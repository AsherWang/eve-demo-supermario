"""Native 3-2 diagnostic using integrated runtime hooks and an immutable copy.

No gameplay replacements; no edits to shared files in the checkout. A prefix
movie is rendering diagnostics only, never a whole-level acceptance result.
"""
import shutil
import subprocess
import sys
import json
from pathlib import Path
import run_actual
from world23_capture_lock import capture_lock

ROOT=Path(__file__).resolve().parents[2]

def require_world32(movie):
    if (movie.get('world'),movie.get('level'))!=(3,2):raise ValueError('World 3-2 only')
    return 3,2

if __name__=='__main__':
    if '--project' in sys.argv:raise SystemExit('Uses an immutable local integration snapshot')
    output=Path(sys.argv[sys.argv.index('--output')+1]).resolve()
    output.mkdir(parents=True,exist_ok=False)
    project=output/'integration-project';project.mkdir()
    for name in ('main.nut','config.nut'):shutil.copy2(ROOT/name,project/name)
    for name in ('scripts','assets'):shutil.copytree(ROOT/name,project/name)
    if '--stage-render-hooks' in sys.argv:
        sys.argv.remove('--stage-render-hooks')
        render=project/'scripts/render.nut';source=render.read_text(encoding='utf-8')
        replacements={
            'assets.scenery.flagShaft':'(isWorld32(g)?world32FlagpoleTexture(false):assets.scenery.flagShaft)',
            'assets.scenery.flagBall':'(isWorld32(g)?world32FlagpoleTexture(true):assets.scenery.flagBall)',
            'local texture = isWorld22Water(g)?assets.world22.coins[phase]':
                'local texture = isWorld32(g)?world32CoinTexture(g):isWorld22Water(g)?assets.world22.coins[phase]',
        }
        for before,after in replacements.items():
            if source.count(before)!=1:raise RuntimeError('render hook no longer unique: '+before)
            source=source.replace(before,after)
        render.write_text(source,encoding='utf-8',newline='\n')
        (output/'stage-render-hooks.json').write_text(json.dumps(replacements,indent=2)+'\n',encoding='utf-8')
    if '--stage-animation-hook' in sys.argv:
        sys.argv.remove('--stage-animation-hook')
        simulation=project/'scripts/simulation.nut'
        source=simulation.read_text(encoding='utf-8')
        before='        p.playerAnimTimerSet = 4;'
        after='        p.playerAnimTimerSet = isWorld32(g)?world32FlagAnimationTimer(g):4;'
        if source.count(before)!=1:raise RuntimeError('flag animation hook no longer unique')
        simulation.write_text(source.replace(before,after),encoding='utf-8',newline='\n')
        (output/'stage-animation-hook.json').write_text(json.dumps({before:after})+'\n')
    if '--stage-transition-render-hooks' in sys.argv:
        sys.argv.remove('--stage-transition-render-hooks')
        render=project/'scripts/render.nut';source=render.read_text(encoding='utf-8')
        replacements={
            'g.state == "levelComplete" && g.level != 3 && !isWorld22(g)':
                'g.state == "levelComplete" && g.level != 3 && !isWorld22(g) && !isWorld32(g)',
            '            if(isWorld31(g) || isWorld32(g)) screenRect(0,0,256,240,0,0,0);':
                '            if(isWorld31(g) || isWorld32(g) || isWorld33(g)) screenRect(0,0,256,240,0,0,0);',
        }
        for before,after in replacements.items():
            if source.count(before)!=1:raise RuntimeError('transition render hook no longer unique: '+before)
            source=source.replace(before,after)
        render.write_text(source,encoding='utf-8',newline='\n')
        (output/'stage-transition-render-hooks.json').write_text(json.dumps(replacements,indent=2)+'\n')
    common=Path(subprocess.check_output(['git','rev-parse','--git-common-dir'],cwd=ROOT,text=True).strip())
    if not common.is_absolute():common=ROOT/common
    native=common.resolve().parent/'native/bin'
    if native.exists():shutil.copytree(native,project/'native/bin')
    sys.argv.extend(['--project',str(project)])
    run_actual.require_supported_stage=require_world32
    with capture_lock('world32-native',wait_seconds=1800):
        raise SystemExit(run_actual.main())
