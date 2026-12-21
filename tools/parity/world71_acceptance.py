"""Audit complete World 7-1 main and underground-branch routes; the six strict gates are unchanged."""
from __future__ import annotations

import argparse
import hashlib
import json
from pathlib import Path

from common import expand_input_masks
from run_reference import EXPECTED_ROM_SHA256

ROOT = Path(__file__).resolve().parents[2]
CASES = {
    "main": "world-7-1-main-complete",
    "underground": "world-7-1-branch-underground",
}
EXPECTED_AREAS = {
    "main": [0xAB80, 0xA834, 0xAE47],
    "underground": [0xAB80, 0xAD7B, 0xAB80, 0xA834, 0xAE47],
}


def read(p: Path) -> dict:
    return json.loads(p.read_text(encoding="utf-8"))


def digest(p: Path) -> str:
    return hashlib.sha256(p.read_bytes()).hexdigest()


def audit(route: str, folder: Path) -> dict:
    movie = read(folder / "movie.json")
    name = CASES[route]
    normal = (
        movie.get("world"),
        movie.get("level"),
        movie.get("origin"),
    ) == (7, 1, "normal-entrance") and not any(
        k in movie for k in ["checkpoint_page", "test_state", "teleport", "invulnerable"]
    )
    canonical_movie = ROOT / "tests/parity/movies" / (name + ".json")
    identity = (
        movie["name"] == name
        and canonical_movie.is_file()
        and digest(canonical_movie) == digest(folder / "movie.json")
    )
    ref = folder / "capture/reference" / name
    act = folder / "capture/actual" / name
    reports = folder / "capture/reports" / name
    identity = (
        identity
        and all(read(d / "manifest.json")["movie_sha256"] == digest(folder / "movie.json") for d in [ref, act])
        and read(ref / "manifest.json")["rom_sha256"] == EXPECTED_ROM_SHA256
    )

    original = []
    areas = []
    for line in (ref / "ram-trace.jsonl").read_text(encoding="utf-8").splitlines():
        row = json.loads(line)
        r = bytes.fromhex(row["ram_hex"])
        area = r[0xE7] + r[0xE8] * 256
        if not areas or areas[-1] != area:
            areas.append(area)
        area_type = {0: "water", 1: "main", 2: "underground", 3: "castle"}.get(r[0x74E], "other")
        original.append(
            {
                "frame": row["frame"],
                "world": r[0x75F] + 1,
                "level": r[0x75C] + 1,
                "area": area_type,
                "area_data": area,
                "engine": r[0x0E],
                "task": r[0x772],
                "lives": r[0x75A] + 1,
                "x": r[0x6D] * 256 + r[0x86],
            }
        )

    actual = []
    for line in (act / "state.jsonl").read_text(encoding="utf-8").splitlines():
        s = json.loads(line)
        actual.append(
            {
                "frame": s["frame"],
                "world": s["world"],
                "level": s["level"],
                "area": s["area"],
                "engine": s["rom_state"]["game_engine_subroutine"],
                "task": s["rom_state"]["oper_mode_task"],
                "lives": s["lives"],
                "x": s["player"]["x"],
            }
        )

    masks = expand_input_masks(movie)
    traces = {}
    for label, trace in [("reference", original), ("actual", actual)]:
        tail = trace[-40:]
        death = [s["frame"] for s in trace if s["lives"] != 3 or s["engine"] == 11]
        controlled = len(tail) == 40 and all(
            (s["world"], s["level"], s["area"], s["engine"], s["task"]) == (7, 2, "water", 8, 3)
            for s in tail
        )
        driven = controlled and tail[-1]["x"] > tail[0]["x"] and all(masks[s["frame"]] & 0xC0 for s in tail)
        ug_entered = next(
            (s["frame"] for s in trace if s["area"] == "underground" and s["engine"] == 8 and s["task"] == 3),
            None,
        )
        ug_returned = next(
            (
                s["frame"]
                for s in trace
                if ug_entered is not None
                and s["frame"] > ug_entered
                and s["world"] == 7
                and s["level"] == 1
                and s["area"] == "main"
                and s["engine"] == 8
                and s["task"] == 3
            ),
            None,
        )
        ug_ok = True
        ug_return_x = None
        if route == "underground":
            ug_return_x = trace[ug_returned]["x"] if ug_returned is not None else None
            ug_ok = (
                ug_entered is not None
                and ug_returned is not None
                and ug_return_x is not None
                and 7 * 256 <= ug_return_x < 8 * 256
            )
        traces[label] = {
            "passed": (
                not death
                and driven
                and ug_ok
                and len(trace) == movie["frames"]
                and [s["frame"] for s in trace] == list(range(movie["frames"]))
            ),
            "normal_entrance_x": trace[0]["x"],
            "death_frames": death,
            "underground_entered_frame": ug_entered,
            "underground_returned_frame": ug_returned,
            "underground_return_x": ug_return_x,
            "controlled_tail_frames": 40,
            "destination": [7, 2, "water"],
            "tail_x": [tail[0]["x"], tail[-1]["x"]],
        }

    summary = read(reports / "summary.json")
    frames = read(reports / "report.json")
    six = (
        set(summary["checks"]) == {"artifacts", "frames", "states", "events", "apu", "audio"}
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
    return {
        "passed": (
            normal
            and identity
            and six
            and exact
            and areas == EXPECTED_AREAS[route]
            and all(t["passed"] and t["normal_entrance_x"] == 40 for t in traces.values())
        ),
        "normal_origin": normal,
        "canonical_identity": identity,
        "loaded_area_sequence": [hex(x) for x in areas],
        "traces": traces,
        "six_gates": summary["checks"],
        "evidence_directory": str(folder.resolve()),
        "movie_sha256": digest(folder / "movie.json"),
        "frozen_manifest_sha256": digest(folder / "frozen-manifest.json"),
        "report_sha256": {p.name: digest(p) for p in sorted(reports.glob("*.json"))},
    }


def main() -> int:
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
    result = {
        "schema": "world71-whole-route-evidence-v1",
        "whole_level_accepted": set(results) == set(CASES) and all(r["passed"] for r in results.values()),
        "routes": results,
    }
    a.output.parent.mkdir(parents=True, exist_ok=True)
    a.output.write_text(json.dumps(result, indent=2) + "\n", encoding="utf-8", newline="\n")
    print({k: v["passed"] for k, v in results.items()})
    return 0 if result["whole_level_accepted"] else 1


if __name__ == "__main__":
    raise SystemExit(main())
