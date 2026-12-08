"""Compare landing and continuous-entry Koopa motion with recorded ROM RAM."""
import hashlib
import json
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / 'tools/parity'))
from common import expand_input_masks, tool_path


class World31EnemyMotionTests(unittest.TestCase):
    def test_original_koopa_motion(self):
        fixture = json.loads((ROOT / 'tests/fixtures/world31_enemy_motion.json').read_text())
        movie = ROOT / 'tests/parity/movies/world-3-1-contact-clear.json'
        self.assertEqual(hashlib.sha256(movie.read_bytes()).hexdigest(), fixture['movie_sha256'])
        source = r'''
eve_init<-function(){};eve_update<-function(dt){};eve_render<-function(){};eve_quit<-function(){};
dofile("main.nut");loadTexture=function(path){return path;};loadAssets();PARITY_MOVIE_ENABLED=false;
local g=createGame();startLevel(g,3,1);initializeWorld31Parity(g);
g.player.parityOriginFriction=true;parityInitialize(g);local masks=MASKS;
for(local f=0;f<masks.len();f+=1) {
 g.parity.frame=f;parityApplyMask(g,masks[f]);
 if(f==0)g.nesFrameCounter=(g.nesFrameCounter+1)&255;else simulateFixed(g,FIXED_DT);
 g.input.jumpQueued=false;g.input.fireQueued=false;g.input.resetQueued=false;
 if((f>=1248 && f<=1269) || (f>=2157 && f<=2192))
  foreach(e in g.goombas) if(e.alive && e.awake && e.slot==0 && e.kind=="koopa")
   print("MOTION "+f+" "+e.x+" "+e.y+" "+floor(e.vx/NES_FRAME_RATE*16.0)+"\n");
}
print("MOTION_COMPLETE\n");
'''.replace('MASKS', json.dumps(expand_input_masks(json.loads(movie.read_text()))))
        with tempfile.TemporaryDirectory() as directory:
            script = Path(directory) / 'motion.nut'
            script.write_text(source, encoding='utf-8', newline='\n')
            result = subprocess.run([str(tool_path('eve')), 'run', '--no-window', '-r', str(script)],
                                    cwd=ROOT, capture_output=True, text=True, timeout=90)
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
        self.assertIn('MOTION_COMPLETE', result.stdout)
        actual = [list(map(float, line.split()[1:])) for line in result.stdout.splitlines()
                  if line.startswith('MOTION ')]
        self.assertEqual(actual, fixture['rows'])


if __name__ == '__main__':
    unittest.main()
