"""Freeze the integrated 4-2 runtime, then run unmodified six gates.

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

ROOT=Path(__file__).resolve().parents[2]


def patch(path,old,new):
    text=path.read_text(encoding='utf-8')
    if old not in text:raise RuntimeError(f'missing integration anchor in {path}: {old}')
    path.write_text(text.replace(old,new),encoding='utf-8',newline='\n')


def freeze(out):
    project=out/'runtime';project.mkdir()
    for name in ('scripts','assets','tools','native/bin'):
        shutil.copytree(ROOT/name,project/name)
    for name in ('main.nut','config.nut'):
        shutil.copy2(ROOT/name,project/name)
    files={str(p.relative_to(project)):hashlib.sha256(p.read_bytes()).hexdigest()
           for p in project.rglob('*') if p.is_file()}
    (out/'freeze.json').write_text(json.dumps(files,indent=2)+'\n',encoding='utf-8')
    return project


def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--movie',type=Path,required=True)
    parser.add_argument('--rom',type=Path,required=True)
    parser.add_argument('--output',type=Path,required=True)
    args=parser.parse_args()
    out=args.output.resolve();out.mkdir(parents=True,exist_ok=False)
    project=freeze(out)
    movie=out/'movie.json';shutil.copy2(args.movie,movie)
    # run_case holds the common capture lock; never acquire a second one here.
    result=subprocess.run([sys.executable,str(project/'tools/parity/run_case.py'),
        '--movie',str(movie),'--rom',str(args.rom.resolve()),'--artifacts',str(out/'artifacts'),
        '--actual-timeout','180'],cwd=project)
    raise SystemExit(result.returncode)


if __name__=='__main__':main()
