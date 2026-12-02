"""Original 3-2 controller-only route evidence, not a six-gate comparison.

Select the course before its first controllable frame, save that origin, then
replay only controller inputs. No RAM writes occur during the movie. Snapshot
video is sparse and state-restored: it is not continuous pixel-parity proof.
"""
import argparse
import json
import re
from pathlib import Path
from common import load_movie, mesen_section_input_arguments, sha256_file, tool_path
from run_reference import EXPECTED_ROM_SHA256, build_capture_lua, run_command
from world32_reference import build_world32_origin_lua
from world23_capture_lock import capture_lock

def main():
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument('--rom',type=Path,required=True)
    p.add_argument('--movie',type=Path,required=True)
    p.add_argument('--output',type=Path,required=True)
    p.add_argument('--require-clear',action='store_true')
    args=p.parse_args();movie=load_movie(args.movie)
    if (movie.get('world'),movie.get('level'))!=(3,2):p.error('requires 3-2')
    if sha256_file(args.rom)!=EXPECTED_ROM_SHA256:p.error('unverified ROM')
    if any(k in movie for k in ('checkpoint_page','test_state','invulnerable','teleport')):
        p.error('requires normal course entrance')
    out=args.output.resolve();out.mkdir(parents=True,exist_ok=False)
    (out/'frames').mkdir()
    origin=out/'origin.lua';origin.write_text(build_world32_origin_lua(),encoding='utf-8')
    base=[str(tool_path('mesen')),str(args.rom.resolve()),'--home',str(out/'home'),'--timeout','120']
    with capture_lock('world32-route',wait_seconds=1800):
        scan,summaries=run_command(base+['--frames','800','--input','0:start@40-46','--lua',str(origin)],out/'scan.jsonl',out/'scan-stderr.log')
        match=re.search(r'PARITY_ORIGIN frame=(\d+)',scan.stdout)
        if scan.returncode or not match:raise RuntimeError('origin scan failed; inspect '+str(out))
        origin_frame=int(match.group(1));state=out/'origin.mss'
        boot,_=run_command(base+['--frames',str(origin_frame+1),'--input','0:start@40-46','--lua',str(origin),'--save-state',str(state)],out/'bootstrap.jsonl',out/'bootstrap-stderr.log')
        if boot.returncode or not state.exists():raise RuntimeError('bootstrap failed')
        capture_movie=dict(movie,capture_frames=sorted(set(range(0,movie['frames'],120))|{movie['frames']-1}))
        capture=out/'capture.lua';capture.write_text(build_capture_lua(out,capture_movie),encoding='utf-8')
        result,_=run_command(base+['--load-state',str(state),'--frames',str(movie['frames']),
            '--lua',str(capture),'--lua-allow-io','--audio',str(out/'audio.wav')]+
            mesen_section_input_arguments(movie['inputs']),out/'replay.jsonl',out/'replay-stderr.log')
        if result.returncode:raise RuntimeError('reference replay failed')
    rows=[json.loads(line) for line in (out/'ram-trace.jsonl').read_text().splitlines()]
    states=[]
    for row in rows:
        ram=bytes.fromhex(row['ram_hex'])
        states.append(dict(frame=row['frame'],world=ram[0x75f]+1,level=ram[0x75c]+1,
            lives=ram[0x75a]+1,engine=ram[0xe],x=ram[0x6d]*256+ram[0x86],
            y=ram[0xb5]*256+ram[0xce],task=ram[0x772],mode=ram[0x770]))
    deaths=[s['frame'] for s in states if s['lives']!=3 or s['engine']==11]
    next_stage=next((s['frame'] for s in states if (s['world'],s['level'])==(3,3)),None)
    report=dict(passed=len(states)==movie['frames'] and not deaths and next_stage is not None,
        scope='original controller-only route, full RAM/APU trace and sparse screenshots; NOT strict six-gate acceptance',
        frames=len(states),origin_frame=origin_frame,movie_sha256=sha256_file(args.movie),
        rom_sha256=sha256_file(args.rom),capture_script_sha256=sha256_file(capture),
        movie_ram_writes=False,next_stage_frame=next_stage,first_death_frame=deaths[0] if deaths else None,
        furthest_main_x=max(s['x'] for s in states if s['world']==3 and s['level']==2),final=states[-1])
    (out/'route-states.jsonl').write_text(''.join(json.dumps(s)+'\n' for s in states),encoding='utf-8')
    (out/'verification.json').write_text(json.dumps(report,indent=2)+'\n',encoding='utf-8')
    print(json.dumps(report,indent=2))
    if args.require_clear and not report['passed']:raise SystemExit(1)

if __name__=='__main__':main()
