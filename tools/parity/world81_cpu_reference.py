"""Independent continuous-boot fixed-input World 8-1 reference diagnostic.

CPU-only RAM/APU diagnostic: no screenshots, no audio and no strict acceptance.
"""
from __future__ import annotations

import argparse
import json
import re
from pathlib import Path

from common import load_movie, mesen_section_input_arguments, sha256_file, tool_path
from extract_reference_state import decode_line
from run_reference import EXPECTED_ROM_SHA256, build_capture_lua, run_command
from world81_reference import build_world81_origin_lua

ROOT = Path(__file__).resolve().parents[2]


def run(movie_path: Path, output: Path, rom: Path) -> dict:
    movie = load_movie(movie_path)
    movie["capture_frames"] = []
    if (movie.get("world"), movie.get("level")) != (8, 1):
        raise ValueError("World 8-1 required")
    if sha256_file(rom) != EXPECTED_ROM_SHA256:
        raise ValueError("unverified ROM")
    output.mkdir(parents=True, exist_ok=True)
    (output / "frames").mkdir(exist_ok=True)
    origin = build_world81_origin_lua()
    script = output / "origin.lua"
    script.write_text(origin, encoding="utf-8", newline="\n")
    bootstrap = movie.get(
        "reference_bootstrap",
        {"frames": 600, "inputs": [{"start": 40, "end": 46, "buttons": ["start"]}]},
    )
    command = [str(tool_path("mesen")), str(rom), "--home", str(output / "home"), "--timeout", "180"]
    result, _ = run_command(
        command
        + ["--frames", str(bootstrap["frames"]), "--lua", str(script)]
        + mesen_section_input_arguments(bootstrap["inputs"]),
        output / "origin-events.jsonl",
        output / "origin-stderr.log",
    )
    match = re.search(r"PARITY_ORIGIN frame=(\d+)", result.stdout)
    if result.returncode or match is None:
        raise RuntimeError("Normal entrance origin not found")
    warmup = int(match[1]) + 1
    script = output / "capture.lua"
    script.write_text(origin + "\n" + build_capture_lua(output, movie, warmup), encoding="utf-8", newline="\n")
    result, summaries = run_command(
        command
        + ["--frames", str(warmup + movie["frames"]), "--lua", str(script), "--lua-allow-io"]
        + mesen_section_input_arguments(bootstrap["inputs"])
        + mesen_section_input_arguments(movie["inputs"], offset=warmup),
        output / "events.jsonl",
        output / "stderr.log",
    )
    raw_lines = (output / "ram-trace.jsonl").read_text(encoding="utf-8").splitlines()
    rows = [decode_line(line) for line in raw_lines]
    (output / "state.jsonl").write_text(
        "".join(json.dumps(r) + "\n" for r in rows), encoding="utf-8", newline="\n"
    )
    areas = []
    w82_control = None
    ug_enter = None
    ug_return = None
    for line, r in zip(raw_lines, rows):
        ram = bytes.fromhex(json.loads(line)["ram_hex"])
        area = ram[0xE7] + ram[0xE8] * 256
        if not areas or areas[-1] != area:
            areas.append(area)
        if area == 0xAD7B and ug_enter is None and r["rom_state"]["game_engine_subroutine"] == 8:
            ug_enter = r["frame"]
        if (
            ug_enter is not None
            and ug_return is None
            and area == 0xAA01
            and r["frame"] > ug_enter
            and r["rom_state"]["game_engine_subroutine"] == 8
        ):
            ug_return = r["frame"]
        if (
            w82_control is None
            and r["world"] == 8
            and r["level"] == 2
            and r["rom_state"]["game_engine_subroutine"] == 8
            and r["rom_state"]["oper_mode_task"] == 3
        ):
            w82_control = r["frame"]
    flag = next((r["frame"] for r in rows if r["rom_state"]["game_engine_subroutine"] in (4, 5)), None)
    summary = {
        "movie_sha256": sha256_file(movie_path),
        "rom_sha256": EXPECTED_ROM_SHA256,
        "origin_frame": int(match[1]),
        "comparison_frames": len(rows),
        "areas": [hex(a) for a in areas],
        "ug_enter_frame": ug_enter,
        "ug_return_frame": ug_return,
        "flag_frame": flag,
        "w82_control_frame": w82_control,
        "minimum_lives": min(r["lives"] for r in rows),
        "furthest_x": max(r["player"]["x"] for r in rows),
        "successful_normal_route": w82_control is not None and min(r["lives"] for r in rows) == 3,
        "exit_code": result.returncode,
        "summary": summaries[-1] if summaries else None,
    }
    (output / "summary.json").write_text(json.dumps(summary, indent=2) + "\n", encoding="utf-8", newline="\n")
    print(json.dumps(summary, indent=2))
    return summary


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--movie", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument(
        "--rom",
        type=Path,
        default=Path("D:/workspace/eve-demos/super-mario/roms/Super Mario Bros. (World).nes"),
    )
    args = parser.parse_args()
    run(args.movie, args.output.resolve(), args.rom.resolve())
