"""Offline headless beam search for World 7-1 main and underground-branch routes."""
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
    parser.add_argument("--beam", type=int, default=28)
    parser.add_argument("--steps", type=int, default=320)
    parser.add_argument("--underground", action="store_true")
    parser.add_argument("--name", default=None)
    args = parser.parse_args()
    out = args.output.resolve()
    out.mkdir(parents=True, exist_ok=True)

    ug_mode = "true" if args.underground else "false"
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
        g.hammerBros.miscAvailable = function(slot, alias) { return world71MiscAvailable(g, slot, alias); };
        g.hammerBros.random = g.world71Random;
    }
    if("cannons" in g) g.cannons.random = g.world71Random;
}
function advance(g,mask) {
    parityApplyMask(g,mask);simulateFixed(g,FIXED_DT);
    g.input.jumpQueued=false;g.input.fireQueued=false;g.input.resetQueued=false;
}
local origin=createGame();startLevel(origin,7,1);initializeWorld71Parity(origin);
origin.player.parityOriginFriction=true;
origin.nesFrameCounter=(origin.nesFrameCounter+1)&255;
local beam=[{g=origin,path=[],score=origin.player.x,visitedUg=false,returnedMain=false}];
local found=null;
local requireUg=UG_MODE;
for(local step=0;step<STEPS;step+=1) {
    local candidates=[],seen={};
    foreach(node in beam) {
        local actionMasks = [130, 131, 2, 3, 66, 67];
        if(requireUg && !node.visitedUg && node.g.area=="main" && node.g.player.x>=1450.0 && node.g.player.x<=1540.0) {
            actionMasks = [32, 0, 130, 131, 2, 3, 66, 67];
        } else if(node.g.area=="underground") {
            actionMasks = [130, 131, 128];
        } else if(node.g.state!="playing") {
            actionMasks = [0];
        }
        foreach(mask in actionMasks) {
            local g=copyState(node.g),path=clone node.path;
            rebindClosures(g);
            local visitedUg=node.visitedUg,returnedMain=node.returnedMain;
            local chunk = (requireUg && !visitedUg && g.area=="main" && g.player.x>=1468.0 && g.player.x<=1520.0) ? 4 : 8;
            for(local f=0;f<chunk;f+=1) {
                advance(g,mask);path.append(mask);
                if(g.area=="underground") visitedUg=true;
                if(visitedUg && g.area=="main" && g.state=="playing") returnedMain=true;
                if(g.player.dead) break;
            }
            if(g.player.dead || g.lives!=3 || (g.state=="playing" && g.player.y>240.0)) continue;
            local p=g.player;
            if(g.state=="endLevel" || g.state=="flagSlide") {
                if(!requireUg || returnedMain) {found={g=g,path=path,visitedUg=visitedUg,returnedMain=returnedMain};break;}
                continue;
            }
            if(requireUg && !visitedUg && p.x>1560.0) continue;
            if(g.area=="underground" && p.y<64.0 && p.x>176.0) continue;
            local key=(g.area=="underground"?"U":(returnedMain?"R":(visitedUg?"V":"M")))+":"+g.state+":"+
                (floor(p.x/4.0))+":"+(floor(p.y/4.0))+":"+(p.grounded?1:0)+":"+
                (g.input.jumpDown?1:0)+":"+floor(p.nesYSpeed)+":"+floor(p.nesXSpeed/8.0);
            if(key in seen) continue;seen[key]<-true;
            local score=p.x-(p.y>208.0?(p.y-208.0)*2.0:0.0);
            if(requireUg) {
                if(returnedMain) score = 20000.0 + p.x - (p.y>208.0?(p.y-208.0)*2.0:0.0);
                else if(visitedUg) score = 10000.0 + (g.area=="underground" ? (g.state=="pipeSide" ? 6000.0 + g.areaTransitionFrames*10.0 : (p.x*4.0 + (p.y>=144.0 ? 800.0 : 0.0))) : 7500.0 + g.areaReloadFrames*10.0 + g.areaEntranceFrames*10.0);
                else if(g.state=="pipeDown" || g.state=="areaReload") score = 8000.0 + g.areaTransitionFrames*10.0;
                else {
                    // Guide onto col 93 (x=1488..1504, top y=160) pipe
                    local targetX = 1496.0;
                    if(p.x > 1440.0 && p.x < 1536.0) {
                        score = 3000.0 - fabs(p.x - targetX)*4.0 + (p.y <= 160.0 ? 500.0 : 0.0) + (p.grounded && fabs(p.y+p.height-160.0)<2.0 ? 1500.0 : 0.0);
                    }
                }
            }
            candidates.append({g=g,path=path,score=score,visitedUg=visitedUg,returnedMain=returnedMain});
        }
        if(found!=null) break;
    }
    if(found!=null) break;
    candidates.sort(function(a,b){return a.score>b.score?-1:(a.score<b.score?1:0);});
    beam=[];
    for(local i=0;i<candidates.len() && i<BEAM;i+=1) beam.append(candidates[i]);
    if(beam.len()==0) {print("NO_CANDIDATES\n");break;}
    if((step%10)==0) print("PROGRESS "+step+" area="+beam[0].g.area+" st="+beam[0].g.state+" x="+beam[0].g.player.x+" y="+beam[0].g.player.y+" ug="+beam[0].visitedUg+" ret="+beam[0].returnedMain+"\n");
}
local best=found!=null?found:(beam.len()>0?beam[0]:null);
if(best!=null) {
    local csv="";foreach(i,mask in best.path) csv+=(i?",":"")+mask;
    print("MASKS [0,"+csv+"]\n");
    print("RESULT "+best.g.state+" x="+best.g.player.x+" ug="+best.visitedUg+" ret="+best.returnedMain+" found="+(found!=null)+"\n");
}
"""
    )
    code = (
        code.replace("STEPS", str(args.steps))
        .replace("BEAM", str(args.beam))
        .replace("UG_MODE", ug_mode)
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
    # Pad enough frames to complete flagpole, castle, 7-2 intro (~220f), and 7-2 water control tail.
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
    name = args.name or ("world-7-1-branch-underground" if args.underground else "world-7-1-main-complete")
    movie = {
        "schema": "smb-parity-movie-v1",
        "name": name,
        "level_id": "7-1",
        "world": 7,
        "level": 1,
        "origin": "normal-entrance",
        "frames": len(masks),
        "description": (
            "World 7-1 underground bonus branch route from normal small-Mario entrance."
            if args.underground
            else "World 7-1 main route from normal small-Mario entrance."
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
