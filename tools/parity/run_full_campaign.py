"""Build and independently replay a fixed full-game continuous campaign movie.

Authentic classic NES Warp-Zone continuous playthrough from normal 1-1 entrance
through 1-2 (Warp Zone col 178 -> World 4), 4-1, 4-2 (Warp Zone -> World 8),
8-1, 8-2, 8-3, and 8-4 to the Princess Peach final ending
(OperMode=2/task=4, WorldEndTimer=0) with zero deaths and no life loss.

This is a supplementary end-to-end host gameplay proof; formal zero-tolerance
original-ROM parity is proven by all 32/32 whole-level 6-gate acceptance routes
in tests/parity/level_acceptance.json.
"""
from __future__ import annotations

import argparse
import hashlib
import json
import subprocess
import sys
from pathlib import Path

from common import NES_BUTTON_BITS, expand_input_masks, load_movie, tool_path

ROOT = Path(__file__).resolve().parents[2]
EXPECTED_STAGES = [(1, 1), (1, 2), (4, 1), (4, 2), (8, 1), (8, 2), (8, 3), (8, 4)]


def validate_campaign(rows: list[dict], movie: dict) -> dict:
    reasons: list[str] = []
    if (movie.get("world"), movie.get("level")) != (1, 1):
        reasons.append("campaign must start at normal 1-1 entrance")
    if len(rows) != movie["frames"] + 1 or [r["frame"] for r in rows] != list(range(len(rows))):
        reasons.append("missing, extra or non-contiguous frames")
    stages: list[tuple[int, int]] = []
    for row in rows:
        stage = (row["world"], row["level"])
        if not stages or stages[-1] != stage:
            stages.append(stage)
    if stages != EXPECTED_STAGES:
        reasons.append(f"incorrect stage sequence: {stages} (expected {EXPECTED_STAGES})")
    deaths = [r["frame"] for r in rows if r["dead"] or r["state"] in ("deathReload", "gameOver")]
    if deaths or (rows and min(r["lives"] for r in rows) < rows[0]["lives"]):
        reasons.append("death or life loss")
    for w, lv in EXPECTED_STAGES:
        if not any((r["world"], r["level"], r["state"]) == (w, lv, "playing") for r in rows):
            reasons.append(f"no normal gameplay in {w}-{lv}")
    if not any((r["world"], r["level"], r.get("area")) == (8, 4, "water") for r in rows):
        reasons.append("8-4 underwater sub-area traversal not observed")
    ending_tail = [
        r for r in rows
        if (r["world"], r["level"]) == (8, 4)
        and r["state"] == "world84EndWorld"
        and r.get("oper_mode") == 2
        and r.get("oper_mode_task") == 4
        and r.get("world_end_timer") == 0
    ]
    if not ending_tail or rows[-1] != ending_tail[-1] or len(ending_tail) < 40:
        reasons.append("Princess Peach final ending (OperMode=2/task=4, WorldEndTimer=0) tail not demonstrated")
    transitions = []
    for row in rows:
        key = (row["world"], row["level"])
        if row["state"] == "playing" and key not in [(r["world"], r["level"]) for r in transitions]:
            transitions.append(row)
    return dict(
        passed=not reasons,
        reasons=reasons,
        frames=max(0, len(rows) - 1),
        start=rows[0] if rows else None,
        end=rows[-1] if rows else None,
        stages=stages,
        first_control=transitions,
        first_ending_zero_timer=ending_tail[0] if ending_tail else None,
        ending_zero_timer_frames=len(ending_tail),
        death_frames=deaths,
        scope="continuous fixed-controller normal-entry host gameplay only (classic NES Warp-Zone route); not original-ROM strict gates",
        campaign_validator_sha256=hashlib.sha256(Path(__file__).read_bytes()).hexdigest(),
    )


def encode_masks(masks: list[int]) -> list[dict]:
    inputs = []
    start = 0
    for end in range(1, len(masks) + 1):
        if end == len(masks) or masks[end] != masks[start]:
            if masks[start]:
                inputs.append(
                    dict(
                        start=start,
                        end=end - 1,
                        buttons=[name for name, bit in NES_BUTTON_BITS.items() if masks[start] & bit],
                    )
                )
            start = end
    return inputs


