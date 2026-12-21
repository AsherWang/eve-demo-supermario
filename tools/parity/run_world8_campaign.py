"""Build candidates, then independently replay a fixed World 8 campaign movie.

The builder observes stage transitions only to select controller input. Its log
is diagnostic; acceptance here is a separate fixed-input host gameplay replay
from normal 8-1 entrance through 8-2, 8-3, and 8-4 to the Princess Peach final
ending (OperMode=2/task=4, WorldEndTimer=0).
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
SOURCES = [
    "world-8-1-main-complete.json",
    "world-8-2-main-complete.json",
    "world-8-3-main-complete.json",
    "world-8-4-main-complete.json",
]


def validate_campaign(rows: list[dict], movie: dict) -> dict:
    reasons: list[str] = []
    if (movie.get("world"), movie.get("level")) != (8, 1):
        reasons.append("campaign must start at normal 8-1 entrance")
    if len(rows) != movie["frames"] + 1 or [r["frame"] for r in rows] != list(range(len(rows))):
        reasons.append("missing, extra or non-contiguous frames")
    stages: list[tuple[int, int]] = []
    for row in rows:
        stage = (row["world"], row["level"])
        if not stages or stages[-1] != stage:
            stages.append(stage)
    if stages != [(8, 1), (8, 2), (8, 3), (8, 4)]:
        reasons.append(f"incorrect stage sequence: {stages}")
    deaths = [r["frame"] for r in rows if r["dead"] or r["state"] in ("deathReload", "gameOver")]
    if deaths or (rows and min(r["lives"] for r in rows) < rows[0]["lives"]):
        reasons.append("death or life loss")
    for stage in range(1, 5):
        if not any((r["world"], r["level"], r["state"]) == (8, stage, "playing") for r in rows):
            reasons.append(f"no normal gameplay in 8-{stage}")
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


def build(output: Path, movie_path: Path, skips: list[int], source_paths: list[Path] | None = None) -> int:
    output.mkdir(parents=True, exist_ok=True)
    sources = (
        [p.resolve() for p in source_paths]
        if source_paths
        else [ROOT / "tests/parity/movies" / name for name in SOURCES]
    )
    source_movies = [load_movie(p) for p in sources]
    if [(m.get("world"), m.get("level")) for m in source_movies] != [(8, i) for i in range(1, 5)]:
        raise ValueError("Sources must be 8-1, 8-2, 8-3, 8-4 in that order")
    masks = [expand_input_masks(m) for m in source_movies]
    script = output / "builder.nut"
    script.write_text(
        '''eve_init<-function(){};eve_update<-function(dt){};eve_render<-function(){};eve_quit<-function(){};
dofile("main.nut");loadTexture=function(path){return path;};loadAssets();PARITY_MOVIE_ENABLED=false;
local g=createGame();startLevel(g,8,1);
local sources='''
        + json.dumps(masks)
        + ";local skips="
        + json.dumps(skips)
        + ''';
local active=0,index=skips[0],endTail=0;
for(local f=0;f<30000;f+=1) {
    local mask=0;
    if(g.world==8) {
        if(g.level-1!=active && g.state=="playing") {
            active=g.level-1;index=skips[active];
            print("ENTRY "+f+" "+g.world+" "+g.level+"\\n");
        }
        if(g.level-1==active) {
            if(index>=0 && index<sources[active].len()) mask=sources[active][index];
            index+=1;
        }
    }
    print("INPUT "+mask+"\\n");
    parityApplyMask(g,mask);simulateFixed(g,FIXED_DT);
    g.input.jumpQueued=false;g.input.fireQueued=false;g.input.startQueued=false;
    local endZero=(g.world==8 && g.level==4 && g.state=="world84EndWorld" && "world84" in g && g.world84.victoryTask==4 && g.world84.worldEndTimer==0);
    if(endZero) endTail+=1;
    print("POSITION "+f+" "+g.world+" "+g.level+" "+g.area+" "+g.state+" "+g.player.x+" "+g.player.y+" "+g.lives+"\\n");
    if(g.player.dead || g.lives<3 || g.state=="gameOver") {print("BUILD_FAILED\\n");break;}
    if(endTail>=60) {print("BUILD_COMPLETE\\n");break;}
}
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
        name="world-8-campaign-gameplay",
        world=8,
        level=1,
        level_id="8-1",
        frames=len(recorded),
        description=(
            "Fixed controller-only continuous normal host gameplay from 8-1 through 8-2, 8-3, and 8-4 "
            "to the Princess Peach final ending (OperMode=2/task=4, WorldEndTimer=0). "
            "Gameplay supplement, not strict original parity."
        ),
        inputs=encode_masks(recorded),
        capture_frames=[0, len(recorded) - 1] if recorded else [],
    )
    (output / "candidate.json").write_text(json.dumps(candidate, indent=2) + "\n", encoding="utf-8", newline="\n")
    provenance = dict(
        source_movies=[
            dict(path=p.relative_to(ROOT).as_posix(), sha256=hashlib.sha256(p.read_bytes()).hexdigest())
            for p in sources
        ],
        source_skip_frames=skips,
        complete="BUILD_COMPLETE" in result.stdout,
        exit_code=result.returncode,
        generated_frames=len(recorded),
        scope="adaptive construction diagnostic only; independent fixed-input replay required",
    )
    (output / "build-summary.json").write_text(json.dumps(provenance, indent=2) + "\n", encoding="utf-8")
    print(json.dumps(provenance))
    if result.returncode or not provenance["complete"]:
        return 1
    movie_path.parent.mkdir(parents=True, exist_ok=True)
    movie_path.write_text(json.dumps(candidate, indent=2) + "\n", encoding="utf-8", newline="\n")
    return 0


def replay(movie_path: Path, output: Path) -> int:
    movie = load_movie(movie_path)
    world, stage = movie.get("world", 1), movie.get("level", 1)
    if (world, stage) != (8, 1):
        raise ValueError("World 8 campaign must start at 8-1")
    if movie.get("checkpoint_page", 0):
        raise ValueError("Whole campaign must start at the normal entrance")
    out = output.resolve()
    out.mkdir(parents=True, exist_ok=True)
    source = (
        '''eve_init <- function() {};eve_update <- function(dt) {};eve_render <- function() {};eve_quit <- function() {};
dofile("main.nut");loadTexture=function(path) {return path;};loadAssets();
PARITY_MOVIE_ENABLED=false;
local g=createGame();
startLevel(g,8,1);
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
        report["reasons"].append("runtime failed or replay did not finish")
    report["movie_sha256"] = hashlib.sha256(movie_path.read_bytes()).hexdigest()
    report["runner_sha256"] = hashlib.sha256(Path(__file__).read_bytes()).hexdigest()
    report["replay_sha256"] = hashlib.sha256(script.read_bytes()).hexdigest()
    report["exit_code"] = result.returncode
    runtime_hash = hashlib.sha256()
    for path in sorted([ROOT / "main.nut", *(ROOT / "scripts").rglob("*.nut")]):
        runtime_hash.update(path.relative_to(ROOT).as_posix().encode() + b"\0" + path.read_bytes())
    report["runtime_sources_sha256"] = runtime_hash.hexdigest()
    (out / "state.jsonl").write_text("".join(json.dumps(r) + "\n" for r in rows), encoding="utf-8")
    (out / "summary.json").write_text(json.dumps(report, indent=2) + "\n", encoding="utf-8")
    print(json.dumps({k: v for k, v in report.items() if k != "death_frames"}))
    return 0 if report["passed"] else 1


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--build", action="store_true")
    parser.add_argument("--movie", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--source-skips", type=int, nargs=4, default=[0, 0, 0, 0])
    parser.add_argument(
        "--sources",
        type=Path,
        nargs=4,
        help="Stage 8-1 through 8-4 source movies; skips may be negative to insert neutral waits",
    )
    args = parser.parse_args()
    if args.build:
        return build(args.output.resolve(), args.movie.resolve(), args.source_skips, args.sources)
    return replay(args.movie.resolve(), args.output.resolve())


if __name__ == "__main__":
    raise SystemExit(main())
