"""Freeze a World 5-4 integration snapshot, then run unchanged strict six gates.
All stage dispatch is integrated in this worktree; snapshots isolate mutable outputs.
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
from world54_harness import ROOT, prepare


def main():
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument('--rom',type=Path,required=True)
    p.add_argument('--movie',type=Path,required=True)
    p.add_argument('--output',type=Path,required=True)
    p.add_argument('--reuse-reference',type=Path)
    p.add_argument('--mode',choices=['case','reference'],default='case')
    p.add_argument('--timeout',type=float,default=240)
    args=p.parse_args()
    out=args.output.resolve();out.mkdir(parents=True,exist_ok=False)
    runtime=prepare(out/'runtime',visual=True)
    shutil.copytree(ROOT/'tools',runtime/'tools',ignore=shutil.ignore_patterns('__pycache__'))
    runner=runtime/'tools/parity/run_case.py'
    runner.write_text(runner.read_text(encoding="utf-8").replace("with capture_lock('strict-six-gate-case'):","with capture_lock('strict-six-gate-case',wait_seconds=1800):"),encoding='utf-8',newline='\n')
    movie=out/'movie.json';shutil.copy2(args.movie,movie)
    manifest={str(f.relative_to(runtime)).replace(chr(92),'/'):hashlib.sha256(f.read_bytes()).hexdigest()
              for f in runtime.rglob('*') if f.is_file()}
    (out/'frozen-files.json').write_text(json.dumps(manifest,indent=2)+'\n',encoding='utf-8',newline='\n')
    env=os.environ.copy()
    from common import tool_path
    env['EVE_EXE']=str(tool_path('eve').resolve())
    env['MESEN_AGENT']=str(tool_path('mesen').resolve())
    if args.reuse_reference:
        from common import sha256_file
        from world23_capture_lock import capture_lock
        data=json.loads(movie.read_text(encoding='utf-8'))
        old=json.loads((args.reuse_reference/'manifest.json').read_text(encoding='utf-8'))
        if old['movie_sha256']!=sha256_file(movie) or old['rom_sha256']!=sha256_file(args.rom):
            raise ValueError('Reference identity mismatch')
        old_runtime=args.reuse_reference.resolve().parents[2]/'runtime'
        for relative in ['tools/parity/run_reference.py','tools/parity/world54_reference.py',
                         'tools/parity/continuous_reference_video.py']:
            if sha256_file(old_runtime/relative)!=sha256_file(runtime/relative):
                raise ValueError('Reference producer changed: '+relative)
        reference_out=out/'artifacts/reference'/data['name']
        reference_out.parent.mkdir(parents=True,exist_ok=True)
        shutil.copytree(args.reuse_reference,reference_out)
        command=[sys.executable,str(runtime/'tools/parity/run_actual.py'),'--movie',str(movie),'--output',str(out/'artifacts/actual'/data['name']),'--project',str(runtime),'--timeout',str(args.timeout)]
        with capture_lock('world54-native-retry',wait_seconds=1800):
            result=subprocess.run(command,cwd=runtime,env=env)
        if result.returncode:return result.returncode
        # Report reconstruction also renders PCM through Mesen. Reacquire the
        # shared lock with the full queue window, without the CLI's 120s limit
        # and without nesting locks around run_case's __main__ wrapper.
        runner="import sys;sys.path.insert(0,'tools/parity');import run_case;from world23_capture_lock import capture_lock\nwith capture_lock('world54-six-gate-reports',wait_seconds=1800):\n raise SystemExit(run_case.main())"
        command=[sys.executable,'-c',runner,'--rom',str(args.rom.resolve()),'--movie',str(movie),'--artifacts',str(out/'artifacts'),'--skip-runs']
        result=subprocess.run(command,cwd=runtime,env=env)
    elif args.mode=='reference':
        # Direct producer needs an outer lock; run_case already owns its lock.
        from world23_capture_lock import capture_lock
        command=[sys.executable,str(runtime/'tools/parity/run_reference.py'),'--rom',str(args.rom.resolve()),'--movie',str(movie),'--output',str(out/'reference')]
        with capture_lock('world54-reference',wait_seconds=1800):
            result=subprocess.run(command,cwd=runtime,env=env)
    else:
        command=[sys.executable,str(runtime/'tools/parity/run_case.py'),'--rom',str(args.rom.resolve()),'--movie',str(movie),'--artifacts',str(out/'artifacts'),'--actual-timeout',str(args.timeout)]
        result=subprocess.run(command,cwd=runtime,env=env)
    (out/'command.json').write_text(json.dumps(command,indent=2)+'\n',encoding='utf-8',newline='\n')
    return result.returncode
if __name__=='__main__': raise SystemExit(main())
