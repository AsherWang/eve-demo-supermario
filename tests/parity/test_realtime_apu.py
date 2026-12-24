"""End-to-end verification for the real-time C++ 2A03 APU synthesizer."""
from __future__ import annotations

import json
import shutil
import subprocess
import sys
import unittest
from pathlib import Path

PROJECT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(PROJECT / "tools"))
sys.path.insert(0, str(PROJECT / "tools/parity"))

from model_apu_writes import SmbApuModel  # noqa: E402
from render_smb_rom_music import load_prg  # noqa: E402
from tool_paths import tool_path  # noqa: E402
from window_guard import run_guarded  # noqa: E402


def find_mixer_test_exe() -> Path:
    candidates = [
        PROJECT / "build/native-audio/Release/audio_mixer_test.exe",
        PROJECT / "build/native-audio/Debug/audio_mixer_test.exe",
    ]
    for path in candidates:
        if path.is_file():
            return path
    raise FileNotFoundError(
        "audio_mixer_test.exe not found; run tools/build_native_audio.ps1 first"
    )


def dump_cpp_writes(exe: Path, scenario: str) -> list[tuple[int, int, int]]:
    proc = subprocess.run(
        [str(exe), "--dump-apu-writes", scenario],
        capture_output=True,
        text=True,
        check=True,
        timeout=30,
    )
    writes: list[tuple[int, int, int]] = []
    for line in proc.stdout.splitlines():
        line = line.strip()
        if not line:
            continue
        f_str, a_str, v_str = line.split(",")
        writes.append((int(f_str), int(a_str), int(v_str)))
    return writes


def run_python_model_scenario(prg: bytes, scenario: str) -> list[tuple[int, int, int]]:
    model = SmbApuModel(prg, bytes(0x800))
    writes: list[tuple[int, int, int]] = []

    def step_range(count: int, hook) -> None:
        for f in range(count):
            hook(f)
            for addr, val in model.step(1):
                writes.append((f, addr, val))

    if scenario == "overworld":
        model.s(0xFB, 0x01)
        step_range(300, lambda _f: None)
    elif scenario == "channel_stealing":
        model.s(0xFB, 0x01)

        def hook(f: int) -> None:
            if f == 20:
                model.s(0xFF, 0x80)  # small jump
            if f == 50:
                model.s(0xFE, 0x01)  # coin
            if f == 80:
                model.s(0xFD, 0x01)  # break
            if f == 105:
                model.s(0xFE, 0x20)  # powerup grab

        step_range(140, hook)
    elif scenario == "all_tracks":

        def hook(f: int) -> None:
            if f == 0:
                model.s(0xFB, 0x04)  # underground
            if f == 40:
                model.s(0xFB, 0x02)  # water
            if f == 80:
                model.s(0xFB, 0x08)  # castle
            if f == 120:
                model.s(0xFB, 0x40)  # star
            if f == 160:
                model.s(0xFC, 0x40)  # hurry
            if f == 280:
                model.s(0xFC, 0x01)  # death
            if f == 320:
                model.s(0xFC, 0x20)  # course_clear
            if f == 360:
                model.s(0xFC, 0x08)  # castle_clear

        step_range(400, hook)
    else:
        raise ValueError(f"Unknown scenario: {scenario}")
    return writes


