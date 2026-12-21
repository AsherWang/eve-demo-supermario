"""Offline headless beam search for World 8-3 main and powerup routes."""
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
    parser.add_argument("--beam", type=int, default=36)
    parser.add_argument("--steps", type=int, default=420)
    parser.add_argument("--powerup", action="store_true")
    parser.add_argument("--name", default=None)
    args = parser.parse_args()
    out = args.output.resolve()
    out.mkdir(parents=True, exist_ok=True)

    pu_mode = "true" if args.powerup else "false"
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
        if(k=="descriptor" || k=="metatiles" || k=="map" || k=="baseTiles" || k=="oamOffset" || k=="miscAvailable") out[k]<-v;
        else if(k=="tiles") out[k]<-clone v;
        else out[k]<-copyState(v,memo);
    } else foreach(v in value) out.append(copyState(v,memo));
    return out;
}
function rebindClosures(g) {
    if("hammerBros" in g) {
        g.hammerBros.oamOffset = function(offset) { return world21ShuffledOamOffset(g, offset); };
        g.hammerBros.miscAvailable = function(slot, alias) { return world83MiscAvailable(g, slot, alias); };
        g.hammerBros.random = g.world83Random;
    }
    if("cannons" in g) g.cannons.random = g.world83Random;
}
function advance(g,mask) {
    parityApplyMask(g,mask);simulateFixed(g,FIXED_DT);
    g.input.jumpQueued=false;g.input.fireQueued=false;g.input.resetQueued=false;
}
local origin=createGame();startLevel(origin,8,3);initializeWorld83Parity(origin);
origin.player.parityOriginFriction=true;
origin.nesFrameCounter=(origin.nesFrameCounter+1)&255;
local beam=[{g=origin,path=[],score=origin.player.x,gotBig=false,spawnedPu=false}];
local found=null;
local requirePu=PU_MODE;
for(local step=0;step<STEPS;step+=1) {
    local candidates=[],seen={};
    foreach(node in beam) {
        local actionMasks = [130, 131, 2, 3, 66, 67];
        if(requirePu && !node.gotBig && node.g.player.x>=960.0 && node.g.player.x<=1160.0) {
            actionMasks = [130, 131, 2, 3, 66, 67, 128, 129, 0, 1];
        } else if(node.g.state!="playing") {
            actionMasks = [0];
        }
        foreach(mask in actionMasks) {
            local g=copyState(node.g),path=clone node.path;
            rebindClosures(g);
            local gotBig=node.gotBig,spawnedPu=node.spawnedPu;
            local chunk = (requirePu && !gotBig && g.player.x>=980.0 && g.player.x<=1140.0) ? 4 : 8;
            for(local f=0;f<chunk;f+=1) {
                advance(g,mask);path.append(mask);
                if(g.powerups.len()>0) spawnedPu=true;
                if(g.player.big) gotBig=true;
                if(g.player.dead) break;
            }
            if(g.player.dead || g.lives!=3 || (g.state=="playing" && g.player.y>240.0)) continue;
            if(requirePu && gotBig && !g.player.big) continue;
            local p=g.player;
            if(g.state=="endLevel" || g.state=="flagSlide") {
                if(!requirePu || p.big) {found={g=g,path=path,gotBig=gotBig,spawnedPu=spawnedPu};break;}
                continue;
            }
            if(requirePu && !gotBig && p.x>1180.0) continue;
            local key=(gotBig?"B":(spawnedPu?"S":"N"))+":"+g.state+":"+
                (floor(p.x/4.0))+":"+(floor(p.y/4.0))+":"+(p.grounded?1:0)+":"+
                (g.input.jumpDown?1:0)+":"+floor(p.nesYSpeed)+":"+floor(p.nesXSpeed/8.0);
            if(key in seen) continue;seen[key]<-true;
            local score=p.x-(p.y>208.0?(p.y-208.0)*2.0:0.0);
            if(requirePu) {
                if(gotBig) {
                    score = 20000.0 + p.x - (p.y>208.0?(p.y-208.0)*2.0:0.0);
                } else if(spawnedPu) {
                    local puDist = 500.0;
                    foreach(item in g.powerups) if(item.active) {
                        local d = fabs(p.x - item.x) + fabs(p.y - item.y);
                        if(d < puDist) puDist = d;
                    }
                    score = 10000.0 - puDist * 4.0;
                } else if(p.x >= 960.0) {
                    // Guide Mario under brick (66, 5) at x=1056, y=80 (standing on brick shelf y=144)
                    score = 3000.0 - fabs(p.x - 1056.0)*3.0 + (p.y <= 144.0 ? 800.0 : 0.0) + (p.y <= 112.0 ? 600.0 : 0.0);
                }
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
    code = (
        code.replace("STEPS", str(args.steps))
        .replace("BEAM", str(args.beam))
        .replace("PU_MODE", pu_mode)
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
    # Pad enough frames to complete flagpole, castle, 8-4 load, and 40f control tail.
    masks.extend([0] * 1000)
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
                        for bit, button in [(1, "a"), (2, "b"), (32, "down"), (64, "left"), (128, "right")]
                        if masks[start] & bit
                    ],
                }
            )
        start = end
    name = args.name or ("world-8-3-powerup-complete" if args.powerup else "world-8-3-main-complete")
    movie = {
        "schema": "smb-parity-movie-v1",
        "name": name,
        "level_id": "8-3",
        "world": 8,
        "level": 3,
        "origin": "normal-entrance",
        "frames": len(masks),
        "description": (
            "World 8-3 powerup route from normal small-Mario entrance."
            if args.powerup
            else "World 8-3 main route from normal small-Mario entrance."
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
