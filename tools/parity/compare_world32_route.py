"""Diagnose 3-2 core fields and enemy slots before the next-course boundary.

This never substitutes for the registered whole-movie six-gate comparison.
It explicitly reports the unexamined next-course suffix and enemy differences.
"""
import argparse
import json
from pathlib import Path
from extract_reference_state import decode_line
from common import sha256_file

CORE=['camera_x','time','score','coins','lives','frame_counter']
PLAYER=['x','y','x_speed_raw','y_speed_raw','size_raw','status_raw',
        'x_position_fraction','x_acceleration_fraction','y_move_force','y_move_dummy']

def main():
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument('--reference',type=Path,required=True)
    p.add_argument('--actual',type=Path,required=True)
    p.add_argument('--output',type=Path,required=True);args=p.parse_args()
    reference=[decode_line(line) for line in args.reference.read_text().splitlines()]
    actual=[json.loads(line) for line in args.actual.read_text().splitlines()]
    end=next((i for i,r in enumerate(reference) if (r['world'],r['level'])!=(3,2)),len(reference))
    if len(actual)<end:raise ValueError('missing host frames')
    fields={};enemy=[]
    for key in CORE+['player.'+key for key in PLAYER]:
        def value(row):
            return row['player'][key[7:]] if key.startswith('player.') else row[key]
        bad=[i for i in range(end) if value(reference[i])!=value(actual[i])]
        fields[key]=dict(mismatch_frames=len(bad),first_frame=bad[0] if bad else None)
    for i in range(end):
        def slots(row):
            return sorted((e['slot'],e['x'],e['y'],e['x_speed_raw']) for e in row['enemies'])
        if slots(reference[i])!=slots(actual[i]):
            enemy.append(dict(frame=i,reference=slots(reference[i]),actual=slots(actual[i])))
    report=dict(scope='diagnostic course prefix only; NOT whole-movie strict acceptance',
        reference_frames=len(reference),examined_frames=end,excluded_next_course_frames=len(reference)-end,
        reference_sha256=sha256_file(args.reference),actual_sha256=sha256_file(args.actual),
        core_fields_match=all(not v['mismatch_frames'] for v in fields.values()),fields=fields,
        enemy_slots_match=not enemy,enemy_mismatch_frames=len(enemy),first_enemy_mismatch=enemy[0] if enemy else None)
    args.output.parent.mkdir(parents=True,exist_ok=True)
    args.output.write_text(json.dumps(report,indent=2)+'\n',encoding='utf-8')
    print(json.dumps({k:v for k,v in report.items() if k!='fields'},indent=2))

if __name__=='__main__':main()