class RealtimeApuTests(unittest.TestCase):
    def test_cpp_sound_engine_matches_python_model(self) -> None:
        rom_path = PROJECT / "roms/Super Mario Bros. (World).nes"
        if not rom_path.is_file():
            self.skipTest("SMB ROM not present locally")
        prg, _ = load_prg(rom_path)
        exe = find_mixer_test_exe()
        for scenario in ("overworld", "channel_stealing", "all_tracks"):
            with self.subTest(scenario=scenario):
                cpp_writes = dump_cpp_writes(exe, scenario)
                py_writes = run_python_model_scenario(prg, scenario)
                self.assertGreater(len(cpp_writes), 100)
                self.assertEqual(
                    cpp_writes,
                    py_writes,
                    f"C++ SmbSoundEngine diverged from Python SmbApuModel on {scenario}",
                )

    def test_live_apu_audio_runtime_capture(self) -> None:
        proc = subprocess.run(
            [sys.executable, str(PROJECT / "tools/check_apu_audio.py"), "--all"],
            cwd=PROJECT,
            capture_output=True,
            text=True,
            timeout=180,
        )
        self.assertEqual(
            proc.returncode,
            0,
            f"check_apu_audio.py failed:\nSTDOUT:\n{proc.stdout}\nSTDERR:\n{proc.stderr}",
        )
        report = json.loads(proc.stdout)
        self.assertTrue(report["passed"])
        self.assertEqual(len(report["scenarios"]), 7)
        for item in report["scenarios"]:
            self.assertTrue(item["passed"], f"Scenario failed: {item}")
            self.assertIn("synth=apu-2a03", item["runtime_status"])

    def test_f10_live_toggle_and_parity_guard(self) -> None:
        eve = tool_path("eve")
        output = PROJECT / "local-parity/apu-f10-toggle-test"
        stage = output / "game"
        if output.exists():
            shutil.rmtree(output)
        stage.mkdir(parents=True, exist_ok=True)
        for directory in ("scripts", "assets", "native/bin"):
            shutil.copytree(PROJECT / directory, stage / directory, dirs_exist_ok=True)
        shutil.copy2(PROJECT / "main.nut", stage / "main.nut")

        config = (PROJECT / "config.nut").read_text(encoding="utf-8")
        config += '\nconfig.hotReload = false;\nconfig.audioBackend <- "apu";\nconfig.bootToTitle = false;\n'
        (stage / "config.nut").write_text(config, encoding="utf-8")

        main_source = (stage / "main.nut").read_text(encoding="utf-8")
        main_source += """
local toggleProbeDone = false;
local origUpdate = eve_update;
eve_update = function(dt) {
    origUpdate(dt);
    if (toggleProbeDone) {
        platform_event.pushData("quit", "");
        return;
    }
    if (!toggleProbeDone) {
        toggleProbeDone = true;
        local b0 = nativeAudio.backend();
        local s0 = nativeAudio.status();
        // Press F10 -> apu -> wav
        updateDisplayHotkeys({ f10 = true });
        local b1 = nativeAudio.backend();
        local s1 = nativeAudio.status();
        // Hold F10 -> edge-triggered, must remain wav
        updateDisplayHotkeys({ f10 = true });
        local b2 = nativeAudio.backend();
        // Release and press F10 again -> wav -> apu
        updateDisplayHotkeys({ f10 = false });
        updateDisplayHotkeys({ f10 = true });
        local b3 = nativeAudio.backend();
        local s3 = nativeAudio.status();
        updateDisplayHotkeys({ f10 = false });
        // Verify parityIsEnabled() blocks F10 toggle
        local origParity = parityIsEnabled;
        parityIsEnabled = function() { return true; };
        local blocked = updateDisplayHotkeys({ f10 = true });
        local b4 = nativeAudio.backend();
        parityIsEnabled = origParity;
        print("F10_PROBE b0=" + b0 + " b1=" + b1 + " b2=" + b2 + " b3=" + b3 + " b4=" + b4 + " blocked=" + blocked + "\\n");
        print("F10_S0 " + s0 + "\\n");
        print("F10_S1 " + s1 + "\\n");
        print("F10_S3 " + s3 + "\\n");
        platform_event.pushData("quit", "");
    }
};
"""
        (stage / "main.nut").write_text(main_source, encoding="utf-8")
        with (output / "stdout.log").open("w", encoding="utf-8") as stdout, (
            output / "stderr.log"
        ).open("w", encoding="utf-8") as stderr:
            result = run_guarded(
                [str(eve.resolve()), "run", "-l", str(output / "eve.log"), str(stage)],
                cwd=stage,
                stdout=stdout,
                stderr=stderr,
                timeout=60,
            )
        self.assertEqual(result.returncode, 0, f"F10 probe crashed; inspect {output}")
        log = (output / "stdout.log").read_text(encoding="utf-8")
        self.assertIn("F10_PROBE b0=apu b1=wav b2=wav b3=apu b4=apu blocked=false", log)
        self.assertIn("synth=apu-2a03", [l for l in log.splitlines() if l.startswith("F10_S0 ")][0])
        self.assertIn("synth=wav-mixer", [l for l in log.splitlines() if l.startswith("F10_S1 ")][0])
        self.assertIn("synth=apu-2a03", [l for l in log.splitlines() if l.startswith("F10_S3 ")][0])


if __name__ == "__main__":
    unittest.main()
