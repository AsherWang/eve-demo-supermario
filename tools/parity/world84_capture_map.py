"""Capture the ROM's parsed World 8-4 main castle (0x65) and underwater (0x02) columns and ROM byte streams."""
from __future__ import annotations

import argparse
import json
import subprocess
from pathlib import Path

from common import sha256_file, tool_path
from run_reference import EXPECTED_ROM_SHA256

ROOT = Path(__file__).resolve().parents[2]


def selection_lua(area_ptr: int) -> str:
    """Select World 8-4 area through the ROM's normal area state variables."""
    return f"""
local selected = false
emu.addEventCallback(function()
  if not selected and emu.read(0x0770, emu.memType.nesInternalRam) == 1
     and emu.read(0x000e, emu.memType.nesInternalRam) == 8 then
    selected = true
    emu.write(0x075f, 7, emu.memType.nesInternalRam) -- World 8
    emu.write(0x075c, 3, emu.memType.nesInternalRam) -- LevelNumber: level 4
    emu.write(0x0760, 3, emu.memType.nesInternalRam) -- AreaNumber: World8Areas[3]
    emu.write(0x0750, {area_ptr}, emu.memType.nesInternalRam)
    emu.write(0x0752, 0, emu.memType.nesInternalRam)
    emu.write(0x075b, 0, emu.memType.nesInternalRam)
    emu.write(0x0757, 1, emu.memType.nesInternalRam)
    emu.write(0x0769, 1, emu.memType.nesInternalRam)
    emu.write(0x0772, 0, emu.memType.nesInternalRam)
  end
end, emu.eventType.endFrame)
"""


def capture_area(rom_path: Path, output: Path, area_ptr: int, area_data_addr: int, total_cols: int, frames: int, fly_y: int) -> dict[int, list[int]]:
    output.mkdir(parents=True, exist_ok=True)
    columns_path = str((output / "columns.jsonl").resolve()).replace("\\", "/")
    addr_lo = area_data_addr & 0xFF
    addr_hi = (area_data_addr >> 8) & 0xFF
    lua = selection_lua(area_ptr) + f"""
local columns = {{}}
local file = assert(io.open({json.dumps(columns_path)}, "wb"))
local function in_area(ram)
  return emu.read(0x075f, ram) == 7
     and emu.read(0x00e7, ram) == {addr_lo}
     and emu.read(0x00e8, ram) == {addr_hi}
end
emu.addMemoryCallback(function()
  local ram = emu.memType.nesInternalRam
  if not in_area(ram) then return end
  local x = emu.read(0x0725, ram) * 16 + emu.read(0x0726, ram)
  if columns[x] then return end
  columns[x] = true
  local values = {{}}
  for row = 0, 12 do
    values[#values + 1] = tostring(emu.read(0x06a1 + row, ram))
  end
  file:write('{{"x":' .. x .. ',"tiles":[' .. table.concat(values, ',') .. ']}}\\n')
  file:flush()
end, emu.callbackType.exec, 0x88ae, 0x88ae, emu.cpuType.nes)
emu.addEventCallback(function()
  local ram = emu.memType.nesInternalRam
  if in_area(ram)
     and emu.read(0x0770, ram) == 1 and emu.read(0x0772, ram) == 3
     and emu.read(0x000e, ram) == 8 then
    emu.write(0x00ce, {fly_y}, ram)
    emu.write(0x00b5, 1, ram)
    emu.write(0x009f, 0, ram)
    emu.write(0x0433, 0, ram)
    emu.write(0x001d, 2, ram)
    emu.write(0x079e, 255, ram) -- enemy-contact immunity for geometry only
    emu.write(0x0716, 1, ram)   -- disable collisions for geometry extraction only
    emu.write(0x0745, 0, ram)   -- bypass loops for geometry extraction only
    emu.write(0x0723, 0, ram)   -- let parser emit complete room past scroll lock
  end
end, emu.eventType.endFrame)
"""
    script = output / "capture-forward.lua"
    script.write_text(lua, encoding="utf-8", newline="\n")
    result = subprocess.run(
        [
            str(tool_path("mesen")),
            str(rom_path.resolve()),
            "--frames", str(frames),
            "--home", str(output / "forward-home"),
            "--input", "0:start@40-46",
            "--input", f"0:right,b@80-{frames - 1}",
            "--lua", str(script),
            "--lua-allow-io",
            "--timeout", "120",
        ],
        creationflags=getattr(subprocess, "CREATE_NO_WINDOW", 0),
        capture_output=True,
        text=True,
        encoding="utf-8",
        timeout=150,
    )
    (output / "stdout.log").write_text(result.stdout, encoding="utf-8", newline="\n")
    (output / "stderr.log").write_text(result.stderr, encoding="utf-8", newline="\n")
    if result.returncode:
        raise RuntimeError(result.stdout + result.stderr)

    columns = {
        row["x"]: row["tiles"]
        for row in map(json.loads, (output / "columns.jsonl").read_text(encoding="utf-8").splitlines())
    }
    missing = [x for x in range(total_cols) if x not in columns]
    if missing:
        raise RuntimeError(f"area {hex(area_ptr)}: ROM parser did not emit columns: {missing[:12]} (max={max(columns) if columns else None})")
    return columns


