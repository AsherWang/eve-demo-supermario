"""Offline ROM parser capture of all 4 World 6-2 bonus areas (ug1, ug2, water, sky)."""
from __future__ import annotations

import argparse
import json
import subprocess
import sys
from pathlib import Path

from common import sha256_file, tool_path
from run_reference import EXPECTED_ROM_SHA256
from world62_reference import build_world62_map_origin_lua

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from extract_world21_branches import stream

ROOT = Path(__file__).resolve().parents[2]
DEFAULT_ROM = Path("D:/workspace/eve-demos/super-mario/roms/Super Mario Bros. (World).nes")

# (name, area_pointer, entry_page, expected_width, cloud_override, frames)
BONUS_SPECS = [
    ("ug1", 0xC2, 8, 16, False, 400),
    ("ug2", 0x42, 6, 16, False, 400),
    ("water", 0x00, 0, 72, False, 1800),
    ("sky", 0xB4, 0, 80, True, 1800),
]


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument(
        "--rom",
        type=Path,
        default=ROOT / "roms/Super Mario Bros. (World).nes"
        if (ROOT / "roms/Super Mario Bros. (World).nes").exists()
        else DEFAULT_ROM,
    )
    parser.add_argument(
        "--output", type=Path, default=ROOT / "local-parity/world62-bonus-maps"
    )
    args = parser.parse_args()
    if sha256_file(args.rom) != EXPECTED_ROM_SHA256:
        parser.error("unverified ROM")
    prg = args.rom.read_bytes()[16:32784]
    signature = bytes.fromhex("ad260729018505ac40038400ad2107")
    if prg.count(signature) != 1:
        raise ValueError("parser callback signature is not unique")
    callback = prg.index(signature) + 0x8000

    all_columns = {}
    records = []
    for name, pointer, entry_page, expected_width, cloud, frames in BONUS_SPECS:
        out = args.output.resolve() / name
        out.mkdir(parents=True, exist_ok=True)
        area_base = stream(prg, pointer, False)[0] + 2
        origin = build_world62_map_origin_lua(pointer, entry_page, cloud)
        lua = origin + f"""
local seen = {{}}
local dumped_pal = false
local file = assert(io.open({json.dumps(str(out / 'columns.jsonl').replace(chr(92), '/'))}, "wb"))
local function active(ram)
  return emu.read(0x075f, ram) == 5 and emu.read(0x075c, ram) == 1
     and emu.read(0x00e7, ram) == {area_base & 255}
     and emu.read(0x00e8, ram) == {area_base >> 8}
end
emu.addMemoryCallback(function()
  local ram = emu.memType.nesInternalRam
  if not active(ram) then return end
  local x = emu.read(0x0725, ram) * 16 + emu.read(0x0726, ram)
  if seen[x] then return end
  seen[x] = true
  local tiles, blocks = {{}}, {{}}
  local col = emu.read(0x06a0, ram)
  local base = (col & 0xf0) == 0 and 0x0500 or 0x05d0
  for row = 0, 12 do
    tiles[#tiles + 1] = tostring(emu.read(0x06a1 + row, ram))
    blocks[#blocks + 1] = tostring(emu.read(base + (col & 15) + row * 16, ram))
  end
  file:write('{{"x":' .. x .. ',"tiles":[' .. table.concat(tiles, ",") .. '],"blocks":[' .. table.concat(blocks, ",") .. ']}}\\n')
  file:flush()
end, emu.callbackType.exec, {callback}, {callback}, emu.cpuType.nes)
emu.addEventCallback(function()
  local ram = emu.memType.nesInternalRam
  if active(ram) and emu.read(0x0772, ram) == 3 and emu.read(0x000e, ram) == 8 then
    if not dumped_pal then
      dumped_pal = true
      local pal = {{}}
      for i = 0, 31 do pal[#pal + 1] = string.format("%02x", emu.read(0x3f00 + i, emu.memType.nesPpuDebug)) end
      emu.log("BONUS_PAL {name} " .. table.concat(pal, " "))
    end
    emu.write(0x00ce, 0x00, ram); emu.write(0x00b5, 1, ram)
    emu.write(0x009f, 0, ram); emu.write(0x0433, 0, ram); emu.write(0x001d, 2, ram)
    emu.write(0x0716, 1, ram); emu.write(0x079e, 255, ram) -- offline geometry only
  end
end, emu.eventType.endFrame)
"""
        script = out / "capture.lua"
        script.write_text(lua, encoding="utf-8")
        result = subprocess.run(
            [
                str(tool_path("mesen")),
                str(args.rom.resolve()),
                "--frames",
                str(frames),
                "--home",
                str(out / "home"),
                "--input",
                "0:start@40-46",
                "--input",
                f"0:right,b@80-{frames - 1}",
                "--lua",
                str(script),
                "--lua-allow-io",
                "--timeout",
                "120",
            ],
            capture_output=True,
            text=True,
            encoding="utf-8",
        )
        (out / "stdout.log").write_text(result.stdout, encoding="utf-8")
        (out / "stderr.log").write_text(result.stderr, encoding="utf-8")
        if result.returncode:
            raise RuntimeError(result.stdout + result.stderr)
        columns = {
            d["x"]: d
            for d in map(json.loads, (out / "columns.jsonl").read_text().splitlines())
        }
        xs = sorted(columns.keys())
        start_x = entry_page * 16
        # Keep contiguous columns from start_x
        width = 0
        while (start_x + width) in columns:
            width += 1
        print(f"{name}: start_x={start_x}, captured {width} contiguous cols (min={min(xs) if xs else None}, max={max(xs) if xs else None})")
        if width < expected_width:
            raise ValueError(f"{name}: captured only {width}/{expected_width} columns")
        all_columns[name] = [columns[x] for x in range(start_x, start_x + width)]
        records.append(
            dict(
                name=name,
                area_pointer=pointer,
                area_data_address=hex(area_base),
                width=width,
                height=13,
                entrance_page=entry_page,
                observed_columns=len(columns),
                cloud_override=int(cloud),
                columns_sha256=sha256_file(out / "columns.jsonl"),
                stdout_sha256=sha256_file(out / "stdout.log"),
                script_sha256=sha256_file(script),
            )
        )

    lines = ["// Offline ROM parser output; generated by world62_capture_bonus_maps.py."]
    for name, cols in all_columns.items():
        for key, suffix in [("tiles", "METATILES"), ("blocks", "BLOCKS")]:
            lines.append(
                "ROM_WORLD_6_2_"
                + name.upper()
                + "_"
                + suffix
                + " <- [\n"
                + ",\n".join("[" + ",".join(map(str, col[key])) + "]" for col in cols)
                + "\n];"
            )
    target = ROOT / "scripts/generated/world62_branch_maps.nut"
    target.write_text("\n".join(lines) + "\n", encoding="utf-8", newline="\n")
    manifest = dict(
        rom_sha256=EXPECTED_ROM_SHA256,
        parser_cpu_address=hex(callback),
        captures=records,
        fixture_player_above_terrain=True,
        fixture_collision_disabled=True,
        fixture_enemy_contact_immunity=True,
        output_sha256=sha256_file(target),
    )
    (ROOT / "assets/world62/branch-maps-manifest.json").write_text(
        json.dumps(manifest, indent=2) + "\n", encoding="utf-8", newline="\n"
    )
    print(f"wrote {target}")


if __name__ == "__main__":
    main()
