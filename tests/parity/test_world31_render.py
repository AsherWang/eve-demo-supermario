"""Native render coordinates against captured ROM OAM; no GPU required."""
import hashlib
import json
import os
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / 'tools/parity'))
from common import expand_input_masks, tool_path


class World31RenderTests(unittest.TestCase):
    def test_castle_flag_and_visible_background_erase(self):
        fixture = json.loads((ROOT / 'tests/fixtures/world31_finish_render.json').read_text())
        movie = json.loads((ROOT / 'tests/parity/movies/world-3-1-contact-clear.json').read_text())
        source = '''
eve_init <- function() {};eve_update <- function(dt) {};eve_render <- function() {};eve_quit <- function() {};
dofile("main.nut");loadTexture=function(path){return path;};loadAssets();PARITY_MOVIE_ENABLED=false;
local g=createGame();startLevel(g,3,1);initializeWorld31Parity(g);
g.player.parityOriginFriction=true;parityInitialize(g);
worldTexture=function(g,texture,x,y,w,h) {
    if(texture!="assets/scenery/castle-flag.png") throw "wrong castle flag texture";
    print("CASTLE_FLAG "+g.parity.frame+" "+(x-visualCameraX(g)).tointeger()+" "+y.tointeger()+"\\n");
};
local masks=MASKS,erases=ERASES,anims=ANIMS;
for(local f=0;f<masks.len();f+=1) {
    g.parity.frame=f;g.parity.eventSequence=0;g.parity.inputMask=masks[f];parityApplyMask(g,masks[f]);
    if(f==0) g.nesFrameCounter=(g.nesFrameCounter+1)&255;else simulateFixed(g,FIXED_DT);
    g.input.jumpQueued=false;g.input.fireQueued=false;g.input.resetQueued=false;
    foreach(row in erases) if(f==row[0] && g.bump.backgroundErasePending!=row[1])
        throw "background erase must follow the captured PPU write";
    foreach(row in anims) if(f==row[0] &&
        (g.player.playerAnimTimer!=row[1] || g.player.playerAnimTimerSet!=row[2] ||
         g.player.playerAnimCtrl!=row[3])) throw "flag contact animation must match ROM timing";
    if(f>=1810 && f<1955) drawCastle(g);
}
print("WORLD31_FINISH_COMPLETE\\n");
'''.replace('MASKS', json.dumps(expand_input_masks(movie)[:1955])).replace(
            'ERASES', json.dumps(fixture['pending_erase_rows'])).replace('ANIMS', json.dumps(fixture['flag_animation_rows']))
        eve = Path(os.environ.get('EVE_EXE', str(tool_path('eve'))))
        self.assertTrue(eve.is_file(), 'EVE_EXE must point to the native Squirrel runtime')
        with tempfile.TemporaryDirectory() as directory:
            script = Path(directory) / 'world31-finish.nut'
            script.write_text(source)
            result = subprocess.run([str(eve), 'run', '--no-window', '-r', str(script)],
                                    cwd=ROOT, capture_output=True, text=True, timeout=90)
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
        self.assertIn('WORLD31_FINISH_COMPLETE', result.stdout)
        actual = [list(map(int, line.split()[1:])) for line in result.stdout.splitlines()
                  if line.startswith('CASTLE_FLAG ')]
        self.assertEqual(actual, fixture['castle_flag_rows'])

    def test_floating_scores_against_rom_oam(self):
        fixture = json.loads((ROOT / 'tests/fixtures/world31_floating_score_oam.json').read_text())
        movie_path = ROOT / 'tests/parity/movies/world-3-1-contact-clear.json'
        self.assertEqual(hashlib.sha256(movie_path.read_bytes()).hexdigest(), fixture['movie_sha256'])
        masks = expand_input_masks(json.loads(movie_path.read_text()))[:1250]
        source = '''
eve_init <- function() {};eve_update <- function(dt) {};eve_render <- function() {};eve_quit <- function() {};
dofile("main.nut");loadTexture=function(path){return path;};loadAssets();PARITY_MOVIE_ENABLED=false;
local g=createGame();startLevel(g,3,1);initializeWorld31Parity(g);
g.player.parityOriginFriction=true;parityInitialize(g);
local opaque={getPixelA=function(x,y){return 1.0;}};
local transparent={getPixelA=function(x,y){return 0.0;}};
local covers=[{key=0x40,dx=4.0,dy=2.0,rows=255,pixels=opaque}];
if(!floatingScorePixelCovered(4,2,0x48,covers) ||
   floatingScorePixelCovered(3,2,0x48,covers) ||
   floatingScorePixelCovered(4,1,0x48,covers)) throw "score overlap bounds";
covers[0].key=0x48;
if(floatingScorePixelCovered(4,2,0x48,covers) ||
   !floatingScorePixelCovered(8,2,0x48,covers)) throw "score half-cell priority";
covers[0].key=0x4c;
if(floatingScorePixelCovered(8,2,0x48,covers)) throw "later OAM cannot cover score";
covers[0].key=0x40;covers[0].rows=254;
if(floatingScorePixelCovered(4,2,0x48,covers) ||
   !floatingScorePixelCovered(4,3,0x48,covers)) throw "overflowed cover scanline";
covers[0].pixels=transparent;
if(floatingScorePixelCovered(4,3,0x48,covers)) throw "transparent cover texel";
// Outside 3-1 the shared draw entry must retain its original coordinates,
// including the status-bar carry boundary and either shell collision height.
foreach(world in [1,2,3]) foreach(level in [1,2,3,4]) {
    if((world==3 && level==1) || (world==1 && level==3)) continue;
    foreach(height in [14,24]) foreach(y in [23.0,24.0,108.0]) {
        local score={owner={kind="koopa",state="shell",height=height},displayY=y};
        if(floatingScoreDrawY({world=world,level=level},score)!=y-(y<24.0?8.0:7.0))
            throw "floating score changed outside World 3-1";
    }
}
local masks=MASKS;
for(local f=0;f<masks.len();f+=1) {
    g.parity.frame=f;g.parity.eventSequence=0;g.parity.inputMask=masks[f];parityApplyMask(g,masks[f]);
    if(f==0) g.nesFrameCounter=(g.nesFrameCounter+1)&255;else simulateFixed(g,FIXED_DT);
    g.input.jumpQueued=false;g.input.fireQueued=false;g.input.resetQueued=false;
    foreach(s in g.floatingScores) if(s.age>0 && s.control==1) {
        local slot=s.owner.slot>=0?s.owner.slot:s.owner.erasedSlot;
        print("SCORE_OAM "+f+" "+world21OamOffset(g,slot)+" "+s.x.tointeger()+" "+floatingScoreDrawY(g,s).tointeger()+"\\n");
    }
}
print("WORLD31_RENDER_TRACE_COMPLETE\\n");
'''.replace('MASKS', json.dumps(masks))
        eve = Path(os.environ.get('EVE_EXE', str(tool_path('eve'))))
        self.assertTrue(eve.is_file(), 'EVE_EXE must point to the native Squirrel runtime')
        with tempfile.TemporaryDirectory() as directory:
            script = Path(directory) / 'world31-render.nut'
            script.write_text(source)
            result = subprocess.run([str(eve), 'run', '--no-window', '-r', str(script)],
                                    cwd=ROOT, capture_output=True, text=True, timeout=90)
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
        self.assertIn('WORLD31_RENDER_TRACE_COMPLETE', result.stdout)
        actual = [list(map(int, line.split()[1:])) for line in result.stdout.splitlines()
                  if line.startswith('SCORE_OAM ')]
        self.assertEqual(actual, fixture['rows'])


if __name__ == '__main__':
    unittest.main()