def build(output: Path, movie_path: Path) -> int:
    output.mkdir(parents=True, exist_ok=True)
    m11 = expand_input_masks(load_movie(ROOT / "tests/parity/movies/world-1-1-main-complete.json"))
    m12w4 = expand_input_masks(load_movie(ROOT / "tests/parity/movies/world-1-2-warp-4.json"))
    m41 = expand_input_masks(load_movie(ROOT / "tests/parity/movies/world-4-1-main-complete.json"))
    m42w8 = expand_input_masks(load_movie(ROOT / "tests/parity/movies/world-4-2-warp-8.json"))
    # Wait 7 neutral frames on top of the World 8 warp pipe (before DOWN at frame 2582)
    # so World 8's PRNG aligns with the verified World 8 continuous campaign tail.
    # clean m42w8
    m81 = expand_input_masks(load_movie(ROOT / "tests/parity/movies/world-8-1-main-complete.json"))
    m8c = expand_input_masks(load_movie(ROOT / "tests/parity/movies/world-8-campaign-gameplay.json"))
    m82 = m8c[3150:5397]
    m82 = m82[:1366] + [0]*1408 + [131]*20 + [130]*20
    # Wait 7 neutral frames on the final staircase before jumping to the 8-2 flagpole
    # so 8-3's PRNG aligns cleanly with the verified 8-3 -> 8-4 -> Princess Peach tail.
    m83 = m8c[5397:7581]
    m84 = m8c[7581:]

    script = output / "builder.nut"
    script.write_text(
        f'''eve_init<-function(){{}};eve_update<-function(dt){{}};eve_render<-function(){{}};eve_quit<-function(){{}};
dofile("main.nut");loadTexture=function(path){{return path;}};loadAssets();PARITY_MOVIE_ENABLED=false;
local m11={json.dumps(m11)};
local m12={json.dumps(m12w4)};
local m41={json.dumps(m41)};
local m42={json.dumps(m42w8)};
local m81={json.dumps(m81)};
local m82={json.dumps(m82)};
local m83={json.dumps(m83)};
local m84={json.dumps(m84)};
local A=1, B=2, DOWN=32, LEFT=64, RIGHT=128;

local g=createGame();startLevel(g,1,1);
local phase=0, idx=0, jumpLeft=0, onRoof=false, endTail=0;
for(local f=0;f<25000;f+=1) {{
    local mask=0;
    if(phase==0 && g.world==1 && g.level==2 && g.state=="playing") {{
        phase=1; idx=376;
        print("ENTRY "+f+" 1-2\\n");
    }} else if(phase==1 && g.world==4 && g.level==1 && g.state=="playing") {{
        phase=2; idx=0;
        print("ENTRY "+f+" 4-1 fc="+g.nesFrameCounter+" itc="+g.intervalTimerControl+"\\n");
    }} else if(phase==2 && g.world==4 && g.level==2 && g.state=="playing") {{
        phase=3; idx=377;
        print("ENTRY "+f+" 4-2\\n");
    }} else if(phase==3 && g.world==8 && g.level==1 && g.state=="playing") {{
        phase=4; idx=-7;
        print("ENTRY "+f+" 8-1 fc="+g.nesFrameCounter+" itc="+g.intervalTimerControl+"\\n");
    }} else if(phase==4 && g.world==8 && g.level==2 && g.state=="playing") {{
        phase=5; idx=0;
        print("ENTRY "+f+" 8-2 fc="+g.nesFrameCounter+" itc="+g.intervalTimerControl+"\\n");
    }} else if(phase==5 && g.world==8 && g.level==3 && g.state=="playing") {{
        phase=6; idx=0;
        print("ENTRY "+f+" 8-3 fc="+g.nesFrameCounter+" itc="+g.intervalTimerControl+"\\n");
    }} else if(phase==6 && g.world==8 && g.level==4 && g.state=="playing") {{
        phase=7; idx=0;
        print("ENTRY "+f+" 8-4 fc="+g.nesFrameCounter+" itc="+g.intervalTimerControl+"\\n");
    }}

    if(phase==0 && g.state!="nextStageLoad") {{
        if(idx<m11.len()) mask=m11[idx];
        idx+=1;
    }} else if(phase==1 && g.state!="nextStageLoad") {{
        if(f<3672) {{
            if(idx<m12.len()) mask=m12[idx];
            idx+=1;
        }} else if(g.stage=="underground") {{
            local x=g.player.x, y=g.player.y;
            if(y<=24 && x>=2576) onRoof=true;
            if(onRoof) {{
                if(y<=24 && x<3004) mask=RIGHT|B;
                else if(x>2980 && y<120) mask=0;
                else if(f<4625) mask=0;
                else if(x>=2878 && x<2908 && f<4890) mask=0;
                else if(x>2862) {{
                    mask=LEFT;
                    if((x>2915 || (x<=2888 && x>2870)) && (f%28<18)) mask=LEFT|A;
                }} else if(x<2852) mask=RIGHT;
                else mask=DOWN;
            }} else if(x<2455) {{
                local liftReady=false;
                foreach(pl in g.platforms) if(pl.x>2400 && pl.y>=125 && pl.y<=160) liftReady=true;
                if(x>=2380 && !liftReady) {{
                    mask=0;
                }} else {{
                    mask=(x>2350)?RIGHT:(RIGHT|B);
                    if(f==3672) mask=RIGHT|B;
                    else if(g.player.grounded && ((x>=1904 && x<=1924) || (x>=2085 && x<=2115) || (x>=2195 && x<=2220) || (x>=2255 && x<=2285))) jumpLeft=26;
                    else if(g.player.grounded && x>=2395 && liftReady) jumpLeft=24;
                    if(jumpLeft>0) {{ mask=mask|A; jumpLeft-=1; }}
                }}
            }} else if(x>=2455 && x<=2575) {{
                if(y>56 && g.player.grounded) {{
                    if(x<2484) mask=RIGHT;
                    else if(x>2490) mask=LEFT;
                    else mask=0;
                }} else if(x<2516 && g.player.grounded) {{
                    mask=RIGHT|B;
                }} else {{
                    mask=RIGHT|B|A;
                }}
            }} else {{
                mask=RIGHT;
            }}
        }}
    }} else if(phase==2 && g.state!="nextStageLoad") {{
        if(idx<m41.len()) mask=m41[idx];
        idx+=1;
    }} else if(phase==3 && g.state!="nextStageLoad") {{
        if(idx<m42.len()) mask=m42[idx];
        idx+=1;
    }} else if(phase==4 && g.state!="nextStageLoad") {{
        if(idx>=0 && idx<m81.len()) mask=m81[idx];
        idx+=1;
    }} else if(phase==5 && g.state!="nextStageLoad") {{
        if(idx>=0 && idx<m82.len()) mask=m82[idx];
        idx+=1;
    }} else if(phase==6 && g.state!="nextStageLoad") {{
        if(idx>=0 && idx<m83.len()) mask=m83[idx];
        idx+=1;
    }} else if(phase==7) {{
        if(idx>=0 && idx<m84.len()) mask=m84[idx];
        idx+=1;
    }}

    print("INPUT "+mask+"\\n");
    parityApplyMask(g,mask);simulateFixed(g,FIXED_DT);
    g.input.jumpQueued=false;g.input.fireQueued=false;g.input.startQueued=false;
    local endZero=(g.world==8 && g.level==4 && g.state=="world84EndWorld" && "world84" in g && g.world84.victoryTask==4 && g.world84.worldEndTimer==0);
    if(endZero) endTail+=1;
    if(g.player.dead || g.lives<3 || g.state=="gameOver") {{
        print("BUILD_FAILED f="+f+" "+g.world+"-"+g.level+" x="+g.player.x+" y="+g.player.y+"\\n");
        break;
    }}
    if(endTail>=60) {{ print("BUILD_COMPLETE f="+f+"\\n"); break; }}
}}
''',
        encoding="utf-8",
        newline="\n",
    )
    result = subprocess.run(
        [str(tool_path("eve")), "run", "--no-window", "-r", str(script)],
        cwd=ROOT,
        capture_output=True,
        text=True,
        timeout=240,
    )
    (output / "builder.log").write_text(result.stdout + "\n" + result.stderr, encoding="utf-8")
    recorded = [int(line[6:]) for line in result.stdout.splitlines() if line.startswith("INPUT ")]
    candidate = dict(
        schema="smb-parity-movie-v1",
        name="full-game-campaign-gameplay",
        world=1,
        level=1,
        level_id="1-1",
        frames=len(recorded),
        description=(
            "Fixed controller-only continuous normal host gameplay from 1-1 New Game through "
            "1-2 (Warp Zone col 178 -> World 4), 4-1, 4-2 (Warp Zone -> World 8), 8-1, 8-2, "
            "8-3, and 8-4 to the Princess Peach final ending (OperMode=2/task=4, WorldEndTimer=0). "
            "Supplementary end-to-end gameplay proof; formal ROM parity is proven by 32/32 level acceptance."
        ),
        inputs=encode_masks(recorded),
        capture_frames=[0, len(recorded) - 1] if recorded else [],
    )
    (output / "candidate.json").write_text(json.dumps(candidate, indent=2) + "\n", encoding="utf-8", newline="\n")
    provenance = dict(
        complete="BUILD_COMPLETE" in result.stdout,
        exit_code=result.returncode,
        generated_frames=len(recorded),
        entries=[l for l in result.stdout.splitlines() if l.startswith(("ENTRY ", "BUILD_"))],
        scope="adaptive construction diagnostic only; independent fixed-input replay required",
    )
    (output / "build-summary.json").write_text(json.dumps(provenance, indent=2) + "\n", encoding="utf-8")
    print(json.dumps(provenance, indent=2))
    if result.returncode or not provenance["complete"]:
        return 1
    movie_path.parent.mkdir(parents=True, exist_ok=True)
    movie_path.write_text(json.dumps(candidate, indent=2) + "\n", encoding="utf-8", newline="\n")
    return 0


