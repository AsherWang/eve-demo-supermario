"""Freeze a World 4-4 integration snapshot, then run unchanged strict six gates.
Shared dispatch changes live only in the ignored snapshot, pending parent integration.
The six comparators, tolerances, full movie and producers remain unchanged.
"""
import argparse
import hashlib
import json
import os
from pathlib import Path
import shutil
import subprocess
import sys
from world44_harness import ROOT, prepare


def main():
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument('--rom',type=Path,required=True)
    p.add_argument('--movie',type=Path,required=True)
    p.add_argument('--output',type=Path,required=True)
    p.add_argument('--mode',choices=['case','reference'],default='case')
    p.add_argument('--timeout',type=float,default=240)
    args=p.parse_args()
    out=args.output.resolve();out.mkdir(parents=True,exist_ok=False)
    runtime=prepare(out/'runtime',visual=True)
    shutil.copytree(ROOT/'tools',runtime/'tools',ignore=shutil.ignore_patterns('__pycache__'))
    common=runtime/'tools/parity/common.py'
    source=common.read_text();source=source.replace("world==3 and stage in (1,2,3,4)","world==4 and stage==4 or world==3 and stage in (1,2,3,4)")
    common.write_text(source,newline='\n')
    reference=runtime/'tools/parity/run_reference.py'
    source=reference.read_text();source=source.replace('def build_movie_origin_lua(movie: dict) -> str:', 'def build_movie_origin_lua(movie: dict) -> str:\n    if (movie.get("world"),movie.get("level"))==(4,4):\n        from world44_reference import build_world44_origin_lua\n        return build_world44_origin_lua(movie.get("checkpoint_page",0))')
    reference.write_text(source,newline='\n')
    movie=out/'movie.json';shutil.copy2(args.movie,movie)
    manifest={str(f.relative_to(runtime)).replace(chr(92),'/'):hashlib.sha256(f.read_bytes()).hexdigest()
              for f in runtime.rglob('*') if f.is_file()}
    (out/'frozen-files.json').write_text(json.dumps(manifest,indent=2)+'\n',newline='\n')
    env=os.environ.copy()
    if args.mode=='reference':
        # Direct producer needs an outer lock; run_case already owns its lock.
        from world23_capture_lock import capture_lock
        command=[sys.executable,str(reference),'--rom',str(args.rom.resolve()),'--movie',str(movie),'--output',str(out/'reference')]
        with capture_lock('world44-reference',wait_seconds=1800):
            result=subprocess.run(command,cwd=runtime,env=env)
    else:
        command=[sys.executable,str(runtime/'tools/parity/run_case.py'),'--rom',str(args.rom.resolve()),'--movie',str(movie),'--artifacts',str(out/'artifacts'),'--actual-timeout',str(args.timeout)]
        result=subprocess.run(command,cwd=runtime,env=env)
    (out/'command.json').write_text(json.dumps(command,indent=2)+'\n',newline='\n')
    return result.returncode
if __name__=='__main__': raise SystemExit(main())
