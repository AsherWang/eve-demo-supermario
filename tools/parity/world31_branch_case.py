"""Freeze a World 3-1 branch case before run_case takes the shared GPU lock."""
import argparse
import json
import os
from pathlib import Path
import shutil
import subprocess
import sys
import time
from common import load_movie, sha256_file, tool_path
from world23_capture_lock import lock_directory, capture_lock

ROOT = Path(__file__).resolve().parents[2]

def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--movie', type=Path, required=True)
    parser.add_argument('--rom', type=Path, required=True)
    parser.add_argument('--output', type=Path, required=True)
    parser.add_argument('--reference', type=Path, help='Reuse complete capture of the exact same movie')
    args = parser.parse_args()
    if not (ROOT / 'native/bin/mario_audio.dll').is_file():
        parser.error('Missing native/bin/mario_audio.dll; build or restore it before capture')
    movie = load_movie(args.movie)
    if (movie.get('world'), movie.get('level'), movie.get('checkpoint_page', 0)) != (3, 1, 0):
        parser.error('Normal World 3-1 entrance required')
    if movie.get('branch_target') not in ('underground', 'sky'):
        parser.error('Branch target required')
    out = args.output.resolve()
    out.mkdir(parents=True, exist_ok=False)
    frozen = out / 'frozen-project'
    frozen.mkdir()
    for name in ('main.nut', 'config.nut'):
        shutil.copy2(ROOT / name, frozen / name)
    for name in ('scripts', 'assets', 'tools'):
        shutil.copytree(ROOT / name, frozen / name, ignore=shutil.ignore_patterns('__pycache__'))
    if (ROOT / 'native/bin').exists():
        shutil.copytree(ROOT / 'native/bin', frozen / 'native/bin')
    if args.reference:
        ref = args.reference.resolve()
        ref_manifest = json.loads((ref / 'manifest.json').read_text())
        if ref_manifest['movie_sha256'] != sha256_file(args.movie) or not ref_manifest.get('continuous_video_passed'):
            raise ValueError('Reference movie hash/provenance mismatch')
        shutil.copytree(ref, out / 'case/reference' / movie['name'])
    saved_movie = out / 'movie.json'
    shutil.copy2(args.movie, saved_movie)
    manifest = dict(commit=subprocess.check_output(['git', 'rev-parse', 'HEAD'], cwd=ROOT, text=True).strip(),
                    movie_sha256=sha256_file(saved_movie),
                    files={str(p.relative_to(frozen)).replace('\\', '/'): sha256_file(p)
                           for p in sorted(frozen.rglob('*')) if p.is_file()})
    (out / 'frozen-manifest.json').write_text(json.dumps(manifest, indent=2) + '\n')
    env = os.environ.copy()
    env.update(EVE_EXE=str(tool_path('eve').resolve()), MESEN_AGENT=str(tool_path('mesen').resolve()),
               SMB_GPU_CAPTURE_LOCK=str(lock_directory()))
    # run_case already holds capture_lock for capture AND audio synthesis.
    # Do not wrap this subprocess in another lock.
    command = [sys.executable, str(frozen / 'tools/parity/run_case.py'),
               '--rom', str(args.rom.resolve()), '--movie', str(saved_movie),
               '--artifacts', str(out / 'case'), '--actual-timeout', '600']
    # Wait without owning the lock; run_case alone acquires it. Its internal
    # 120-second acquisition window still handles a race with another worker.
    deadline = time.monotonic() + 1200
    capture_lock_path = Path(env['SMB_GPU_CAPTURE_LOCK'])
    if capture_lock_path.exists():
        print(f'Frozen runtime ready; waiting for {capture_lock_path}', flush=True)
    while capture_lock_path.exists():
        if time.monotonic() >= deadline:
            raise TimeoutError('Capture remains occupied; frozen evidence preserved')
        time.sleep(1)
    with (out / 'case.log').open('w', encoding='utf-8') as log:
        if args.reference:
            actual_command = [sys.executable, str(frozen / 'tools/parity/run_actual.py'),
                '--movie', str(saved_movie), '--project', str(frozen),
                '--output', str(out / 'case/actual' / movie['name']), '--timeout', '600']
            with capture_lock('world31-branch-actual', wait_seconds=1200):
                subprocess.run(actual_command, cwd=frozen, env=env, stdout=log, stderr=subprocess.STDOUT, check=True)
            # The actual lock is released before run_case acquires its own.
            command.append('--skip-runs')
        result = subprocess.run(command, cwd=frozen, env=env, stdout=log, stderr=subprocess.STDOUT)
    print(f'Case exit {result.returncode}: {out / "case.log"}', flush=True)
    return result.returncode

if __name__ == '__main__':
    raise SystemExit(main())
