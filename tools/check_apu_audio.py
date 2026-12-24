"""Run the real game on the 2A03 APU synthesizer backend and verify submitted PCM."""
from __future__ import annotations

import argparse
import array
import json
import math
import shutil
import wave
from pathlib import Path

from tool_paths import tool_path
from parity.window_guard import run_guarded

PROJECT = Path(__file__).resolve().parents[1]


def analyze_wav(path: Path) -> dict:
    with wave.open(str(path), "rb") as stream:
        rate = stream.getframerate()
        ch = stream.getnchannels()
        width = stream.getsampwidth()
        nframes = stream.getnframes()
        if (rate, ch, width) != (48000, 2, 2):
            raise ValueError(f"Expected 48 kHz stereo PCM16: {path}")
        raw = stream.readframes(nframes)

    samples = array.array("h")
    samples.frombytes(raw)
    mono_count = len(samples) // 2
    if mono_count == 0:
        raise ValueError(f"Empty capture: {path}")

    left = samples[0::2]
    right = samples[1::2]
    stereo_identical = left == right
    mean = sum(left) / mono_count
    rms = math.sqrt(sum(s * s for s in left) / mono_count)
    peak = max(abs(s) for s in left)
    return {
        "frames": mono_count,
        "duration_seconds": round(mono_count / 48000.0, 3),
        "rms": round(rms, 2),
        "dc_mean": round(mean, 2),
        "peak": peak,
        "stereo_identical": stereo_identical,
    }


def run_scenario(
    project: Path,
    eve: Path,
    output_root: Path,
    scenario: str,
    seconds: int,
    extra_init_nut: str = "",
    extra_update_nut: str = "",
) -> dict:
    output = output_root / scenario
    stage = output / "game"
    if output.exists():
        shutil.rmtree(output)
    stage.mkdir(parents=True, exist_ok=True)

    for directory in ("scripts", "assets", "native/bin"):
        shutil.copytree(project / directory, stage / directory, dirs_exist_ok=True)
    shutil.copy2(project / "main.nut", stage / "main.nut")

    capture = output / "runtime-apu.wav"
    config = (project / "config.nut").read_text(encoding="utf-8")
    config += (
        "\nconfig.hotReload = false;\n"
        'config.audioBackend <- "apu";\n'
        "config.audioForceApuCapture <- true;\n"
        f"config.audioCaptureSeconds <- {seconds};\n"
        "config.audioCapturePath <- " + json.dumps(capture.as_posix()) + ";\n"
    )
    (stage / "config.nut").write_text(config, encoding="utf-8")

    main_source = (stage / "main.nut").read_text(encoding="utf-8")
    if extra_init_nut:
        main_source += f"""
local apuScenarioInit = eve_init;
eve_init = function() {{
    apuScenarioInit();
{extra_init_nut}
}};
"""
    main_source += f"""
local apuScenarioElapsed = 0.0;
local apuScenarioUpdate = eve_update;
eve_update = function(dt) {{
    apuScenarioElapsed += dt;
{extra_update_nut}
    apuScenarioUpdate(dt);
    if (nativeAudioCaptureTime < 0.0) platform_event.pushData("quit", "");
}};
"""
    (stage / "main.nut").write_text(main_source, encoding="utf-8")

    result = None
    for attempt in range(3):
        with (output / "stdout.log").open("w", encoding="utf-8") as stdout, (
            output / "stderr.log"
        ).open("w", encoding="utf-8") as stderr:
            result = run_guarded(
                [str(eve.resolve()), "run", "-l", str(output / "eve.log"), str(stage)],
                cwd=stage,
                stdout=stdout,
                stderr=stderr,
                timeout=seconds + 60,
            )
        if result.returncode == 0:
            break
        err_text = (output / "stderr.log").read_text(encoding="utf-8", errors="ignore")
        if "VK_INCOMPLETE" not in err_text or attempt == 2:
            break

    log = (output / "stdout.log").read_text(encoding="utf-8")
    statuses = [line for line in log.splitlines() if line.startswith("NATIVE_AUDIO_CAPTURE ")]
    if result is None or result.returncode != 0 or not statuses:
        raise RuntimeError(f"APU runtime capture failed for {scenario}; inspect {output}")

    status_line = statuses[-1]
    stats = analyze_wav(capture)
    healthy = all(
        token in status_line
        for token in ("synth=apu-2a03", "underruns=0 ", "clipped_samples=0 ", "error=0")
    )
    signal_ok = stats["rms"] > 500.0 and abs(stats["dc_mean"]) < 250.0 and stats["stereo_identical"]
    return {
        "scenario": scenario,
        "passed": healthy and signal_ok,
        "runtime_status": status_line,
        "signal": stats,
    }


