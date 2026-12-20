"""Offline headless beam search for World 6-1 main and powerup routes."""
from __future__ import annotations

import argparse
import json
import shutil
import subprocess
from pathlib import Path

from common import tool_path

ROOT = Path(__file__).resolve().parents[2]
PRELUDE = """eve_init <- function() {};eve_update <- function(dt) {};eve_render <- function() {};eve_quit <- function() {};
dofile("main.nut");loadTexture=function(path){return path;};loadAssets();
loadWorld13Assets();loadWorld14Assets();loadWorld21Assets();loadWorld23Assets();loadWorld24Assets();
PARITY_MOVIE_ENABLED=false;
"""


def prepare(folder: Path) -> Path:
    if folder.exists():
        shutil.rmtree(folder)
    folder.mkdir(parents=True, exist_ok=True)
    shutil.copy2(ROOT / "main.nut", folder / "main.nut")
    shutil.copytree(ROOT / "scripts", folder / "scripts")
    return folder


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--beam", type=int, default=50)
    parser.add_argument("--steps", type=int, default=260)
    parser.add_argument("--powerup", action="store_true")
    parser.add_argument("--name", default=None)
    args = parser.parse_args()
    out = args.output.resolve()
    out.mkdir(parents=True, exist_ok=True)

    powerup_mode = "true" if args.powerup else "false"
    code = (
        PRELUDE
        + r"""
function copyState(value,memo=null) {
    local t=typeof value;
    if(t!="table" && t!="array") return value;
    if(memo==null) memo={};
    if(value in memo) return memo[value];
    local out=t=="table"?{}:[];memo[value]<-out;
    if(t=="table") foreach(k,v in value) {
        if(k=="descriptor" || k=="metatiles") out[k]<-v;
        else out[k]<-copyState(v,memo);
    } else foreach(v in value) out.append(copyState(v,memo));
    return out;
}
function advance(g,mask) {
    parityApplyMask(g,mask);simulateFixed(g,FIXED_DT);
    g.input.jumpQueued=false;g.input.fireQueued=false;g.input.resetQueued=false;
}
local origin=createGame();startLevel(origin,6,1);initializeWorld61Parity(origin);
origin.player.parityOriginFriction=true;
origin.nesFrameCounter=(origin.nesFrameCounter+1)&255;
local beam=[{g=origin,path=[],score=origin.player.x}];
local found=null;
local requirePowerup=POWERUP_MODE;
for(local step=0;step<STEPS;step+=1) {
    local candidates=[],seen={};
    foreach(node in beam) foreach(mask in [130,131,2,3,66,67]) {
        local g=copyState(node.g),path=clone node.path;
        for(local f=0;f<8;f+=1) {advance(g,mask);path.append(mask);if(g.player.dead) break;}
        if(g.player.dead || g.lives!=3 || g.player.y>240.0) continue;
        local p=g.player;
        if(g.state=="endLevel" || g.state=="flagSlide") {
            if(!requirePowerup || p.big) {found={g=g,path=path};break;}
            continue;
        }
        if(requirePowerup && !p.big && p.x>680.0) continue;
        local key=(floor(p.x/4.0))+":"+(floor(p.y/4.0))+":"+(p.grounded?1:0)+":"+
            (p.big?1:0)+":"+(g.input.jumpDown?1:0)+":"+floor(p.nesYSpeed)+":"+floor(p.nesXSpeed/8.0);
        if(key in seen) continue;seen[key]<-true;
        local score=p.x-(p.y>208.0?(p.y-208.0)*2.0:0.0);
        if(requirePowerup) {
            if(p.big) score=5000.0+p.x-(p.y>208.0?(p.y-208.0)*2.0:0.0);
            else {
                local bumped=getTile(g,36,5)==TILE_USED;
                if(bumped) {
                    score=2500.0;
                    foreach(item in g.powerups) if(item.active) score+=1000.0-fabs(p.x-item.x)*2.0-fabs(p.y-item.y);
                } else {
                    score=p.x<576.0?p.x:(576.0-fabs(p.x-576.0)*2.0);
                    if(p.x>=552.0 && p.x<=608.0) score+=(200.0-p.y)*3.0;
                }
            }
        }
        candidates.append({g=g,path=path,score=score});
    }
    if(found!=null) break;
    candidates.sort(function(a,b){return a.score>b.score?-1:(a.score<b.score?1:0);});
    beam=[];
    for(local i=0;i<candidates.len() && i<BEAM;i+=1) beam.append(candidates[i]);
    if(beam.len()==0) {print("NO_CANDIDATES\n");break;}
    if((step%10)==0) print("PROGRESS "+step+" x="+beam[0].g.player.x+" y="+beam[0].g.player.y+" big="+beam[0].g.player.big+"\n");
}
local best=found!=null?found:(beam.len()>0?beam[0]:null);
if(best!=null) {
    local csv="";foreach(i,mask in best.path) csv+=(i?",":"")+mask;
    print("MASKS [0,"+csv+"]\n");
    print("RESULT "+best.g.state+" x="+best.g.player.x+" big="+best.g.player.big+" found="+(found!=null)+"\n");
}
"""
    )
    code = (
        code.replace("STEPS", str(args.steps))
        .replace("BEAM", str(args.beam))
        .replace("POWERUP_MODE", powerup_mode)
    )
    script = out / "search.nut"
    script.write_text(code, encoding="utf-8", newline="\n")
    r = subprocess.run(
        [str(tool_path("eve")), "run", "--no-window", "-r", str(script)],
        cwd=prepare(out / "runtime"),
        capture_output=True,
        text=True,
        timeout=600,
    )
    (out / "engine.log").write_text(r.stdout + "\n" + r.stderr, encoding="utf-8", newline="\n")
    print("\n".join(line for line in r.stdout.splitlines() if not line.startswith("MASKS ")))
    rows = [json.loads(line[6:]) for line in r.stdout.splitlines() if line.startswith("MASKS ")]
    if not rows:
        raise RuntimeError(f"No route; inspect {out / 'engine.log'}")
    masks = rows[-1]
    # Pad enough frames to complete flagpole slide, castle walk, time tally, fireworks,
    # and transition into 6-2 (+ controlled movement tail).
    masks.extend([0] * 700)
    sections = []
    start = 0
    for end in range(1, len(masks) + 1):
        if end < len(masks) and masks[end] == masks[start]:
            continue
        if masks[start]:
            sections.append(
                {
                    "start": start,
                    "end": end - 1,
                    "buttons": [
                        button
                        for bit, button in [(1, "a"), (2, "b"), (64, "left"), (128, "right")]
                        if masks[start] & bit
                    ],
                }
            )
        start = end
    name = args.name or ("world-6-1-powerup-complete" if args.powerup else "world-6-1-main-complete")
    movie = {
        "schema": "smb-parity-movie-v1",
        "name": name,
        "level_id": "6-1",
        "world": 6,
        "level": 1,
        "origin": "normal-entrance",
        "frames": len(masks),
        "description": (
            "World 6-1 powerup route from normal small-Mario entrance."
            if args.powerup
            else "World 6-1 main route from normal small-Mario entrance."
        ),
        "reference_bootstrap": {
            "frames": 800,
            "inputs": [{"start": 40, "end": 46, "buttons": ["start"]}],
        },
        "inputs": sections,
    }
    (out / "movie.json").write_text(json.dumps(movie, indent=2) + "\n", encoding="utf-8", newline="\n")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
