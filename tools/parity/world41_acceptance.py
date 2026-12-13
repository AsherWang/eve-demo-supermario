"""Audit normal World 4-1 main/bonus routes and all six unchanged gates."""
import argparse
import hashlib
import json
from pathlib import Path

from common import expand_input_masks
from verify_world41_main import verify
from world41_branch_reference import verify_roundtrip


def digest(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def audit(folder, branch=False):
    folder = folder.resolve()
    movie_path = folder / 'movie.json'
    movie = json.loads(movie_path.read_text())
    if (movie.get('world'), movie.get('level'), movie.get('checkpoint_page', 0)) != (4, 1, 0):
        raise ValueError('Normal World 4-1 entrance required')
    if any(k in movie for k in ('test_state', 'teleport', 'invulnerable')):
        raise ValueError('Controller-only route required')
    root = folder / 'capture'
    name = movie['name']
    reference = root / 'reference' / name
    actual = root / 'actual' / name
    reports = root / 'reports' / name
    summary = json.loads((reports / 'summary.json').read_text())
    frames = json.loads((reports / 'report.json').read_text())
    gates = (set(summary['checks']) == {'artifacts', 'frames', 'states', 'events', 'apu', 'audio'}
             and summary['passed'] and all(v['passed'] for v in summary['checks'].values()))
    exact = (frames['passed'] and frames['compared_frames'] == movie['frames']
             and frames['missing_frames'] == frames['failed_frames'] == 0
             and frames['channel_tolerance'] == frames['max_mismatched_pixels'] == 0)
    identity = all(json.loads((p / 'manifest.json').read_text())['movie_sha256'] == digest(movie_path)
                   for p in (reference, actual))
    if branch:
        route = verify_roundtrip(reference, movie)
        states = [json.loads(s) for s in (actual / 'state.jsonl').read_text().splitlines()]
        entered = next((s['frame'] for s in states if s['area'] == 'underground'
                        and s['state'] == 'playing'), None)
        returned = next((s['frame'] for s in states if entered is not None
                         and s['frame'] > entered and s['area'] == 'main'
                         and s['state'] == 'playing'), None)
        tail = states[returned + 1:] if returned is not None else []
        masks = expand_input_masks(movie)
        host = (len(states) == movie['frames'] and entered is not None and len(tail) == 40
                and all(s['lives'] == 3 and s['rom_state']['game_engine_subroutine'] != 11 for s in states)
                and all(s['state'] == 'playing' and s['area'] == 'main'
                        and masks[s['frame']] == 0x82 for s in tail)
                and states[-1]['player']['x'] > states[returned]['player']['x'])
        route['actual_roundtrip_passed'] = bool(host)
        route['passed'] = bool(route['passed'] and host and route['post_return_frames'] == 40
                               and route['post_return_displacement'] > 0)
    else:
        route = verify(movie_path, reference, actual / 'state.jsonl')
    return dict(passed=bool(gates and exact and identity and route['passed']),
                frames=movie['frames'], movie_sha256=digest(movie_path),
                evidence_directory=str(folder), six_gates=summary['checks'],
                frozen_manifest_sha256=digest(folder / 'frozen-manifest.json'),
                report_sha256={p.name: digest(p) for p in reports.glob('*.json')},
                route=route)


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument('--main', type=Path, required=True)
    p.add_argument('--underground', type=Path, required=True)
    p.add_argument('--output', type=Path, required=True)
    a = p.parse_args()
    routes = {'main': audit(a.main), 'underground': audit(a.underground, True)}
    result = dict(schema='world41-whole-route-evidence-v1',
                  whole_level_accepted=all(r['passed'] for r in routes.values()), routes=routes)
    a.output.parent.mkdir(parents=True, exist_ok=True)
    a.output.write_text(json.dumps(result, indent=2) + '\n', encoding='utf-8', newline='\n')
    print(json.dumps({k: v['passed'] for k, v in routes.items()}))
    return 0 if result['whole_level_accepted'] else 1


if __name__ == '__main__':
    raise SystemExit(main())