def extract_rom_streams(rom_path: Path) -> tuple[list[int], list[int], list[int], list[int]]:
    rom = rom_path.read_bytes()[16:]

    def rb(addr: int) -> int:
        return rom[addr - 0x8000]

    def read_area(start: int) -> list[int]:
        out: list[int] = []
        addr = start
        while True:
            val = rb(addr)
            out.append(val)
            addr += 1
            if val == 0xFD and len(out) >= 2 and (len(out) % 2 == 1):
                break
        return out

    def read_enemies(start: int) -> list[int]:
        out: list[int] = []
        addr = start
        while True:
            val = rb(addr)
            out.append(val)
            addr += 1
            if val == 0xFF:
                break
        return out

    return (
        read_area(0xA3FA),
        read_enemies(0x9E1F),
        read_area(0xAEC0),
        read_enemies(0xA19B),
    )


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument(
        "--rom",
        type=Path,
        default=Path("D:/workspace/eve-demos/super-mario/roms/Super Mario Bros. (World).nes"),
    )
    parser.add_argument(
        "--output",
        type=Path,
        default=ROOT / "local-parity/world84-map",
    )
    parser.add_argument("--columns", type=int, default=352)
    parser.add_argument("--water-columns", type=int, default=80)
    args = parser.parse_args()
    if sha256_file(args.rom) != EXPECTED_ROM_SHA256:
        parser.error("unverified ROM")

    area_bytes, enemy_bytes, water_area_bytes, water_enemy_bytes = extract_rom_streams(args.rom)

    output = args.output.resolve()
    main_cols = capture_area(args.rom, output / "main", 0x65, 0xA3FC, args.columns + 16, 4800, 0x20)
    water_cols = capture_area(args.rom, output / "water", 0x02, 0xAEC2, args.water_columns, 1800, 0x20)

    main_metas = sorted({m for x in range(args.columns + 16) for m in main_cols[x] if m != 0})
    water_metas = sorted({m for x in range(args.water_columns) for m in water_cols[x] if m != 0})
    missing_world44 = [m for m in main_metas if not (ROOT / f"assets/world44/metatile-{m}.png").exists()]
    missing_water22 = [m for m in water_metas if not (ROOT / f"assets/world22/metatile-{m}.png").exists()]
    print(f"main unique metatiles: {[hex(m) for m in main_metas]}")
    print(f"missing world44 metatile assets: {[hex(m) for m in missing_world44]}")
    print(f"water unique metatiles: {[hex(m) for m in water_metas]}")
    print(f"missing world22 metatile assets: {[hex(m) for m in missing_water22]}")

    destination = ROOT / "scripts/generated/world84_data.nut"
    destination.parent.mkdir(parents=True, exist_ok=True)
    destination.write_text(
        "// World 8-4 (CastleArea6, area_ptr=0x65, area=0xa3fa, enemies=0x9e1f; water ptr=0x02, area=0xaec0, enemies=0xa19b).\n"
        + f"ROM_WORLD_8_4_AREA <- [{','.join(map(str, area_bytes))}];\n"
        + f"ROM_WORLD_8_4_ENEMY <- [{','.join(map(str, enemy_bytes))}];\n"
        + f"ROM_WORLD_8_4_WATER_AREA <- [{','.join(map(str, water_area_bytes))}];\n"
        + f"ROM_WORLD_8_4_WATER_ENEMY <- [{','.join(map(str, water_enemy_bytes))}];\n"
        + "// ROM RenderAreaGraphics output for World 8-4 main castle; offline extraction evidence.\n"
        + "ROM_WORLD_8_4_METATILES <- [\n"
        + ",\n".join("[" + ",".join(map(str, main_cols[x])) + "]" for x in range(args.columns))
        + "\n];\n"
        + "// Following parser columns used by victory-scroll right-edge rendering.\n"
        + "ROM_WORLD_8_4_RIGHT_GUARD <- [\n"
        + ",\n".join("[" + ",".join(map(str, main_cols[x])) + "]" for x in range(args.columns, args.columns + 16))
        + "\n];\n"
        + "// ROM RenderAreaGraphics output for World 8-4 underwater sub-area (0x02); offline extraction evidence.\n"
        + "ROM_WORLD_8_4_WATER_METATILES <- [\n"
        + ",\n".join("[" + ",".join(map(str, water_cols[x])) + "]" for x in range(args.water_columns))
        + "\n];\n",
        encoding="utf-8",
        newline="\n",
    )
    print(f"captured main={len(main_cols)} water={len(water_cols)}; wrote {destination}")


if __name__ == "__main__":
    main()
