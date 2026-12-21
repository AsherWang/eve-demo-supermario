"""Fast headless CPU-only state comparison against a Mesen reference state.jsonl."""
from __future__ import annotations
import argparse
import json
import subprocess
from pathlib import Path
import sys
sys.path.insert(0, str(Path(__file__).resolve().parent))
from common import load_movie, expand_input_masks, tool_path

ROOT = Path(__file__).resolve().parents[2]


def main() -> int:
    p = argparse.ArgumentParser()
    p.add_argument('--movie', type=Path, required=True)
    p.add_argument('--ref-state', type=Path, required=True)
    p.add_argument('--max-frames', type=int, default=0)
    args = p.parse_args()
    movie = load_movie(args.movie)
    masks = expand_input_masks(movie)
    if args.max_frames > 0:
        masks = masks[:args.max_frames]
    nut = (
        'eve_init <- function() {}; eve_update <- function(dt) {}; eve_render <- function() {}; eve_quit <- function() {};\n'
        'dofile("main.nut"); loadTexture = function(p) { return p; };\n'
        'loadAssets(); loadWorld13Assets(); loadWorld14Assets(); loadWorld21Assets(); loadWorld23Assets(); loadWorld24Assets(); loadWorld42Assets();\n'
        'PARITY_MOVIE_ENABLED = true; PARITY_MOVIE_NAME = "cpu-check"; PARITY_CAPTURE_FRAMES = [];\n'
        f'PARITY_FRAME_MASKS = [{",".join(map(str, masks))}];\n'
        'local g = createGame(); initializeWorld12StrictParity(g); parityInitialize(g);\n'
        'for (local f = 0; f < PARITY_FRAME_MASKS.len(); f += 1) {\n'
        '    parityAdvanceOneFrame(g);\n'
        '    print("PARITY_STATE " + parityStateJson(g, f) + "\\n");\n'
        '    g.parity.originPending = false; g.parity.frame += 1; g.parity.awaitingCapture = false;\n'
        '}\n'
    )
    tag = movie['name']
    script = ROOT / f'local-parity/cpu_check_{tag}.nut'
    script.write_text(nut, encoding='utf-8')
    res = subprocess.run([str(tool_path('eve')), 'run', '--no-window', '-r', str(script)],
                         cwd=ROOT, capture_output=True, text=True, timeout=120)
    if res.returncode != 0:
        print(res.stdout[-2000:], res.stderr[-2000:])
        return 1
    actual_lines = [line.split('PARITY_STATE ', 1)[1]
                    for line in res.stdout.splitlines() if 'PARITY_STATE ' in line]
    act_path = ROOT / f'local-parity/cpu_actual_state_{tag}.jsonl'
    act_path.write_text('\n'.join(actual_lines) + '\n', encoding='utf-8')
    out_dir = ROOT / f'local-parity/cpu-state-report-{tag}'
    out_dir.mkdir(parents=True, exist_ok=True)
    cmp_res = subprocess.run([
        sys.executable, str(ROOT / 'tools/parity/compare_states.py'),
        '--reference', str(args.ref_state), '--actual', str(act_path), '--output', str(out_dir)
    ], capture_output=True, text=True)
    rep = json.loads((out_dir / 'state-report.json').read_text(encoding='utf-8'))
    mismatched = [f for f in rep.get('fields', []) if f.get('mismatch_frames', 0) > 0]
    print(f'passed={rep["passed"]} compared={rep["compared_frames"]} mismatched_fields={len(mismatched)}')
    if not rep['passed']:
        for f in mismatched[:10]:
            print(f'  {f["field"]}: mismatch_frames={f["mismatch_frames"]} first={f["first_mismatch"]}')
        return 1
    return 0


if __name__ == '__main__':
    raise SystemExit(main())
