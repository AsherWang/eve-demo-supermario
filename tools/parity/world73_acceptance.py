"""Audit complete World 7-3 main/powerup routes; the six strict gates are unchanged."""
import argparse
import hashlib
import json
from pathlib import Path
from common import expand_input_masks
from run_reference import EXPECTED_ROM_SHA256

ROOT = Path(__file__).resolve().parents[2]
CASES = {
    "main": "world-7-3-main-complete",
    "powerup": "world-7-3-powerup-complete",
}


def read(p: Path):
    return json.loads(p.read_text(encoding="utf-8"))


def digest(p: Path) -> str:
    return hashlib.sha256(p.read_bytes()).hexdigest()


def audit(route: str, folder: Path):
    movie = read(folder / "movie.json")
    name = CASES[route]
    normal = (
        movie.get("world"),
        movie.get("level"),
        movie.get("origin"),
    ) == (7, 3, "normal-entrance") and not any(
        k in movie
        for k in ["checkpoint_page", "test_state", "teleport", "invulnerable"]
    )
    identity = (
        movie["name"] == name
        and digest(ROOT / "tests/parity/movies" / (name + ".json"))
        == digest(folder / "movie.json")
    )
    cap = folder / "c" if (folder / "c").is_dir() else folder / "capture"
    ref = cap / "reference" / name
    act = cap / "actual" / name
    reports = cap / "reports" / name
    identity = (
        identity
        and all(
            read(d / "manifest.json")["movie_sha256"] == digest(folder / "movie.json")
            for d in [ref, act]
        )
        and read(ref / "manifest.json")["rom_sha256"] == EXPECTED_ROM_SHA256
    )
    original = []
    areas = []
    for line in (ref / "ram-trace.jsonl").read_text().splitlines():
        row = json.loads(line)
        r = bytes.fromhex(row["ram_hex"])
        area = r[0xE7] + r[0xE8] * 256
        if not areas or areas[-1] != area:
            areas.append(area)
        original.append(
            dict(
                frame=row["frame"],
                world=r[0x75F] + 1,
                level=r[0x75C] + 1,
                engine=r[0xE],
                task=r[0x772],
                lives=r[0x75A] + 1,
                x=r[0x6D] * 256 + r[0x86],
                big=r[0x754] == 0,
            )
        )
    actual = []
    for line in (act / "state.jsonl").read_text().splitlines():
        s = json.loads(line)
        actual.append(
            dict(
                frame=s["frame"],
                world=s["world"],
                level=s["level"],
                engine=s["rom_state"]["game_engine_subroutine"],
                task=s["rom_state"]["oper_mode_task"],
                lives=s["lives"],
                x=s["player"]["x"],
                big=s["player"]["big"],
            )
        )
    masks = expand_input_masks(movie)
    traces = {}
    for label, trace in [("reference", original), ("actual", actual)]:
        tail = trace[-40:]
        death = [s["frame"] for s in trace if s["lives"] != 3 or s["engine"] == 11]
        controlled = len(tail) == 40 and all(
            (s["world"], s["level"], s["engine"], s["task"]) == (7, 4, 8, 3)
            for s in tail
        )
        driven = (
            controlled
            and tail[-1]["x"] > tail[0]["x"]
            and all(masks[s["frame"]] & 0xC0 for s in tail)
        )
        pickup = any(
            s["big"] and (s["world"], s["level"]) == (7, 3) for s in trace
        )
        finished_big = route != "powerup" or all(s["big"] for s in tail)
        traces[label] = dict(
            passed=not death
            and driven
            and len(trace) == movie["frames"]
            and [s["frame"] for s in trace] == list(range(movie["frames"]))
            and (route != "powerup" or (pickup and finished_big)),
            normal_entrance_x=trace[0]["x"],
            powerup_collected=pickup,
            finished_with_powerup=all(s["big"] for s in tail),
            death_frames=death,
            controlled_tail_frames=40,
            destination=[7, 4],
            tail_x=[tail[0]["x"], tail[-1]["x"]],
        )
    summary = read(reports / "summary.json")
    frames = read(reports / "report.json")
    six = (
        set(summary["checks"])
        == {"artifacts", "frames", "states", "events", "apu", "audio"}
        and summary["passed"]
        and all(v["passed"] for v in summary["checks"].values())
    )
    exact = (
        frames["compared_frames"] == movie["frames"]
        and frames["missing_frames"]
        == frames["failed_frames"]
        == frames["channel_tolerance"]
        == frames["max_mismatched_pixels"]
        == 0
        and movie["capture_frames"] == list(range(movie["frames"]))
    )
    # World 7-3 loaded area is 0xa74a (0xa748+2); World 7-4 (CastleArea5) loaded area is 0xa371 (0xa36f+2).
    expected_areas = [0xA74A, 0xA371]
    return dict(
        passed=normal
        and identity
        and six
        and exact
        and areas == expected_areas
        and all(t["passed"] and t["normal_entrance_x"] == 40 for t in traces.values()),
        normal_origin=normal,
        canonical_identity=identity,
        loaded_area_sequence=[hex(x) for x in areas],
        traces=traces,
        six_gates=summary["checks"],
        evidence_directory=str(folder.resolve()),
        movie_sha256=digest(folder / "movie.json"),
        frozen_manifest_sha256=digest(folder / "frozen-manifest.json"),
        report_sha256={p.name: digest(p) for p in reports.glob("*.json")},
    )


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("--case", action="append", required=True)
    p.add_argument("--output", type=Path, required=True)
    a = p.parse_args()
    results = {}
    for spec in a.case:
        route, path = spec.split("=", 1)
        if route not in CASES or route in results:
            p.error("unknown or repeated route")
        results[route] = audit(route, Path(path))
    result = dict(
        schema="world73-whole-route-evidence-v1",
        whole_level_accepted=set(results) == set(CASES)
        and all(r["passed"] for r in results.values()),
        routes=results,
    )
    a.output.parent.mkdir(parents=True, exist_ok=True)
    a.output.write_text(json.dumps(result, indent=2) + "\n", encoding="utf-8", newline="\n")
    print({k: v["passed"] for k, v in results.items()})
    return 0 if result["whole_level_accepted"] else 1


if __name__ == "__main__":
    raise SystemExit(main())
