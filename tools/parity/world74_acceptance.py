"""Audit all 4 required World 7-4 normal-entrance routes without replacing any strict comparison gate."""
import argparse
import hashlib
import json
from pathlib import Path
from common import expand_input_masks
from run_reference import EXPECTED_ROM_SHA256

ROOT = Path(__file__).resolve().parents[2]
CASES = {
    'correct-clear': 'world-7-4-correct-clear',
    'maze1-recover': 'world-7-4-maze1-recover',
    'maze2-recover': 'world-7-4-maze2-recover',
    'repeated-loops-recover': 'world-7-4-repeated-loops-recover',
}
WORLD74_LOOP_PAGES = {4: 0xB0, 5: 0x80, 6: 0x40, 8: 0x40, 9: 0x80, 10: 0x40}


def read(path):
    return json.loads(path.read_text(encoding='utf-8'))


def digest(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def extract_loop_decisions(rams):
    """Extract every ROM ProcessLoopCommand evaluation from the Mesen RAM trace."""
    decisions = []
    for i, (before, after) in enumerate(zip(rams, rams[1:]), 1):
        if before[0x745] and not after[0x745] and before[0x75F] == 6 and after[0x75F] == 6:
            rewound = after[0x71A] == ((before[0x71A] - 4) & 0xFF)
            page = (after[0x725] + (4 if rewound else 0)) & 0xFF
            y = after[0xCE]
            player_state = after[0x1D]
            expected_y = WORLD74_LOOP_PAGES.get(page)
            step_correct = (expected_y is not None and y == expected_y and player_state == 0)
            decisions.append(dict(
                frame=i,
                page=page,
                y=y,
                player_state=player_state,
                correct=step_correct,
                rewound=rewound,
                pass_before=before[0x6DA],
                pass_after=after[0x6DA],
                correct_before=before[0x6D9],
                correct_after=after[0x6D9],
            ))
    return decisions


def verify_route_predicates(route, decisions):
    rewinds = [d for d in decisions if d['rewound']]
    # Every valid World 7-4 completion ends with a clean Maze 1 pass (pages 4,5,6 all correct, no rewind)
    # and clean Maze 2 pass (pages 8,9,10 all correct, no rewind).
    if len(decisions) < 6:
        return False
    tail3 = decisions[-3:]
    if not all(d['page'] == pg and d['correct'] and not d['rewound'] for d, pg in zip(tail3, [8, 9, 10])):
        return False
    # Verify MultiLoopPassCntr / MultiLoopCorrectCntr reset to 0 after every 3-step pass or rewind
    for d in decisions:
        if d['pass_before'] == 2:
            if d['pass_after'] != 0 or d['correct_after'] != 0:
                return False
        else:
            if d['pass_after'] != d['pass_before'] + 1:
                return False
            if d['correct_after'] != d['correct_before'] + (1 if d['correct'] else 0):
                return False
    if route == 'correct-clear':
        return (
            len(decisions) == 6
            and len(rewinds) == 0
            and [d['page'] for d in decisions] == [4, 5, 6, 8, 9, 10]
            and all(d['correct'] for d in decisions)
        )
    if route == 'maze1-recover':
        return (
            any(d['page'] == 6 and d['rewound'] for d in decisions)
            and not any(d['page'] == 10 and d['rewound'] for d in decisions)
        )
    if route == 'maze2-recover':
        return (
            not any(d['page'] == 6 and d['rewound'] for d in decisions)
            and any(d['page'] == 10 and d['rewound'] for d in decisions)
        )
    if route == 'repeated-loops-recover':
        return len(rewinds) >= 2
    return False


def audit(route, folder):
    case = CASES[route]
    destination = (8, 1)
    movie_path = folder / 'movie.json'
    movie = read(movie_path)
    normal = (
        (movie.get('world'), movie.get('level'), movie.get('origin')) == (7, 4, 'normal-entrance')
        and not any(k in movie for k in ['checkpoint_page', 'test_state', 'teleport', 'invulnerable'])
    )
    canonical = ROOT / 'tests/parity/movies' / (case + '.json')
    identity = movie['name'] == case and canonical.exists() and digest(canonical) == digest(movie_path)
    root = folder / 'artifacts'
    ref = root / 'reference' / movie['name']
    act = root / 'actual' / movie['name']
    reports = root / 'reports' / movie['name']
    identity = (
        identity
        and all(read(p / 'manifest.json')['movie_sha256'] == digest(movie_path) for p in [ref, act])
        and read(ref / 'manifest.json')['rom_sha256'] == EXPECTED_ROM_SHA256
    )
    original = []
    rams = []
    for line in (ref / 'ram-trace.jsonl').read_text(encoding='utf-8').splitlines():
        row = json.loads(line)
        r = bytes.fromhex(row['ram_hex'])
        rams.append(r)
        original.append(dict(
            frame=row['frame'],
            world=r[0x75F] + 1,
            level=r[0x75C] + 1,
            area=r[0xE7] + r[0xE8] * 256,
            engine=r[0x0E],
            task=r[0x772],
            lives=r[0x75A] + 1,
            x=r[0x6D] * 256 + r[0x86],
            y=r[0xCE],
            mode=r[0x770],
            axe=r[0x369],
            sec_hard=r[0x6CC],
            hammers=sum(1 for i in range(9) if r[0x2A + i] != 0),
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
        ))
    areas = []
    for s in original:
        if not areas or areas[-1] != s['area']:
            areas.append(s['area'])
    decisions = extract_loop_decisions(rams)
    maze_predicates_passed = verify_route_predicates(route, decisions)
    castle_clear = any(s['world'] == 7 and s['mode'] == 2 and s['axe'] == 15 for s in original)
    sec_hard_verified = original[0]['sec_hard'] == 1
    bowser_hammers_verified = any(s['hammers'] > 0 for s in original)
    topology = (
        len(areas) == 2
        and areas[0] == 0xA371
        and castle_clear
        and sec_hard_verified
        and maze_predicates_passed
    )
    masks = expand_input_masks(movie)
    trace_reports = {}
    for name, trace in [('reference', original), ('actual', host)]:
        tail = trace[-40:]
        death = [s['frame'] for s in trace if s['lives'] != 3 or s['engine'] == 11]
        controlled = len(tail) == 40 and all(
            (s['world'], s['level']) == destination and s['engine'] == 8 and s['task'] == 3 for s in tail
        )
        moving = controlled and tail[-1]['x'] > tail[0]['x'] and any(masks[s['frame']] & 0xC0 for s in tail)
        trace_reports[name] = dict(
            passed=len(trace) == movie['frames'] and [s['frame'] for s in trace] == list(range(movie['frames'])) and not death and bool(moving),
            control_tail_frames=len(tail),
            control_tail_start=tail[0]['frame'],
            control_tail_end=tail[-1]['frame'],
            control_tail_x=[tail[0]['x'], tail[-1]['x']],
            destination=list(destination),
            first_destination_control=next(
                (s['frame'] for s in trace if (s['world'], s['level']) == destination and s['engine'] == 8 and s['task'] == 3),
                None,
            ),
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
        normal_origin=normal,
        normal_destination=list(destination),
        route=route,
        secondary_hard_mode_verified=sec_hard_verified,
        bowser_hammers_verified=bowser_hammers_verified,
        castle_clear_verified=castle_clear,
        maze_predicates_passed=maze_predicates_passed,
        maze_decisions=decisions,
        rewind_count=sum(1 for d in decisions if d['rewound']),
        canonical_identity=identity,
        loaded_area_sequence=[hex(x) for x in areas],
        route_topology=topology,
        traces=trace_reports,
        six_gates=summary['checks'],
        evidence_directory=str(folder.resolve()),
        movie_sha256=digest(movie_path),
        frozen_manifest_sha256=digest(folder / 'frozen-files.json'),
        report_sha256={p.name: digest(p) for p in reports.glob('*.json')},
    )


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument('--case', action='append', required=True, help='route=evidence-directory')
    p.add_argument('--output', type=Path, required=True)
    a = p.parse_args()
    results = {}
    for spec in a.case:
        route, path = spec.split('=', 1)
        if route not in CASES or route in results:
            p.error('Unknown or repeated route: ' + route)
        results[route] = audit(route, Path(path))
    missing = sorted(set(CASES) - set(results))
    result = dict(
        schema='world74-whole-route-evidence-v1',
        whole_level_accepted=not missing and all(r['passed'] for r in results.values()),
        missing_routes=missing,
        routes=results,
    )
    a.output.parent.mkdir(parents=True, exist_ok=True)
    a.output.write_text(json.dumps(result, indent=2) + '\n', encoding='utf-8', newline='\n')
    print(json.dumps(dict(whole_level_accepted=result['whole_level_accepted'], routes={k: v['passed'] for k, v in results.items()})))
    return 0 if result['whole_level_accepted'] else 1


if __name__ == '__main__':
    raise SystemExit(main())
