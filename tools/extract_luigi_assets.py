#!/usr/bin/env python3
"""Extract authentic NES Luigi sprites and 8x8 OAM cells from the verified SMB ROM."""
from __future__ import annotations

import argparse
import hashlib
import json
from pathlib import Path

from PIL import Image

from extract_smb_assets import (
    BIG_MARIO_NAMES,
    NES_RGB,
    SMALL_MARIO_NAMES,
    compose_sprite,
    find_once,
)

ROOT = Path(__file__).resolve().parents[1]
EXPECTED_ROM_SHA256 = "f61548fdf1670cffefcc4f0b7bdcdd9eaba0c226e3b74f8666071496988248de"
EXPECTED_LUIGI_PALETTE = [0x30, 0x27, 0x19]
EXPECTED_LUIGI_RGB = [(255, 254, 255), (234, 158, 34), (56, 135, 0)]

# Exact runtime poses matching assets/mario/ and assets/mario-big/.
SMALL_RUNTIME_POSES = (
    "stand", "walk-1", "walk-2", "walk-3", "jump", "skid", "climb-1", "climb-2", "dead"
)
BIG_RUNTIME_POSES = (
    "stand", "walk-1", "walk-2", "walk-3", "jump", "skid", "climb-1", "climb-2", "crouch"
)

# Exact per-tile horizontal flips applied by SMB's PlayerGfxHandler.
PLAYER_FLIP_TILES = {
    ("big", "crouch"): {7},
    ("big", "stand"): {7},
    ("small", "dead"): {5, 7},
    ("small", "stand"): {7},
}


