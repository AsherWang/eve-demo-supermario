"""Offline beam input search for all 4 World 7-4 normal-entrance routes."""
import argparse
import json
import subprocess
from pathlib import Path
from world74_harness import PRELUDE, prepare
from common import tool_path


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument('--output', type=Path, required=True)
    p.add_argument('--beam', type=int, default=50)
    p.add_argument('--steps', type=int, default=400)
    p.add_argument(
        '--route',
        choices=['correct-clear', 'maze1-recover', 'maze2-recover', 'repeated-loops-recover'],
        required=True,
    )
    p.add_argument('--name', type=str)
    args = p.parse_args()
    name = args.name or f'world-7-4-{args.route}'
    out = args.output.resolve()
    out.mkdir(parents=True, exist_ok=True)

    # Expected sequence of (page, want_correct) decisions for each route.
    # For maze1-recover: fail step 3 of maze 1 (lower/middle instead of upper) -> loopback -> pass maze 1 -> pass maze 2.
    # For maze2-recover: pass maze 1 -> fail step 3 of maze 2 -> loopback -> pass maze 2.
    # For repeated-loops-recover:
    #   Maze 1 attempt 1: step 1 correct, step 2 correct, step 3 wrong -> rewind (proves 2/3 rewinds & resets)
    #   Maze 1 attempt 2: step 1 wrong (or step 2 wrong), step 3 wrong -> rewind (proves counters reset to 0)
    #   Maze 1 attempt 3: all 3 correct -> pass
    #   Maze 2: all 3 correct -> pass
    # Wait: let's make step constraints flexible (None means either, True means must match, False means must fail)
    # and require exact rewound outcomes!
    route_plans = {
        'correct-clear': [
            # Maze 1 pass: lower (0xb0), middle (0x80), upper (0x40)
            (4, True), (5, True), (6, True),
            # Maze 2 pass: upper (0x40), middle (0x80), upper (0x40)
            (8, True), (9, True), (10, True),
        ],
        'maze1-recover': [
            # Maze 1 fail (stay lower on step 2/3 -> quick & easy, rewinds at page 6)
            (4, True), (5, False), (6, False),
            # Maze 1 pass
            (4, True), (5, True), (6, True),
            # Maze 2 pass
            (8, True), (9, True), (10, True),
        ],
        'maze2-recover': [
            # Maze 1 pass
            (4, True), (5, True), (6, True),
            # Maze 2 fail (e.g. stay lower/middle -> rewinds at page 10)
            (8, True), (9, True), (10, False),
            # Maze 2 pass
            (8, True), (9, True), (10, True),
        ],
        'repeated-loops-recover': [
            # Maze 1 fail #1: 2 correct + 1 wrong -> rewinds at page 6 (tests counter reset from 2)
            (4, True), (5, True), (6, False),
            # Maze 1 fail #2: 1 correct + 2 wrong -> rewinds at page 6 (proves counters were reset)
            (4, True), (5, False), (6, False),
            # Maze 1 pass
            (4, True), (5, True), (6, True),
            # Maze 2 pass
            (8, True), (9, True), (10, True),
        ],
    }
    plan = route_plans[args.route]

    code = PRELUDE + r'''
function copyState(value) {
    local t=typeof value;
    if(t=="table") {local out={};foreach(k,v in value) {
        if(k=="baseMetatiles") out[k]<-v;
        else out[k]<-copyState(v);
    }return out;}
    if(t=="array") {local out=[];foreach(v in value) out.append(copyState(v));return out;}
    return value;
}
function advance(g,mask) {
    parityApplyMask(g,mask);simulateFixed(g,FIXED_DT);
    g.input.jumpQueued=false;g.input.fireQueued=false;g.input.resetQueued=false;
}
local PLAN = PLAN_JSON;
function desiredYForStep(idx) {
    local page = PLAN[idx][0];
    local wantCorrect = PLAN[idx][1];
    local req = WORLD74_LOOP_PAGES[page];
    if(wantCorrect) return req;
    // Choose an easy reachable wrong lane:
    if(req == 0x40) return 0xb0;
    if(req == 0x80) return 0xb0;
    return 0x80;
}
local origin=createGame();startLevel(origin,7,4);origin.player.parityOriginFriction=true;
origin.nesFrameCounter=(origin.nesFrameCounter+1)&255;
local beam=[{g=origin,path=[],score=origin.player.x}];
local found=null;
for(local step=0;step<STEPS;step+=1) {
    local candidates=[],seen={};
    foreach(node in beam) foreach(mask in [130,131,2,3,66,67]) {
        local g=copyState(node.g),path=clone node.path;
        for(local f=0;f<8;f+=1) {advance(g,mask);path.append(mask);if(g.player.dead) break;}
        if(g.player.dead || g.lives!=3 || g.player.y>240.0) continue;
        local decs = g.world74.loopDecisions;
        local ok = true;
        if(decs.len() > PLAN.len()) ok = false;
        else {
            for(local di=0; di<decs.len(); di+=1) {
                if(decs[di].page != PLAN[di][0] || decs[di].correct != PLAN[di][1]) {
                    ok = false; break;
                }
            }
        }
        if(!ok) continue;
        if(g.state!="playing") {
            if(decs.len() != PLAN.len()) continue;
            found={g=g,path=path};break;
        }
        local p=g.player;
        local dCount = decs.len();
        local key=dCount+":"+(floor(p.x/4.0))+":"+(floor(p.y/4.0))+":"+(p.grounded?1:0)+":"+
            (g.input.jumpDown?1:0)+":"+floor(p.nesYSpeed)+":"+floor(p.nesXSpeed/8.0);
        if(key in seen) continue;seen[key]<-true;
        // Score: huge bonus per completed planned decision, plus forward progress,
        // plus strong lane guidance toward the next checkpoint's desired Y!
        local score = dCount * 20000.0 + p.x;
        if(p.y > 208.0) score -= (p.y - 208.0) * 3.0;
        if(dCount < PLAN.len()) {
            local targetPage = PLAN[dCount][0];
            local targetY = desiredYForStep(dCount) + 16.0; // small Mario p.y = canonicalY + 16
            // Current column approaches targetPage*16; Mario is ~16-19 cols behind currentColumn
            local evalCamX = (targetPage * 16 - 24) * 16.0;
            local distToEval = evalCamX - g.cameraX;
            if(distToEval < 420.0) {
                local dy = abs(p.y - targetY);
                score -= dy * 3.5;
                if(distToEval < 96.0 && p.grounded && abs(p.y - targetY) < 4.0) score += 250.0;
                // Encourage getting onto upper corridor before walls!
                if(targetY < 100.0 && p.y > 140.0 && distToEval < 260.0) score -= 300.0;
            }
            // Extra hint for Maze 2 step 1 (page 8, upper): climb up around cols 96..115
            if(targetPage == 8 && PLAN[dCount][1] && p.x > 1520.0 && p.y > 100.0) score -= (p.y - 80.0) * 2.5;
            // Extra hint for Maze 2 step 3 (page 10, upper): jump up at gap cols 132..135 (x=2112..2160)
            if(targetPage == 10 && PLAN[dCount][1] && p.x > 2040.0 && p.y > 100.0) score -= (p.y - 80.0) * 4.0;
        }
        candidates.append({g=g,path=path,score=score});
    }
    if(found!=null) break;
    candidates.sort(function(a,b){return a.score>b.score?-1:(a.score<b.score?1:0);});
    beam=[];
    for(local i=0;i<candidates.len() && i<BEAM;i+=1) beam.append(candidates[i]);
    if(beam.len()==0) {print("NO_CANDIDATES\n");break;}
    if((step%15)==0) {
        local b0=beam[0].g;
        print("PROGRESS "+step+" decs="+b0.world74.loopDecisions.len()+"/"+PLAN.len()+" loops="+b0.world74.loopCount+" x="+b0.player.x+" y="+b0.player.y+" cam="+b0.cameraX+" col="+b0.world74.currentColumn+"\n");
    }
}
local best=found!=null?found:(beam.len()>0?beam[0]:null);
if(best!=null) {
    local g=copyState(best.g), path=clone best.path;
    local controlCount=0;
    if(found!=null) {
        for(local f=0;f<1000;f+=1) {
            local mask=0;
            if(g.world==8 && g.level==1 && g.state=="playing" && !g.player.dead) {
                mask=130; // b + right
                controlCount+=1;
            }
            advance(g,mask);path.append(mask);
            if(controlCount>=40) break;
        }
    }
    local csv="";foreach(i,mask in path) csv+=(i?",":"")+mask;
    print("MASKS [0,"+csv+"]\n");
    local dstr="";
    foreach(i,d in g.world74.loopDecisions)
        dstr+=(i?",":"")+"(p="+d.page+",y="+d.y+",g="+(d.grounded?1:0)+",ok="+(d.correct?1:0)+",rw="+(d.rewound?1:0)+")";
    print("DECISIONS ["+dstr+"]\n");
    print("RESULT found="+(found!=null?1:0)+" state="+g.state+" world="+g.world+" level="+g.level+" x="+g.player.x+" control="+controlCount+" frames="+(path.len()+1)+"\n");
}
'''
    plan_sq = '[' + ','.join(f'[{pg},{"true" if ok else "false"}]' for pg, ok in plan) + ']'
    code = code.replace('PLAN_JSON', plan_sq)
    code = code.replace('STEPS', str(args.steps)).replace('BEAM', str(args.beam))
    script = out / 'search.nut'
    script.write_text(code, encoding='utf-8', newline='\n')
    r = subprocess.run(
        [str(tool_path('eve')), 'run', '--no-window', '-r', str(script)],
        cwd=prepare(out / 'runtime'),
        capture_output=True,
        text=True,
        timeout=600,
    )
    (out / 'engine.log').write_text(r.stdout + '\n' + r.stderr, encoding='utf-8', newline='\n')
    print('\n'.join(line for line in r.stdout.splitlines() if not line.startswith('MASKS ')))
    rows = [json.loads(line[6:]) for line in r.stdout.splitlines() if line.startswith('MASKS ')]
    if not rows:
        raise RuntimeError('No route; inspect engine.log')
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
                buttons=[button for bit, button in [(1, 'a'), (2, 'b'), (64, 'left'), (128, 'right')] if masks[start] & bit],
            ))
        start = end
    movie = dict(
        schema='smb-parity-movie-v1',
        name=name,
        level_id='7-4',
        origin='normal-entrance',
        world=7,
        level=4,
        frames=len(masks),
        description=f'World 7-4 {args.route} route from normal entrance through castle clear and 40 controlled movement frames in 8-1.',
        reference_bootstrap=dict(frames=800, inputs=[dict(start=40, end=46, buttons=['start'])]),
        inputs=sections,
        capture_frames=list(range(len(masks))),
    )
    (out / 'movie.json').write_text(json.dumps(movie, indent=2) + '\n', encoding='utf-8', newline='\n')


if __name__ == '__main__':
    main()
