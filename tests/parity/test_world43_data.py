import hashlib
import json
import re
import sys
import unittest
from pathlib import Path
ROOT=Path(__file__).resolve().parents[2]
sys.path.insert(0,str(ROOT/'tools/parity'))
from world43_reference import build_world43_origin_lua

class World43DataTests(unittest.TestCase):
    def test_streams(self):
        manifest=json.loads((ROOT/'assets/world43/manifest.json').read_text())
        source=(ROOT/'scripts/generated/world43_data.nut').read_text()
        for name,address,size in [('AREA','0xa88f',103),('ENEMIES','0x9fa9',37)]:
            record=manifest['streams'][name]
            data=bytes(json.loads(re.search(name+r' <- (\[.*?\]);',source,re.S)[1]))
            self.assertEqual((record['cpu_address'],len(data)),(address,size))
            self.assertEqual(hashlib.sha256(data).hexdigest(),record['sha256'])
    def test_map(self):
        m=json.loads((ROOT/'assets/world43/map-manifest.json').read_text())
        source=(ROOT/m['output']).read_bytes()
        self.assertEqual(hashlib.sha256(source).hexdigest(),m['output_sha256'])
        self.assertEqual((m['world'],m['stage'],m['area_pointer']),(4,3,44))
        cols=json.loads(re.search(r'METATILES <- (\[.*?\]);',source.decode(),re.S)[1])
        self.assertEqual(len(cols),164)
        self.assertTrue(all(len(c)==13 for c in cols))
        self.assertEqual(cols[147][:2],[36,37])
        self.assertEqual(sum(m==193 for c in cols for m in c),1)
        self.assertEqual(sum(m in (194,195) for c in cols for m in c),27)
        for meta in {v for c in cols for v in c}:
            self.assertTrue((ROOT/f'assets/world43/metatile-{meta}.png').is_file())
    def test_mushroom_palette(self):
        m=json.loads((ROOT/"assets/world43/manifest.json").read_text())
        self.assertEqual(m["graphics"]["mushroom_palette"],[0x22,0x27,0x16,0x0f])

    def test_shared_sprite_palette(self):
        from PIL import Image
        for name in ['platform.png','red-koopa-0-left.png','red-paratroopa-0-left.png']:
            self.assertEqual(Image.open(ROOT/'assets/world43'/name).tobytes(),
                             Image.open(ROOT/'assets/world33'/name).tobytes())
    def test_origin_selection_only(self):
        s=build_world43_origin_lua()
        self.assertIn('0x075f,3,ram',s)
        self.assertIn('0x0760,3,ram',s)
        self.assertIn('0x0750,0x2c,ram',s)
        self.assertNotIn('emu.write',s.split('elseif selected')[1])
    def test_branch_matrix(self):
        m=json.loads((ROOT/'tests/fixtures/world43_branch_matrix.json').read_text())
        self.assertEqual(m['bonus_area_links'],[])
        ids=[e['id'] for e in m['enemy_objects']]
        self.assertEqual({i:ids.count(i) for i in set(ids)},
                         {'0x3':5,'0xf':1,'0x24':8,'0x25':3})
if __name__=='__main__':unittest.main()
