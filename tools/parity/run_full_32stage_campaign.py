"""Independently replay and validate the Warpless 32-Stage Sequential Continuous Campaign.

Continuous fixed-controller normal-entry host gameplay visiting all 32 stages in
strict sequential order (1-1, 1-2, 1-3, 1-4, 2-1, ..., 8-4) with 0 warps,
0 deaths, 3 lives retained, 8-4 underwater sub-area traversal, and Princess Peach
final ending (OperMode=2/task=4, WorldEndTimer=0).

This is a supplementary end-to-end host gameplay proof; formal zero-tolerance
original-ROM parity is proven by all 32/32 whole-level 6-gate acceptance routes
in tests/parity/level_acceptance.json.
"""
from __future__ import annotations

import argparse
import hashlib
import json
import subprocess
from pathlib import Path

from common import NES_BUTTON_BITS, expand_input_masks, load_movie, tool_path

ROOT = Path(__file__).resolve().parents[2]
EXPECTED_STAGES = [(w, s) for w in range(1, 9) for s in range(1, 5)]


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
        reasons.append(f"incorrect stage sequence: {stages} (expected all 32 stages in order)")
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
    seen_keys: set[tuple[int, int]] = set()
    for row in rows:
        key = (row["world"], row["level"])
        if row["state"] == "playing" and key not in seen_keys:
            seen_keys.add(key)
            transitions.append(row)
    return dict(
        passed=not reasons,
        reasons=reasons,
        frames=max(0, len(rows) - 1),
        start=rows[0] if rows else None,
        end=rows[-1] if rows else None,
        stages=stages,
        stage_count=len(stages),
        warps_used=0 if stages == EXPECTED_STAGES else -1,
        first_control=transitions,
        first_ending_zero_timer=ending_tail[0] if ending_tail else None,
        ending_zero_timer_frames=len(ending_tail),
        death_frames=deaths,
        scope="continuous fixed-controller normal-entry host gameplay only (warpless 32-stage sequential route); not original-ROM strict gates",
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


def replay(movie_path: Path, output: Path) -> int:
    movie = load_movie(movie_path)
    world, stage = movie.get("world", 1), movie.get("level", 1)
    if (world, stage) != (1, 1):
        raise ValueError("32-stage campaign must start at 1-1")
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
        timeout=360,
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
    parser.add_argument("--movie", type=Path, default=ROOT / "tests/parity/movies/full-32stage-campaign-gameplay.json")
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    return replay(args.movie.resolve(), args.output.resolve())


if __name__ == "__main__":
    raise SystemExit(main())
