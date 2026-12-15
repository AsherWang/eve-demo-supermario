"""Lightweight controller-only ROM route probe from a captured 5-1 origin.

No image/audio gate claim. Origin state must come from capture_world51_route.
Only reads RAM during replay; every probe holds the shared capture lock.
"""
import argparse
import json
from pathlib import Path
from common import load_movie, mesen_section_input_arguments, sha256_file, tool_path
from run_reference import EXPECTED_ROM_SHA256, run_command
from world23_capture_lock import capture_lock

def main():
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument('--rom',type=Path,required=True);p.add_argument('--origin',type=Path,required=True)
    p.add_argument('--movie',type=Path,required=True);p.add_argument('--output',type=Path,required=True)
    args=p.parse_args();movie=load_movie(args.movie)
    if (movie.get('world'),movie.get('level'))!=(5,1):p.error('requires 5-1')
    if sha256_file(args.rom)!=EXPECTED_ROM_SHA256:p.error('unverified ROM')
    if any(k in movie for k in ('checkpoint_page','test_state','invulnerable','teleport')):p.error('normal entrance only')
    out=args.output.resolve();out.mkdir(parents=True,exist_ok=False)
    script=out/'probe.lua'
    script.write_text('local file=assert(io.open('+json.dumps((out/'states.jsonl').as_posix())+',"wb"))\n'+r'''
local frame=0
local function r(a) return emu.read(a,emu.memType.nesInternalRam) end
emu.addEventCallback(function()
 file:write(string.format('{"frame":%d,"world":%d,"level":%d,"x":%d,"y":%d,"lives":%d,"engine":%d,"mode":%d,"task":%d}\n',
  frame,r(0x75f)+1,r(0x75c)+1,r(0x6d)*256+r(0x86),r(0xb5)*256+r(0xce),r(0x75a)+1,r(0xe),r(0x770),r(0x772)))
 file:flush();frame=frame+1
end,emu.eventType.endFrame)
''',encoding='utf-8')
    with capture_lock('world51-route-probe',wait_seconds=1800):
        result,_=run_command([str(tool_path('mesen')),str(args.rom.resolve()),'--home',str(out/'home'),
            '--load-state',str(args.origin.resolve()),'--frames',str(movie['frames']),'--timeout','120',
            '--lua',str(script),'--lua-allow-io']+mesen_section_input_arguments(movie['inputs']),
            out/'events.jsonl',out/'stderr.log')
        if result.returncode:raise RuntimeError('probe failed: '+str(out))
    rows=[json.loads(line) for line in (out/'states.jsonl').read_text().splitlines()]
    deaths=[r['frame'] for r in rows if r['lives']!=3 or r['engine']==11]
    next_stage=next((r['frame'] for r in rows if (r['world'],r['level'])==(5,2)),None)
    report=dict(passed=len(rows)==movie['frames'] and not deaths and next_stage is not None,
        frames=len(rows),first_death=deaths[0] if deaths else None,next_stage_frame=next_stage,
        max_x=max(r['x'] for r in rows if (r['world'],r['level'])==(5,1)),final=rows[-1],
        movie_sha256=sha256_file(args.movie),origin_sha256=sha256_file(args.origin),
        scope='original controller-only state probe; no strict image/audio gates')
    (out/'verification.json').write_text(json.dumps(report,indent=2)+'\n',encoding='utf-8')
    print(json.dumps(report))

if __name__=='__main__':main()
