import hashlib
import json
import subprocess
import sys
import unittest
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools"))
from tool_paths import tool_path

EXPECTED_ROM_SHA256 = "f61548fdf1670cffefcc4f0b7bdcdd9eaba0c226e3b74f8666071496988248de"
EXPECTED_1P_OVERLAY_SHA256 = "40af3e007b0b9e88ff21738e029ef80a61b4805e02f8cd80e36cd133dafa21a0"


class TwoPlayerLuigiTest(unittest.TestCase):
    def test_luigi_assets_and_manifest(self):
        manifest_path = ROOT / "assets/luigi/manifest.json"
        self.assertTrue(manifest_path.exists(), "assets/luigi/manifest.json must exist")
        manifest = json.loads(manifest_path.read_text(encoding="utf-8"))
        self.assertEqual(manifest["schema"], "smb-luigi-assets-v1")
        self.assertEqual(manifest["rom_sha256"], EXPECTED_ROM_SHA256)
        self.assertEqual(manifest["luigi_palette_cpu_address"], "0x85dc")
        self.assertEqual(manifest["luigi_palette_nes"], [0x30, 0x27, 0x19])
        self.assertEqual(
            manifest["luigi_palette_rgb"],
            [[255, 254, 255], [234, 158, 34], [56, 135, 0]],
        )
        self.assertEqual(manifest["hud_luigi_cpu_address"], "0x87ed")
        self.assertEqual(manifest["hud_luigi_glyphs"], [0x15, 0x1E, 0x12, 0x10, 0x12])
        self.assertEqual(manifest["sprite_count"], 66)
        self.assertEqual(manifest["oam_cell_entries"], 66)

        for entry in manifest["files"]:
            asset_path = ROOT / entry["path"]
            self.assertTrue(asset_path.exists(), f"missing Luigi asset {entry['path']}")
            actual_sha = hashlib.sha256(asset_path.read_bytes()).hexdigest()
            self.assertEqual(actual_sha, entry["sha256"], f"checksum mismatch for {entry['path']}")

        # Verify authentic Luigi palette pixels (white/skin/green, zero Mario red).
        stand = Image.open(ROOT / "assets/luigi/stand-right.png").convert("RGBA")
        self.assertEqual(stand.size, (16, 32))
        colors = {px[:3] for px in stand.getdata() if px[3] > 0}
        self.assertEqual(colors, {(255, 254, 255), (234, 158, 34), (56, 135, 0)})
        self.assertNotIn((181, 49, 32), colors)

        # Verify all 66 * 8 = 528 8x8 OAM cells exist under assets/oam-cells/luigi*.
        oam_nut = ROOT / "scripts/generated/luigi_oam_cells.nut"
        self.assertTrue(oam_nut.exists(), "scripts/generated/luigi_oam_cells.nut must exist")
        cell_files = list((ROOT / "assets/oam-cells").glob("luigi*/*/*.png"))
        self.assertEqual(len(cell_files), 66 * 8)

    def test_title_cursor_assets_preserve_1p_overlay(self):
        overlay_path = ROOT / "assets/title/overlay.png"
        base_path = ROOT / "assets/title/overlay-base.png"
        cursor_path = ROOT / "assets/title/cursor.png"
        self.assertTrue(overlay_path.exists())
        self.assertTrue(base_path.exists())
        self.assertTrue(cursor_path.exists())

        actual_overlay_sha = hashlib.sha256(overlay_path.read_bytes()).hexdigest()
        self.assertEqual(
            actual_overlay_sha,
            EXPECTED_1P_OVERLAY_SHA256,
            "assets/title/overlay.png must remain byte-for-byte unchanged for 1P parity",
        )

        cursor = Image.open(cursor_path).convert("RGBA")
        self.assertEqual(cursor.size, (8, 8))
        self.assertGreater(sum(1 for px in cursor.getdata() if px[3] > 0), 0)

        base = Image.open(base_path).convert("RGBA")
        self.assertEqual(base.size, (256, 240))
        # Cursor slot (72..80, 144..152) must be empty on overlay-base.png.
        slot_alpha = sum(px[3] for px in base.crop((72, 144, 80, 152)).getdata())
        self.assertEqual(slot_alpha, 0)

    def test_two_player_headless_regression(self):
        result = subprocess.run(
            [str(tool_path("eve")), "run", "--no-window", "-r", "tools/regression/two_player.nut"],
            cwd=ROOT,
            capture_output=True,
            text=True,
            timeout=90,
        )
        output = result.stdout + "\n" + result.stderr
        self.assertEqual(result.returncode, 0, f"two_player.nut failed:\n{output}")
        for marker in (
            "TWO_PLAYER_PASS title-select-and-start",
            "TWO_PLAYER_PASS course-clear-keeps-player",
            "TWO_PLAYER_PASS checkpoint-alternation-and-sprites",
            "TWO_PLAYER_PASS multi-stage-runtimes",
            "TWO_PLAYER_PASS game-over-handoff-and-title-return",
            "TWO_PLAYER_PASS castle-rescue-and-second-quest",
            "TWO_PLAYER_PASS luigi-oam-completeness",
            "TWO_PLAYER_REGRESSION_OK",
        ):
            self.assertIn(marker, output)


if __name__ == "__main__":
    unittest.main()
