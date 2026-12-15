"""Isolated integration snapshot; never edits shared runtime in the checkout.

All stage dispatch comes from the parent-integrated main runtime.
Snapshots only isolate mutable outputs; no runtime replacement is performed.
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
loadAssets();loadWorld13Assets();loadWorld14Assets();loadWorld54Assets();
PARITY_MOVIE_ENABLED=false;
'''
