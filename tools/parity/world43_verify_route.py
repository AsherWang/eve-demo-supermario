"""Check original normal-entry 4-3 routes through real 4-4 directional control.

This route proof supplements all six unchanged strict parity gates.
"""
import argparse
import json
from pathlib import Path
from common import load_movie, expand_input_masks, sha256_file


def verify(movie_path, reference):
    movie = load_movie(movie_path)
    if (movie.get('world'), movie.get('level')) != (4, 3):
        raise ValueError('World 4-3 movie required')
    if any(key in movie for key in ('checkpoint_page', 'test_state', 'teleport', 'invulnerable')):
        raise ValueError('Normal entrance and controller-only input required')
    rows = [json.loads(line) for line in (reference / 'ram-trace.jsonl').read_text().splitlines()]
    ram = [bytes.fromhex(row['ram_hex']) for row in rows]
    masks = expand_input_masks(movie)
    normal = bool(ram) and all(ram[0][address] == value for address, value in
        ((0x75f, 3), (0x75c, 2), (0x760, 3), (0x86, 40), (0xce, 176), (0xe, 8)))
    flag = next((i for i, r in enumerate(ram) if r[0x75c] == 2 and r[0xe] == 4), None)
    control = [i for i, r in enumerate(ram) if r[0x75f] == 3 and r[0x75c] == 3
        and r[0x760] == 4 and r[0x770] == 1 and r[0x772] == 3 and r[0xe] == 8]
    driven = [i for i in control if i < len(masks) and masks[i] & 0xc0]
    deaths = [i for i, r in enumerate(ram) if r[0x75a] != 2 or r[0xe] == 11]
    final_x = ram[-1][0x6d] * 256 + ram[-1][0x86] if ram else None
    moved = bool(driven) and final_x > ram[driven[0]][0x6d] * 256 + ram[driven[0]][0x86]
    passed = (len(rows) == movie['frames'] and [r['frame'] for r in rows] == list(range(movie['frames']))
        and normal and flag is not None and not deaths and len(driven) >= 30
        and control[-1] == len(ram) - 1 and moved)
    return dict(schema='world43-original-route-v1', passed=bool(passed),
        movie_sha256=sha256_file(movie_path), frames=len(rows), normal_entrance=normal,
        flag_frame=flag, restored_4_4_control_frame=control[0] if control else None,
        directional_control_frames=len(driven), final_x=final_x,
        death_or_life_loss_frames=deaths, strict_six_gates_claimed=False)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--movie', type=Path, required=True)
    parser.add_argument('--reference', type=Path, required=True)
    parser.add_argument('--output', type=Path, required=True)
    args = parser.parse_args()
    report = verify(args.movie, args.reference)
    args.output.write_text(json.dumps(report, indent=2) + '\n', encoding='utf-8', newline='\n')
    print(json.dumps(report, indent=2))
    return 0 if report['passed'] else 1


if __name__ == '__main__':
    raise SystemExit(main())
