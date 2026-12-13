"""Freeze independent entrance evidence before waiting for the shared GPU lock."""
import argparse
import json
import os
from pathlib import Path
import shutil
import subprocess
import sys
from common import sha256_file, tool_path
from world23_capture_lock import lock_directory
from warp_entry_hooks import apply, parity, replace
from warp_entry_enemy_evidence import compare as compare_enemy_slots

ROOT=Path(__file__).resolve().parents[2]

def prepare(out, visual=True):
    frozen=out/'frozen-project';frozen.mkdir(parents=True,exist_ok=False)
    for name in ('main.nut','config.nut'):
        shutil.copy2(ROOT/name,frozen/name)
    for name in ('scripts','tools'):
        shutil.copytree(ROOT/name,frozen/name,ignore=shutil.ignore_patterns('__pycache__'))
    if visual:
        shutil.copytree(ROOT/'assets',frozen/'assets')
        common=Path(subprocess.check_output(['git','rev-parse','--git-common-dir'],cwd=ROOT,text=True).strip())
        if not common.is_absolute():common=ROOT/common
        native=common.resolve().parent/'native/bin'
        if native.exists():shutil.copytree(native,frozen/'native/bin')
    apply(frozen)
    return frozen

def freeze(out,frozen):
    (out/'freeze.json').write_text(json.dumps(dict(
        commit=subprocess.check_output(['git','rev-parse','HEAD'],cwd=ROOT,text=True).strip(),
        files={str(p.relative_to(frozen)).replace('\\','/'):sha256_file(p)
            for p in sorted(frozen.rglob('*')) if p.is_file()}),indent=2)+'\n',encoding='utf-8')

def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--world',type=int,choices=[6,7,8],required=True)
    parser.add_argument('--rom',type=Path,required=True)
    parser.add_argument('--output',type=Path,required=True)
    parser.add_argument('--reference',type=Path,help='Reuse a proven capture of the identical movie')
    args=parser.parse_args();out=args.output.resolve()
    frozen=prepare(out);parity(frozen)
    movie=dict(schema='smb-parity-movie-v1',name=f'warp-entry-{args.world}1-right40',world=args.world,level=1,
        frames=41,origin='normal-entrance',inputs=[dict(start=1,end=40,buttons=['right'])],
        reference_bootstrap=dict(frames=120,inputs=[dict(start=40,end=46,buttons=['start'])]),
        capture_frames=list(range(41)))
    path=out/'movie.json';path.write_text(json.dumps(movie,indent=2)+'\n')
    if args.reference:
        ref=args.reference.resolve();manifest=json.loads((ref/'manifest.json').read_text())
        if manifest['movie_sha256']!=sha256_file(path) or not manifest.get('continuous_video_passed'):
            raise ValueError('Reference movie/provenance mismatch')
        shutil.copytree(ref,out/'case/reference'/movie['name'])
        (out/'reference-source.json').write_text(json.dumps(dict(path=str(ref),files={
            str(p.relative_to(ref)).replace('\\','/'):sha256_file(p) for p in sorted(ref.rglob('*')) if p.is_file()}),indent=2)+'\n')
        # Keep run_case as the sole lock owner. Its reference command becomes
        # a no-op only after the exact-movie and continuous-proof checks above.
        before='''        run([python, str(tools / "run_reference.py"), "--rom", str(args.rom.resolve()),
             "--movie", str(movie_path), "--output", str(reference)])'''
        replace(frozen/'tools/parity/run_case.py',before,'        print("Using hash-verified frozen reference")')
    freeze(out,frozen)
    env=os.environ.copy();env.update(EVE_EXE=str(tool_path('eve').resolve()),
        MESEN_AGENT=str(tool_path('mesen').resolve()),SMB_GPU_CAPTURE_LOCK=str(lock_directory()))
    # run_case is the sole owner of capture_lock(wait_seconds=1800).
    with (out/'case.log').open('w',encoding='utf-8') as log:
        result=subprocess.run([sys.executable,str(frozen/'tools/parity/run_case.py'),
            '--rom',str(args.rom.resolve()),'--movie',str(path),'--artifacts',str(out/'case')],
            cwd=frozen,env=env,stdout=log,stderr=subprocess.STDOUT)
    print(f'Case exit {result.returncode}: {out / "case.log"}',flush=True)
    if result.returncode==0:
        name=movie['name'];case=out/'case'
        report=compare_enemy_slots(case/'reference'/name/'state.jsonl',case/'actual'/name/'state.jsonl')
        (case/'reports'/name/'all-enemy-slots.json').write_text(json.dumps(report,indent=2)+'\n',encoding='utf-8')
        print(f'All normal enemy slots: {report["passed"]}',flush=True)
        if not report['passed']:return 1
    return result.returncode

if __name__=='__main__':raise SystemExit(main())
