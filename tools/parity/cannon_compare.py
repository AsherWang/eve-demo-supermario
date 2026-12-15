"""Exact cannon RAM comparison. Reports every mismatch; never realigns frames."""
import argparse
import json
from pathlib import Path
from cannon_original import CannonOriginal


def compare(reference,actual,end=None):
    refs=[json.loads(x) for x in reference.read_text().splitlines()]
    acts=[json.loads(x) for x in actual.read_text().splitlines()]
    expected=[]
    for row in refs:
        m=bytes.fromhex(row['ram_hex']);s=CannonOriginal.snapshot(None,m)
        s['frame']=row['frame'];s['rng']=list(m[0x7a7:0x7ae]);expected.append(s)
    mismatches=[];checked=0;active=0
    for ref,act in zip(expected,acts):
        if end is not None and ref['frame']>end:break
        checked+=1;active+=len(ref['actors'])
        act['actors'].sort(key=lambda r:r[0])
        for key in ref:
            if ref[key]!=act.get(key):
                mismatches.append(dict(frame=ref['frame'],field=key,expected=ref[key],actual=act.get(key)))
    complete=(checked==(end+1 if end is not None else len(refs)) and
              (end is not None or len(acts)==len(refs)))
    return dict(passed=complete and not mismatches,checked_frames=checked,active_bullet_frames=active,
        mismatch_count=len(mismatches),first_mismatches=mismatches[:30],
        six_gates_passed=False,scope='Exact subsystem RAM diagnostic; full movie mismatch is not waived')

if __name__=='__main__':
    p=argparse.ArgumentParser(description=__doc__);p.add_argument('--reference',type=Path,required=True)
    p.add_argument('--actual',type=Path,required=True);p.add_argument('--end',type=int)
    p.add_argument('--output',type=Path);a=p.parse_args();r=compare(a.reference,a.actual,a.end)
    if a.output:a.output.write_text(json.dumps(r,indent=2)+'\n')
    print(json.dumps(r,indent=2));raise SystemExit(0 if r['passed'] else 1)
