"""Validate complete original controller-only 4-4 routes including maze outcomes.
This supplements, never replaces, the unchanged strict six-gate comparators.
"""
import argparse,json
from pathlib import Path
from common import load_movie,sha256_file


def verify(movie_path,reference):
    movie=load_movie(movie_path)
    if (movie.get('world'),movie.get('level'))!=(4,4): raise ValueError('4-4 only')
    if any(k in movie for k in ('checkpoint_page','test_state','teleport','invulnerable')):
        raise ValueError('controller-only normal entrance required')
    rows=[json.loads(x) for x in (reference/'ram-trace.jsonl').read_text().splitlines()]
    rams=[bytes.fromhex(r['ram_hex']) for r in rows]
    decisions=[]
    for i,(before,after) in enumerate(zip(rams,rams[1:]),1):
        if before[0x745] and not after[0x745] and before[0x75f]==3 and after[0x75f]==3:
            rewind=after[0x71a]==((before[0x71a]-4)&255)
            page=after[0x725]+(4 if rewind else 0)
            decisions.append(dict(frame=i,page=page,correct=not rewind,y=after[0xce],player_state=after[0x1d]))
    deaths=[i for i,r in enumerate(rams) if r[0x75a]!=2 or r[0xe]==11]
    final=rams[-1]
    next_control=next((i for i,r in enumerate(rams) if r[0x75f]==4 and r[0x75c]==0 and r[0x770]==1 and r[0x772]==3 and r[0xe]==8),None)
    restored=next_control is not None
    final_x=final[0x6d]*256+final[0x86]
    expected=movie.get('maze_decisions',[dict(page=5,correct=True),dict(page=9,correct=True)])
    matched=[{k:r[k] for k in ('page','correct')} for r in decisions]==expected
    passed=len(rows)==movie['frames'] and [r['frame'] for r in rows]==list(range(movie['frames'])) and not deaths and restored and final_x>40 and matched
    return dict(schema='world44-original-route-v1',passed=passed,movie_sha256=sha256_file(movie_path),frames=len(rows),
        maze_decisions=decisions,expected_maze_decisions=expected,death_or_life_loss_frames=deaths,
        restored_5_1_control_frame=next_control,final_x=final_x,strict_six_gates_claimed=False)

def main():
    p=argparse.ArgumentParser(description=__doc__);p.add_argument('--movie',type=Path,required=True);p.add_argument('--reference',type=Path,required=True);args=p.parse_args()
    report=verify(args.movie,args.reference)
    (args.reference/'route-verification.json').write_text(json.dumps(report,indent=2)+'\n',newline='\n');print(json.dumps(report,indent=2))
    return 0 if report['passed'] else 1
if __name__=='__main__':raise SystemExit(main())
