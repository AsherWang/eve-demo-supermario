"""Independent World2 regression; never writes production or canonical references."""
import argparse, hashlib, json, os, shutil, subprocess, sys
from pathlib import Path
ROOT=Path(__file__).resolve().parents[2]
OUT=ROOT/'local-parity/world2-main4f50b19-regression'
FROZEN=OUT/'frozen'
MAIN=Path('D:/workspace/eve-demos/super-mario')
CASES=['world-2-2-strict-clear','world-2-3-strict-clear','world-2-4-original-clear']
def digest(p): return hashlib.sha256(p.read_bytes()).hexdigest()
def save(p,v):
    p.parent.mkdir(parents=True,exist_ok=True)
    p.write_text(json.dumps(v,indent=2)+'\n',encoding='utf-8')
def run(args,accepted=(0,)):
    print('+',subprocess.list2cmdline(list(map(str,args))),flush=True)
    r=subprocess.run(list(map(str,args)),cwd=FROZEN)
    if r.returncode not in accepted: raise RuntimeError(f'exit {r.returncode}')
    return r.returncode

def prepare():
    OUT.mkdir(parents=True,exist_ok=False)
    FROZEN.mkdir()
    for name in ('main.nut','config.nut'): shutil.copy2(ROOT/name,FROZEN/name)
    for name in ('scripts','assets','native/bin','tools','tests/parity/movies','roms'):
        if (ROOT/name).exists(): shutil.copytree(ROOT/name,FROZEN/name)
    hashes={str(p.relative_to(FROZEN)).replace('\\','/'):digest(p) for p in FROZEN.rglob('*') if p.is_file() and '__pycache__' not in p.parts}
    save(OUT/'freeze.json',dict(commit=subprocess.check_output(['git','rev-parse','HEAD'],cwd=ROOT,text=True).strip(),main='4f50b19e7f863c2d7202af44f3ca36b73c4647f1',files=hashes))
    for case in CASES:
        movie=FROZEN/f'tests/parity/movies/{case}.json'
        ref=MAIN/'local-parity/reference'/case
        manifest=json.loads((ref/'manifest.json').read_text())
        assert digest(movie)==manifest['movie_sha256'],case
        # Local copies permit run_case extraction without touching canonical data.
        shutil.copytree(ref,OUT/'reference'/case)
        save(OUT/f'canonical-{case}.json',dict(path=str(ref),movie_sha256=digest(movie),files={str(p.relative_to(ref)):digest(p) for p in ref.rglob('*') if p.is_file()}))
    print('FROZEN',flush=True)

def cpu():
    results={}
    for case in CASES:
        actual=OUT/'cpu'/case
        movie=FROZEN/f'tests/parity/movies/{case}.json'
        run([sys.executable,FROZEN/'tools/parity/run_strict_simulation.py','--movie',movie,'--output',actual])
        checks={}
        for tool,refname,actname in [('compare_states.py','state.jsonl','state.jsonl'),('compare_events.py','events-semantic.jsonl','events.jsonl')]:
            checks[tool]=run([sys.executable,FROZEN/'tools/parity'/tool,'--reference',OUT/'reference'/case/refname,'--actual',actual/actname,'--output',actual/'reports'],(0,1))
        results[case]=checks
    save(OUT/'cpu-summary.json',results)
    print(json.dumps(results),flush=True)

def native(case):
    sys.path.insert(0,str(FROZEN/'tools/parity'))
    from world23_capture_lock import capture_lock
    import run_case
    movie=FROZEN/f'tests/parity/movies/{case}.json'
    with capture_lock('world2-regression-'+case,wait_seconds=1200):
        run([sys.executable,FROZEN/'tools/parity/run_actual.py','--movie',movie,'--output',OUT/'actual'/case,'--project',FROZEN,'--timeout','1200'])
        sys.argv=['run_case','--rom',str(FROZEN/'roms/Super Mario Bros. (World).nes'),'--movie',str(movie),'--artifacts',str(OUT),'--skip-runs']
        result=run_case.main()
    print('LOCK_RELEASED',case,'exit',result,flush=True)
    return result
if __name__=='__main__':
    p=argparse.ArgumentParser();p.add_argument('mode',choices=['prepare','cpu','native']);p.add_argument('--case',choices=CASES);a=p.parse_args()
    if a.mode=='prepare': prepare()
    elif a.mode=='cpu': cpu()
    else: sys.exit(native(a.case))
