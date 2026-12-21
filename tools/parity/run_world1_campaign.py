"""Build and independently replay a fixed World 1 continuous campaign movie.

Continuous fixed-controller normal-entry host gameplay from 1-1 through 1-2,
1-3, and 1-4 to restored normal control in 2-1 with zero deaths and no life
loss. Supplementary gameplay proof matching Worlds 2..8 campaign coverage.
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
EXPECTED_STAGES = [(1, 1), (1, 2), (1, 3), (1, 4), (2, 1)]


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
    tail = [r for r in rows if (r["world"], r["level"], r["state"]) == (2, 1, "playing")]
    if not tail or rows[-1] != tail[-1] or len(tail) < 40:
        reasons.append("restored 2-1 control tail (<40 frames) not demonstrated")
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
        destination_control_frames=len(tail),
        death_frames=deaths,
        scope="continuous fixed-controller normal-entry host gameplay only; not original-ROM strict gates",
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


def build(output: Path, movie_path: Path, skip13: int = -1, skip14: int = -1) -> int:
    output.mkdir(parents=True, exist_ok=True)
    m11 = expand_input_masks(load_movie(ROOT / "tests/parity/movies/world-1-1-main-complete.json"))
    m12 = expand_input_masks(load_movie(ROOT / "tests/parity/movies/world-1-2-warp-4.json"))
    m13 = expand_input_masks(load_movie(ROOT / "tests/parity/movies/world-1-3-main-complete.json"))
    m14 = expand_input_masks(load_movie(ROOT / "tests/parity/movies/world-1-4-main-complete.json"))

    script = output / "builder.nut"
    script.write_text(
        f'''eve_init<-function(){{}};eve_update<-function(dt){{}};eve_render<-function(){{}};eve_quit<-function(){{}};
dofile("main.nut");loadTexture=function(path){{return path;}};loadAssets();PARITY_MOVIE_ENABLED=false;
local m11={json.dumps(m11)};
local m12={json.dumps(m12)};
local m13={json.dumps(m13)};
local m14={json.dumps(m14)};
local A=1, B=2, RIGHT=128;

local g=createGame();startLevel(g,1,1);
local phase=0, idx=0, jumpLeft=0, tail=0;
for(local f=0;f<14000;f+=1) {{
    local mask=0;
    if(phase==0 && g.world==1 && g.level==2 && g.state=="playing") {{
        phase=1; idx=376;
        print("ENTRY "+f+" 1-2\\n");
    }} else if(phase==1 && g.world==1 && g.level==3 && g.state=="playing") {{
        phase=2; idx=0;
        print("ENTRY "+f+" 1-3\\n");
    }} else if(phase==2 && g.world==1 && g.level==4 && g.state=="playing") {{
        phase=3; idx={skip14};
        print("ENTRY "+f+" 1-4\\n");
    }} else if(phase==3 && g.world==2 && g.level==1 && g.state=="playing") {{
        phase=4; idx=0;
        print("ENTRY "+f+" 2-1\\n");
    }}

    if(phase==0 && g.state!="nextStageLoad") {{
        if(idx<m11.len()) mask=m11[idx];
        idx+=1;
    }} else if(phase==1 && g.state!="nextStageLoad") {{
        if(f<3672) {{
            if(idx<m12.len()) mask=m12[idx];
            idx+=1;
        }} else if(g.stage=="underground") {{
            local x=g.player.x;
            mask=RIGHT|B;
            if(f==3672) mask=RIGHT|B;
            else if(g.player.grounded && ((x>=1904 && x<=1924) || (x>=2085 && x<=2115) || (x>=2195 && x<=2220) || (x>=2255 && x<=2285) || (x>=2410 && x<=2445))) jumpLeft=26;
            if(jumpLeft>0) {{ mask=mask|A; jumpLeft-=1; }}
        }} else if(g.stage=="exit") {{
            mask=RIGHT|B;
            if(g.player.grounded && (g.player.x>=2895 && g.player.x<=3140) && (f%28!=0)) {{ if(jumpLeft==0) jumpLeft=20; }}
            if(jumpLeft>0) {{ mask=mask|A; jumpLeft-=1; }}
            // If grounded at exit pipe x<2895, ensure we walk right smoothly
        }}
    }} else if(phase==2 && g.state!="nextStageLoad") {{
        if(idx>=2 && idx<5) mask=0;
        else if(idx>=0 && idx<m13.len()) mask=m13[idx];
        idx+=1;
    }} else if(phase==3 && g.state!="nextStageLoad") {{
        if(idx>=0 && idx<m14.len()) mask=m14[idx];
        idx+=1;
    }} else if(phase==4) {{
        mask=RIGHT;
        tail+=1;
    }}

    print("INPUT "+mask+"\\n");
    parityApplyMask(g,mask);simulateFixed(g,FIXED_DT);
    g.input.jumpQueued=false;g.input.fireQueued=false;g.input.startQueued=false;
    if(g.player.dead || g.lives<3 || g.state=="gameOver") {{
        print("BUILD_FAILED f="+f+" "+g.world+"-"+g.level+" x="+g.player.x+" y="+g.player.y+"\\n");
        break;
    }}
    if(tail>=45) {{ print("BUILD_COMPLETE f="+f+"\\n"); break; }}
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
        name="world-1-campaign-gameplay",
        world=1,
        level=1,
        level_id="1-1",
        frames=len(recorded),
        description=(
            "Fixed controller-only continuous normal host gameplay from 1-1 through 1-2, 1-3, "
            "and 1-4 to restored normal control in 2-1. Gameplay supplement, not strict original parity."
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
        raise ValueError("World 1 campaign must start at 1-1")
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
    print("ROUTE "+"{\\"frame\\":"+f+",\\"world\\":"+g.world+",\\"level\\":"+g.level+
        ",\\"area\\":\\""+g.area+"\\",\\"state\\":\\""+g.state+"\\",\\"x\\":"+g.player.x+
        ",\\"y\\":"+g.player.y+",\\"lives\\":"+g.lives+",\\"dead\\":"+(g.player.dead?"true":"false")+"}\\n");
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
    parser.add_argument("--movie", type=Path, default=ROOT / "tests/parity/movies/world-1-campaign-gameplay.json")
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--build", action="store_true")
    parser.add_argument("--skip13", type=int, default=-1)
    parser.add_argument("--skip14", type=int, default=-1)
    args = parser.parse_args()
    if args.build:
        return build(args.output.resolve(), args.movie.resolve(), args.skip13, args.skip14)
    return replay(args.movie.resolve(), args.output.resolve())


if __name__ == "__main__":
    raise SystemExit(main())
