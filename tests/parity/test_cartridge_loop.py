import json
import subprocess
import sys
import unittest
import wave
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools"))
from tool_paths import tool_path


class CartridgeLoopTest(unittest.TestCase):
    def test_pause_audio_asset_and_manifest(self):
        wav_path = ROOT / "assets/audio/pause.wav"
        manifest_path = ROOT / "assets/audio/pause-audio-manifest.json"
        self.assertTrue(wav_path.exists(), "assets/audio/pause.wav must exist")
        self.assertTrue(manifest_path.exists(), "assets/audio/pause-audio-manifest.json must exist")
        with wave.open(str(wav_path), "rb") as wav:
            self.assertEqual((wav.getframerate(), wav.getnchannels(), wav.getsampwidth()), (48000, 2, 2))
            self.assertGreater(wav.getnframes(), 10000)
        manifest = json.loads(manifest_path.read_text(encoding="utf-8"))
        self.assertEqual(manifest["rom_sha256"], "f61548fdf1670cffefcc4f0b7bdcdd9eaba0c226e3b74f8666071496988248de")
        self.assertIn("pause", manifest["clips"])
        self.assertEqual(manifest["clips"]["pause"]["queue_address"], 0xFA)
        self.assertEqual(manifest["clips"]["pause"]["queue_value"], 1)

    def test_cartridge_outer_loop_headless_regression(self):
        result = subprocess.run(
            [str(tool_path("eve")), "run", "--no-window", "-r", "tools/regression/cartridge_loop.nut"],
            cwd=ROOT,
            capture_output=True,
            text=True,
            timeout=90,
        )
        output = result.stdout + "\n" + result.stderr
        self.assertEqual(result.returncode, 0, f"cartridge_loop.nut failed:\n{output}")
        for marker in (
            "CARTRIDGE_PASS boot-to-title",
            "CARTRIDGE_PASS attract-demo",
            "CARTRIDGE_PASS pause-debounce",
            "CARTRIDGE_PASS world-continue",
            "CARTRIDGE_PASS world84-second-quest",
            "CARTRIDGE_LOOP_REGRESSION_OK",
        ):
            self.assertIn(marker, output)


if __name__ == "__main__":
    unittest.main()
