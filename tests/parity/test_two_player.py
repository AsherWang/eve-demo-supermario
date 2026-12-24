import hashlib
import json
import struct
import subprocess
import sys
import unittest
import zlib
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools"))
from tool_paths import tool_path

EXPECTED_ROM_SHA256 = "f61548fdf1670cffefcc4f0b7bdcdd9eaba0c226e3b74f8666071496988248de"
EXPECTED_1P_OVERLAY_SHA256 = "40af3e007b0b9e88ff21738e029ef80a61b4805e02f8cd80e36cd133dafa21a0"


def _paeth(a: int, b: int, c: int) -> int:
    p = a + b - c
    pa = abs(p - a)
    pb = abs(p - b)
    pc = abs(p - c)
    if pa <= pb and pa <= pc:
        return a
    if pb <= pc:
        return b
    return c


def read_png_rgba(path: Path) -> tuple[int, int, list[tuple[int, int, int, int]]]:
    """Decode an 8-bit non-interlaced RGBA (or RGB) PNG using only Python stdlib."""
    data = path.read_bytes()
    if data[:8] != b"\x89PNG\r\n\x1a\n":
        raise ValueError(f"{path} is not a valid PNG file")

    pos = 8
    width = height = bit_depth = color_type = interlace = 0
    idat_chunks: list[bytes] = []
    while pos + 8 <= len(data):
        length, chunk_type = struct.unpack(">I4s", data[pos : pos + 8])
        pos += 8
        chunk_data = data[pos : pos + length]
        pos += length + 4  # skip CRC
        if chunk_type == b"IHDR":
            width, height, bit_depth, color_type, _comp, _filt, interlace = struct.unpack(
                ">IIBBBBB", chunk_data
            )
        elif chunk_type == b"IDAT":
            idat_chunks.append(chunk_data)
        elif chunk_type == b"IEND":
            break

    if bit_depth != 8 or color_type not in (2, 6) or interlace != 0:
        raise ValueError(
            f"{path}: unsupported PNG format (bit_depth={bit_depth}, color_type={color_type}, interlace={interlace})"
        )

    bpp = 4 if color_type == 6 else 3
    stride = width * bpp
    raw = zlib.decompress(b"".join(idat_chunks))
    expected_len = height * (1 + stride)
    if len(raw) != expected_len:
        raise ValueError(f"{path}: decompressed length {len(raw)} != expected {expected_len}")

    pixels: list[tuple[int, int, int, int]] = []
    prev_row = bytearray(stride)
    offset = 0
    for _y in range(height):
        filter_type = raw[offset]
        offset += 1
        row = bytearray(raw[offset : offset + stride])
        offset += stride
        if filter_type == 0:
            pass
        elif filter_type == 1:  # Sub
            for i in range(bpp, stride):
                row[i] = (row[i] + row[i - bpp]) & 0xFF
        elif filter_type == 2:  # Up
            for i in range(stride):
                row[i] = (row[i] + prev_row[i]) & 0xFF
        elif filter_type == 3:  # Average
            for i in range(stride):
                left = row[i - bpp] if i >= bpp else 0
                up = prev_row[i]
                row[i] = (row[i] + ((left + up) >> 1)) & 0xFF
        elif filter_type == 4:  # Paeth
            for i in range(stride):
                left = row[i - bpp] if i >= bpp else 0
                up = prev_row[i]
                up_left = prev_row[i - bpp] if i >= bpp else 0
                row[i] = (row[i] + _paeth(left, up, up_left)) & 0xFF
        else:
            raise ValueError(f"{path}: unsupported PNG filter type {filter_type}")

        if bpp == 4:
            for i in range(0, stride, 4):
                pixels.append((row[i], row[i + 1], row[i + 2], row[i + 3]))
        else:
            for i in range(0, stride, 3):
                pixels.append((row[i], row[i + 1], row[i + 2], 255))
        prev_row = row

    return width, height, pixels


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
        stand_w, stand_h, stand_pixels = read_png_rgba(ROOT / "assets/luigi/stand-right.png")
        self.assertEqual((stand_w, stand_h), (16, 32))
        colors = {px[:3] for px in stand_pixels if px[3] > 0}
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

        cursor_w, cursor_h, cursor_pixels = read_png_rgba(cursor_path)
        self.assertEqual((cursor_w, cursor_h), (8, 8))
        self.assertGreater(sum(1 for px in cursor_pixels if px[3] > 0), 0)

        base_w, base_h, base_pixels = read_png_rgba(base_path)
        self.assertEqual((base_w, base_h), (256, 240))
        # Cursor slot (72..80, 144..152) must be empty on overlay-base.png.
        slot_alpha = sum(
            base_pixels[y * base_w + x][3]
            for y in range(144, 152)
            for x in range(72, 80)
        )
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
