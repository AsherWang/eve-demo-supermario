"""Extract World 8-4 sprites (Princess Peach, period glyph, castle-palette enemies) and victory.wav offline."""
from __future__ import annotations

import argparse
import hashlib
import json
import shutil
import subprocess
import sys
import wave
from pathlib import Path
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools"))
from extract_smb_assets import compose_sprite, find_once, tile_image  # noqa: E402
from tool_paths import tool_path  # noqa: E402

EXPECTED_ROM_SHA256 = "f61548fdf1670cffefcc4f0b7bdcdd9eaba0c226e3b74f8666071496988248de"
CASTLE_PALETTE_SIGNATURE = bytes.fromhex(
    "3f00200f3010000f3010000f3016000f2717000f1627180f1c36170f1630270f00301000"
)
BOWSER_PALETTE_SIGNATURE = bytes.fromhex("3f14040f1a302700")
ENEMY_GFX_SIGNATURE = bytes.fromhex("fcfcaaabacadfcfcaeafb0b1")


def compose_peach(chr_data: bytes, palette: list[int]) -> Image.Image:
    """Compose Princess Peach (OAM tiles 7a, 7b, da, db, d8, d8-Hflip, SPR2)."""
    image = Image.new("RGBA", (16, 24), (0, 0, 0, 0))
    image.alpha_composite(tile_image(chr_data, 0x7A, palette, 0, True), (0, 0))
    image.alpha_composite(tile_image(chr_data, 0x7B, palette, 0, True), (8, 0))
    image.alpha_composite(tile_image(chr_data, 0xDA, palette, 0, True), (0, 8))
    image.alpha_composite(tile_image(chr_data, 0xDB, palette, 0, True), (8, 8))
    image.alpha_composite(tile_image(chr_data, 0xD8, palette, 0, True), (0, 16))
    image.alpha_composite(tile_image(chr_data, 0xD8, palette, 0, True, flip_x=True), (8, 16))
    return image


def compose_goomba(chr_data: bytes, tiles: bytes, palette: list[int], mirror_feet: bool) -> Image.Image:
    """Compose Goomba matching DrawEnemyObjRow (top symmetrical, feet flipped on frame 1)."""
    image = Image.new("RGBA", (16, 24), (0, 0, 0, 0))
    # EnemyGraphicsTable entry 14: [fc, fc, 70, 71, 72, 73]
    for row in range(3):
        left_id = tiles[row * 2]
        right_id = tiles[row * 2 + 1]
        if row == 1:
            if left_id != 0xFC:
                image.alpha_composite(tile_image(chr_data, left_id, palette, 0, True), (0, row * 8))
            if right_id != 0xFC:
                image.alpha_composite(tile_image(chr_data, right_id, palette, 0, True), (8, row * 8))
        elif row == 2:
            if not mirror_feet:
                image.alpha_composite(tile_image(chr_data, left_id, palette, 0, True), (0, row * 8))
                image.alpha_composite(tile_image(chr_data, right_id, palette, 0, True), (8, row * 8))
            else:
                image.alpha_composite(tile_image(chr_data, right_id, palette, 0, True, flip_x=True), (0, row * 8))
                image.alpha_composite(tile_image(chr_data, left_id, palette, 0, True, flip_x=True), (8, row * 8))
    return image


def compose_sym_sprite(chr_data: bytes, tiles: bytes, palette: list[int], mirror_rows: tuple[int, ...]) -> Image.Image:
    image = Image.new("RGBA", (16, 24), (0, 0, 0, 0))
    for row in range(3):
        left_id = tiles[row * 2]
        right_id = tiles[row * 2 + 1]
        if row in mirror_rows:
            if left_id != 0xFC:
                image.alpha_composite(tile_image(chr_data, left_id, palette, 0, True), (0, row * 8))
                image.alpha_composite(tile_image(chr_data, left_id, palette, 0, True, flip_x=True), (8, row * 8))
        else:
            if left_id != 0xFC:
                image.alpha_composite(tile_image(chr_data, left_id, palette, 0, True), (0, row * 8))
            if right_id != 0xFC:
                image.alpha_composite(tile_image(chr_data, right_id, palette, 0, True), (8, row * 8))
    return image


