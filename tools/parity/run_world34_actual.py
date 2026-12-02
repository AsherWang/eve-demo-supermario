"""Native diagnostic in an isolated integration snapshot; no shared source edits.

Until 4-1 loader integration, pass an explicit prefix movie ending at load request.
A prefix capture is diagnostic only and never whole-level strict acceptance.
"""
import sys
from pathlib import Path
import run_actual
from world34_harness import prepare
from world23_capture_lock import capture_lock

def require_world34(movie):
    if (movie.get('world'),movie.get('level'))!=(3,4):
        raise ValueError('World 3-4 only')
    return 3,4

if __name__=='__main__':
    if '--project' in sys.argv:
        raise SystemExit('Project is an isolated generated harness; do not override it')
    output=Path(sys.argv[sys.argv.index('--output')+1]).resolve()
    output.mkdir(parents=True,exist_ok=False)
    project=prepare(output/'integration-project',visual=True)
    sys.argv.extend(['--project',str(project)])
    run_actual.require_supported_stage=require_world34
    with capture_lock('world34-native'):
        raise SystemExit(run_actual.main())
