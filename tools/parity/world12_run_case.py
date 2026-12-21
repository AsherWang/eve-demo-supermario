"""Freeze the integrated 1-2 runtime, then run unmodified six gates.

The snapshot is completed before run_case waits for the common capture lock.
No local dispatch overrides or changes to gate tolerances are applied.
"""
from __future__ import annotations
import argparse
import hashlib
import json
from pathlib import Path
import shutil
import subprocess
import sys

ROOT = Path(__file__).resolve().parents[2]


def patch(path, old, new):
    text = path.read_text(encoding='utf-8')
    if old not in text:
        raise RuntimeError(f'missing integration anchor in {path}: {old}')
    path.write_text(text.replace(old, new), encoding='utf-8', newline='\n')


def freeze(out):
    project = out / 'runtime'
    project.mkdir()
    for name in ('scripts', 'assets', 'tools', 'native/bin'):
        shutil.copytree(ROOT / name, project / name)
    for name in ('main.nut', 'config.nut'):
        shutil.copy2(ROOT / name, project / name)
    patch(project / 'tools/parity/run_case.py',
          "with capture_lock('strict-six-gate-case'):",
          "with capture_lock('strict-six-gate-case', wait_seconds=1800):")
    rp_root = (ROOT / 'local-parity/rp').as_posix()
    patch(project / 'tools/parity/run_actual.py',
          'capture_project = output / "runtime-project"',
          f'capture_project = Path("{rp_root}") / output.name\n    if capture_project.exists(): shutil.rmtree(capture_project)')
    patch(project / 'tools/parity/run_actual.py',
          'capture_project.mkdir()',
          'capture_project.mkdir(parents=True)')
    files = {str(p.relative_to(project)): hashlib.sha256(p.read_bytes()).hexdigest()
             for p in project.rglob('*') if p.is_file()}
    (out / 'frozen-manifest.json').write_text(json.dumps(files, indent=2) + '\n', encoding='utf-8')
    return project


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--movie', type=Path, required=True)
    parser.add_argument('--rom', type=Path, required=True)
    parser.add_argument('--output', type=Path, required=True)
    parser.add_argument('--reference', type=Path, help='Verified reference directory for this unchanged movie')
    args = parser.parse_args()
    out = args.output.resolve()
    out.mkdir(parents=True, exist_ok=False)
    project = freeze(out)
    movie = out / 'movie.json'
    shutil.copy2(args.movie, movie)
    if args.reference:
        from common import sha256_file
        reference_manifest = json.loads((args.reference / 'manifest.json').read_text())
        if reference_manifest['movie_sha256'] != sha256_file(movie) or reference_manifest['rom_sha256'] != sha256_file(args.rom):
            raise RuntimeError('reference ROM/movie provenance differs')
        data = json.loads(movie.read_text())
        name = data['name']
        reference = out / 'capture/reference' / name
        shutil.copytree(args.reference, reference)
        from world23_capture_lock import capture_lock
        actual_dir = out / 'capture/actual' / name
        with capture_lock('world12-actual-verified-reference', wait_seconds=1800):
            for attempt in range(3):
                if actual_dir.exists():
                    shutil.rmtree(actual_dir)
                run_res = subprocess.run([sys.executable, str(project / 'tools/parity/run_actual.py'),
                                          '--movie', str(movie), '--output', str(actual_dir),
                                          '--project', str(project), '--timeout', '300'], cwd=project)
                if run_res.returncode == 0:
                    break
                if attempt == 2:
                    raise SystemExit(run_res.returncode)
    result = subprocess.run([sys.executable, str(project / 'tools/parity/run_case.py'),
                             '--movie', str(movie), '--rom', str(args.rom.resolve()),
                             '--artifacts', str(out / 'capture'),
                             '--actual-timeout', '300'] + (['--skip-runs'] if args.reference else []),
                            cwd=project)
    raise SystemExit(result.returncode)


if __name__ == '__main__':
    main()