def sha256_file(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


def extract_luigi(rom_path: Path, output_root: Path) -> dict:
    raw = rom_path.read_bytes()
    rom_sha = hashlib.sha256(raw).hexdigest()
    if rom_sha != EXPECTED_ROM_SHA256:
        raise SystemExit(f"ROM SHA-256 mismatch: {rom_sha} != {EXPECTED_ROM_SHA256}")
    if raw[:4] != b"NES\x1a":
        raise SystemExit("Not an iNES ROM")
    prg = raw[16 : 16 + 32768]
    chr_data = raw[16 + 32768 : 16 + 32768 + 8192]

    # Locate PlayerColors at PRG $85d8 (Mario $16,$27,$18; Luigi $30,$27,$19; Fire $37,$27,$16).
    colors_offset = find_once(
        prg,
        bytes.fromhex("1627182230271922372716"),
        "PlayerColors (PRG $85d8)",
    )
    luigi_colors_cpu = 0x8000 + colors_offset + 4
    luigi_color_bytes = list(prg[colors_offset + 4 : colors_offset + 7])
    if luigi_color_bytes != EXPECTED_LUIGI_PALETTE:
        raise SystemExit(f"Unexpected Luigi palette bytes: {luigi_color_bytes}")
    luigi_rgb = [NES_RGB[c] for c in luigi_color_bytes]
    if luigi_rgb != EXPECTED_LUIGI_RGB:
        raise SystemExit(f"Unexpected Luigi RGB values: {luigi_rgb}")
    # Index 0 is transparent during sprite composition; $22 is backdrop.
    luigi_palette = [0x22] + luigi_color_bytes

    # Locate PlayerGraphicsTable.
    player_offset = find_once(
        prg,
        bytes.fromhex("000102030405060708090a0b0c0d0e0f"),
        "PlayerGraphicsTable",
    )
    player_data = prg[player_offset : player_offset + 208]
    big_frames = [player_data[i : i + 8] for i in range(0, 96, 8)]
    small_frames = [player_data[i : i + 8] for i in range(96, 184, 8)]
    common_frames = [player_data[i : i + 8] for i in range(184, 208, 8)]
    big_map = dict(zip(BIG_MARIO_NAMES + ["stand"], big_frames + [common_frames[2]]))
    small_map = dict(zip(SMALL_MARIO_NAMES + ["stand"], small_frames + [common_frames[0]]))

    small_dir = output_root / "assets/luigi"
    big_dir = output_root / "assets/luigi-big"
    growth_dir = output_root / "assets/luigi-growth"
    water_dir = output_root / "assets/luigi-water"
    for directory in (small_dir, big_dir, growth_dir, water_dir):
        directory.mkdir(parents=True, exist_ok=True)

    sprite_paths: list[Path] = []
    manifest_files: list[dict] = []

    def save_sprite(image: Image.Image, target: Path) -> None:
        image.save(target)
        sprite_paths.append(target)
        manifest_files.append(
            {
                "path": target.relative_to(output_root).as_posix(),
                "sha256": sha256_file(target),
            }
        )

    # 1. Small Luigi (assets/luigi/)
    for pose in SMALL_RUNTIME_POSES:
        right = compose_sprite(
            chr_data,
            small_map[pose],
            luigi_palette,
            4,
            flip_x_indices=PLAYER_FLIP_TILES.get(("small", pose)),
        )
        left = right.transpose(Image.Transpose.FLIP_LEFT_RIGHT)
        save_sprite(right, small_dir / f"{pose}-right.png")
        save_sprite(left, small_dir / f"{pose}-left.png")

    # 2. Big Luigi (assets/luigi-big/)
    for pose in BIG_RUNTIME_POSES:
        right = compose_sprite(
            chr_data,
            big_map[pose],
            luigi_palette,
            4,
            flip_x_indices=PLAYER_FLIP_TILES.get(("big", pose)),
        )
        left = right.transpose(Image.Transpose.FLIP_LEFT_RIGHT)
        save_sprite(right, big_dir / f"{pose}-right.png")
        save_sprite(left, big_dir / f"{pose}-left.png")

    # 3. Growth transition frames (assets/luigi-growth/ matching assets/world43/grow-*)
    for index in range(3):
        frame = prg[player_offset + 184 + index * 8 : player_offset + 192 + index * 8]
        right = compose_sprite(
            chr_data,
            frame,
            luigi_palette,
            4,
            flip_x_indices={5, 7} if index == 2 else {7},
        )
        left = right.transpose(Image.Transpose.FLIP_LEFT_RIGHT)
        save_sprite(right, growth_dir / f"grow-{index}-right.png")
        save_sprite(left, growth_dir / f"grow-{index}-left.png")

    # 4. Underwater swim & swim-kick frames (assets/luigi-water/ matching assets/world22/)
    for size, base in (("big", 0), ("small", 96)):
        for frame_idx in range(3):
            offset = player_offset + base + (5 + frame_idx) * 8
            swim_right = compose_sprite(chr_data, prg[offset : offset + 8], luigi_palette, 4)
            save_sprite(swim_right, water_dir / f"luigi-{size}-swim-{frame_idx}-right.png")
            save_sprite(
                swim_right.transpose(Image.Transpose.FLIP_LEFT_RIGHT),
                water_dir / f"luigi-{size}-swim-{frame_idx}-left.png",
            )
            kick_tiles = list(prg[offset : offset + 8])
            if size == "big":
                kick_tiles[6] = 0x31
            elif kick_tiles[6] != prg[player_offset + 0x9E]:
                kick_tiles[6] = 0x46
            kick_right = compose_sprite(chr_data, bytes(kick_tiles), luigi_palette, 4)
            save_sprite(kick_right, water_dir / f"luigi-{size}-swim-kick-{frame_idx}-right.png")
            save_sprite(
                kick_right.transpose(Image.Transpose.FLIP_LEFT_RIGHT),
                water_dir / f"luigi-{size}-swim-kick-{frame_idx}-left.png",
            )

    # 5. Split all 66 Luigi sprite canvases into native 8x8 OAM cells
    oam_entries = []
    for path in sorted(sprite_paths):
        sprite = Image.open(path).convert("RGBA")
        columns, rows = sprite.width // 8, sprite.height // 8
        cell_dir = output_root / "assets/oam-cells" / path.parent.name / path.stem
        cell_dir.mkdir(parents=True, exist_ok=True)
        cells = []
        for row in range(rows):
            for column in range(columns):
                cell_target = cell_dir / f"{row}-{column}.png"
                sprite.crop((column * 8, row * 8, column * 8 + 8, row * 8 + 8)).save(cell_target)
                cells.append(cell_target.relative_to(output_root).as_posix())
        oam_entries.append([path.relative_to(output_root).as_posix(), columns, rows, cells])

    oam_nut = output_root / "scripts/generated/luigi_oam_cells.nut"
    oam_nut.parent.mkdir(parents=True, exist_ok=True)
    oam_nut.write_text(
        "// Generated by tools/extract_luigi_assets.py from verified SMB ROM.\n"
        "LUIGI_OAM_CELLS <- " + json.dumps(oam_entries, indent=2) + ";\n",
        encoding="utf-8",
        newline="\n",
    )

    # 6. Provenance manifest
    hud_luigi_offset = find_once(
        prg,
        bytes([0x15, 0x1E, 0x12, 0x10, 0x12, 0x04, 0x03, 0x02, 0x00]),
        "LUIGI HUD text (PRG $87ed)",
    )
    manifest = {
        "schema": "smb-luigi-assets-v1",
        "rom_sha256": EXPECTED_ROM_SHA256,
        "player_colors_cpu_address": hex(0x8000 + colors_offset),
        "luigi_palette_cpu_address": hex(luigi_colors_cpu),
        "luigi_palette_nes": luigi_color_bytes,
        "luigi_palette_rgb": [list(c) for c in luigi_rgb],
        "fire_palette_shared": "assets.marioFire (PRG $85e0)",
        "star_palettes_shared": "assets.marioPalettes[1..3]",
        "hud_luigi_cpu_address": hex(0x8000 + hud_luigi_offset),
        "hud_luigi_glyphs": [0x15, 0x1E, 0x12, 0x10, 0x12],
        "player_graphics_cpu_address": hex(0x8000 + player_offset),
        "oam_registry": "scripts/generated/luigi_oam_cells.nut",
        "sprite_count": len(sprite_paths),
        "oam_cell_entries": len(oam_entries),
        "files": manifest_files,
    }
    manifest_path = small_dir / "manifest.json"
    manifest_path.write_text(json.dumps(manifest, indent=2) + "\n", encoding="utf-8", newline="\n")
    return manifest


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument(
        "--rom",
        type=Path,
        default=ROOT / "roms/Super Mario Bros. (World).nes",
        help="Path to verified Super Mario Bros. (World).nes iNES ROM",
    )
    parser.add_argument(
        "--output-root",
        type=Path,
        default=ROOT,
        help="Repository root where assets/ and scripts/generated/ are written",
    )
    args = parser.parse_args()
    manifest = extract_luigi(args.rom, args.output_root)
    print(
        json.dumps(
            {
                "sprite_count": manifest["sprite_count"],
                "oam_cell_entries": manifest["oam_cell_entries"],
                "luigi_palette_cpu_address": manifest["luigi_palette_cpu_address"],
                "hud_luigi_cpu_address": manifest["hud_luigi_cpu_address"],
            }
        )
    )


if __name__ == "__main__":
    main()
