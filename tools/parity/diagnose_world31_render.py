"""Frozen native World 3-1 capture and strict, per-frame render diagnosis.

Reuses an existing ROM reference without altering it. This is a pixel diagnostic,
not a six-gate acceptance runner. run_actual runs under exactly one capture_lock.
"""
from __future__ import annotations

import argparse
import hashlib
import json
import shutil
import subprocess
import sys
from pathlib import Path

from PIL import Image, ImageChops

from common import load_movie, tool_path
from world23_capture_lock import capture_lock

ROOT = Path(__file__).resolve().parents[2]


def digest(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--reference', required=True, type=Path,
                        help='Existing reference case directory (contains frames/)')
    parser.add_argument('--output', required=True, type=Path)
    parser.add_argument('--movie', type=Path,
                        default=ROOT / 'tests/parity/movies/world-3-1-contact-clear.json')
    parser.add_argument('--eve', type=Path, default=tool_path('eve'))
    parser.add_argument('--timeout', type=float, default=600)
    parser.add_argument('--skip-capture', action='store_true')
    args = parser.parse_args()
    movie = load_movie(args.movie)
    if (movie.get('world'), movie.get('level')) != (3, 1):
        parser.error('World 3-1 movies only')
    output = args.output.resolve()
    reference = args.reference.resolve()
    actual = output / 'actual'
    report = output / 'reports'
    if not args.skip_capture:
        output.mkdir(parents=True, exist_ok=False)
        snapshot = output / 'source'
        snapshot.mkdir()
        for name in ('main.nut', 'config.nut'):
            shutil.copy2(ROOT / name, snapshot / name)
        for name in ('scripts', 'assets'):
            shutil.copytree(ROOT / name, snapshot / name)
        common = Path(subprocess.check_output(
            ['git', 'rev-parse', '--git-common-dir'], cwd=ROOT, text=True).strip())
        if not common.is_absolute():
            common = ROOT / common
        native = common.resolve().parent / 'native/bin'
        if native.exists():
            shutil.copytree(native, snapshot / 'native/bin')
        shutil.copy2(args.movie, output / 'movie.json')
        provenance = {
            'head': subprocess.check_output(['git', 'rev-parse', 'HEAD'], cwd=ROOT, text=True).strip(),
            'movie_sha256': digest(output / 'movie.json'),
            'reference': str(reference),
            'reference_manifest_sha256': digest(reference / 'manifest.json'),
            'files': {p.relative_to(snapshot).as_posix(): digest(p)
                      for p in sorted(snapshot.rglob('*')) if p.is_file()},
        }
        (output / 'source-manifest.json').write_text(json.dumps(provenance, indent=2) + '\n')
        # All sources and the movie are frozen before acquiring the GPU lock.
        with capture_lock('world31-render-diagnostic', wait_seconds=1800):
            subprocess.run([
                sys.executable, str(ROOT / 'tools/parity/run_actual.py'),
                '--project', str(snapshot), '--movie', str(output / 'movie.json'),
                '--output', str(actual), '--eve', str(args.eve.resolve()),
                '--timeout', str(args.timeout),
            ], check=True)
    result = subprocess.run([
        sys.executable, str(ROOT / 'tools/parity/compare_frames.py'),
        '--reference', str(reference / 'frames'), '--actual', str(actual / 'frames'),
        '--output', str(report),
    ])
    if result.returncode not in (0, 1):
        raise RuntimeError('frame comparison did not complete')
    data = json.loads((report / 'report.json').read_text())
    differences = []
    for row in data['frames']:
        if row['status'] == 'match':
            continue
        name = f"frame-{row['frame']:06d}.png"
        if not (reference / 'frames' / name).exists() or not (actual / 'frames' / name).exists():
            differences.append({'frame': row['frame'], 'status': row['status'],
                                'bbox_exclusive': None})
            continue
        with Image.open(reference / 'frames' / name) as r, Image.open(actual / 'frames' / name) as a:
            a = a.convert('RGB').resize(r.size, Image.Resampling.NEAREST)
            bbox = ImageChops.difference(r.convert('RGB'), a).getbbox()
        differences.append({'frame': row['frame'], 'pixels': row['mismatched_pixels'],
                            'bbox_exclusive': bbox})
    summary = {key: data[key] for key in ('passed', 'compared_frames', 'failed_frames',
                                         'missing_frames', 'channel_tolerance', 'max_mismatched_pixels')}
    summary['differences'] = differences
    (output / 'diagnosis.json').write_text(json.dumps(summary, indent=2) + '\n')
    print(json.dumps({k: v for k, v in summary.items() if k != 'differences'}))
    return result.returncode


if __name__ == '__main__':
    raise SystemExit(main())
