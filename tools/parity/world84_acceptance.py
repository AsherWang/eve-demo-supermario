"""Audit all 3 required World 8-4 normal-entrance routes without replacing any strict comparison gate."""
import argparse
import hashlib
import json
from pathlib import Path
from run_reference import EXPECTED_ROM_SHA256

ROOT = Path(__file__).resolve().parents[2]
CASES = {
    'main-complete': 'world-8-4-main-complete',
    'wrong-pipe-recover': 'world-8-4-wrong-pipe-recover',
    'loopback-recover': 'world-8-4-loopback-recover',
}
MAIN_AREA_ADDR = 0xA3FC
WATER_AREA_ADDR = 0xAEC2
REQUIRED_ENDING_VRAM = [12, 15, 16, 17, 18]


def read(path):
    return json.loads(path.read_text(encoding='utf-8'))


def digest(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def extract_loopbacks(rams):
    """Extract every ROM ExecGameLoopback 4-page rewind from the Mesen RAM trace."""
    rewinds = []
    for i, (before, after) in enumerate(zip(rams, rams[1:]), 1):
        if (
            before[0x75F] == 7
            and after[0x75F] == 7
            and before[0x770] == 1
            and after[0x770] == 1
            and before[0x772] == 3
            and after[0x772] == 3
            and after[0x71A] == ((before[0x71A] - 4) & 0xFF)
            and before[0xE7] + before[0xE8] * 256 == MAIN_AREA_ADDR
            and after[0xE7] + after[0xE8] * 256 == MAIN_AREA_ADDR
        ):
            rewinds.append(dict(
                frame=i,
                page_before=before[0x71A],
                page_after=after[0x71A],
                player_x_before=before[0x6D] * 256 + before[0x86],
                player_x_after=after[0x6D] * 256 + after[0x86],
            ))
    return rewinds


def extract_pipe_reloads(rams):
    """Extract every gameplay pipe reload destination (area_addr, exit_page) from Mesen RAM."""
    reloads = []
    for i, (before, after) in enumerate(zip(rams, rams[1:]), 1):
        # Gameplay area reload enters OperModeTask=3 with GameEngineSubroutine=0 (Entrance_GameTimerSetup)
        if (
            before[0x770] == 1
            and after[0x770] == 1
            and before[0x772] != 3
            and after[0x772] == 3
            and after[0x0E] == 0
        ):
            reloads.append(dict(
                frame=i,
                area_addr=hex(after[0xE7] + after[0xE8] * 256),
                exit_page=after[0x71A],
                player_x=after[0x6D] * 256 + after[0x86],
            ))
    return reloads


def audit(route, folder):
    case = CASES[route]
    movie_path = folder / 'movie.json'
    movie = read(movie_path)
    normal = (
        (movie.get('world'), movie.get('level'), movie.get('origin')) == (8, 4, 'normal-entrance')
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
    vram_ctrls = set()
    for line in (ref / 'ram-trace.jsonl').read_text(encoding='utf-8').splitlines():
        row = json.loads(line)
        r = bytes.fromhex(row['ram_hex'])
        rams.append(r)
        if r[0x770] == 2:
            vram_ctrls.add(r[0x773])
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
            world_end_timer=r[0x7A1],
        ))
    host = []
    for line in (act / 'state.jsonl').read_text(encoding='utf-8').splitlines():
        s = json.loads(line)
        host.append(dict(
            frame=s['frame'],
            world=s['world'],
            level=s['level'],
            mode=s['rom_state']['oper_mode'],
            engine=s['rom_state']['game_engine_subroutine'],
            task=s['rom_state']['oper_mode_task'],
            lives=s['lives'],
            x=s['player']['x'],
        ))

    # Verify VictoryMusic ($04) in semantic events
    ref_events = [json.loads(l) for l in (ref / 'events-semantic.jsonl').read_text(encoding='utf-8').splitlines() if l.strip()]
    victory_music_verified = any(e.get('type') == 'music' and e.get('name') == 'victory' for e in ref_events)

    areas = []
    for s in original:
        if not areas or areas[-1] != s['area']:
            areas.append(s['area'])
    loopbacks = extract_loopbacks(rams)
    reloads = extract_pipe_reloads(rams)
    reload_pages = [(r['area_addr'], r['exit_page']) for r in reloads]

    wrong_pipe_p1 = any(r['area_addr'] == hex(MAIN_AREA_ADDR) and r['exit_page'] == 1 for r in reloads)
    correct_tail_reloads = [
        (hex(MAIN_AREA_ADDR), 7),
        (hex(MAIN_AREA_ADDR), 12),
        (hex(WATER_AREA_ADDR), 0),
        (hex(MAIN_AREA_ADDR), 16),
    ]
    has_all_correct_pipes = len(reload_pages) >= 4 and reload_pages[-4:] == correct_tail_reloads

    if route == 'main-complete':
        route_predicate = has_all_correct_pipes and not wrong_pipe_p1 and len(loopbacks) == 1
    elif route == 'wrong-pipe-recover':
        route_predicate = has_all_correct_pipes and wrong_pipe_p1
    elif route == 'loopback-recover':
        route_predicate = has_all_correct_pipes and not wrong_pipe_p1 and len(loopbacks) >= 2
    else:
        route_predicate = False

    castle_clear = any(s['world'] == 8 and s['mode'] == 2 and s['axe'] == 15 for s in original)
    sec_hard_verified = original[0]['sec_hard'] == 1
    ending_messages_verified = all(v in vram_ctrls for v in REQUIRED_ENDING_VRAM)
    topology = (
        areas == [MAIN_AREA_ADDR, WATER_AREA_ADDR, MAIN_AREA_ADDR]
        and castle_clear
        and sec_hard_verified
        and ending_messages_verified
        and victory_music_verified
        and route_predicate
    )

    trace_reports = {}
    for name, trace in [('reference', original), ('actual', host)]:
        tail = trace[-60:]
        death = [s['frame'] for s in trace if s['lives'] != 3 or s['engine'] == 11]
        ending_stable = len(tail) == 60 and all(
            (s['world'], s['level']) == (8, 4) and s['mode'] == 2 and s['task'] == 4 and s['lives'] == 3
            for s in tail
        )
        wet_zero_tail = None
        if name == 'reference':
            wet_zero_tail = sum(1 for s in tail if s['world_end_timer'] == 0)
            ending_stable = ending_stable and tail[-1]['world_end_timer'] == 0 and wet_zero_tail >= 45
        entry = dict(
            passed=len(trace) == movie['frames'] and [s['frame'] for s in trace] == list(range(movie['frames'])) and not death and bool(ending_stable),
            ending_tail_frames=len(tail),
            ending_tail_start=tail[0]['frame'],
            ending_tail_end=tail[-1]['frame'],
            final_mode=[tail[-1]['mode'], tail[-1]['task']],
            final_x=tail[-1]['x'],
            death_or_life_loss_frames=death,
        )
        if wet_zero_tail is not None:
            entry['world_end_timer_zero_tail_frames'] = wet_zero_tail
        trace_reports[name] = entry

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
        endpoint_kind='final-ending',
        route=route,
        secondary_hard_mode_verified=sec_hard_verified,
        castle_clear_verified=castle_clear,
        ending_messages_verified=ending_messages_verified,
        ending_vram_packets=sorted(v for v in vram_ctrls if v in REQUIRED_ENDING_VRAM),
        victory_music_verified=victory_music_verified,
        route_predicate_passed=route_predicate,
        pipe_reloads=reloads,
        loopbacks=loopbacks,
        loopback_count=len(loopbacks),
        wrong_pipe_return_p1=wrong_pipe_p1,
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
    manifests = {r['frozen_manifest_sha256'] for r in results.values()}
    same_manifest = len(manifests) == 1
    result = dict(
        schema='world84-whole-route-evidence-v1',
        endpoint_kind='final-ending',
        whole_level_accepted=not missing and same_manifest and all(r['passed'] for r in results.values()),
        same_frozen_manifest=same_manifest,
        missing_routes=missing,
        routes=results,
    )
    a.output.parent.mkdir(parents=True, exist_ok=True)
    a.output.write_text(json.dumps(result, indent=2) + '\n', encoding='utf-8', newline='\n')
    print(json.dumps(dict(
        whole_level_accepted=result['whole_level_accepted'],
        same_frozen_manifest=same_manifest,
        routes={k: v['passed'] for k, v in results.items()},
    )))
    return 0 if result['whole_level_accepted'] else 1


if __name__ == '__main__':
    raise SystemExit(main())
