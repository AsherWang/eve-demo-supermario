"""Headless CI-safe verification for the real-time C++ 2A03 APU synthesizer (stdlib-only)."""
from __future__ import annotations

import hashlib
import json
import subprocess
import sys
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools"))
from tool_paths import tool_path  # noqa: E402

EXPECTED_ROM_SHA256 = "f61548fdf1670cffefcc4f0b7bdcdd9eaba0c226e3b74f8666071496988248de"


class RealtimeApuHeadlessTest(unittest.TestCase):
    def test_apu_tables_manifest_and_header_integrity(self) -> None:
        manifest_path = ROOT / "assets/audio/apu-tables-manifest.json"
        self.assertTrue(manifest_path.is_file(), "assets/audio/apu-tables-manifest.json must exist")
        manifest = json.loads(manifest_path.read_text(encoding="utf-8"))

        self.assertEqual(manifest["schema"], "smb-apu-tables-v1")
        self.assertEqual(manifest["generator"], "tools/extract_apu_tables.py")
        self.assertEqual(manifest["rom_sha256"], EXPECTED_ROM_SHA256)
        self.assertEqual(manifest["header_path"], "native/audio/SmbAudioTables.h")
        self.assertEqual(manifest["total_table_bytes"], 1773)

        header_path = ROOT / manifest["header_path"]
        self.assertTrue(header_path.is_file(), f"{manifest['header_path']} must exist")
        header_bytes = header_path.read_bytes()
        actual_sha = hashlib.sha256(header_bytes).hexdigest()
        self.assertEqual(
            actual_sha,
            manifest["header_sha256"],
            "native/audio/SmbAudioTables.h SHA-256 mismatch against apu-tables-manifest.json",
        )
        self.assertNotIn(
            b"NES\x1a",
            header_bytes,
            "native/audio/SmbAudioTables.h must never contain an iNES ROM header",
        )

        tables = manifest["tables"]
        expected_tables = (
            "kHeaderData",
            "kMusicData",
            "kFreqTable",
            "kLengthTable",
            "kEnvelopeTable",
            "kBrickEnvelopes",
            "kFlameEnvelopes",
        )
        self.assertEqual(sum(tables[name]["bytes"] for name in expected_tables), manifest["total_table_bytes"])

    def test_realtime_apu_headless_regression(self) -> None:
        result = subprocess.run(
            [str(tool_path("eve")), "run", "--no-window", "-r", "tools/regression/realtime_apu.nut"],
            cwd=ROOT,
            capture_output=True,
            text=True,
            timeout=90,
        )
        output = result.stdout + "\n" + result.stderr
        self.assertEqual(result.returncode, 0, f"realtime_apu.nut failed:\n{output}")
        for marker in (
            "REALTIME_APU_PASS default-apu-status",
            "REALTIME_APU_PASS backend-switch-and-validation",
            "REALTIME_APU_PASS headless-transport-controls",
            "REALTIME_APU_PASS f10-edge-toggle-and-parity-lock",
            "REALTIME_APU_REGRESSION_OK",
        ):
            self.assertIn(marker, output)


if __name__ == "__main__":
    unittest.main()
