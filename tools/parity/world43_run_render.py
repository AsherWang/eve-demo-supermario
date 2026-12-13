"""Freeze and capture native frames against an existing identical original movie.

This is a strict frame diagnostic, not a replacement for six-gate acceptance.
"""
import argparse,json,shutil,subprocess,sys,hashlib
from pathlib import Path
from world23_capture_lock import capture_lock
ROOT=Path(__file__).resolve().parents[2]
def main():
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument('--movie',type=Path,required=True)
    p.add_argument('--reference',type=Path,required=True)
    p.add_argument('--output',type=Path,required=True)
    a=p.parse_args();out=a.output.resolve();out.mkdir(parents=True,exist_ok=False)
    m=json.loads(a.movie.read_text());m['capture_frames']=list(range(m['frames']))
    movie=out/'movie.json';movie.write_text(json.dumps(m,indent=2)+'\n',encoding='utf-8',newline='\n')
    ref=a.reference.resolve();manifest=json.loads((ref/'manifest.json').read_text())
    if manifest['movie_sha256']!=hashlib.sha256(movie.read_bytes()).hexdigest():
        raise ValueError('Reference movie differs from expanded capture movie')
    if any(not (ref/'frames'/f'frame-{f:06d}.png').is_file() for f in range(m['frames'])):
        raise ValueError('Reference frames incomplete')
    frozen=out/'frozen-project';frozen.mkdir()
    for name in ('main.nut','config.nut'):shutil.copy2(ROOT/name,frozen/name)
    for name in ('scripts','assets','native/bin'):
        shutil.copytree(ROOT/name,frozen/name)
    print('Runtime frozen before GPU wait: '+str(frozen),flush=True)
    with capture_lock('world43-render',wait_seconds=600):
        subprocess.run([sys.executable,str(ROOT/'tools/parity/run_actual.py'),
            '--movie',str(movie),'--output',str(out/'actual'),'--project',str(frozen),
            '--timeout','600'],cwd=ROOT,check=True)
    return subprocess.call([sys.executable,str(ROOT/'tools/parity/compare_frames.py'),
        '--reference',str(ref/'frames'),'--actual',str(out/'actual/frames'),
        '--output',str(out/'reports')],cwd=ROOT)
if __name__=='__main__':raise SystemExit(main())
