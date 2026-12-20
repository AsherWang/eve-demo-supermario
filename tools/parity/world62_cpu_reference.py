"""Headless CPU/state/events/APU diagnostic for World 6-2 (no GPU lock needed)."""
from pathlib import Path
import argparse
import json
import re
import shutil
import subprocess
import sys

from common import load_movie, mesen_section_input_arguments, sha256_file, tool_path
from run_reference import EXPECTED_ROM_SHA256, build_capture_lua, run_command
from world62_reference import build_world62_origin_lua
from extract_reference_state import decode_line

ROOT = Path(__file__).resolve().parents[2]
DEFAULT_ROM = Path("D:/workspace/eve-demos/super-mario/roms/Super Mario Bros. (World).nes")


def run_mesen_cpu(movie_path: Path, output: Path, rom: Path) -> dict:
    movie = load_movie(movie_path)
    movie["capture_frames"] = []
    if (movie.get("world"), movie.get("level")) != (6, 2):
        raise ValueError("World 6-2 required")
    if sha256_file(rom) != EXPECTED_ROM_SHA256:
        raise ValueError("unverified ROM")
    output.mkdir(parents=True, exist_ok=True)
    (output / "frames").mkdir(exist_ok=True)
    origin = build_world62_origin_lua()
    script = output / "origin.lua"
    script.write_text(origin, encoding="utf-8", newline="\n")
    bootstrap = movie.get(
        "reference_bootstrap",
        dict(frames=800, inputs=[dict(start=40, end=46, buttons=["start"])]),
    )
    command = [
        str(tool_path("mesen")),
        str(rom),
        "--home",
        str(output / "home"),
        "--timeout",
        "120",
    ]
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
    script.write_text(
        origin + "\n" + build_capture_lua(output, movie, warmup),
        encoding="utf-8",
        newline="\n",
    )
    result, summaries = run_command(
        command
        + [
            "--frames",
            str(warmup + movie["frames"]),
            "--lua",
            str(script),
            "--lua-allow-io",
        ]
        + mesen_section_input_arguments(bootstrap["inputs"])
        + mesen_section_input_arguments(movie["inputs"], offset=warmup),
        output / "events.jsonl",
        output / "stderr.log",
    )
    raw_lines = (output / "ram-trace.jsonl").read_text().splitlines()
    rows = [decode_line(line) for line in raw_lines]
    (output / "state.jsonl").write_text(
        "".join(json.dumps(r) + "\n" for r in rows), encoding="utf-8", newline="\n"
    )
    areas = []
    for line in raw_lines:
        r = bytes.fromhex(json.loads(line)["ram_hex"])
        area = r[0xE7] + r[0xE8] * 256
        if not areas or areas[-1] != area:
            areas.append(area)
    transition = next((r["frame"] for r in rows if r["world"] == 6 and r["level"] == 3), None)
    flag = next(
        (r["frame"] for r in rows if r["rom_state"]["game_engine_subroutine"] in (4, 5)),
        None,
    )
    summary = dict(
        movie_sha256=sha256_file(movie_path),
        rom_sha256=EXPECTED_ROM_SHA256,
        origin_frame=int(match[1]),
        comparison_frames=len(rows),
        flag_frame=flag,
        transition_frame=transition,
        loaded_areas=[hex(a) for a in areas],
        minimum_lives=min(r["lives"] for r in rows),
        furthest_x=max(r["player"]["x"] for r in rows),
        successful_normal_route=transition is not None and min(r["lives"] for r in rows) == 3,
        exit_code=result.returncode,
    )
    (output / "summary.json").write_text(
        json.dumps(summary, indent=2) + "\n", encoding="utf-8", newline="\n"
    )
    return summary


