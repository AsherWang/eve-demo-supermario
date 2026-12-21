"""Offline beam search for World 7-3 main and powerup routes using eve.exe --no-window."""
import argparse
import json
import subprocess
from pathlib import Path
from common import tool_path

ROOT = Path(__file__).resolve().parents[2]


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("--output", type=Path, required=True)
    p.add_argument("--powerup", action="store_true")
    p.add_argument("--beam", type=int, default=40)
    p.add_argument("--steps", type=int, default=350)
    p.add_argument("--name", type=str, default=None)
    args = p.parse_args()
    out = args.output.resolve()
    out.mkdir(parents=True, exist_ok=True)
    name = args.name or (
        "world-7-3-powerup-complete" if args.powerup else "world-7-3-main-complete"
    )

    code = r'''
eve_init <- function() {};eve_update <- function(dt) {};eve_render <- function() {};eve_quit <- function() {};
dofile("main.nut");
loadTexture=function(path){return path;};
loadAssets();
loadWorld73Assets();

function copyState(value) {
    local t=typeof value;
    if(t=="table") {
        local out={};
        foreach(k,v in value) {
            if(k=="descriptor" || k=="baseTiles" || k=="commands" || k=="baseMetatiles") out[k] <- v;
            else out[k] <- copyState(v);
        }
        return out;
    }
    if(t=="array") {
        local out=[];
        foreach(v in value) out.append(copyState(v));
        return out;
    }
    return value;
}

function advance(g,mask) {
    parityApplyMask(g,mask);
    simulateFixed(g,FIXED_DT);
    g.input.jumpQueued=false;
    g.input.fireQueued=false;
    g.input.resetQueued=false;
    g.soundEvents.clear();
}

local WANT_POWERUP = WANT_POWERUP_BOOL;
local origin=createGame();
startLevel(origin,7,3);
initializeWorld73Parity(origin);
origin.player.parityOriginFriction=true;
origin.nesFrameCounter=(origin.nesFrameCounter+1)&255;

local beam=[{g=origin,path=[],score=origin.player.x,gotPowerup=false,bumped=false}];
local found=null;
for(local step=0;step<STEPS;step+=1) {
    local candidates=[],seen={};
    foreach(node in beam) {
        local masks=[130,131,2,3];
        if(WANT_POWERUP && !node.gotPowerup && node.g.player.x>=1550.0 && node.g.player.x<=1700.0)
            masks=[130,131,0,1,64,65,128,129];
        foreach(mask in masks) {
            local g=copyState(node.g),path=clone node.path;
            local dead=false;
            for(local f=0;f<8;f+=1) {
                advance(g,mask);
                path.append(mask);
                if(g.player.dead || g.lives!=3) {dead=true;break;}
                if(g.state!="playing") break;
            }
            if(dead || g.player.y>240.0) continue;
            local p=g.player;
            local bumped=node.bumped || getTile(g,102,5)==TILE_USED;
            local gotPowerup=node.gotPowerup || p.big;
            if(WANT_POWERUP && !node.gotPowerup && p.big && p.y<96.0) continue; // collect cleanly on bridge, not inside Q-block!
            if(WANT_POWERUP && node.gotPowerup && !p.big) continue; // must keep powerup!
            if(WANT_POWERUP && !bumped && p.x>1664.0) continue; // missed Q-block!
            if(WANT_POWERUP && bumped && !gotPowerup && p.x>1730.0) continue; // left bridge without collecting!
            if(g.state!="playing") {
                if(WANT_POWERUP && !p.big) continue;
                found={g=g,path=path,gotPowerup=gotPowerup};
                break;
            }
            local key=(gotPowerup?2:(bumped?1:0))+":"+(floor(p.x/6.0))+":"+(floor(p.y/8.0))+":"+(p.grounded?1:0)+":"+(g.input.jumpDown?1:0)+":"+(p.transformFrames>0?1:0);
            if(key in seen) continue;
            seen[key] <- true;
            local score=p.x;
            if(WANT_POWERUP) {
                if(gotPowerup) score += 10000.0;
                else if(bumped) {
                    score += 5000.0 - abs(p.x-1648.0)*2.0;
                    foreach(item in g.powerups) if(item.active) score += 500.0 - abs(p.x-item.x)*3.0;
                } else if(p.x>=1550.0) {
                    score = 1550.0 + (p.x-1550.0)*0.5 - abs(p.x-1632.0)*2.0;
                    if(p.x>=1616.0 && p.x<=1648.0 && !p.grounded && p.y<128.0) score += 200.0;
                }
            }
            candidates.append({g=g,path=path,score=score,gotPowerup=gotPowerup,bumped=bumped});
        }
        if(found!=null) break;
    }
    if(found!=null) break;
    candidates.sort(function(a,b){return a.score>b.score?-1:(a.score<b.score?1:0);});
    beam=[];
    for(local i=0;i<candidates.len() && i<BEAM;i+=1) beam.append(candidates[i]);
    if(beam.len()==0) {print("NO_CANDIDATES\n");break;}
    if((step%20)==0) {
        local b=beam[0];
        print("PROGRESS step="+step+" x="+b.g.player.x+" y="+b.g.player.y+" bumped="+b.bumped+" big="+b.gotPowerup+" frames="+b.path.len()+"\n");
    }
}
local best=found!=null?found:(beam.len()>0?beam[0]:null);
if(best!=null) {
    local g=copyState(best.g),path=clone best.path;
    local controlCount=0;
    if(found!=null) {
        for(local f=0;f<1000;f+=1) {
            local mask=0;
            if(g.world==7 && g.level==4 && g.state=="playing" && !g.player.dead) {
                mask=130; // b + right
                controlCount+=1;
            }
            advance(g,mask);
            path.append(mask);
            if(controlCount>=40) break;
        }
    }
    local csv="";foreach(i,m in path) csv+=(i?",":"")+m;
    print("MASKS [0,"+csv+"]\n");
    print("RESULT found="+(found!=null?1:0)+" state="+g.state+" world="+g.world+" level="+g.level+" big="+(g.player.big?1:0)+" lives="+g.lives+" x="+g.player.x+" control="+controlCount+" frames="+(path.len()+1)+"\n");
}
'''
    code = (
        code.replace("WANT_POWERUP_BOOL", "true" if args.powerup else "false")
        .replace("STEPS", str(args.steps))
        .replace("BEAM", str(args.beam))
    )
    script = out / "search.nut"
    script.write_text(code, encoding="utf-8", newline="\n")
    r = subprocess.run(
        [str(tool_path("eve")), "run", "--no-window", "-r", str(script)],
        cwd=ROOT,
        capture_output=True,
        text=True,
        timeout=600,
    )
    (out / "engine.log").write_text(r.stdout + "\n" + r.stderr, encoding="utf-8")
    print("\n".join(l for l in r.stdout.splitlines() if not l.startswith("MASKS ")))
    rows = [json.loads(l[6:]) for l in r.stdout.splitlines() if l.startswith("MASKS ")]
    if not rows:
        raise RuntimeError(f"Search failed; inspect {out / 'engine.log'}")
    masks = rows[-1]
    sections = []
    start = 0
    for end in range(1, len(masks) + 1):
        if end < len(masks) and masks[end] == masks[start]:
            continue
        if masks[start]:
            sections.append(
                dict(
                    port=0,
                    start=start,
                    end=end - 1,
                    buttons=[
                        btn
                        for bit, btn in [(1, "a"), (2, "b"), (64, "left"), (128, "right")]
                        if masks[start] & bit
                    ],
                )
            )
        start = end
    movie = dict(
        schema="smb-parity-movie-v1",
        name=name,
        level_id="7-3",
        origin="normal-entrance",
        world=7,
        level=3,
        description=f"World 7-3 {'powerup' if args.powerup else 'main'} route from normal entrance through flagpole/castle and 40 controlled movement frames in 7-4.",
        frames=len(masks),
        inputs=sections,
        reference_bootstrap=dict(
            frames=600,
            inputs=[dict(port=0, start=40, end=46, buttons=["start"])],
        ),
        capture_frames=list(range(len(masks))),
    )
    movie_path = out / "movie.json"
    movie_path.write_text(json.dumps(movie, indent=2) + "\n", encoding="utf-8", newline="\n")
    print("Wrote", movie_path)


if __name__ == "__main__":
    main()
