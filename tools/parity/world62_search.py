"""Offline headless input search for World 6-2 main and all 4 bonus branches."""
import argparse
import json
import shutil
import subprocess
from pathlib import Path

from common import NES_BUTTON_BITS, expand_input_masks, load_movie, tool_path

ROOT = Path(__file__).resolve().parents[2]
PRELUDE = """eve_init <- function() {};eve_update <- function(dt) {};eve_render <- function() {};eve_quit <- function() {};
dofile("main.nut");loadTexture=function(path){return path;};loadAssets();PARITY_MOVIE_ENABLED=false;
"""


def prepare(folder: Path) -> Path:
    if folder.exists():
        shutil.rmtree(folder)
    folder.mkdir(parents=True, exist_ok=True)
    shutil.copy2(ROOT / "main.nut", folder / "main.nut")
    shutil.copytree(ROOT / "scripts", folder / "scripts")
    return folder


def movie_from_masks(masks: list[int], name: str, description: str) -> dict:
    inputs = []
    start = 0
    for end in range(1, len(masks) + 1):
        if end < len(masks) and masks[end] == masks[start]:
            continue
        if masks[start]:
            inputs.append(
                dict(
                    start=start,
                    end=end - 1,
                    buttons=[
                        b for b, bit in NES_BUTTON_BITS.items() if masks[start] & bit
                    ],
                )
            )
        start = end
    return dict(
        schema="smb-parity-movie-v1",
        name=name,
        level_id="6-2",
        world=6,
        level=2,
        origin="normal-entrance",
        frames=len(masks),
        capture_frames=list(range(len(masks))),
        description=description,
        reference_bootstrap=dict(
            frames=800, inputs=[dict(start=40, end=46, buttons=["start"])]
        ),
        inputs=inputs,
    )


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("--output", type=Path, required=True)
    p.add_argument("--name", default="world-6-2-main-complete")
    p.add_argument(
        "--goal",
        choices=["flag", "pipe", "vine", "climb", "swim", "exit", "waypoint", "sky-exit", "hidden"],
        default="flag",
    )
    p.add_argument("--target-x", type=int, default=3456)
    p.add_argument("--target-y", type=int, default=176)
    p.add_argument("--y-weight", type=float, default=0.3)
    p.add_argument("--beam", type=int, default=60)
    p.add_argument("--steps", type=int, default=260)
    p.add_argument("--stride", type=int, default=8)
    p.add_argument("--prefix", type=Path)
    p.add_argument("--prefix-frames", type=int)
    p.add_argument("--walk", action="store_true")
    p.add_argument("--pipe-name", help="Specific bonus pipe name (ug1, water, ug2) for --goal pipe")
    p.add_argument("--masks", help="Comma-separated mask integers override")
    p.add_argument("--no-powerup", action="store_true", help="Skip states that spawn a powerup")
    p.add_argument("--finish-63", action="store_true", help="Wait for 6-3 restored control and add 40 right+b movement frames")
    args = p.parse_args()

    out = args.output.resolve()
    out.mkdir(parents=True, exist_ok=True)
    prefix = []
    if args.prefix:
        raw_masks = expand_input_masks(load_movie(args.prefix))
        end_idx = args.prefix_frames if args.prefix_frames is not None else len(raw_masks)
        prefix = raw_masks[1:end_idx]

    if args.goal == "flag":
        goal_expr = 'g.state=="endLevel" || g.state=="flagSlide"'
        score_expr = "p.x-(p.y>208.0?(p.y-208.0)*2.0:0.0)"
        masks_list = "[128,129,0,1,64,65]" if args.walk else "[130,131,2,3,66,67]"
    elif args.goal == "pipe":
        goal_expr = f'g.state=="pipeDown" && ("world62ActiveBranch" in g) && g.world62ActiveBranch.name=="{args.pipe_name}"' if args.pipe_name else 'g.state=="pipeDown"'
        score_expr = f"-abs(p.x-{args.target_x})-abs(p.y-{args.target_y})*{args.y_weight}"
        masks_list = "[130,131,128,129,66,67,64,65,0,1,32,160]"
    elif args.goal == "vine":
        goal_expr = "g.world62.vines.len()>0"
        score_expr = f"-abs(p.x-{args.target_x})-abs(p.y-{args.target_y})*{args.y_weight}"
        masks_list = "[130,131,128,129,66,67,64,65,0,1]"
    elif args.goal == "climb":
        goal_expr = '"vineClimbing" in p && p.vineClimbing && g.world62.vines.len()>0 && g.world62.vines[0].height>=64'
        score_expr = f"(g.world62.vines.len()>0?(g.world62.vines[0].height<64?300.0+g.world62.vines[0].height*4.0-abs(p.x-1320):800.0-abs(p.x-{args.target_x})-abs(p.y-{args.target_y})*{args.y_weight}):-abs(p.x-{args.target_x})-abs(p.y-96)*{args.y_weight})"
        masks_list = "[130,131,128,129,66,67,64,65,0,1,16,144,145,80]"
    elif args.goal == "swim":
        goal_expr = f'abs(p.x-{args.target_x})<12 && abs(p.y-{args.target_y})<16'
        score_expr = f"-abs(p.x-{args.target_x})-abs(p.y-{args.target_y})*{args.y_weight}"
        masks_list = "[128,129,0,1,64,65]"
    elif args.goal == "exit":
        goal_expr = 'g.state=="pipeSide"'
        score_expr = f"-abs(p.x-{args.target_x})-abs(p.y-{args.target_y})*{args.y_weight}"
        masks_list = "[128,129,130,131,0,1,64,65]"
    elif args.goal == "sky-exit":
        goal_expr = 'g.state=="areaReload" && g.areaReloadTarget=="main"'
        score_expr = "p.y*2.0+p.x*0.1"
        masks_list = "[130,131,128,129,0,1,64,65]"
    elif args.goal == "hidden":
        goal_expr = "getTile(g,82,9)==TILE_USED"
        score_expr = f"-abs(p.x-{args.target_x})-abs(p.y-{args.target_y})*{args.y_weight}"
        masks_list = "[130,131,128,129,66,67,64,65,0,1]"
    else:
        goal_expr = f'abs(p.x-{args.target_x})<12 && abs(p.y-{args.target_y})<4 && p.grounded'
        score_expr = f"-abs(p.x-{args.target_x})-abs(p.y-{args.target_y})*{args.y_weight}"
        masks_list = "[130,131,128,129,66,67,64,65,0,1]"

    if args.masks:
        masks_list = "[" + args.masks + "]"
    no_powerup_check = "local _hp=false;foreach(_pw in g.powerups) if(_pw.active) _hp=true;if(_hp) continue;" if args.no_powerup else ""
    followup = "true" if args.finish_63 else "false"
    auto_enter = "true" if args.goal in ("pipe", "climb", "exit", "sky-exit") else "false"

    code = (
        PRELUDE
        + f"""
function copyState(value,memo=null) {{
    local t=typeof value;
    if(t!="table" && t!="array") return value;
    if(memo==null) memo={{}};
    if(value in memo) return memo[value];
    local out=t=="table"?{{}}:[];memo[value]<-out;
    if(t=="table") foreach(k,v in value) {{
        if(k=="descriptor" || k=="metatiles" || k=="blocks" || k=="baseTiles") out[k]<-v;
        else out[k]<-copyState(v,memo);
    }} else foreach(v in value) out.append(copyState(v,memo));
    return out;
}}
function advance(g,mask) {{
    parityApplyMask(g,mask);simulateFixed(g,FIXED_DT);
    g.input.jumpQueued=false;g.input.fireQueued=false;g.input.resetQueued=false;g.soundEvents.clear();
}}
local origin=createGame();startLevel(origin,6,2);initializeWorld62Parity(origin);
origin.player.parityOriginFriction=true;
origin.nesFrameCounter=(origin.nesFrameCounter+1)&255;
local initial={json.dumps(prefix)};
foreach(mask in initial) advance(origin,mask);
local beam=[{{g=origin,path=initial,score=0}}];
local found=null;
for(local step=0;step<{args.steps} && found==null;step+=1) {{
    collectgarbage();
    local candidates=[],seen={{}};
    foreach(node in beam) {{
        foreach(mask in {masks_list}) {{
            local g=copyState(node.g),path=clone node.path;
            for(local f=0;f<{args.stride};f+=1) {{
                advance(g,mask);path.append(mask);
                local p=g.player;
                if(p.dead || ({goal_expr})) break;
            }}
            local p=g.player;
            if(p.dead || g.lives!=3 || (g.area!="sky" && p.y>240.0)) continue;
            {no_powerup_check}
            if({goal_expr}) {{found={{g=g,path=path}};break;}}
            local key=floor(p.x/3.0)+":"+floor(p.y/4.0)+":"+(p.grounded?1:0)+":"+
                (g.input.jumpDown?1:0)+":"+floor(p.nesYSpeed)+":"+floor(p.nesXSpeed/8.0)+":"+g.area;
            if(key in seen) continue;seen[key]<-true;
            local score={score_expr};
            candidates.append({{g=g,path=path,score=score}});
        }}
        if(found!=null) break;
    }}
    if(found!=null) break;
    candidates.sort(function(a,b){{return a.score>b.score?-1:(a.score<b.score?1:0);}});
    beam=[];
    for(local i=0;i<candidates.len() && i<{args.beam};i+=1) beam.append(candidates[i]);
    if(beam.len()==0) {{print("NO_CANDIDATES\\n");break;}}
    if((step%15)==0) print("PROGRESS "+step+" area="+beam[0].g.area+" state="+beam[0].g.state+" x="+beam[0].g.player.x+" y="+beam[0].g.player.y+"\\n");
}}
local best=found!=null?found:(beam.len()>0?beam[0]:null);
if(best!=null) {{
    local g=best.g,path=best.path;
    if({auto_enter}) {{
        local startArea=g.area;
        for(local f=0;f<400;f+=1) {{
            local m=(g.area=="main" && ("vineClimbing" in g.player) && g.player.vineClimbing)?16:0;
            advance(g,m);path.append(m);
            if(g.area!=startArea && g.state=="playing") break;
            if(g.player.dead) break;
        }}
    }}
    if({followup}) {{
        for(local f=0;f<1000;f+=1) {{
            advance(g,0);path.append(0);
            if(g.world==6 && g.level==3 && g.state=="playing") break;
        }}
        if(g.world==6 && g.level==3 && g.state=="playing") {{
            for(local f=0;f<40;f+=1) {{advance(g,130);path.append(130);}}
        }}
    }}
    local csv="0";foreach(mask in path) csv+=","+mask;
    print("MASKS ["+csv+"]\\n");
    print("RESULT world="+g.world+" level="+g.level+" area="+g.area+" state="+g.state+" x="+g.player.x+" y="+g.player.y+" frames="+(path.len()+1)+"\\n");
}} else print("SEARCH_FAILED\\n");
"""
    )
    script = out / "search.nut"
    script.write_text(code, encoding="utf-8", newline="\n")
    runtime = prepare(out / "runtime")
    with (out / "engine.log").open("w", encoding="utf-8") as log:
        r = subprocess.run(
            [str(tool_path("eve")), "run", "--no-window", "-r", str(script)],
            cwd=runtime,
            stdout=log,
            stderr=subprocess.STDOUT,
            text=True,
            timeout=600,
        )
    stdout = (out / "engine.log").read_text(encoding="utf-8")
    print("\n".join(l for l in stdout.splitlines() if not l.startswith("MASKS ")))
    rows = [json.loads(l[6:]) for l in stdout.splitlines() if l.startswith("MASKS ")]
    if r.returncode or not rows:
        raise RuntimeError(f"Search failed (rc={r.returncode}); inspect {out / 'engine.log'}")
    movie = movie_from_masks(
        rows[-1],
        args.name,
        f"World 6-2 normal-entrance route ({args.name}).",
    )
    (out / "movie.json").write_text(
        json.dumps(movie, indent=2) + "\n", encoding="utf-8", newline="\n"
    )
    print(f"wrote {out / 'movie.json'} ({movie['frames']} frames)")


if __name__ == "__main__":
    main()