def run_host_cpu(movie_path: Path, output: Path) -> Path:
    from common import expand_input_masks
    movie = load_movie(movie_path)
    masks = expand_input_masks(movie)
    output = output.resolve()
    output.mkdir(parents=True, exist_ok=True)
    runtime = output / "runtime"
    if runtime.exists():
        shutil.rmtree(runtime)
    runtime.mkdir(parents=True, exist_ok=True)
    shutil.copy2(ROOT / "main.nut", runtime / "main.nut")
    shutil.copytree(ROOT / "scripts", runtime / "scripts")
    state_file = output / "state.jsonl"
    events_file = output / "events.jsonl"
    out_posix = str(output).replace(chr(92), "/")
    code = f"""eve_init <- function() {{}};eve_update <- function(dt) {{}};eve_render <- function() {{}};eve_quit <- function() {{}};
dofile("main.nut");loadTexture=function(path){{return path;}};loadAssets();
PARITY_MOVIE_ENABLED <- true;
PARITY_START_WORLD <- 6;PARITY_START_LEVEL <- 2;
PARITY_FRAME_MASKS <- {json.dumps(masks)};
PARITY_CAPTURE_FRAMES <- [];
PARITY_OUTPUT_DIR <- {json.dumps(out_posix)};
local g=createGame();startLevel(g,6,2);initializeWorld62Parity(g);parityInitialize(g);
for(local f=0;f<{movie['frames']};f+=1) {{
    parityAdvanceOneFrame(g);
    print("PARITY_STATE " + parityStateJson(g, f) + "\\n");
    g.parity.originPending = false;
    g.parity.frame += 1;
    g.parity.awaitingCapture = false;
    g.soundEvents.clear();
}}
print("HOST_DONE frames=" + {movie['frames']} + " world=" + g.world + " level=" + g.level + " state=" + g.state + " x=" + g.player.x + "\\n");
"""
    script = (output / "run_host.nut").resolve()
    script.write_text(code, encoding="utf-8", newline="\n")
    r = subprocess.run(
        [str(tool_path("eve")), "run", "--no-window", "-r", str(script)],
        cwd=runtime,
        capture_output=True,
        text=True,
        timeout=300,
    )
    (output / "host.log").write_text(r.stdout + "\n" + r.stderr, encoding="utf-8")
    if r.returncode:
        raise RuntimeError(f"Host headless run failed:\n{r.stdout}\n{r.stderr}")
    states = [l[13:] for l in r.stdout.splitlines() if l.startswith("PARITY_STATE ")]
    events = [l[13:] for l in r.stdout.splitlines() if l.startswith("PARITY_EVENT ")]
    state_file.write_text("\n".join(states) + "\n", encoding="utf-8", newline="\n")
    events_file.write_text("\n".join(events) + ("\n" if events else ""), encoding="utf-8", newline="\n")
    return state_file


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--movie", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--rom", type=Path, default=DEFAULT_ROM)
    parser.add_argument("--compare", action="store_true", help="Also run headless host and compare states")
    args = parser.parse_args()
    out = args.output.resolve()
    ref_dir = out / "ref"
    summary = run_mesen_cpu(args.movie.resolve(), ref_dir, args.rom.resolve())
    print("MESEN:", json.dumps(summary, indent=2))
    if args.compare:
        act_dir = out / "act"
        run_host_cpu(args.movie.resolve(), act_dir)
        rep_dir = out / "report"
        rep_dir.mkdir(parents=True, exist_ok=True)
        r = subprocess.run(
            [
                sys.executable,
                str(ROOT / "tools/parity/compare_states.py"),
                "--reference",
                str(ref_dir / "state.jsonl"),
                "--actual",
                str(act_dir / "state.jsonl"),
                "--output",
                str(rep_dir),
            ],
            capture_output=True,
            text=True,
        )
        print("STATE_COMPARE:", r.stdout.strip(), r.stderr.strip())
        state_rep = json.loads((rep_dir / "state-report.json").read_text())
        print(
            f"State mismatches: {state_rep.get('failed_frames')}/{state_rep.get('compared_frames')}"
        )
        if state_rep.get("failures"):
            print("First failure:", json.dumps(state_rep["failures"][0], indent=2))
        return 0 if r.returncode == 0 else 1
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
