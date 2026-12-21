"""Capture World 1-2 underground and bonus parser maps; static fixture, not route acceptance."""
from __future__ import annotations
import argparse
import json
import subprocess
from pathlib import Path
from common import sha256_file, tool_path
from world12_reference import build_world12_map_origin_lua
from world23_capture_lock import capture_lock

ROOT = Path(__file__).resolve().parents[2]
AREAS = {
    'underground': (0xc0, 0xac37, 0, 208),
    'bonus': (0xc2, 0xad7b, 2, 32),
}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--rom', type=Path, required=True)
    parser.add_argument('--output', type=Path, required=True)
    parser.add_argument('--area', choices=AREAS, required=True)
    args = parser.parse_args()
    manifest = json.loads((ROOT / 'assets/world12/manifest.json').read_text())
    if sha256_file(args.rom) != manifest['rom_sha256']:
        parser.error('unverified ROM')
    prg = args.rom.read_bytes()[16:32784]
    signature = bytes.fromhex('ad260729018505ac40038400ad2107')
    if prg.count(signature) != 1:
        raise RuntimeError('ambiguous RenderAreaGraphics')
    callback = prg.index(signature) + 0x8000
    pointer, address, page, width = AREAS[args.area]
    frames = 800 + width * 10
    out = args.output.resolve()
    out.mkdir(parents=True, exist_ok=False)
    lua = build_world12_map_origin_lua(pointer, page) + f'''
local file=assert(io.open({json.dumps((out / 'columns.jsonl').as_posix())},"wb"))
local columns={{}}
emu.addMemoryCallback(function()
  local ram=emu.memType.nesInternalRam
  if emu.read(0x075f,ram)~=0 or emu.read(0x00e7,ram)~={address & 255}
     or emu.read(0x00e8,ram)~={address >> 8} then return end
  local x=emu.read(0x0725,ram)*16+emu.read(0x0726,ram)
  if columns[x] then return end
  columns[x]=true
  local tiles,blocks={{}},{{}}
  local column=emu.read(0x06a0,ram)
  local base=(column & 0xf0)==0 and 0x0500 or 0x05d0
  for row=0,12 do
    tiles[#tiles+1]=tostring(emu.read(0x06a1+row,ram))
    blocks[#blocks+1]=tostring(emu.read(base+(column & 15)+row*16,ram))
  end
  file:write('{{"x":'..x..',"tiles":['..table.concat(tiles,",")..'],"blocks":['..table.concat(blocks,",")..']}}\\n')
  file:flush()
end,emu.callbackType.exec,{callback},{callback},emu.cpuType.nes)
emu.addEventCallback(function()
  local ram=emu.memType.nesInternalRam
  if emu.read(0x075f,ram)==0 and emu.read(0x00e7,ram)=={address & 255}
     and emu.read(0x00e8,ram)=={address >> 8} and emu.read(0x0772,ram)==3 then
    -- Static extraction only: forward parsing above objects, no tile RAM edits.
    emu.write(0x00ce,0,ram)
    emu.write(0x00b5,1,ram)
    emu.write(0x009f,0,ram)
    emu.write(0x0433,0,ram)
    emu.write(0x001d,2,ram)
    emu.write(0x0490,3,ram)
    emu.write(0x0723,0,ram) -- ignore scroll locks for parser continuation
    emu.write(0x000e,8,ram)
  end
end,emu.eventType.endFrame)
'''
    script = out / 'capture.lua'
    script.write_text(lua, encoding='utf-8')
    frozen = dict(rom_sha256=sha256_file(args.rom), script_sha256=sha256_file(script),
                  generator_sha256=sha256_file(Path(__file__)), area=args.area, fixture=True)
    (out / 'freeze.json').write_text(json.dumps(frozen, indent=2) + '\n', encoding='utf-8')
    with capture_lock('world12-map-' + args.area, wait_seconds=1800):
        result = subprocess.run([str(tool_path('mesen')), str(args.rom.resolve()),
            '--frames', str(frames), '--home', str(out / 'home'), '--input', '0:start@40-46',
            '--input', f'0:right,b@80-{frames - 1}', '--lua', str(script), '--lua-allow-io', '--timeout', '120'],
            capture_output=True, text=True, encoding='utf-8')
    (out / 'stdout.log').write_text(result.stdout, encoding='utf-8')
    (out / 'stderr.log').write_text(result.stderr, encoding='utf-8')
    if result.returncode:
        raise RuntimeError(result.stdout + result.stderr)
    rows = {v['x']: v for v in map(json.loads, (out / 'columns.jsonl').read_text().splitlines())}
    missing = [x for x in range(page * 16, page * 16 + width) if x not in rows]
    if missing:
        raise RuntimeError(f'missing columns: {missing}')
    lines = ['// ROM parser output; static fixture, not route acceptance.']
    for key, suffix in [('tiles', 'METATILES'), ('blocks', 'BLOCKS')]:
        lines.append(f'ROM_WORLD_1_2_STRICT_{args.area.upper()}_{suffix} <- [\n' + ',\n'.join(
            '[' + ','.join(map(str, rows[x][key])) + ']' for x in range(page * 16, page * 16 + width)) + '\n];')
    target = ROOT / f'scripts/generated/world12_strict_{args.area}_map.nut'
    target.write_text('\n'.join(lines) + '\n', encoding='utf-8', newline='\n')
    frozen.update(area_pointer=pointer, area_data_address=hex(address), first_page=page,
                  width=width, output_sha256=sha256_file(target), columns_sha256=sha256_file(out / 'columns.jsonl'))
    (ROOT / f'assets/world12/strict-{args.area}-map-manifest.json').write_text(json.dumps(frozen, indent=2) + '\n', encoding='utf-8')
    print(target)


if __name__ == '__main__':
    main()
