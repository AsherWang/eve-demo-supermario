"""Check every normal enemy slot in entrance captures, including offscreen IDs."""
import argparse
import json
from pathlib import Path

def compare(reference,actual):
    ref=[json.loads(line) for line in Path(reference).read_text().splitlines()]
    act=[json.loads(line) for line in Path(actual).read_text().splitlines()]
    errors=[]
    if len(ref)!=len(act):errors.append(dict(reason='frame counts differ'))
    for r,a in zip(ref,act):
        expected=[[e['slot'],e['id'],e['x'],e['y'],e['x_speed_raw'],e['state_raw']]
            for e in r['enemies'] if e['slot']<5 and e['id']!=13]
        observed=a.get('entry_enemy_ram')
        if observed!=expected:errors.append(dict(frame=r['frame'],reference=expected,actual=observed))
    return dict(passed=not errors,frames=len(ref),fields=['slot','id','x','y','x_speed','state'],
        scope='All normal enemy slots; pipe plants retain separate shared actor path',mismatches=errors)

def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--reference',type=Path,required=True)
    parser.add_argument('--actual',type=Path,required=True)
    parser.add_argument('--output',type=Path,required=True)
    args=parser.parse_args();report=compare(args.reference,args.actual)
    args.output.write_text(json.dumps(report,indent=2)+'\n',encoding='utf-8')
    print(json.dumps(report));return 0 if report['passed'] else 1

if __name__=='__main__':raise SystemExit(main())
