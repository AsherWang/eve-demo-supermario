"""Exact-field diagnostics for World 3-3; never grants six-gate acceptance."""
import argparse
import json
from pathlib import Path

FIELDS=['x','y','x_speed_raw','y_speed_raw','x_acceleration_fraction',
        'x_position_fraction','y_move_force','y_move_dummy','state_raw',
        'moving_direction_raw','size_raw','status_raw']

def compare(reference,actual):
    report={'reference_frames':len(reference),'actual_frames':len(actual),
            'fields':{},'strict_parity_accepted':False}
    for key in FIELDS:
        mismatches=[]
        for a,b in zip(reference,actual):
            av=a['player'].get(key);bv=b['player'].get(key)
            if av!=bv:mismatches.append({'frame':a['frame'],'reference':av,'actual':bv})
        report['fields'][key]={'mismatch_frames':len(mismatches),'first':mismatches[:1]}
    report['limitation']='Selected player registers only. Y is the low byte in both traces; high-byte/absolute position, actors and all six gates require separate checks.'
    return report

if __name__=='__main__':
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument('--reference',type=Path,required=True)
    p.add_argument('--actual',type=Path,required=True)
    p.add_argument('--output',type=Path,required=True)
    a=p.parse_args()
    r=compare([json.loads(l) for l in a.reference.read_text().splitlines()],
              [json.loads(l) for l in a.actual.read_text().splitlines()])
    a.output.parent.mkdir(parents=True,exist_ok=True)
    a.output.write_text(json.dumps(r,indent=2)+'\n',encoding='utf-8')
    print(json.dumps(r,indent=2))
