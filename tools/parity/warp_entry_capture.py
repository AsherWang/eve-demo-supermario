"""Capture warp destination entrance's ROM area-parser metatiles as offline evidence."""
from __future__ import annotations

import argparse
import json
import subprocess
from pathlib import Path

from common import sha256_file, tool_path
from run_reference import EXPECTED_ROM_SHA256
from warp_entry_reference import build_warp_entry_origin_lua
from extract_warp_entries import streams


ROOT = Path(__file__).resolve().parents[2]
WIDTH = 48


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--world", type=int, choices=[6,7,8], required=True)
    parser.add_argument(
        "--rom", type=Path, default=ROOT / "roms/Super Mario Bros. (World).nes"
    )
    parser.add_argument(
        "--output", type=Path, default=ROOT / "local-parity/warp-entry-map"
    )
    args = parser.parse_args()
    if sha256_file(args.rom) != EXPECTED_ROM_SHA256:
        parser.error("unverified ROM")

    prg = args.rom.read_bytes()[16:32784]
    area_start = streams(prg,args.world)["AREA"]["address"]+2
    signature = bytes.fromhex("ad260729018505ac40038400ad2107")
    if prg.count(signature) != 1:
        raise RuntimeError("RenderAreaGraphics signature not unique")
    offset = prg.index(signature)

    out = args.output.resolve()
    out.mkdir(parents=True, exist_ok=True)
    lua = (
        build_warp_entry_origin_lua(args.world)
        + f'''
local columns = {{}}
local path = {json.dumps(str(out / "columns.jsonl").replace(chr(92), "/"))}
local file = assert(io.open(path, "wb"))
emu.addMemoryCallback(function()
  -- AreaPointer changes to a destination when a bonus link is parsed. Match
  -- the active area-data base instead of confusing that link with an exit.
  if emu.read(0x00e7, emu.memType.nesInternalRam) ~= {area_start & 255}
     or emu.read(0x00e8, emu.memType.nesInternalRam) ~= {area_start >> 8} then return end
  if emu.read(0x075c, emu.memType.nesInternalRam) ~= 0 then return end
  if emu.read(0x075f, emu.memType.nesInternalRam) ~= {args.world-1} then return end
  local x = emu.read(0x0725, emu.memType.nesInternalRam) * 16
             + emu.read(0x0726, emu.memType.nesInternalRam)
  if columns[x] then return end
  columns[x] = true
  local values = {{}}
  local blocks = {{}}
  for row = 0, 12 do
    values[#values + 1] = tostring(emu.read(0x06a1 + row, emu.memType.nesInternalRam))
  end
  local block_column = emu.read(0x06a0, emu.memType.nesInternalRam)
  local block_base = (block_column & 0xf0) == 0 and 0x0500 or 0x05d0
  local block_offset = block_column & 0x0f
  for row = 0, 12 do
    blocks[#blocks + 1] = tostring(emu.read(block_base + block_offset + row * 16,
                                             emu.memType.nesInternalRam))
  end
  file:write('{{"x":' .. x .. ',"tiles":[' .. table.concat(values, ",") ..
             '],"blocks":[' .. table.concat(blocks, ",") .. ']}}\\n')
  file:flush()
end, emu.callbackType.exec, {offset + 0x8000}, {offset + 0x8000}, emu.cpuType.nes)
'''
    )

    # Parse forward from the actual entrance and retain its first 48 columns.
    # Restarting in later pages would lose long-object continuations.
    # Keep the offline fixture player above terrain; never modify map/parser RAM.
    lua += f"""
emu.addEventCallback(function()
  local ram=emu.memType.nesInternalRam
  if emu.read(0x075f,ram)=={args.world-1} and emu.read(0x00e7,ram)=={area_start & 255}
     and emu.read(0x00e8,ram)=={area_start >> 8}
     and emu.read(0x0770,ram)==1 and emu.read(0x0772,ram)==3
     and emu.read(0x000e,ram)==8 then
    emu.write(0x00ce,0x20,ram)
    emu.write(0x00b5,1,ram)
    emu.write(0x009f,0,ram)
    emu.write(0x0433,0,ram)
    emu.write(0x001d,2,ram)
    emu.write(0x0716,1,ram) -- geometry fixture only
    emu.write(0x079e,255,ram) -- enemy-contact immunity for map extraction only
  end
end,emu.eventType.endFrame)
"""
    script=out/"capture-forward.lua"
    script.write_text(lua,encoding="utf-8")
    from world23_capture_lock import capture_lock
    with capture_lock("warp-entry-map",wait_seconds=1800):
        result=subprocess.run([str(tool_path("mesen")),str(args.rom.resolve()),
        "--frames","600","--home",str(out/"forward-home"),
        "--input","0:start@40-46","--input","0:right,b@80-599",
        "--lua",str(script),"--lua-allow-io","--timeout","120"],
        capture_output=True,text=True,encoding="utf-8")
    (out/"stdout.log").write_text(result.stdout,encoding="utf-8")
    (out/"stderr.log").write_text(result.stderr,encoding="utf-8")
    if result.returncode: raise RuntimeError(result.stdout+result.stderr)
    columns={v["x"]:{"tiles":v["tiles"],"blocks":v["blocks"]}
        for v in map(json.loads,(out/"columns.jsonl").read_text().splitlines())
        if 0<=v["x"]<WIDTH}
    missing=[x for x in range(WIDTH) if x not in columns]
    if missing: raise RuntimeError(f'Missing entrance columns: {missing}')
    destination=ROOT/f'scripts/generated/warp_entry{args.world}1_map.nut'
    source='// Original parsed warp destination entrance ONLY; not whole-level acceptance.\n'
    for key,name in [('tiles','METATILES'),('blocks','BLOCKS')]:
        source+=f'ROM_WARP_ENTRY_{args.world}1_'+name+' <- '+json.dumps([columns[x][key] for x in range(WIDTH)])+';\n'
    destination.write_text(source,encoding='utf-8',newline='\n')
    manifest=dict(rom_sha256=EXPECTED_ROM_SHA256,world=args.world,level=1,width=WIDTH,
        active_area_data=area_start,scope='Entrance geometry only; not gameplay evidence',
        lua_sha256=sha256_file(script),columns_sha256=sha256_file(out/'columns.jsonl'),
        map_sha256=sha256_file(destination))
    (ROOT/f'assets/warp_entries/{args.world}1/map-manifest.json').write_text(
        json.dumps(manifest,indent=2)+'\n',encoding='utf-8',newline='\n')
    print(f'Captured {WIDTH} entrance columns: {destination}')

if __name__=='__main__':
    main()
