"""Audit complete World 4-4 cases without replacing any strict gate."""
import argparse
import hashlib
import json
from pathlib import Path
from world44_verify_route import verify

REQUIRED = {
    'correct-clear': [(5, True, 64, 0), (9, True, 176, 0)],
    'first-lower-recover': [(5, False, 176, 0), (5, True, 64, 0), (9, True, 176, 0)],
    'first-loop-recover': [(5, False, None, 1), (5, True, 64, 0), (9, True, 176, 0)],
    'second-upper-recover': [(5, True, 64, 0), (9, False, 64, 0), (9, True, 176, 0)],
    'second-middle-recover': [(5, True, 64, 0), (9, False, 128, 0), (9, True, 176, 0)],
    'second-loop-recover': [(5, True, 64, 0), (9, False, None, 1), (9, True, 176, 0)],
    'repeated-loops-recover': [(5, False, None, 1), (5, False, None, 1), (5, True, 64, 0), (9, True, 176, 0)],
}

def digest(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()

def audit(folder):
    folder=folder.resolve()
    movie_path=folder/'movie.json'
    movie=json.loads(movie_path.read_text(encoding='utf-8'))
    name=movie['name']; key=name.removeprefix('world-4-4-')
    if key not in REQUIRED: raise ValueError('Unknown required route: '+name)
    root=folder/('capture' if (folder/'capture').exists() else 'artifacts')
    reports=root/'reports'/name; ref=root/'reference'/name
    summary=json.loads((reports/'summary.json').read_text())
    frames=json.loads((reports/'report.json').read_text())
    route=verify(movie_path,ref)
    wanted=REQUIRED[key]; observed=route['maze_decisions']
    predicates=len(wanted)==len(observed) and all(
        r['page']==p and r['correct']==c and (y is None or r['y']==y) and r['player_state']==s
        for r,(p,c,y,s) in zip(observed,wanted))
    gates=summary['passed'] and set(summary['checks'])=={'artifacts','frames','states','events','apu','audio'} and all(v['passed'] for v in summary['checks'].values())
    exact=frames['passed'] and frames['compared_frames']==movie['frames'] and frames['missing_frames']==0 and frames['failed_frames']==0 and frames['channel_tolerance']==0 and frames['max_mismatched_pixels']==0
    identity=all(json.loads((root/producer/name/'manifest.json').read_text())['movie_sha256']==digest(movie_path) for producer in ['actual','reference'])
    frozen=folder/('frozen-manifest.json' if (folder/'frozen-manifest.json').exists() else 'frozen-files.json')
    return key,dict(passed=bool(gates and exact and identity and route['passed'] and predicates),frames=movie['frames'],report_root=str(reports),six_gates_passed=bool(gates),exact_full_frames=bool(exact),maze_predicates_passed=predicates,movie_sha256=digest(movie_path),frozen_files_sha256=digest(frozen),reports={p.name:digest(p) for p in reports.glob('*.json')},route_verification=route)

def main():
    p=argparse.ArgumentParser(description=__doc__);p.add_argument('--case',type=Path,action='append',required=True);p.add_argument('--output',type=Path,required=True);a=p.parse_args()
    routes={}
    for folder in a.case:
        key,result=audit(folder)
        if key in routes:raise ValueError('Duplicate route: '+key)
        routes[key]=result
    missing=sorted(set(REQUIRED)-set(routes));passed=not missing and all(r['passed'] for r in routes.values())
    result=dict(schema='world44-route-evidence-v2',whole_level_accepted=passed,missing_routes=missing,routes=routes)
    a.output.parent.mkdir(parents=True,exist_ok=True);a.output.write_text(json.dumps(result,indent=2)+'\n',encoding='utf-8',newline='\n')
    print(json.dumps(dict(passed=passed,missing=missing,routes={k:v['passed'] for k,v in routes.items()})))
    return 0 if passed else 1
if __name__=='__main__':raise SystemExit(main())
