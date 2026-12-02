"""Run isolated 3-2 unit fixtures; never treat these as gameplay movies."""
import argparse
import subprocess
import sys
from pathlib import Path
ROOT=Path(__file__).resolve().parents[2]
sys.path.insert(0,str(ROOT/'tools/parity'))
from common import tool_path
from world32_harness import PRELUDE

def main():
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument('--output',type=Path,required=True);args=p.parse_args()
    out=args.output.resolve();out.mkdir(parents=True,exist_ok=False)
    script=out/'units.nut'
    script.write_text(PRELUDE+'\ndofile("tests/fixtures/world32_units.nut");\n',encoding='utf-8')
    result=subprocess.run([str(tool_path('eve')),'run','--no-window','-r',str(script)],
        cwd=ROOT,capture_output=True,text=True,timeout=120)
    (out/'engine.log').write_text(result.stdout+'\n'+result.stderr,encoding='utf-8')
    if result.returncode or 'WORLD32_UNITS_PASSED' not in result.stdout:
        raise RuntimeError('unit fixtures failed: '+str(out/'engine.log'))
    print('WORLD32_UNITS_PASSED (isolated fixtures, not a whole-level movie)')

if __name__=='__main__':main()
