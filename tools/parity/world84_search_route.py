"""Offline staged beam input search for all 3 World 8-4 normal-entrance routes."""
import argparse
import json
import subprocess
from pathlib import Path
from world84_harness import PRELUDE, prepare
from common import tool_path


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument('--output', type=Path, required=True)
    p.add_argument('--beam', type=int, default=60)
    p.add_argument(
        '--route',
        choices=['main-complete', 'wrong-pipe-recover', 'loopback-recover'],
        required=True,
    )
    p.add_argument('--name', type=str)
    args = p.parse_args()
    name = args.name or f'world-8-4-{args.route}'
    out = args.output.resolve()
    out.mkdir(parents=True, exist_ok=True)

    code = PRELUDE + r'''
function copyState(value, memo = null) {
    local t=typeof value;
    if(t!="table" && t!="array") return value;
    if(memo==null) memo={};
    if(value in memo) return memo[value];
    if(t=="table") {
        local out={};
        memo[value] <- out;
        foreach(k,v in value) {
            if(k=="baseMetatiles" || k=="scrollLockColumns" || k=="goombas" || k=="levelCoins" ||
               k=="powerups" || k=="fireballs" || k=="brickDebris" || k=="enterablePipes" ||
               k=="soundEvents" || k=="frenzyCommands") out[k]<-v;
            else if(k=="tiles") out[k]<-clone v;
            else if(k=="metatiles") {
                local cols=[]; foreach(c in v) cols.append(clone c); out[k]<-cols;
            }
            else out[k]<-copyState(v, memo);
        }
        return out;
    }
    local out=[];
    memo[value] <- out;
    foreach(v in value) out.append(copyState(v, memo));
    return out;
}

function advance(g, mask) {
    parityApplyMask(g, mask);
    simulateFixed(g, FIXED_DT);
    g.input.jumpQueued = false;
    g.input.fireQueued = false;
    g.input.resetQueued = false;
}

function runAutoTransition(g, path) {
    // Advance automatically with mask=0 while in pipe/reload/exit states until playing again.
    local guard = 0;
    while(g.state != "playing" && !g.player.dead && guard < 300) {
        advance(g, 0);
        path.append(0);
        guard += 1;
    }
}

function searchSegment(startNode, label, maxSteps, stepFrames, beamWidth, masksFn, goalFn, scoreFn, pruneFn) {
    local beam = [startNode];
    local found = null;
    for(local step = 0; step < maxSteps; step += 1) {
        local candidates = [], seen = {};
        foreach(node in beam) {
            local masks = masksFn(node.g);
            foreach(mask in masks) {
                local g = copyState(node.g);
                local path = clone node.path;
                local hitGoal = false;
                for(local f = 0; f < stepFrames; f += 1) {
                    advance(g, mask);
                    path.append(mask);
                    if(g.player.dead || g.lives != 3) break;
                    if(goalFn(g)) { hitGoal = true; break; }
                }
                if(g.player.dead || g.lives != 3) continue;
                if(hitGoal) {
                    found = {g = g, path = path, score = 0};
                    break;
                }
                if(pruneFn(g)) continue;
                local p = g.player;
                local hiddenHit = getTile(g, 150, 9) == TILE_USED ? 1 : 0;
                local key = g.area + ":" + g.state + ":" + hiddenHit + ":" + g.world84.loopCount + ":" +
                    floor(p.x / 4.0) + ":" + floor(p.y / 4.0) + ":" + (p.grounded ? 1 : 0) + ":" +
                    (g.input.jumpDown ? 1 : 0) + ":" + floor(p.nesYSpeed) + ":" + floor(p.nesXSpeed / 8.0);
                if(key in seen) continue;
                seen[key] <- true;
                candidates.append({g = g, path = path, score = scoreFn(g)});
            }
            if(found != null) break;
        }
        if(found != null) {
            print("SEG " + label + " FOUND at step=" + step + " frames=" + found.path.len() +
                  " state=" + found.g.state + " area=" + found.g.area +
                  " x=" + found.g.player.x + " y=" + found.g.player.y + "\n");
            return found;
        }
        candidates.sort(function(a, b) { return a.score > b.score ? -1 : (a.score < b.score ? 1 : 0); });
        beam = [];
        for(local i = 0; i < candidates.len() && i < beamWidth; i += 1) beam.append(candidates[i]);
        if(beam.len() == 0) {
            print("SEG " + label + " NO_CANDIDATES at step=" + step + "\n");
            return null;
        }
        if((step % 15) == 0) {
            local b0 = beam[0].g;
            print("SEG " + label + " step=" + step + " x=" + b0.player.x + " y=" + b0.player.y +
                  " cam=" + b0.cameraX + " col=" + b0.world84.currentColumn + " loops=" + b0.world84.loopCount + "\n");
        }
    }
    print("SEG " + label + " FAILED (best x=" + beam[0].g.player.x + " y=" + beam[0].g.player.y + ")\n");
    return null;
}

local ROUTE = "ROUTE_NAME";
local BEAM = BEAM_WIDTH;
local origin = createGame();
startLevel(origin, 8, 4);
origin.player.parityOriginFriction = true;
origin.nesFrameCounter = (origin.nesFrameCounter + 1) & 255;
local cur = {g = origin, path = [], score = 0};

// Helper: search to vertical pipe at pipeCol (entering pipeDown).
// Note: in Section 1, reaching pipe c81 triggers ROM page-6 loopback right before the pipe,
// moving the buffered pipe from col 81 (x=1304) to col 17 (x=280) while preserving dest page 7!
function goToPipe(node, label, pipeCol, pipeTopY, maxX, needHiddenBlock = false, wantExtraLoop = false) {
    local baseTargetX = pipeCol * 16.0 + 8.0;
    local startLoops = node.g.world84.loopCount;
    local allowLoopRewind = (pipeCol == 81);
    return searchSegment(
        node, label, 220, 6, BEAM,
        function(g) {
            local p = g.player;
            local tx = (allowLoopRewind && g.world84.loopCount > startLoops) ? (17 * 16.0 + 8.0) : baseTargetX;
            if(!wantExtraLoop && abs(p.x - tx) < 32.0 && p.grounded)
                return [32, 130, 131, 66, 67, 0, 128, 64];
            if(needHiddenBlock && p.x >= 2350.0 && p.x <= 2460.0)
                return [130, 131, 128, 129, 66, 67, 64, 65, 1, 0, 32];
            return [130, 131, 128, 2, 3, 66, 67];
        },
        function(g) {
            if(wantExtraLoop) return g.world84.loopCount > startLoops && g.player.x > 460.0;
            return g.state == "pipeDown";
        },
        function(g) {
            local p = g.player;
            if(wantExtraLoop) return (g.world84.loopCount - startLoops) * 20000.0 + p.x * 2.5;
            local looped = allowLoopRewind && g.world84.loopCount > startLoops;
            local tx = looped ? (17 * 16.0 + 8.0) : baseTargetX;
            local s = looped ? 25000.0 : 0.0;
            if(needHiddenBlock) {
                local hit = getTile(g, 150, 9) == TILE_USED;
                if(!hit) {
                    s = 5000.0 - abs(p.x - 2400.0) * 3.0;
                    if(abs(p.x - 2400.0) < 20.0 && p.y < 185.0) s += (200.0 - p.y) * 4.0;
                } else {
                    s = 20000.0 - abs(p.x - tx) * 4.0 + (220.0 - p.y) * 6.0;
                    if(p.x >= 2428.0 && p.x <= 2454.0 && p.y <= 92.0) s += 5000.0;
                }
            } else {
                s += 10000.0 - abs(p.x - tx) * 3.0;
                if(abs(p.x - tx) < 120.0) s += (220.0 - abs(p.y - (pipeTopY - 16.0))) * 2.5;
                if(abs(p.x - tx) < 16.0 && p.grounded && abs(p.y - (pipeTopY - 16.0)) < 4.0) s += 3000.0;
            }
            if(p.y > 208.0) s -= (p.y - 208.0) * 10.0;
            return s;
        },
        function(g) {
            if(!wantExtraLoop && g.state != "playing") return true;
            if(!wantExtraLoop && !allowLoopRewind && g.world84.loopCount != startLoops) return true;
            if(allowLoopRewind && g.world84.loopCount > startLoops + 1) return true;
            if(g.player.y > 236.0) return true;
            local mx = (allowLoopRewind && g.world84.loopCount > startLoops) ? 400.0 : maxX;
            if(!wantExtraLoop && g.player.x > mx) return true;
            return false;
        }
    );
}

// 1. Optional detour (wrong-pipe or loopback)
if(ROUTE == "wrong-pipe-recover") {
    cur = goToPipe(cur, "wrong-pipe-c51", 51, 176.0, 920.0, false, false);
    if(cur != null) runAutoTransition(cur.g, cur.path);
} else if(ROUTE == "loopback-recover") {
    cur = goToPipe(cur, "loopback-p6", 99, 176.0, 2000.0, false, true);
}

// 2. Section 1: correct pipe c81 -> page 7
if(cur != null) {
    cur = goToPipe(cur, "sec1-pipe-c81", 81, 128.0, 1400.0, false, false);
    if(cur != null) runAutoTransition(cur.g, cur.path);
}

// 3. Section 2: hidden block c150 + high pipe c152 -> page 12
if(cur != null) {
    cur = goToPipe(cur, "sec2-pipe-c152", 152, 96.0, 2520.0, true, false);
    if(cur != null) runAutoTransition(cur.g, cur.path);
}

// 4. Section 3: Flying Cheep-Cheep lava -> pipe c228 -> water 0x02
if(cur != null) {
    cur = goToPipe(cur, "sec3-pipe-c228", 228, 128.0, 3740.0, false, false);
    if(cur != null) runAutoTransition(cur.g, cur.path);
}

// 5. Water 0x02: swim to side pipe c68 -> page 16
if(cur != null) {
    cur = searchSegment(
        cur, "water-sidepipe-c68", 240, 6, BEAM,
        function(g) { return [128, 129, 130, 131, 0, 1, 64, 65]; },
        function(g) { return g.state == "pipeSide"; },
        function(g) {
            local p = g.player;
            local s = p.x * 3.0;
            // Mid-height swimming lane avoids ceiling/floor firebars; near c68 aim for y=128 (row 8)
            if(p.x > 960.0) s += (160.0 - abs(p.y - 128.0)) * 3.0;
            else s += (120.0 - abs(p.y - 120.0)) * 1.0;
            return s;
        },
        function(g) { return g.area != "water" || g.state != "playing" || g.player.y > 236.0; }
    );
    if(cur != null) runAutoTransition(cur.g, cur.path);
}

// 6. Section 4: Hammer Bro + Podoboo + Final Bowser -> Axe c301
if(cur != null) {
    cur = searchSegment(
        cur, "sec4-axe-c301", 200, 6, BEAM,
        function(g) { return [130, 131, 128, 2, 3, 66, 67]; },
        function(g) { return g.state == "world84Axe"; },
        function(g) {
            local p = g.player;
            local s = p.x * 3.0;
            if(p.x >= 4550.0 && p.y > 160.0) s -= (p.y - 160.0) * 8.0;
            return s;
        },
        function(g) { return g.state != "playing" || g.player.y > 236.0; }
    );
}

// 7. Run complete Final Princess Peach Ending (through task=4 WorldEndTimer == 0 + 60 frames)
local endedOk = false;
if(cur != null) {
    local g = cur.g, path = cur.path;
    local postTimerFrames = 0;
    for(local f = 0; f < 1400; f += 1) {
        advance(g, 0);
        path.append(0);
        if(g.state == "world84EndWorld" && g.world84.worldEndTimer == 0) {
            postTimerFrames += 1;
            if(postTimerFrames >= 60) { endedOk = true; break; }
        }
    }
    // Verify clean replay from fresh origin matches final state!
    local vg = createGame();
    startLevel(vg, 8, 4);
    PARITY_MOVIE_ENABLED = true;
    PARITY_MOVIE_NAME = "verify";
    PARITY_FRAME_MASKS = [0];
    foreach(m in path) PARITY_FRAME_MASKS.append(m);
    PARITY_CAPTURE_FRAMES = [];
    parityInitialize(vg);
    for(local f = 0; f < PARITY_FRAME_MASKS.len(); f += 1) {
        vg.parity.frame = f;
        vg.parity.awaitingCapture = false;
        parityAdvanceOneFrame(vg);
    }
    local replayOk = vg.state == "world84EndWorld" && vg.world84.victoryTask == 4 &&
                     vg.world84.worldEndTimer == 0 && vg.lives == 3;
    print("REPLAY_CHECK ok=" + (replayOk ? 1 : 0) + " state=" + vg.state + " task=" + vg.world84.victoryTask +
          " wet=" + vg.world84.worldEndTimer + " lives=" + vg.lives + " x=" + vg.player.x + "\n");
    local csv = "";
    foreach(i, mask in path) csv += (i ? "," : "") + mask;
    print("MASKS [0," + csv + "]\n");
    print("RESULT ok=" + ((endedOk && replayOk) ? 1 : 0) + " state=" + g.state + " task=" + g.world84.victoryTask +
          " wet=" + g.world84.worldEndTimer + " loops=" + g.world84.loopCount +
          " lives=" + g.lives + " frames=" + (path.len() + 1) + "\n");
}
'''
    code = code.replace('ROUTE_NAME', args.route).replace('BEAM_WIDTH', str(args.beam))
    script = out / 'search.nut'
    script.write_text(code, encoding='utf-8', newline='\n')
    with (out / 'engine.log').open('w', encoding='utf-8') as log:
        subprocess.run(
            [str(tool_path('eve')), 'run', '--no-window', '-r', str(script)],
            cwd=prepare(out / 'runtime'),
            stdout=log,
            stderr=subprocess.STDOUT,
            text=True,
            timeout=600,
        )
    stdout = (out / 'engine.log').read_text(encoding='utf-8')
    print('\n'.join(line for line in stdout.splitlines() if not line.startswith('MASKS ')))
    rows = [json.loads(line[6:]) for line in stdout.splitlines() if line.startswith('MASKS ')]
    if not rows:
        raise RuntimeError('No route; inspect ' + str(out / 'engine.log'))
    masks = rows[-1]
    sections = []
    start = 0
    for end in range(1, len(masks) + 1):
        if end < len(masks) and masks[end] == masks[start]:
            continue
        if masks[start]:
            sections.append(dict(
                start=start,
                end=end - 1,
                buttons=[button for bit, button in [(1, 'a'), (2, 'b'), (32, 'down'), (64, 'left'), (128, 'right')] if masks[start] & bit],
            ))
        start = end
    movie = dict(
        schema='smb-parity-movie-v1',
        name=name,
        level_id='8-4',
        origin='normal-entrance',
        world=8,
        level=4,
        frames=len(masks),
        description=f'World 8-4 {args.route} route from normal entrance through all castle sections, underwater sub-area, Final Bowser, and Princess Peach ending.',
        reference_bootstrap=dict(frames=800, inputs=[dict(start=40, end=46, buttons=['start'])]),
        inputs=sections,
        capture_frames=list(range(len(masks))),
    )
    (out / 'movie.json').write_text(json.dumps(movie, indent=2) + '\n', encoding='utf-8', newline='\n')


if __name__ == '__main__':
    main()
