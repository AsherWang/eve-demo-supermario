"""Audit normal-entrance World 2-1 main, underground, and sky routes across all 6 strict gates."""
from __future__ import annotations

import argparse
import hashlib
import json
from pathlib import Path
import sys

sys.path.insert(0, str(Path(__file__).resolve().parent))
from common import expand_input_masks, load_movie
from run_reference import EXPECTED_ROM_SHA256


def digest(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


def decode_reference_trace(reference: Path) -> list[dict]:
    rows = [json.loads(line) for line in (reference / "ram-trace.jsonl").read_text(encoding="utf-8").splitlines()]
    out = []
    for row in rows:
        r = bytes.fromhex(row["ram_hex"])
        area_ptr = r[0x0750]
        area_type = r[0x074E]
        area_data = r[0x00E7] | (r[0x00E8] << 8)
        if area_type == 0:
            area = "water"
        elif area_type == 2:
            area = "underground"
        elif area_data == 0xA87C:
            area = "sky"
        else:
            area = "main"
        out.append(dict(
            frame=row["frame"],
            world=r[0x075F] + 1,
            level=r[0x075C] + 1,
            area=area,
            area_ptr=area_ptr,
            area_type=area_type,
            area_data=area_data,
            engine=r[0x000E],
            task=r[0x0772],
            lives=r[0x075A] + 1,
            x=r[0x006D] * 256 + r[0x0086],
        ))
    return out


def decode_actual_trace(actual: Path) -> list[dict]:
    rows = [json.loads(line) for line in (actual / "state.jsonl").read_text(encoding="utf-8").splitlines()]
    out = []
    for s in rows:
        out.append(dict(
            frame=s["frame"],
            world=s["world"],
            level=s["level"],
            area=s["area"],
            engine=s["rom_state"]["game_engine_subroutine"],
            task=s["rom_state"]["oper_mode_task"],
            lives=s["lives"],
            x=s["player"]["x"],
        ))
    return out


def verify_trace(trace: list[dict], movie: dict, route_kind: str) -> dict:
    masks = expand_input_masks(movie)
    frames = movie["frames"]
    deaths = [s["frame"] for s in trace if s["lives"] != 3 or s["engine"] == 11]

    branch_enter = None
    branch_return = None
    max_branch_x = None
    branch_ok = True
    if route_kind in ("underground", "sky"):
        branch_enter = next(
            (s["frame"] for s in trace if s["world"] == 2 and s["level"] == 1 and s["area"] == route_kind and s["engine"] == 8 and s["task"] == 3),
            None,
        )
        branch_return = next(
            (
                s["frame"]
                for s in trace
                if branch_enter is not None
                and s["frame"] > branch_enter
                and s["world"] == 2
                and s["level"] == 1
                and s["area"] == "main"
                and s["engine"] == 8
                and s["task"] == 3
            ),
            None,
        )
        branch_rows = [
            s for s in trace
            if branch_enter is not None and s["frame"] >= branch_enter and (branch_return is None or s["frame"] < branch_return) and s["area"] == route_kind
        ]
        max_branch_x = max((s["x"] for s in branch_rows), default=None)
        min_return_x = 7 * 256 if route_kind == "underground" else 10 * 256
        branch_ok = (
            branch_enter is not None
            and branch_return is not None
            and trace[branch_return]["x"] >= min_return_x
            and max_branch_x is not None
        )

    flag_frame = next(
        (s["frame"] for s in trace if s["world"] == 2 and s["level"] == 1 and s["engine"] == 4),
        None,
    )
    exit_frame = next(
        (s["frame"] for s in trace if s["world"] == 2 and s["level"] == 2),
        None,
    )
    restored = next(
        (
            s["frame"]
            for s in trace
            if (s["world"], s["level"]) == (2, 2)
            and s["area"] == "water"
            and s["engine"] == 8
            and s["task"] == 3
        ),
        None,
    )
    tail = trace[restored + 1:] if restored is not None else []
    tail_valid = (
        len(tail) >= 40
        and all(
            (masks[s["frame"]] & 0x80) != 0
            and (s["world"], s["level"]) == (2, 2)
            and s["area"] == "water"
            and s["engine"] == 8
            and s["task"] == 3
            for s in tail
        )
    )
    displacement = (trace[-1]["x"] - trace[restored]["x"]) if restored is not None else None
    passed = (
        len(trace) == frames
        and [s["frame"] for s in trace] == list(range(frames))
        and not deaths
        and branch_ok
        and flag_frame is not None
        and exit_frame is not None
        and restored is not None
        and tail_valid
        and displacement is not None
        and displacement > 0
    )
    return dict(
        passed=bool(passed),
        branch_enter_frame=branch_enter,
        branch_return_frame=branch_return,
        maximum_branch_x=max_branch_x,
        flag_frame=flag_frame,
        exit_frame=exit_frame,
        restored_control_frame=restored,
        post_control_frames=len(tail),
        post_control_displacement=displacement,
        death_or_life_loss_frames=deaths,
    )


def audit_route(movie_path: Path, artifacts_dir: Path, route_kind: str) -> dict:
    movie_path = movie_path.resolve()
    artifacts_dir = artifacts_dir.resolve()
    movie = load_movie(movie_path)
    if (movie.get("world"), movie.get("level"), movie.get("checkpoint_page", 0)) != (2, 1, 0):
        raise ValueError("Normal World 2-1 entrance required")
    if any(k in movie for k in ("test_state", "teleport", "invulnerable")):
        raise ValueError("Controller-only route required")

    name = movie["name"]
    reference = artifacts_dir / "reference" / name
    actual = artifacts_dir / "actual" / name
    reports = artifacts_dir / "reports" / name

    movie_sha = digest(movie_path)
    ref_manifest = json.loads((reference / "manifest.json").read_text(encoding="utf-8"))
    act_manifest = json.loads((actual / "manifest.json").read_text(encoding="utf-8"))
    identity = (
        ref_manifest.get("rom_sha256") == EXPECTED_ROM_SHA256
        and ref_manifest.get("movie_sha256") == movie_sha
        and act_manifest.get("movie_sha256") == movie_sha
    )

    summary = json.loads((reports / "summary.json").read_text(encoding="utf-8"))
    frames_rep = json.loads((reports / "report.json").read_text(encoding="utf-8"))
    gates = (
        set(summary["checks"]) == {"artifacts", "frames", "states", "events", "apu", "audio"}
        and summary["passed"]
        and all(v["passed"] and v["exit_code"] == 0 for v in summary["checks"].values())
    )
    exact_frames = (
        frames_rep["passed"]
        and frames_rep["compared_frames"] == movie["frames"]
        and frames_rep["missing_frames"] == 0
        and frames_rep["failed_frames"] == 0
        and frames_rep["channel_tolerance"] == 0
        and frames_rep["max_mismatched_pixels"] == 0
    )

    ref_trace = verify_trace(decode_reference_trace(reference), movie, route_kind)
    act_trace = verify_trace(decode_actual_trace(actual), movie, route_kind)
    traces_match = ref_trace == act_trace

    route_passed = bool(identity and gates and exact_frames and ref_trace["passed"] and act_trace["passed"] and traces_match)
    return dict(
        passed=route_passed,
        movie=f"tests/parity/movies/{movie_path.name}",
        frames=movie["frames"],
        movie_sha256=movie_sha,
        normal_origin=True,
        canonical_identity=bool(identity),
        evidence_directory=str(artifacts_dir),
        six_gates=summary["checks"],
        exact_zero_tolerance_frames=bool(exact_frames),
        report_sha256={p.name: digest(p) for p in sorted(reports.glob("*.json"))},
        traces=dict(reference=ref_trace, actual=act_trace),
    )


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument("--main-movie", type=Path, required=True)
    ap.add_argument("--main-artifacts", type=Path, required=True)
    ap.add_argument("--underground-movie", type=Path, required=True)
    ap.add_argument("--underground-artifacts", type=Path, required=True)
    ap.add_argument("--sky-movie", type=Path, required=True)
    ap.add_argument("--sky-artifacts", type=Path, required=True)
    ap.add_argument("--output", type=Path, required=True)
    args = ap.parse_args()

    routes = {
        "main": audit_route(args.main_movie, args.main_artifacts, "main"),
        "underground": audit_route(args.underground_movie, args.underground_artifacts, "underground"),
        "sky": audit_route(args.sky_movie, args.sky_artifacts, "sky"),
    }
    result = dict(
        schema="world21-whole-route-evidence-v1",
        level_id="2-1",
        whole_level_accepted=all(r["passed"] for r in routes.values()),
        routes=routes,
    )
    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_text(json.dumps(result, indent=2) + "\n", encoding="utf-8", newline="\n")
    print(json.dumps({k: v["passed"] for k, v in routes.items()}))
    return 0 if result["whole_level_accepted"] else 1


if __name__ == "__main__":
    raise SystemExit(main())
