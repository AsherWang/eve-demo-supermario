import hashlib
import json
from pathlib import Path
import re
import sys
import unittest
ROOT=Path(__file__).resolve().parents[2]
sys.path.insert(0,str(ROOT/'tools/parity'))
from world33_reference import build_world33_origin_lua

class World33DataTests(unittest.TestCase):
    def test_streams(self):
        manifest=json.loads((ROOT/'assets/world33/manifest.json').read_text())
        source=(ROOT/'scripts/generated/world33_data.nut').read_text()
        for name,address,size in [('AREA','0xa46b',99),('ENEMIES','0x9e59',37)]:
            record=manifest['streams'][name]
            data=bytes(json.loads(re.search(name+r' <- (\[.*?\]);',source,re.S)[1]))
            self.assertEqual((record['cpu_address'],len(data)),(address,size))
            self.assertEqual(hashlib.sha256(data).hexdigest(),record['sha256'])
    def test_map_provenance(self):
        m=json.loads((ROOT/'assets/world33/map-manifest.json').read_text())
        p=ROOT/m['output']
        self.assertEqual(hashlib.sha256(p.read_bytes()).hexdigest(),m['output_sha256'])
        self.assertEqual((m['world'],m['stage'],m['area_pointer']),(3,3,32))
        self.assertTrue(m['fixture_player_above_terrain'])
        for name in ['METATILES','BLOCKS']:
            cols=json.loads(re.search(name+r' <- (\[.*?\]);',p.read_text(),re.S)[1])
            self.assertEqual(len(cols),164)
            self.assertTrue(all(len(c)==13 for c in cols))
            if name=='METATILES':
                self.assertEqual(cols[151][0:2],[36,37])
                for meta in {v for c in cols for v in c}:
                    self.assertTrue((ROOT/f'assets/world33/metatile-{meta}.png').is_file())
    def test_night_ground_palette_assets(self):
        from PIL import Image
        self.assertEqual(Image.open(ROOT/'assets/world33/metatile-22.png').tobytes(),
                            Image.open(ROOT/'assets/world13/metatile-22.png').tobytes())
        self.assertEqual(Image.open(ROOT/'assets/world33/platform.png').tobytes(),
                         Image.open(ROOT/'assets/world13/platform.png').tobytes())
    def test_origin_does_not_patch_route(self):
        source=build_world33_origin_lua()
        self.assertIn('0x075f,2,ram',source)
        self.assertIn('0x0760,2,ram',source)
        self.assertNotIn('emu.write',source.split('elseif selected')[1])
        with self.assertRaises(ValueError):build_world33_origin_lua(10)
    def test_movie_controller_only(self):
        m=json.loads((ROOT/'tests/parity/movies/world-3-3-gameplay-clear.json').read_text())
        self.assertEqual((m['world'],m['level'],m['frames']),(3,3,1773))
        for event in m['inputs']:
            self.assertEqual(set(event),{'port','start','end','buttons'})
            self.assertTrue(set(event['buttons'])<={'a','b','right'})
if __name__=='__main__':unittest.main()
