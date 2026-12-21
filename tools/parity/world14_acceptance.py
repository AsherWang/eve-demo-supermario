"""Audit both complete World 1-4 routes (main + powerup) without replacing any strict comparison gate."""
import argparse
import hashlib
import json
from pathlib import Path
from common import expand_input_masks
from run_reference import EXPECTED_ROM_SHA256

ROOT = Path(__file__).resolve().parents[2]
CASES = {
    'main': ('world-1-4-main-complete', (2, 1)),
    'powerup': ('world-1-4-powerup-complete', (2, 1)),
}


def read(path):
    return json.loads(path.read_text(encoding='utf-8'))


def digest(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def audit(route, artifacts_root):
    case, destination = CASES[route]
    canonical = ROOT / 'tests/parity/movies' / (case + '.json')
    movie = read(canonical)
    movie_sha = digest(canonical)
    normal = (
        (movie.get('world'), movie.get('level'), movie.get('level_id'), movie.get('origin'))
        == (1, 4, '1-4', 'normal-entrance')
        and not any(k in movie for k in ['checkpoint_page', 'test_state', 'teleport', 'invulnerable'])
    )
    ref = artifacts_root / 'reference' / case
    act = artifacts_root / 'actual' / case
    reports = artifacts_root / 'reports' / case
    identity = (
        movie['name'] == case
        and canonical.exists()
        and all(read(p / 'manifest.json')['movie_sha256'] == movie_sha for p in [ref, act])
        and read(ref / 'manifest.json')['rom_sha256'] == EXPECTED_ROM_SHA256
    )
    original = []
    for line in (ref / 'ram-trace.jsonl').read_text(encoding='utf-8').splitlines():
        row = json.loads(line)
        r = bytes.fromhex(row['ram_hex'])
        original.append(dict(
            frame=row['frame'],
            world=r[0x75f] + 1,
            level=r[0x75c] + 1,
            area=r[0xe7] + r[0xe8] * 256,
            engine=r[0x0e],
            task=r[0x772],
            lives=r[0x75a] + 1,
            x=r[0x6d] * 256 + r[0x86],
            y=r[0xce],
            mode=r[0x770],
            axe=r[0x369],
            status=r[0x756],
            sec_hard=r[0x6cc],
        ))
    host = []
    for line in (act / 'state.jsonl').read_text(encoding='utf-8').splitlines():
        s = json.loads(line)
        host.append(dict(
            frame=s['frame'],
            world=s['world'],
            level=s['level'],
            engine=s['rom_state']['game_engine_subroutine'],
            task=s['rom_state']['oper_mode_task'],
            lives=s['lives'],
            x=s['player']['x'],
            status=s['player'].get('status_raw', 0),
        ))
    areas = []
    for s in original:
        if not areas or areas[-1] != s['area']:
            areas.append(s['area'])
    castle_clear = any(s['world'] == 1 and s['mode'] == 2 and s['axe'] == 15 for s in original)
    normal_mode_verified = original[0]['sec_hard'] == 0
    powerup_verified = True
    if route == 'powerup':
        powerup_verified = (
            any(s['world'] == 1 and s['status'] >= 1 for s in original)
            and all(s['status'] >= 1 for s in original[-40:])
            and all(s['status'] >= 1 for s in host[-40:])
        )
    topology = len(areas) == 2 and castle_clear and normal_mode_verified and powerup_verified
    masks = expand_input_masks(movie)
    trace_reports = {}
    for name, trace in [('reference', original), ('actual', host)]:
        tail = trace[-40:]
        death = [s['frame'] for s in trace if s['lives'] != 3 or s['engine'] == 11]
        controlled = len(tail) == 40 and all(
            (s['world'], s['level']) == destination and s['engine'] == 8 and s['task'] == 3 for s in tail
        )
        moving = controlled and tail[-1]['x'] > tail[0]['x'] and any(masks[s['frame']] & 0xc0 for s in tail)
        first_dest = next(
            (s['frame'] for s in trace if (s['world'], s['level']) == destination and s['engine'] == 8 and s['task'] == 3),
            None,
        )
        trace_reports[name] = dict(
            passed=len(trace) == movie['frames'] and [s['frame'] for s in trace] == list(range(movie['frames'])) and not death and bool(moving),
            control_tail_frames=len(tail),
            control_tail_start=tail[0]['frame'],
            control_tail_end=tail[-1]['frame'],
            control_tail_x=[tail[0]['x'], tail[-1]['x']],
            destination=list(destination),
            first_destination_control=first_dest,
            death_or_life_loss_frames=death,
        )
    summary = read(reports / 'summary.json')
    frames = read(reports / 'report.json')
    six = (
        set(summary['checks']) == {'artifacts', 'frames', 'states', 'events', 'apu', 'audio'}
        and summary['passed']
        and all(v['passed'] for v in summary['checks'].values())
    )
    exact = (
        frames['compared_frames'] == movie['frames']
        and frames['missing_frames'] == frames['failed_frames'] == frames['channel_tolerance'] == frames['max_mismatched_pixels'] == 0
        and movie.get('capture_frames') == list(range(movie['frames']))
    )
    return dict(
        passed=bool(normal and identity and topology and six and exact and all(t['passed'] for t in trace_reports.values())),
        frames=movie['frames'],
        exit_frame=movie['frames'] - 1,
        normal_origin=normal,
        normal_destination=list(destination),
        route=route,
        normal_mode_verified=normal_mode_verified,
        powerup_verified=powerup_verified,
        castle_clear_verified=castle_clear,
        canonical_identity=identity,
        loaded_area_sequence=[hex(x) for x in areas],
        route_topology=topology,
        traces=trace_reports,
        six_gates=summary['checks'],
        evidence_directory=str(artifacts_root.resolve()),
        movie_sha256=movie_sha,
        report_sha256={p.name: digest(p) for p in sorted(reports.glob('*.json'))},
    )


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument('--artifacts', type=Path, default=ROOT / 'local-parity/world14-accepted')
    p.add_argument('--output', type=Path, default=ROOT / 'tests/fixtures/world14_evidence.json')
    a = p.parse_args()
    results = {route: audit(route, a.artifacts) for route in CASES}
    result = dict(
        schema='world14-whole-route-evidence-v1',
        whole_level_accepted=set(results) == set(CASES) and all(r['passed'] for r in results.values()),
        routes=results,
    )
    a.output.parent.mkdir(parents=True, exist_ok=True)
    a.output.write_text(json.dumps(result, indent=2) + '\n', encoding='utf-8', newline='\n')
    print({k: (v['passed'], v['frames'], v['movie_sha256']) for k, v in results.items()})
    return 0 if result['whole_level_accepted'] else 1


if __name__ == '__main__':
    raise SystemExit(main())