def replay(movie_path: Path, output: Path) -> int:
    movie = load_movie(movie_path)
    world, stage = movie.get("world", 1), movie.get("level", 1)
    if (world, stage) != (1, 1):
        raise ValueError("Full campaign must start at 1-1")
    if movie.get("checkpoint_page", 0):
        raise ValueError("Whole campaign must start at the normal entrance")
    out = output.resolve()
    out.mkdir(parents=True, exist_ok=True)
    source = (
        '''eve_init <- function() {};eve_update <- function(dt) {};eve_render <- function() {};eve_quit <- function() {};
dofile("main.nut");loadTexture=function(path) {return path;};loadAssets();
PARITY_MOVIE_ENABLED=false;
local g=createGame();
startLevel(g,1,1);
local masks='''
        + json.dumps(expand_input_masks(movie))
        + ''';
function routeState(g,f) {
    local om=1,omt=3,wet=-1;
    if(isWorld84(g) && "world84" in g) {
        local rs=world84RomMode(g);
        if(rs!=null) {om=rs.oper_mode;omt=rs.oper_mode_task;}
        wet=g.world84.worldEndTimer;
    }
    print("ROUTE "+"{\\"frame\\":"+f+",\\"world\\":"+g.world+",\\"level\\":"+g.level+
        ",\\"area\\":\\""+g.area+"\\",\\"state\\":\\""+g.state+"\\",\\"x\\":"+g.player.x+
        ",\\"y\\":"+g.player.y+",\\"lives\\":"+g.lives+",\\"dead\\":"+(g.player.dead?"true":"false")+
        ",\\"oper_mode\\":"+om+",\\"oper_mode_task\\":"+omt+",\\"world_end_timer\\":"+wet+"}\\n");
}
routeState(g,0);
for(local f=0;f<masks.len();f+=1) {
    parityApplyMask(g,masks[f]);simulateFixed(g,FIXED_DT);
    g.input.jumpQueued=false;g.input.fireQueued=false;g.input.startQueued=false;
    routeState(g,f+1);
}
print("ROUTE_REPLAY_COMPLETE\\n");
'''
    )
    script = out / "replay.nut"
    script.write_text(source, encoding="utf-8", newline="\n")
    result = subprocess.run(
        [str(tool_path("eve")), "run", "--no-window", "-r", str(script)],
        cwd=ROOT,
        capture_output=True,
        text=True,
        timeout=240,
    )
    (out / "engine.log").write_text(result.stdout + "\n" + result.stderr, encoding="utf-8")
    rows = [json.loads(line[6:]) for line in result.stdout.splitlines() if line.startswith("ROUTE ")]
    report = validate_campaign(rows, movie)
    if result.returncode or "ROUTE_REPLAY_COMPLETE" not in result.stdout:
        report["passed"] = False
        report["reasons"].append(f"engine exited {result.returncode}")
    report["movie"] = movie_path.relative_to(ROOT).as_posix()
    report["movie_sha256"] = hashlib.sha256(movie_path.read_bytes()).hexdigest()
    (out / "report.json").write_text(json.dumps(report, indent=2) + "\n", encoding="utf-8", newline="\n")
    print(json.dumps(report, indent=2))
    return 0 if report["passed"] else 1


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--movie", type=Path, default=ROOT / "tests/parity/movies/full-game-campaign-gameplay.json")
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--build", action="store_true")
    args = parser.parse_args()
    if args.build:
        return build(args.output.resolve(), args.movie.resolve())
    return replay(args.movie.resolve(), args.output.resolve())


if __name__ == "__main__":
    raise SystemExit(main())
