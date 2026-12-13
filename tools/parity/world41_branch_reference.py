"""Standard original branch capture, serialized with every graphical worker."""
import argparse
import json
import sys
from pathlib import Path
from common import load_movie,tool_path,sha256_file
from world23_capture_lock import capture_lock
import run_reference

def verify_roundtrip(output,movie):
    target=movie['branch_target'];base={'underground':0xad7b,'sky':0xabd9}[target]
    states=[]
    for line in (output/'ram-trace.jsonl').read_text().splitlines():
        row=json.loads(line);ram=bytes.fromhex(row['ram_hex'])
        states.append(dict(frame=row['frame'],area_data=ram[0xe7]+256*ram[0xe8],
            engine=ram[0xe],task=ram[0x772],lives=ram[0x75a]+1,
            x=ram[0x6d]*256+ram[0x86],world=ram[0x75f]+1,level=ram[0x75c]+1))
    entered=next((r['frame'] for r in states if r['area_data']==base and r['engine']==8 and r['task']==3),None)
    returned=next((r['frame'] for r in states if entered is not None and r['frame']>entered and r['area_data']==0xa539 and r['engine']==8 and r['task']==3),None)
    death=next((r['frame'] for r in states if r['engine']==11 or r['lives']!=3),None)
    # Underground exit contact uses X+13 >= 13*16 (local X195),
    # 171 pixels beyond entrance X24. Include the side-pipe transition.
    branch_rows=[r for r in states if entered is not None and r['frame']>=entered and r['area_data']==base and (r['engine']==8 or target=='underground' and r['engine']==2) and r['task']==3]
    maximum_x=max((r['x'] for r in branch_rows),default=None)
    traversed=maximum_x is not None and maximum_x >= (branch_rows[0]['x']+171 if target=='underground' else 1328)
    report=dict(traversed=traversed,maximum_branch_x=maximum_x,frames=len(states),branch=target,entered_control=entered,returned_control=returned,
        first_death=death,final=states[-1],passed=len(states)==movie['frames'] and returned is not None and death is None and traversed,
        scope='Original controller-only roundtrip; separate from six comparison gates')
    report['post_return_frames']=len(states)-1-returned if returned is not None else 0
    report['post_return_displacement']=states[-1]['x']-states[returned]['x'] if returned is not None else None
    (output/'branch-verification.json').write_text(json.dumps(report,indent=2)+'\n')
    print(json.dumps(report,indent=2))
    return report

def main():
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument('--movie',type=Path,required=True)
    p.add_argument('--rom',type=Path,required=True)
    p.add_argument('--output',type=Path,required=True)
    args=p.parse_args();movie=load_movie(args.movie)
    if (movie.get('world'),movie.get('level'))!=(4,1):p.error('World 4-1 required')
    if movie.get('checkpoint_page',0):p.error('Normal entrance required')
    if any(k in movie for k in ('test_state','teleport','invulnerable')):p.error('No gameplay state fixtures')
    if args.output.exists():p.error('Use a fresh output directory; preserve failures')
    sys.argv=['run_reference','--rom',str(args.rom.resolve()),'--movie',str(args.movie.resolve()),
              '--output',str(args.output.resolve()),'--mesen-agent',str(tool_path('mesen'))]
    with capture_lock('world41-branch-reference',wait_seconds=1200):
        result=run_reference.main()
    if result:return result
    return 0 if verify_roundtrip(args.output.resolve(),movie)['passed'] else 1

if __name__=='__main__':raise SystemExit(main())
