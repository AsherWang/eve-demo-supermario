"""Freeze 4-2 plus explicit local dispatch hooks, then run unmodified six gates.

Parent owns shared dispatch. This prepares reviewable hooks only in a new local
snapshot; it does not modify shared checkout files or tolerances.
"""
from __future__ import annotations
import argparse
import hashlib
import json
from pathlib import Path
import shutil
import subprocess
import sys
from world42_harness import PRELUDE

ROOT=Path(__file__).resolve().parents[2]


def patch(path,old,new):
    text=path.read_text(encoding='utf-8')
    if old not in text:raise RuntimeError(f'missing integration anchor in {path}: {old}')
    path.write_text(text.replace(old,new),encoding='utf-8',newline='\n')


def freeze(out):
    project=out/'runtime';project.mkdir()
    for name in ('scripts','assets','tools','native/bin'):
        shutil.copytree(ROOT/name,project/name)
    for name in ('main.nut','config.nut'):
        shutil.copy2(ROOT/name,project/name)
    hooks=PRELUDE[PRELUDE.index('LEVEL_DATA.append'):]
    hooks += '''
local transition42=updateWorld42Transition;
updateWorld42Transition=function(g){
    local handled=transition42(g);
    g.world22Transition <- g.world42Transition;
    if(g.state=="playing") g.world42Transition.hudTimeReady=true;
    if(handled) {updatePlayerAnimationState(g,false);preparePlayerPresentation(g);}
    return handled;
};
'''
    (project/'scripts/world42_local_hooks.nut').write_text(hooks,encoding='utf-8')
    main=project/'main.nut'
    patch(main,'eve_init = function()',
        'dofile("scripts/world42.nut");\ndofile("scripts/world42_transition.nut");\ndofile("scripts/world42_local_hooks.nut");\n\neve_init = function()')
    patch(main,'startLevel(game,4,PARITY_START_LEVEL);',
        'startLevel(game,4,PARITY_START_LEVEL);\n        if(PARITY_START_LEVEL==2) initializeWorld42Parity(game);')
    common=project/'tools/parity/common.py'
    patch(common,'world==4 and stage==1','world==4 and (stage==1 or stage==2 and movie.get("origin")=="normal-entrance")')
    reference=project/'tools/parity/run_reference.py'
    patch(reference,'    require_supported_stage(movie)\n',
        '    require_supported_stage(movie)\n    if movie.get("world")==4 and movie.get("level")==2:\n        from world42_reference import build_world42_origin_lua\n        return build_world42_origin_lua()\n')
    render=project/'scripts/render.nut'
    patch(render,'function drawBackground(g) {',
        'function drawBackground(g) {\n    if(isWorld42(g)) return;')
    patch(render,'            if(isWorld22Water(g)) {',
        '            if(isWorld42(g)) {\n                local texture=world42TileTexture(g,tx,ty,tile);\n                if(texture!=null) worldTexture(g,texture,tx*16.0,ty*16.0,16,16);\n                continue;\n            }\n            if(isWorld22Water(g)) {')
    for file in (render,project/'scripts/parity.nut'):
        patch(file,'isWorld22(g) && "world22Transition" in g',
                   '(isWorld22(g) || isWorld42(g)) && "world22Transition" in g')
    patch(project/'scripts/parity.nut','isWorld22(g) && g.state=="world12Intro"',
          '(isWorld22(g) || isWorld42(g)) && g.state=="world12Intro"')
    files={str(p.relative_to(project)):hashlib.sha256(p.read_bytes()).hexdigest()
           for p in project.rglob('*') if p.is_file()}
    (out/'freeze.json').write_text(json.dumps(files,indent=2)+'\n',encoding='utf-8')
    return project


def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--movie',type=Path,required=True)
    parser.add_argument('--rom',type=Path,required=True)
    parser.add_argument('--output',type=Path,required=True)
    args=parser.parse_args()
    out=args.output.resolve();out.mkdir(parents=True,exist_ok=False)
    project=freeze(out)
    movie=out/'movie.json';shutil.copy2(args.movie,movie)
    # run_case holds the common capture lock; never acquire a second one here.
    result=subprocess.run([sys.executable,str(project/'tools/parity/run_case.py'),
        '--movie',str(movie),'--rom',str(args.rom.resolve()),'--artifacts',str(out/'artifacts'),
        '--actual-timeout','180'],cwd=project)
    raise SystemExit(result.returncode)


if __name__=='__main__':main()
