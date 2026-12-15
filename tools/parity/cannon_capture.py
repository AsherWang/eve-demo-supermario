"""Short native/ROM capture serialized with all other GPU workers."""
import argparse
import os
import shutil
import subprocess
from pathlib import Path
from common import load_movie, tool_path
from world23_capture_lock import capture_lock

ROOT=Path(__file__).resolve().parents[2]


def run(movie_path,out,rom,native_bin):
    movie=load_movie(movie_path)
    if (movie['world'],movie['level'])!=(5,2):raise ValueError('5-2 short probe required')
    out.mkdir(parents=True,exist_ok=True);project=out/'source';project.mkdir()
    for name in ['main.nut','config.nut']:shutil.copy2(ROOT/name,project/name)
    for name in ['scripts','assets']:shutil.copytree(ROOT/name,project/name)
    shutil.copytree(native_bin,project/'native/bin')
    main=project/'main.nut';s=main.read_text().replace('initializeWorld52Parity(game);',
        'initializeWorld52Parity(game);initializeCannons(game,game.world52Random,ROM_WORLD_5_2_METATILES);')
    main.write_text(s)
    ref=out/'reference'/movie['name'];actual=out/'actual'/movie['name']
    python=os.sys.executable;parity=ROOT/'tools/parity'
    with capture_lock('ground cannon six-gate short probe',wait_seconds=1800):
        subprocess.run([python,str(parity/'run_reference.py'),'--movie',str(movie_path),
            '--rom',str(rom),'--output',str(ref)],check=True)
        subprocess.run([python,str(parity/'run_actual.py'),'--project',str(project),
            '--movie',str(movie_path),'--output',str(actual),'--eve',str(tool_path('eve'))],check=True)
        run_reports(movie_path,out,rom)
    return out

def run_reports(movie_path,out,rom):
    # run_case's CLI also acquires the GPU lock; call its main under our lock.
    from run_case import main
    previous=os.sys.argv
    try:
        os.sys.argv=['run_case','--movie',str(movie_path),'--rom',str(rom),'--artifacts',str(out),'--skip-runs']
        return main()
    finally:os.sys.argv=previous


if __name__=='__main__':
    p=argparse.ArgumentParser(description=__doc__);p.add_argument('--movie',type=Path,required=True)
    p.add_argument('--rom',type=Path,required=True);p.add_argument('--output',type=Path,required=True)
    p.add_argument('--native-bin',type=Path,required=True)
    a=p.parse_args();run(a.movie.resolve(),a.output.resolve(),a.rom.resolve(),a.native_bin.resolve())