def area_init_snippet(area: str, hurry: bool) -> str:
    return f"""    nativeAudio.stopAll();
    nativeAudio.beginCapture(config.audioCaptureSeconds);
    nativeAudioCaptureTime = 0.0;
    game.area = {json.dumps(area)};
    game.hurryActive = {"true" if hurry else "false"};
    game.state = "preview";
    game.soundEvents.clear();
    resumeMusic();"""


def build_scenarios(args: argparse.Namespace) -> list[tuple[str, int, str, str]]:
    if args.area:
        name = f"area_{args.area}" + ("_hurry" if args.hurry else "")
        return [(name, args.seconds, area_init_snippet(args.area, args.hurry), "")]

    channel_steal_update = """    if (apuScenarioElapsed >= 0.35 && !("stealJumpDone" in getroottable())) {
        stealJumpDone <- true;
        nativeAudio.playEffect("jump");
    }
    if (apuScenarioElapsed >= 0.75 && !("stealCoinDone" in getroottable())) {
        stealCoinDone <- true;
        nativeAudio.playEffect("coin");
    }
    if (apuScenarioElapsed >= 1.15 && !("stealBreakDone" in getroottable())) {
        stealBreakDone <- true;
        nativeAudio.playEffect("break");
    }"""

    pause_update = """    if (apuScenarioElapsed >= 0.5 && !("pauseDone" in getroottable())) {
        pauseDone <- true;
        nativeAudio.setMusicPaused(true);
    }
    if (apuScenarioElapsed >= 1.5 && !("unpauseDone" in getroottable())) {
        unpauseDone <- true;
        nativeAudio.setMusicPaused(false);
    }"""

    all_scenarios = [
        ("overworld", args.seconds, "", ""),
        ("channel_stealing", args.seconds, "", channel_steal_update),
        ("pause_unpause", max(args.seconds, 3), "", pause_update),
        ("area_underground", args.seconds, area_init_snippet("underground", False), ""),
        ("area_water", args.seconds, area_init_snippet("water", False), ""),
        ("area_castle", args.seconds, area_init_snippet("castle", False), ""),
        ("area_main_hurry", args.seconds, area_init_snippet("main", True), ""),
    ]
    if args.scenario:
        selected = [s for s in all_scenarios if s[0] == args.scenario]
        if not selected:
            raise SystemExit(f"Unknown scenario: {args.scenario}")
        return selected
    return all_scenarios


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--project", type=Path, default=PROJECT)
    parser.add_argument("--eve", type=Path, default=tool_path("eve"))
    parser.add_argument("--output", type=Path, default=PROJECT / "local-parity/apu-audio-runtime")
    parser.add_argument("--seconds", type=int, default=2)
    parser.add_argument("--scenario", type=str, help="Run a single named scenario")
    parser.add_argument("--area", choices=["main", "water", "underground", "castle"])
    parser.add_argument("--hurry", action="store_true")
    parser.add_argument("--all", action="store_true", help="Run all APU verification scenarios")
    args = parser.parse_args()
    if args.hurry and not args.area:
        parser.error("--hurry requires --area")

    output = args.output.resolve()
    output.mkdir(parents=True, exist_ok=True)
    results = []
    for name, sec, init_nut, update_nut in build_scenarios(args):
        results.append(
            run_scenario(
                args.project.resolve(),
                args.eve.resolve(),
                output,
                name,
                sec,
                init_nut,
                update_nut,
            )
        )

    passed = all(r["passed"] for r in results)
    report = {
        "schema": "smb-apu-2a03-verification-v1",
        "passed": passed,
        "scenarios": results,
    }
    (output / "report.json").write_text(json.dumps(report, indent=2) + "\n", encoding="utf-8")
    print(json.dumps(report, indent=2))
    return 0 if passed else 1


if __name__ == "__main__":
    raise SystemExit(main())
