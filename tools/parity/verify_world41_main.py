"""Verify normal 4-1 completion and 40 controlled frames inside 4-2.

This route check supplements the unchanged strict six comparison gates.
"""
import argparse
import json
from pathlib import Path
from common import expand_input_masks, load_movie, sha256_file
from run_reference import EXPECTED_ROM_SHA256


def verify(movie_path, reference, actual):
    movie = load_movie(movie_path)
    if (movie.get('world'), movie.get('level')) != (4, 1):
        raise ValueError('World 4-1 normal entrance required')
    if any(k in movie for k in ('checkpoint_page', 'test_state', 'teleport', 'invulnerable')):
        raise ValueError('Controller-only normal entrance required')
    manifest = json.loads((reference / 'manifest.json').read_text())
    if manifest['rom_sha256'] != EXPECTED_ROM_SHA256 or manifest['movie_sha256'] != sha256_file(movie_path):
        raise ValueError('Reference ROM/movie identity mismatch')
    rows = [json.loads(s) for s in (reference / 'ram-trace.jsonl').read_text().splitlines()]
    original = []
    for row in rows:
        r = bytes.fromhex(row['ram_hex'])
        original.append(dict(frame=row['frame'], world=r[0x75f]+1, level=r[0x75c]+1,
            underground=r[0x74e] == 2, engine=r[0xe], task=r[0x772],
            lives=r[0x75a]+1, x=r[0x6d]*256+r[0x86]))
    states = [json.loads(s) for s in actual.read_text().splitlines()]
    host = [dict(frame=s['frame'], world=s['world'], level=s['level'],
        underground=s['area'] == 'underground',
        engine=s['rom_state']['game_engine_subroutine'], task=s['rom_state']['oper_mode_task'],
        lives=s['lives'], x=s['player']['x']) for s in states]
    masks = expand_input_masks(movie)
    reports = {}
    for name, trace in (('reference', original), ('actual', host)):
        flag = next((s['frame'] for s in trace if s['level'] == 1 and s['engine'] == 4), None)
        restored = next((s['frame'] for s in trace if (s['world'], s['level']) == (4, 2)
            and s['underground'] and s['engine'] == 8 and s['task'] == 3), None)
        deaths = [s['frame'] for s in trace if s['lives'] != 3 or s['engine'] == 11]
        tail = trace[restored+1:] if restored is not None else []
        tail_valid = len(tail) == 40 and all(masks[s['frame']] == 0x80 and
            (s['world'], s['level']) == (4, 2) and s['underground'] and
            s['engine'] == 8 and s['task'] == 3 for s in tail)
        displacement = trace[-1]['x']-trace[restored]['x'] if restored is not None else None
        passed = (len(trace) == movie['frames'] and
            [s['frame'] for s in trace] == list(range(movie['frames'])) and
            flag is not None and not deaths and tail_valid and displacement > 0)
        reports[name] = dict(passed=passed, flag_frame=flag, restored_control_frame=restored,
            post_control_frames=len(tail), post_control_displacement=displacement,
            death_or_life_loss_frames=deaths)
    return dict(schema='world41-main-route-v1', movie_sha256=sha256_file(movie_path),
        frames=movie['frames'], passed=all(r['passed'] for r in reports.values()),
        traces=reports, strict_six_gates_claimed=False)


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument('--movie', type=Path, required=True)
    p.add_argument('--reference', type=Path, required=True)
    p.add_argument('--actual-state', type=Path, required=True)
    p.add_argument('--output', type=Path, required=True)
    a = p.parse_args()
    report = verify(a.movie, a.reference, a.actual_state)
    a.output.write_text(json.dumps(report, indent=2)+'\n', encoding='utf-8', newline='\n')
    print(json.dumps(report, indent=2))
    return 0 if report['passed'] else 1


if __name__ == '__main__':
    raise SystemExit(main())
