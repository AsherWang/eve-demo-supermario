"""Extract verified World 6-2 streams, topology and night ground palettes offline."""
from pathlib import Path
import argparse
import hashlib
import json
import sys

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools"))
sys.path.insert(0, str(ROOT / "tools/parity"))
from extract_world21_branches import stream, links
from extract_smb_assets import METATILE_COUNTS, compose_metatile, find_once
from run_reference import EXPECTED_ROM_SHA256

DEFAULT_ROM = Path("D:/workspace/eve-demos/super-mario/roms/Super Mario Bros. (World).nes")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument(
        "--rom",
        type=Path,
        default=ROOT / "roms/Super Mario Bros. (World).nes"
        if (ROOT / "roms/Super Mario Bros. (World).nes").exists()
        else DEFAULT_ROM,
    )
    args = parser.parse_args()
    raw = args.rom.read_bytes()
    assert hashlib.sha256(raw).hexdigest() == EXPECTED_ROM_SHA256
    prg, chr_data = raw[16:32784], raw[32784:40976]
    ground = find_once(
        prg,
        bytes.fromhex("3f00200f291a0f0f36170f0f30210f0f27170f"),
        "ground palette",
    )
    # World 6-2 hdr=(0x54, 0x21) uses the standard ground palette with night black backdrop ($0f).
    palette = list(prg[ground + 3 : ground + 35])
    graphics = find_once(
        prg, bytes.fromhex("242424242727272724242435"), "MetatileGraphics"
    )
    out = ROOT / "assets/world62"
    out.mkdir(parents=True, exist_ok=True)
    cursor = graphics
    for group, count in enumerate(METATILE_COUNTS):
        for i in range(count):
            compose_metatile(
                chr_data,
                prg[cursor + i * 4 : cursor + i * 4 + 4],
                palette[group * 4 : group * 4 + 4],
            ).save(out / f"metatile-{group * 64 + i}.png")
        cursor += count * 4

    lines = ["// Verified World 6-2 ROM data; offline generated, not route acceptance."]
    records = []
    for name, pointer in [("MAIN", 0x23), ("UG1", 0xC2), ("WATER", 0x00), ("SKY", 0xB4), ("UG2", 0x42)]:
        record = dict(name=name.lower(), area_pointer=pointer, streams={})
        for label, enemy in [("AREA", False), ("ENEMIES", True)]:
            address, data = stream(prg, pointer, enemy)
            key = "" if name == "MAIN" else name + "_"
            lines.append(
                "ROM_WORLD_6_2_" + key + label + " <- [" + ",".join(map(str, data)) + "];"
            )
            record["streams"][label.lower()] = dict(
                address=hex(address),
                length=len(data),
                sha256=hashlib.sha256(data).hexdigest(),
            )
            if enemy:
                record["links"] = links(data, 6)
        records.append(record)

    (ROOT / "scripts/generated/world62_data.nut").write_text(
        "\n".join(lines) + "\n", encoding="utf8", newline="\n"
    )
    manifest = dict(
        rom_sha256=EXPECTED_ROM_SHA256,
        palette=palette,
        areas=records,
        strict_accepted=False,
    )
    (out / "manifest.json").write_text(
        json.dumps(manifest, indent=2) + "\n", encoding="utf8"
    )
    print(f"extracted {len(records)} areas and metatiles to {out}")


if __name__ == "__main__":
    main()