def extract_sprites(rom_path: Path, output: Path) -> None:
    raw = rom_path.read_bytes()
    if hashlib.sha256(raw).hexdigest() != EXPECTED_ROM_SHA256:
        raise ValueError("Unverified ROM")
    prg, chr_data = raw[16:32784], raw[32784:40976]
    pal_off = find_once(prg, CASTLE_PALETTE_SIGNATURE, "CastlePaletteData")
    palettes = [list(prg[pal_off + 3 + i * 4 : pal_off + 7 + i * 4]) for i in range(8)]
    bowser_off = find_once(prg, BOWSER_PALETTE_SIGNATURE, "BowserPaletteData")
    bowser_spr1 = list(prg[bowser_off + 3 : bowser_off + 7])
    gfx = find_once(prg, ENEMY_GFX_SIGNATURE, "EnemyGraphicsTable")

    def entry(idx: int) -> bytes:
        return prg[gfx + idx * 6 : gfx + (idx + 1) * 6]

    output.mkdir(parents=True, exist_ok=True)
    saved: list[Path] = []

    def save(name: str, img: Image.Image) -> None:
        p = output / name
        img.save(p)
        saved.append(p)

    # 1. Princess Peach (SPR2)
    save("peach.png", compose_peach(chr_data, palettes[6]))

    # 2. Period glyph '.' (CHR tile 0xAF, BG0) & Castle BG1 grey used block (metatile 0xC4 tiles)
    tile_image(chr_data, 0xAF, palettes[0], 1, True).save(output / "glyph-period.png")
    used_grey = Image.new("RGBA", (16, 16), (0, 0, 0, 0))
    for i, tid in enumerate([0x57, 0x59, 0x58, 0x5A]):
        used_grey.alpha_composite(tile_image(chr_data, tid, palettes[1], 1, True), ((i // 2) * 8, (i % 2) * 8))
    save("used-block-grey.png", used_grey)

    def flip_lower16(img: Image.Image) -> Image.Image:
        out = img.copy()
        strip = out.crop((0, 8, 16, 24)).transpose(Image.Transpose.FLIP_TOP_BOTTOM)
        out.paste(strip, (0, 8))
        return out

    # 3. Castle Goomba (SPR3 = palettes[7])
    goomba_tiles = entry(14)  # goomba
    g0 = compose_goomba(chr_data, goomba_tiles, palettes[7], False)
    g1 = compose_goomba(chr_data, goomba_tiles, palettes[7], True)
    save("goomba-0.png", g0)
    save("goomba-1.png", g1)
    save("goomba-flipped.png", flip_lower16(g0))
    g_def = compose_sym_sprite(chr_data, entry(23), palettes[7], (2,))
    # SMB1 DrawEnemyObject sets OAM V-flip ($80) on tile $ef for squashed Goomba ($04).
    bottom_strip = g_def.crop((0, 16, 16, 24)).transpose(Image.Transpose.FLIP_TOP_BOTTOM)
    g_def.paste(bottom_strip, (0, 16))
    save("goomba-defeated.png", g_def)

    # 4. Castle Buzzy Beetle (SPR3 = palettes[7])
    for phase in range(2):
        img = compose_sprite(chr_data, entry(phase), palettes[7], 3)
        save(f"beetle-right-{phase}.png", img)
        save(f"beetle-left-{phase}.png", img.transpose(Image.Transpose.FLIP_LEFT_RIGHT))
    beetle_shell = compose_sym_sprite(chr_data, entry(19), palettes[7], (1, 2))
    save("beetle-shell.png", beetle_shell)
    save("beetle-flipped.png", flip_lower16(beetle_shell))

    # 5. Castle Green Koopa & Paratroopa (SPR1 = palettes[5])
    for phase in range(2):
        koopa = compose_sprite(chr_data, entry(2 + phase), palettes[5], 3)
        save(f"koopa-right-{phase}.png", koopa)
        save(f"koopa-left-{phase}.png", koopa.transpose(Image.Transpose.FLIP_LEFT_RIGHT))
        para = compose_sprite(chr_data, entry(4 + phase), palettes[5], 3)
        save(f"paratroopa-right-{phase}.png", para)
        save(f"paratroopa-left-{phase}.png", para.transpose(Image.Transpose.FLIP_LEFT_RIGHT))
    shell0 = compose_sym_sprite(chr_data, entry(17), palettes[5], (1, 2))
    shell1 = compose_sym_sprite(chr_data, entry(18), palettes[5], (1, 2))
    save("shell-0.png", shell0)
    save("shell-1.png", shell1)
    save("shell-flipped.png", flip_lower16(shell0))

    # 6. Castle Flying Cheep-Cheep (SPR2 = palettes[6])
    for phase in range(2):
        cheep = compose_sprite(chr_data, entry(12 + phase), palettes[6], 3)
        save(f"cheep-right-{phase}.png", cheep)
        save(f"cheep-left-{phase}.png", cheep.transpose(Image.Transpose.FLIP_LEFT_RIGHT))
        if phase == 0:
            save("cheep-dead-right.png", flip_lower16(cheep))
            save("cheep-dead-left.png", flip_lower16(cheep.transpose(Image.Transpose.FLIP_LEFT_RIGHT)))

    # 7. Castle Hammer Bro (pre-Bowser SPR1 = palettes[5], post-Bowser SPR1 = bowser_spr1)
    for tag, pal in [("", palettes[5]), ("-bowser", bowser_spr1)]:
        for frame in range(4):
            img = compose_sprite(chr_data, entry(28 + frame), pal, 3)
            save(f"bro-right-{frame}{tag}.png", img)
            save(f"bro-left-{frame}{tag}.png", img.transpose(Image.Transpose.FLIP_LEFT_RIGHT))
            if frame == 0:
                save(f"bro-dead-right{tag}.png", img.transpose(Image.Transpose.FLIP_TOP_BOTTOM))
                save(f"bro-dead-left{tag}.png", img.transpose(Image.Transpose.FLIP_LEFT_RIGHT).transpose(Image.Transpose.FLIP_TOP_BOTTOM))

    # Build OAM 8x8 cell sheets for every saved sprite
    oam_entries = []
    cell_root = output / "oam-cells"
    cell_root.mkdir(parents=True, exist_ok=True)
    for path in saved:
        sprite = Image.open(path).convert("RGBA")
        cols, rows = sprite.width // 8, sprite.height // 8
        subdir = cell_root / path.stem
        subdir.mkdir(parents=True, exist_ok=True)
        cells = []
        for r in range(rows):
            for c in range(cols):
                target = subdir / f"{r}-{c}.png"
                sprite.crop((c * 8, r * 8, c * 8 + 8, r * 8 + 8)).save(target)
                cells.append(target.relative_to(ROOT).as_posix())
        oam_entries.append([path.relative_to(ROOT).as_posix(), cols, rows, cells])

    oam_nut = ROOT / "scripts/generated/world84_oam.nut"
    oam_nut.write_text(
        "// Generated by tools/parity/world84_extract_assets.py.\n"
        + "WORLD84_OAM_CELLS <- "
        + json.dumps(oam_entries, indent=2)
        + ";\n",
        encoding="utf-8",
        newline="\n",
    )
    print(f"Extracted {len(saved)} World 8-4 sprites + OAM cells -> {oam_nut}")


def capture_victory_wav(rom_path: Path, out_wav: Path, work: Path) -> None:
    """Capture original SoundEngine VictoryMusic ($FC=$04) twice via Mesen and verify identical PCM."""
    mesen = tool_path("mesen")
    work.mkdir(parents=True, exist_ok=True)
    boot_state = work / "boot.mss"
    boot_home = work / "home-boot"
    boot_home.mkdir(parents=True, exist_ok=True)
    r = subprocess.run([
        str(mesen), str(rom_path), "--home", str(boot_home),
        "--frames", "120", "--timeout", "120",
        "--input", "0:start@40-46",
        "--save-state", str(boot_state),
    ], capture_output=True, text=True, encoding="utf-8", timeout=150)
    if r.returncode or not boot_state.is_file():
        raise RuntimeError("boot state failed: " + r.stdout + r.stderr)

    freeze = """local frame = 0
emu.addEventCallback(function()
  frame = frame + 1
  if frame > 200 then
    emu.write(0x0787, 0xff, emu.memType.nesInternalRam)
  end
end, emu.eventType.endFrame)
"""
    silent_script = work / "silence.lua"
    silent_script.write_text("emu.write(0xfc, 0x80, emu.memType.nesInternalRam)\n" + freeze, encoding="utf-8")
    silent_state = work / "silent.mss"
    silent_home = work / "home-silent"
    silent_home.mkdir(parents=True, exist_ok=True)
    r = subprocess.run([
        str(mesen), str(rom_path), "--home", str(silent_home),
        "--load-state", str(boot_state), "--frames", "120", "--timeout", "120",
        "--lua", str(silent_script), "--lua-allow-io", "--save-state", str(silent_state),
    ], capture_output=True, text=True, encoding="utf-8", timeout=150)
    if r.returncode or not silent_state.is_file():
        raise RuntimeError("silent state failed: " + r.stdout + r.stderr)

    hashes = []
    clips = []
    # VictoryMusic ($fc = $04): 1920 frames (~32s) captures the full two-part victory theme cleanly.
    for tag in ("a", "b"):
        script = work / f"victory-{tag}.lua"
        script.write_text("emu.write(0xfc, 0x04, emu.memType.nesInternalRam)\n" + freeze, encoding="utf-8")
        clip = work / f"victory-{tag}.wav"
        home = work / f"home-victory-{tag}"
        home.mkdir(parents=True, exist_ok=True)
        r = subprocess.run([
            str(mesen), str(rom_path), "--home", str(home),
            "--load-state", str(silent_state), "--frames", "1920", "--timeout", "120",
            "--lua", str(script), "--lua-allow-io", "--audio", str(clip),
        ], capture_output=True, text=True, encoding="utf-8", timeout=150)
        if r.returncode or not clip.is_file():
            raise RuntimeError(f"victory capture {tag} failed: " + r.stdout + r.stderr)
        hashes.append(hashlib.sha256(clip.read_bytes()).hexdigest())
        clips.append(clip)
    if hashes[0] != hashes[1]:
        raise RuntimeError("Non-deterministic victory.wav capture")
    out_wav.parent.mkdir(parents=True, exist_ok=True)
    shutil.copy2(clips[0], out_wav)
    with wave.open(str(out_wav), "rb") as wf:
        print(f"Captured {out_wav}: {wf.getnframes()} frames @ {wf.getframerate()}Hz sha256={hashes[0][:16]}")


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument(
        "--rom",
        type=Path,
        default=Path("D:/workspace/eve-demos/super-mario/roms/Super Mario Bros. (World).nes"),
    )
    parser.add_argument("--skip-audio", action="store_true")
    args = parser.parse_args()
    extract_sprites(args.rom, ROOT / "assets/world84")
    if not args.skip_audio:
        capture_victory_wav(args.rom, ROOT / "assets/audio/victory.wav", ROOT / "local-parity/world84-audio")


if __name__ == "__main__":
    main()
