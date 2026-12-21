"""Capture the ROM's parsed World 7-4 castle columns and ROM byte streams (offline extraction only)."""
from __future__ import annotations

import argparse
import json
import subprocess
from pathlib import Path

from common import sha256_file, tool_path
from run_reference import EXPECTED_ROM_SHA256

ROOT = Path(__file__).resolve().parents[2]


def selection_lua() -> str:
    """Select World 7-4 through the ROM's normal area state variables ($64 = CastleArea5)."""
    return """
local selected = false
emu.addEventCallback(function()
  if not selected and emu.read(0x0770, emu.memType.nesInternalRam) == 1
     and emu.read(0x000e, emu.memType.nesInternalRam) == 8 then
    selected = true
    emu.write(0x075f, 6, emu.memType.nesInternalRam) -- World 7
    emu.write(0x075c, 3, emu.memType.nesInternalRam) -- LevelNumber: level 4
    emu.write(0x0760, 4, emu.memType.nesInternalRam) -- AreaNumber: castle entry (World7Areas[4])
    emu.write(0x0750, 0x64, emu.memType.nesInternalRam) -- World7Areas[4] = CastleArea5
    emu.write(0x0752, 0, emu.memType.nesInternalRam)
    emu.write(0x075b, 0, emu.memType.nesInternalRam)
    emu.write(0x0757, 1, emu.memType.nesInternalRam)
    emu.write(0x0769, 1, emu.memType.nesInternalRam)
    emu.write(0x0772, 0, emu.memType.nesInternalRam)
  end
end, emu.eventType.endFrame)
"""


def capture_lua(output: Path) -> str:
    columns_path = str((output / "columns.jsonl").resolve()).replace("\\", "/")
    return selection_lua() + f"""
local columns = {{}}
local file = assert(io.open({json.dumps(columns_path)}, "wb"))
emu.addMemoryCallback(function()
  if emu.read(0x0750, emu.memType.nesInternalRam) ~= 0x64 then return end
  local x = emu.read(0x0725, emu.memType.nesInternalRam) * 16
            + emu.read(0x0726, emu.memType.nesInternalRam)
  if columns[x] then return end
  columns[x] = true
  local values = {{}}
  for row = 0, 12 do
    values[#values + 1] = tostring(emu.read(0x06a1 + row, emu.memType.nesInternalRam))
  end
  file:write('{{"x":' .. x .. ',"tiles":[' .. table.concat(values, ',') .. ']}}\\n')
  file:flush()
end, emu.callbackType.exec, 0x88ae, 0x88ae, emu.cpuType.nes)
"""


def extract_rom_streams(rom_path: Path) -> tuple[list[int], list[int]]:
    rom = rom_path.read_bytes()[16:]

    def rb(addr: int) -> int:
        return rom[addr - 0x8000]

    area_bytes: list[int] = []
    addr = 0xA36F
    while True:
        val = rb(addr)
        area_bytes.append(val)
        addr += 1
        if val == 0xFD and len(area_bytes) >= 2 and (len(area_bytes) % 2 == 1):
            break

    enemy_bytes: list[int] = []
    addr = 0x9E0A
    while True:
        val = rb(addr)
        enemy_bytes.append(val)
        addr += 1
        if val == 0xFF:
            break

    return area_bytes, enemy_bytes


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
        default=ROOT / "local-parity/world74-map",
    )
    parser.add_argument("--columns", type=int, default=224)
    args = parser.parse_args()
    if sha256_file(args.rom) != EXPECTED_ROM_SHA256:
        parser.error("unverified ROM")

    area_bytes, enemy_bytes = extract_rom_streams(args.rom)

    output = args.output.resolve()
    output.mkdir(parents=True, exist_ok=True)
    lua = capture_lua(output) + """
emu.addEventCallback(function()
  local ram = emu.memType.nesInternalRam
  if emu.read(0x075f, ram) == 6 and emu.read(0x0750, ram) == 0x64
     and emu.read(0x0770, ram) == 1 and emu.read(0x0772, ram) == 3
     and emu.read(0x000e, ram) == 8 then
    emu.write(0x00ce, 0x20, ram)
    emu.write(0x00b5, 1, ram)
    emu.write(0x009f, 0, ram)
    emu.write(0x0433, 0, ram)
    emu.write(0x001d, 2, ram)
    emu.write(0x079e, 255, ram) -- enemy-contact immunity for geometry only
    emu.write(0x0716, 1, ram)   -- disable collisions for geometry extraction only
    emu.write(0x0745, 0, ram)   -- bypass loops for geometry extraction only
    emu.write(0x0723, 0, ram)   -- let parser emit complete final room
  end
end, emu.eventType.endFrame)
"""
    script = output / "capture-forward.lua"
    script.write_text(lua, encoding="utf-8", newline="\n")
    result = subprocess.run(
        [
            str(tool_path("mesen")),
            str(args.rom.resolve()),
            "--frames", "3600",
            "--home", str(output / "forward-home"),
            "--input", "0:start@40-46",
            "--input", "0:right,b@80-3599",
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
    missing = [x for x in range(args.columns + 16) if x not in columns]
    if missing:
        raise RuntimeError(f"ROM parser did not emit columns: {missing[:12]}")

    # Check unique metatiles against assets/world44
    metas = sorted({m for x in range(args.columns + 16) for m in columns[x] if m != 0})
    missing_assets = [m for m in metas if not (ROOT / f"assets/world44/metatile-{m}.png").exists()]
    print(f"unique metatiles: {[hex(m) for m in metas]}")
    print(f"missing world44 metatile assets: {missing_assets}")

    destination = ROOT / "scripts/generated/world74_data.nut"
    destination.parent.mkdir(parents=True, exist_ok=True)
    destination.write_text(
        "// World 7-4 (CastleArea5, area_ptr=0x64, area=0xa36f, enemies=0x9e0a, SecondaryHardMode=1).\n"
        + f"ROM_WORLD_7_4_AREA <- [{','.join(map(str, area_bytes))}];\n"
        + f"ROM_WORLD_7_4_ENEMY <- [{','.join(map(str, enemy_bytes))}];\n"
        + "// ROM RenderAreaGraphics output for World 7-4; offline extraction evidence.\n"
        + "ROM_WORLD_7_4_METATILES <- [\n"
        + ",\n".join("[" + ",".join(map(str, columns[x])) + "]" for x in range(args.columns))
        + "\n];\n"
        + "// Following parser columns used by victory-scroll right-edge rendering.\n"
        + "ROM_WORLD_7_4_RIGHT_GUARD <- [\n"
        + ",\n".join("[" + ",".join(map(str, columns[x])) + "]" for x in range(args.columns, args.columns + 16))
        + "\n];\n",
        encoding="utf-8",
        newline="\n",
    )
    print(f"captured {len(columns)} columns; wrote {destination}")


if __name__ == "__main__":
    main()
