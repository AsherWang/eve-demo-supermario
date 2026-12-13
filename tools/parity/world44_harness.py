"""Isolated integration snapshot; never edits shared runtime in the checkout.

World 5-1 loader is deliberately not stubbed: replay ends on its load request.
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
    for path in [folder / 'main.nut', *(folder / 'scripts').glob('*.nut')]:
        if path.name.startswith('world'): continue
        source = path.read_text(encoding='utf-8')
        source = source.replace('world34', 'world44').replace('World34', 'World44')
        if path.name == 'main.nut':
            source=source.replace('dofile("scripts/world41.nut");','dofile("scripts/world41.nut");\ndofile("scripts/world44_entry51.nut");')
        if path.name == 'render.nut':
            source=source.replace('    if(isWorld41(g)) {screenRect', '    if(isWorld51(g)) {screenRect(0,0,256,240,146.0/255,144.0/255,1.0);return;}\n    if(isWorld41(g)) {screenRect')
            source=source.replace('            if(usesGroundObjectRuntime(g)) {', '            if(isWorld51(g)) {local texture=world51TileTexture(g,tx,ty,tile);if(texture!=null) worldTexture(g,texture,tx*16.0,ty*16.0,16,16);continue;}\n            if(usesGroundObjectRuntime(g)) {',1)
            source=source.replace('if(isWorld41(g) && "loadingWorldTransition"', 'if((isWorld41(g) || isWorld51(g)) && "loadingWorldTransition"')
        if path.name == 'simulation.nut':
            source=source.replace('(isWorld31(g) || isWorld32(g))) g.vramBufferAddrCtrl=10','(isWorld31(g) || isWorld32(g) || isWorld51(g))) g.vramBufferAddrCtrl=10')
        if path.name == 'level_data.nut':
            source=source.replace('LEVEL_DATA <- [','LEVEL_DATA <- [\n    {world=5,stage=1,checkpointPage=0,load=function(g) {startWorld51(g);}},')
            source=source.replace('{world=3, stage=4, checkpointPage=0, load=function(g) {startWorld44(g);}}',
                '{world=4, stage=4, checkpointPage=0, load=function(g) {startWorld44(g);}}')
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
loadAssets();loadWorld13Assets();loadWorld14Assets();loadWorld44Assets();
PARITY_MOVIE_ENABLED=false;
'''
