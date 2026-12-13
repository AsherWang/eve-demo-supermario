"""Freeze and run 18 entrance/handoff simulation cases; no full-route claim."""
import argparse
import json
from pathlib import Path
import subprocess
from common import tool_path,sha256_file
from warp_entry_case import prepare,freeze

def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--output',type=Path,required=True)
    args=parser.parse_args();out=args.output.resolve();frozen=prepare(out,False)
    freeze(out,frozen)
    result=subprocess.run([str(tool_path('eve')),'run','--no-window','-r',
        'tools/parity/warp_entry_test.nut'],cwd=frozen,capture_output=True,text=True,timeout=120)
    log=result.stdout+'\n'+result.stderr;(out/'log.txt').write_text(log,encoding='utf-8')
    entries=[line for line in log.splitlines() if line.startswith('WARP_ENTRY_PASS ')]
    handoffs=[line for line in log.splitlines() if line.startswith('WARP_HANDOFF_PASS ')]
    passed=result.returncode==0 and 'WARP_ENTRIES_OK' in log and len(entries)==9 and len(handoffs)==9
    report=dict(passed=passed,entrances=entries,handoffs=handoffs,
        freeze_sha256=sha256_file(out/'freeze.json'),log_sha256=sha256_file(out/'log.txt'),
        scope='Simulation of entrances and selected 4-2 pipe handoffs; not full routes')
    (out/'summary.json').write_text(json.dumps(report,indent=2)+'\n',encoding='utf-8')
    print(json.dumps(report));return 0 if passed else 1

if __name__=='__main__':raise SystemExit(main())
