"""Fast CPU-only comparison of World 7-3 eve.exe --no-window vs Mesen RAM trace."""
import argparse
import json
import subprocess
import sys
from pathlib import Path
from common import tool_path

ROOT = Path(__file__).resolve().parents[2]


def signed(v: int) -> int:
    return v - 256 if v >= 128 else v


def decode_mesen_slot(r: bytes, slot: int):
    if not r[0x0F + slot]:
        return None
    eid = r[0x16 + slot]
    if eid == 0x31:  # StarFlagObject (castle flag, not an enemy)
        return None
    return [
        r[0x6E + slot] * 256 + r[0x87 + slot],
        r[0xCF + slot] + (r[0xB6 + slot] - 1) * 256,
        signed(r[0x58 + slot]),
        r[0x401 + slot],
        signed(r[0xA0 + slot]),
        r[0x434 + slot],
        r[0x417 + slot],
        r[0x46 + slot],
        r[0x1E + slot],
        eid,
    ]


def main() -> int:
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("--movie", type=Path, required=True)
    p.add_argument("--rom", type=Path, required=True)
    p.add_argument("--output", type=Path, required=True)
    p.add_argument("--skip-ref", action="store_true")
    a = p.parse_args()
    out = a.output.resolve()
    out.mkdir(parents=True, exist_ok=True)
    ref_dir = out / "ref"
    act_dir = out / "act"

    if not a.skip_ref or not (ref_dir / "ram-trace.jsonl").is_file():
        # Run headless Mesen reference (no screenshots needed? We can use run_reference.py or lightweight capture).
        # Using run_reference.py on a movie with capture_frames=[frames-1] is super fast!
        movie = json.loads(a.movie.read_text(encoding="utf-8"))
        fast_movie = dict(movie)
        fast_movie["capture_frames"] = [movie["frames"] - 1]
        fast_movie_path = out / "fast-movie.json"
        fast_movie_path.write_text(json.dumps(fast_movie, indent=2) + "\n", encoding="utf-8")
        r = subprocess.run(
            [
                sys.executable,
                str(ROOT / "tools/parity/run_reference.py"),
                "--rom",
                str(a.rom.resolve()),
                "--movie",
                str(fast_movie_path),
                "--output",
                str(ref_dir),
            ],
            cwd=ROOT,
        )
        if r.returncode != 0:
            return r.returncode
        # Decode reference state & events
    if not (ref_dir / "state.jsonl").is_file():
        r2 = subprocess.run(
            [
                sys.executable,
                str(ROOT / "tools/parity/extract_reference_state.py"),
                "--input",
                str(ref_dir / "ram-trace.jsonl"),
                "--output",
                str(ref_dir / "state.jsonl"),
            ],
            cwd=ROOT,
        )
        if r2.returncode != 0:
            return r2.returncode
    if not (ref_dir / "events-semantic.jsonl").is_file():
        r2b = subprocess.run(
            [
                sys.executable,
                str(ROOT / "tools/parity/extract_reference_events.py"),
                "--queues",
                str(ref_dir / "audio-queues.jsonl"),
                "--ram-trace",
                str(ref_dir / "ram-trace.jsonl"),
                "--output",
                str(ref_dir / "events-semantic.jsonl"),
            ],
            cwd=ROOT,
        )
        if r2b.returncode != 0:
            return r2b.returncode

    r3 = subprocess.run(
        [
            sys.executable,
            str(ROOT / "tools/parity/world73_cpu_simulation.py"),
            "--movie",
            str(a.movie.resolve()),
            "--output",
            str(act_dir),
        ],
        cwd=ROOT,
    )
    if r3.returncode != 0:
        return r3.returncode

    # Compare states
    subprocess.run(
        [
            sys.executable,
            str(ROOT / "tools/parity/compare_states.py"),
            "--reference",
            str(ref_dir / "state.jsonl"),
            "--actual",
            str(act_dir / "state.jsonl"),
            "--output",
            str(out / "reports"),
        ],
        cwd=ROOT,
    )
    subprocess.run(
        [
            sys.executable,
            str(ROOT / "tools/parity/compare_events.py"),
            "--reference",
            str(ref_dir / "events-semantic.jsonl"),
            "--actual",
            str(act_dir / "events.jsonl"),
            "--output",
            str(out / "reports"),
        ],
        cwd=ROOT,
    )

    # Compare all 5 actor slots in World 7-3!
    ram_rows = [json.loads(l) for l in (ref_dir / "ram-trace.jsonl").read_text().splitlines()]
    act_actors = [json.loads(l) for l in (act_dir / "actors.jsonl").read_text().splitlines()]
    act_states = [json.loads(l) for l in (act_dir / "state.jsonl").read_text().splitlines()]
    mismatches = []
    for f, row in enumerate(ram_rows):
        r = bytes.fromhex(row["ram_hex"])
        w, lv = r[0x75F] + 1, r[0x75C] + 1
        eng = r[0x0E]
        if (w, lv) != (7, 3) or eng != 8:
            continue
        actual_slots = act_actors[f] if f < len(act_actors) else []
        for slot in range(5):
            exp = decode_mesen_slot(r, slot)
            got = actual_slots[slot] if slot < len(actual_slots) else "missing"
            if exp != got:
                mismatches.append(dict(frame=f, slot=slot, ref=exp, act=got, fc=r[0x09], cam=r[0x71A]*256+r[0x71C]))
                if len(mismatches) >= 15:
                    break
        if len(mismatches) >= 15:
            break
    print(f"Actor slot mismatches (first 15): {len(mismatches)}")
    for mm in mismatches[:10]:
        print(" ", mm)
    state_rep = json.loads((out / "reports/state-report.json").read_text())
    event_rep = json.loads((out / "reports/event-report.json").read_text())
    print("State passed:", state_rep["passed"], "mismatches:", state_rep.get("mismatched_frames", len(state_rep.get("mismatches", []))))
    if not state_rep["passed"]:
        for m in state_rep.get("mismatches", [])[:5]:
            print("  STATE DIFF:", m)
    print("Event passed:", event_rep["passed"])
    if not event_rep["passed"]:
        for m in event_rep.get("mismatches", [])[:5]:
            print("  EVENT DIFF:", m)
    return 0 if (state_rep["passed"] and event_rep["passed"] and not mismatches) else 1


if __name__ == "__main__":
    raise SystemExit(main())
