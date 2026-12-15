"""Full normal-entrance ROM RAM diagnostic; no screenshot or acceptance claim."""
import argparse
import json
import re
import subprocess
from pathlib import Path
from common import load_movie, mesen_section_input_arguments, tool_path, sha256_file
from run_reference import EXPECTED_ROM_SHA256
from world54_reference import build_world54_origin_lua
from world23_capture_lock import capture_lock

ROOT = Path(__file__).resolve().parents[2]


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument('--movie', type=Path, required=True)
    p.add_argument('--output', type=Path, required=True)
    a = p.parse_args()
    m = load_movie(a.movie)
    assert (m['world'], m['level'], m['origin']) == (5, 4, 'normal-entrance')
    rom = ROOT / 'roms/Super Mario Bros. (World).nes'
    assert sha256_file(rom) == EXPECTED_ROM_SHA256
    out = a.output.resolve()
    out.mkdir(parents=True, exist_ok=False)
    origin = out / 'origin.lua'
    origin.write_text(build_world54_origin_lua(), encoding='utf-8')
    bootstrap = m['reference_bootstrap']
    base = [str(tool_path('mesen')), str(rom), '--home', str(out / 'home'), '--timeout', '120']

    def run(extra, name):
        result = subprocess.run(base + extra, capture_output=True, text=True, encoding='utf-8', timeout=150)
        (out / (name + '.log')).write_text(result.stdout + result.stderr, encoding='utf-8')
        if result.returncode:
            raise RuntimeError(name + ' failed')
        return result.stdout

    with capture_lock('world54-whole-route-ram-diagnostic', wait_seconds=1800):
        inputs = mesen_section_input_arguments(bootstrap['inputs'])
        log = run(['--frames', str(bootstrap['frames']), '--lua', str(origin)] + inputs, 'scan')
        frame = int(re.search(r'PARITY_ORIGIN frame=(\d+)', log)[1])
        run(['--frames', str(frame + 1), '--lua', str(origin), '--save-state', str(out / 'origin.mss')] + inputs, 'origin')
        lua = '''local f=0
local file=assert(io.open(PATH,"wb"))
emu.addEventCallback(function()
 local bytes={}
 for a=0,2047 do bytes[#bytes+1]=string.format("%02x",emu.read(a,emu.memType.nesInternalRam)) end
 file:write(string.format('{"frame":%d,"ram_hex":"%s"}\\n',f,table.concat(bytes)))
 file:flush();f=f+1
end,emu.eventType.endFrame)
'''.replace('PATH', json.dumps((out / 'ram-trace.jsonl').as_posix()))
        script = out / 'probe.lua'
        script.write_text(lua, encoding='utf-8')
        run(['--frames', str(m['frames']), '--load-state', str(out / 'origin.mss'), '--lua', str(script), '--lua-allow-io'] + mesen_section_input_arguments(m['inputs']), 'replay')
    rows = [bytes.fromhex(json.loads(s)['ram_hex']) for s in (out / 'ram-trace.jsonl').read_text().splitlines()]
    result = dict(scope='RAM diagnostic only', frames=len(rows), movie_sha256=sha256_file(a.movie),
                  death=next((i for i, r in enumerate(rows) if r[14] == 11 or r[0x75a] != 2), None),
                  axe=next((i for i, r in enumerate(rows) if r[0x770] == 2), None),
                  next_control=next((i for i, r in enumerate(rows) if r[0x75f] == 5 and r[0x75c] == 0 and r[14] == 8 and r[0x772] == 3), None))
    (out / 'summary.json').write_text(json.dumps(result, indent=2) + '\n', encoding='utf-8')
    print(json.dumps(result))


if __name__ == '__main__':
    main()
