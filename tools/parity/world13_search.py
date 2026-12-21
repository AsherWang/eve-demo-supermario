"""Offline headless beam search for World 1-3 powerup route."""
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
loadWorld13Assets();loadWorld14Assets();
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
    parser.add_argument("--beam", type=int, default=40)
    parser.add_argument("--steps", type=int, default=420)
    parser.add_argument("--name", default="world-1-3-powerup-complete")
    args = parser.parse_args()
    out = args.output.resolve()
    out.mkdir(parents=True, exist_ok=True)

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
        if(k=="world13Metatiles" || k=="world13Blocks" || k=="world13BaseTiles") out[k]<-v;
        else if(k=="tiles") out[k]<-clone v;
        else out[k]<-copyState(v,memo);
    } else foreach(v in value) out.append(copyState(v,memo));
    return out;
}
function advance(g,mask) {
    parityApplyMask(g,mask);simulateFixed(g,FIXED_DT);
    g.input.jumpQueued=false;g.input.fireQueued=false;g.input.resetQueued=false;
}
local origin=createGame();startWorld1Stage(origin,3);initializeWorld13Parity(origin);
origin.player.parityOriginFriction=true;
origin.nesFrameCounter=(origin.nesFrameCounter+1)&255;
local beam=[{g=origin,path=[],score=origin.player.x,gotBig=false,spawnedPu=false}];
local found=null;
for(local step=0;step<STEPS;step+=1) {
    local candidates=[],seen={};
    foreach(node in beam) {
        local actionMasks = [130, 131, 2, 3, 66, 67];
        if(!node.gotBig && node.g.player.x>=880.0 && node.g.player.x<=1040.0) {
            actionMasks = [130, 131, 2, 3, 66, 67, 128, 129, 0, 1];
        } else if(node.g.state!="playing") {
            actionMasks = [0];
        }
        foreach(mask in actionMasks) {
            local g=copyState(node.g),path=clone node.path;
            local gotBig=node.gotBig,spawnedPu=node.spawnedPu;
            local chunk = (!gotBig && g.player.x>=890.0 && g.player.x<=1020.0) ? 4 : 8;
            for(local f=0;f<chunk;f+=1) {
                advance(g,mask);path.append(mask);
                if(g.powerups.len()>0) spawnedPu=true;
                if(g.player.big) gotBig=true;
                if(g.player.dead) break;
            }
            if(g.player.dead || g.lives!=3 || (g.state=="playing" && g.player.y>240.0)) continue;
            if(gotBig && !g.player.big) continue;
            local p=g.player;
            if(g.state=="endLevel" || g.state=="flagSlide") {
                if(p.big) {found={g=g,path=path,gotBig=gotBig,spawnedPu=spawnedPu};break;}
                continue;
            }
            if(!gotBig && p.x>1060.0) continue;
            local key=(gotBig?"B":(spawnedPu?"S":"N"))+":"+g.state+":"+
                (floor(p.x/4.0))+":"+(floor(p.y/4.0))+":"+(p.grounded?1:0)+":"+
                (g.input.jumpDown?1:0)+":"+floor(p.nesYSpeed)+":"+floor(p.nesXSpeed/8.0);
            if(key in seen) continue;seen[key]<-true;
            local score=p.x-(p.y>208.0?(p.y-208.0)*2.0:0.0);
            if(gotBig) {
                score = 20000.0 + p.x - (p.y>208.0?(p.y-208.0)*2.0:0.0);
            } else if(spawnedPu) {
                local puDist = 500.0;
                foreach(item in g.powerups) if(item.active) {
                    local d = fabs(p.x - item.x) + fabs(p.y - item.y);
                    if(d < puDist) puDist = d;
                }
                score = 10000.0 - puDist * 4.0;
            } else if(p.x >= 870.0) {
                // Guide Mario onto row-13 ledge (p.y==192) under Q-block (59, 10) at x=944, y=160
                score = 3000.0 - fabs(p.x - 944.0)*3.0 + (p.y >= 170.0 ? 800.0 : 0.0);
            }
            candidates.append({g=g,path=path,score=score,gotBig=gotBig,spawnedPu=spawnedPu});
        }
        if(found!=null) break;
    }
    if(found!=null) break;
    candidates.sort(function(a,b){return a.score>b.score?-1:(a.score<b.score?1:0);});
    beam=[];
    for(local i=0;i<candidates.len() && i<BEAM;i+=1) beam.append(candidates[i]);
    if(beam.len()==0) {print("NO_CANDIDATES\n");break;}
    if((step%10)==0) print("PROGRESS "+step+" st="+beam[0].g.state+" x="+beam[0].g.player.x+" y="+beam[0].g.player.y+" big="+beam[0].gotBig+" sp="+beam[0].spawnedPu+"\n");
}
local best=found!=null?found:(beam.len()>0?beam[0]:null);
if(best!=null) {
    local csv="";foreach(i,mask in best.path) csv+=(i?",":"")+mask;
    print("MASKS [0,"+csv+"]\n");
    print("RESULT "+best.g.state+" x="+best.g.player.x+" big="+best.gotBig+" sp="+best.spawnedPu+" found="+(found!=null)+"\n");
}
"""
    )
    code = code.replace("STEPS", str(args.steps)).replace("BEAM", str(args.beam))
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
    masks.extend([0] * 1000)
    sections = []
    start = 0
    for end in range(1, len(masks) + 1):
        if end < len(masks) and masks[end] == masks[start]:
            continue
        if masks[start]:
            sections.append(
                {
                    "port": 0,
                    "start": start,
                    "end": end - 1,
                    "buttons": [
                        button
                        for bit, button in [(1, "a"), (2, "b"), (32, "down"), (64, "left"), (128, "right")]
                        if masks[start] & bit
                    ],
                }
            )
        start = end
    movie = {
        "schema": "smb-parity-movie-v1",
        "name": args.name,
        "level_id": "1-3",
        "world": 1,
        "level": 3,
        "origin": "normal-entrance",
        "frames": len(masks),
        "description": "World 1-3 powerup route from normal small-Mario entrance.",
        "reference_bootstrap": {
            "frames": 700,
            "inputs": [{"port": 0, "start": 40, "end": 46, "buttons": ["start"]}],
        },
        "inputs": sections,
    }
    (out / "movie.json").write_text(json.dumps(movie, indent=2) + "\n", encoding="utf-8", newline="\n")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
