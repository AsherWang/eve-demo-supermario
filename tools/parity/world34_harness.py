"""Isolated integration snapshot; never edits shared runtime in the checkout.

World 4-1 loader is deliberately not stubbed: replay ends on its load request.
The replacements are integration hooks, not player/actor state overrides.
"""
from pathlib import Path
import shutil
import subprocess

ROOT = Path(__file__).resolve().parents[2]

def prepare(folder, visual=False):
    folder = Path(folder).resolve()
    folder.mkdir(parents=True, exist_ok=False)
    shutil.copy2(ROOT / 'main.nut', folder / 'main.nut')
    shutil.copytree(ROOT / 'scripts', folder / 'scripts')
    # Headless loadTexture is stubbed; no assets or ROM need copying.
    for path in [folder / 'main.nut', * (folder / 'scripts').glob('*.nut')]:
        if path.name.startswith('world'): continue
        source = path.read_text(encoding='utf-8')
        source = source.replace('world24', 'world34').replace('World24', 'World34')
        if path.name == 'level_data.nut':
            source = source.replace('{world=2, stage=4, load=function(g) {startWorld34(g);}}',
                                    '{world=3, stage=4, load=function(g) {startWorld34(g);}}')
        if path.name == 'main.nut':
            source=source.replace('    parityInitialize(game);',
                '    if(parityIsEnabled() && PARITY_START_WORLD==3 && PARITY_START_LEVEL==4) startLevel(game,3,4);\n    parityInitialize(game);')
        path.write_text(source, encoding='utf-8', newline='\n')
    if visual:
        shutil.copy2(ROOT/'config.nut', folder/'config.nut')
        shutil.copytree(ROOT/'assets', folder/'assets')
        native=ROOT/'native/bin'
        if not native.exists():
            common=Path(subprocess.check_output(['git','rev-parse','--git-common-dir'],cwd=ROOT,text=True).strip())
            if not common.is_absolute():common=ROOT/common
            native=common.resolve().parent/'native/bin'
        if native.exists():
            shutil.copytree(native, folder/'native/bin')
    return folder

PRELUDE = '''eve_init <- function() {};eve_update <- function(dt) {};eve_render <- function() {};eve_quit <- function() {};
dofile("main.nut");loadTexture=function(path){return path;};
loadAssets();loadWorld13Assets();loadWorld14Assets();loadWorld34Assets();
PARITY_MOVIE_ENABLED=false;
'''
