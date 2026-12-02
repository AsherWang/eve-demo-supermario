"""Capture full World 3-3 reference/native frames under the shared GPU lock."""
import argparse
import json
import hashlib
from pathlib import Path
import subprocess
import sys
from world23_capture_lock import capture_lock
from run_world33_reference import run as reference_run
ROOT=Path(__file__).resolve().parents[2]
def main():
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument('--movie',type=Path,required=True)
    p.add_argument('--rom',type=Path,required=True)
    p.add_argument('--output',type=Path,required=True)
    p.add_argument('--reference',type=Path,help='Reuse an existing complete reference capture')
    a=p.parse_args();out=a.output.resolve();out.mkdir(parents=True,exist_ok=False)
    m=json.loads(a.movie.read_text());m['capture_frames']=list(range(m['frames']))
    movie=out/'movie.json';movie.write_text(json.dumps(m,indent=2)+'\n')
    ref=a.reference.resolve() if a.reference else out/'reference'
    if a.reference:
        summary=json.loads((ref/'summary.json').read_text(encoding='utf-8'))
        expected_hash=hashlib.sha256(movie.read_bytes()).hexdigest()
        if summary['movie_sha256'] != expected_hash:
            raise ValueError('Reference capture configuration differs from the expanded movie')
        missing=[f for f in range(m['frames']) if not (ref/'frames'/f'frame-{f:06d}.png').is_file()]
        if missing:
            raise ValueError(f'Reference is incomplete: {len(missing)} missing frames')
    with capture_lock('world33-native',wait_seconds=600):
        if not a.reference:reference_run(movie,ref,a.rom.resolve())
        subprocess.run([sys.executable,str(ROOT/'tools/parity/run_actual.py'),
            '--movie',str(movie),'--output',str(out/'actual'),'--project',str(ROOT),
            '--timeout','600'],cwd=ROOT,check=True)
    result=subprocess.run([sys.executable,str(ROOT/'tools/parity/compare_frames.py'),
        '--reference',str(ref/'frames'),'--actual',str(out/'actual/frames'),
        '--output',str(out/'reports')],cwd=ROOT,check=False)
    return result.returncode
if __name__=='__main__':raise SystemExit(main())
