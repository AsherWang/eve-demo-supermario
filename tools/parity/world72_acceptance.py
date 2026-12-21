"""Audit complete World 7-2 main route; the six strict gates are unchanged."""
import argparse
import hashlib
import json
from pathlib import Path
from common import expand_input_masks
from run_reference import EXPECTED_ROM_SHA256

ROOT = Path(__file__).resolve().parents[2]
CASES = {
    "main": "world-7-2-main-complete",
}


def read(p):
    return json.loads(p.read_text(encoding="utf-8"))


def digest(p):
    return hashlib.sha256(p.read_bytes()).hexdigest()


def audit(route, folder):
    movie_path = folder / "movie.json"
    movie = read(movie_path)
    name = CASES[route]
    normal = (
        movie.get("world"),
        movie.get("level"),
        movie.get("origin"),
    ) == (7, 2, "normal-entrance") and not any(
        k in movie
        for k in ["checkpoint_page", "test_state", "teleport", "invulnerable"]
    )
    canonical = ROOT / "tests/parity/movies" / (name + ".json")
    identity = (
        movie["name"] == name
        and canonical.exists()
        and digest(canonical) == digest(movie_path)
    )
    cap = folder / "c" if (folder / "c").is_dir() else folder / "capture"
    ref = cap / "reference" / name
    act = cap / "actual" / name
    reports = cap / "reports" / name
    identity = (
        identity
        and all(
            read(d / "manifest.json")["movie_sha256"] == digest(movie_path)
            for d in [ref, act]
        )
        and read(ref / "manifest.json")["rom_sha256"] == EXPECTED_ROM_SHA256
    )
    original = []
    areas = []
    water_sec_hard_frames = 0
    blooper_frames = 0
    red_cheep_frames = 0
    for line in (ref / "ram-trace.jsonl").read_text(encoding="utf-8").splitlines():
        row = json.loads(line)
        r = bytes.fromhex(row["ram_hex"])
        area = r[0xE7] + r[0xE8] * 256
        if not areas or areas[-1] != area:
            areas.append(area)
        if area == 0xAE47:
            if r[0x6CC] == 1:
                water_sec_hard_frames += 1
            for slot in range(5):
                if r[0x0F + slot]:
                    eid = r[0x16 + slot]
                    if eid == 0x07:
                        blooper_frames += 1
                    elif eid == 0x0B:
                        red_cheep_frames += 1
        original.append(
            dict(
                frame=row["frame"],
                world=r[0x75F] + 1,
                level=r[0x75C] + 1,
                engine=r[0x0E],
                task=r[0x772],
                lives=r[0x75A] + 1,
                x=r[0x6D] * 256 + r[0x86],
                sec_hard=r[0x6CC],
            )
        )
    actual = []
    for line in (act / "state.jsonl").read_text(encoding="utf-8").splitlines():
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
            )
        )
    masks = expand_input_masks(movie)
    traces = {}
    for label, trace in [("reference", original), ("actual", actual)]:
        tail = trace[-40:]
        death = [s["frame"] for s in trace if s["lives"] != 3 or s["engine"] == 11]
        controlled = len(tail) == 40 and all(
            (s["world"], s["level"], s["engine"], s["task"]) == (7, 3, 8, 3)
            for s in tail
        )
        driven = (
            controlled
            and tail[-1]["x"] > tail[0]["x"]
            and all(masks[s["frame"]] & 0xC0 for s in tail)
        )
        traces[label] = dict(
            passed=not death
            and driven
            and len(trace) == movie["frames"]
            and [s["frame"] for s in trace] == list(range(movie["frames"])),
            normal_entrance_x=trace[0]["x"],
            death_frames=death,
            controlled_tail_frames=40,
            destination=[7, 3],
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
    # 0xa834 (0x29 intro) -> 0xae47 (0x01 water) -> 0xa690 (0x25 exit) -> 0xa74a (0x27 7-3)
    expected_areas = [0xA834, 0xAE47, 0xA690, 0xA74A]
    hard_mode_verified = water_sec_hard_frames > 0 and blooper_frames > 0 and red_cheep_frames > 0
    return dict(
        passed=bool(
            normal
            and identity
            and six
            and exact
            and areas == expected_areas
            and hard_mode_verified
            and all(t["passed"] and t["normal_entrance_x"] == 40 for t in traces.values())
        ),
        frames=movie["frames"],
        normal_origin=normal,
        canonical_identity=identity,
        secondary_hard_mode_verified=hard_mode_verified,
        water_secondary_hard_frames=water_sec_hard_frames,
        blooper_active_frames=blooper_frames,
        red_cheep_active_frames=red_cheep_frames,
        loaded_area_sequence=[hex(x) for x in areas],
        traces=traces,
        six_gates=summary["checks"],
        evidence_directory=str(folder.resolve()),
        movie_sha256=digest(movie_path),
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
        schema="world72-whole-route-evidence-v1",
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
