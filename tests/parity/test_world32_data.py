"""Static source provenance and map/branch audit; no whole-level gate claim."""
import hashlib
import json
import re
import unittest
from pathlib import Path
ROOT=Path(__file__).resolve().parents[2]

def stream(name):
    text=(ROOT/'scripts/generated/world32_data.nut').read_text()
    return bytes(map(int,re.search(name+r' <- \[(.*?)\]',text).group(1).split(',')))

class World32DataTests(unittest.TestCase):
    def test_stream_provenance(self):
        manifest=json.loads((ROOT/'assets/world32/manifest.json').read_text())
        for key in ('AREA','ENEMIES'):
            data=stream('ROM_WORLD_3_2_'+key)
            self.assertEqual(len(data),manifest['streams'][key]['length'])
            self.assertEqual(hashlib.sha256(data).hexdigest(),manifest['streams'][key]['sha256'])
        self.assertEqual(stream('ROM_WORLD_3_2_AREA')[:2],b'\x96\x31')
        self.assertEqual(manifest['palette'][:4],[0x0f,0x30,0x00,0x10],
            'BackgroundColorCtrl=6 must select NightSnowPaletteData')

    def test_no_optional_area_links(self):
        enemies=stream('ROM_WORLD_3_2_ENEMIES')
        cursor=0
        while enemies[cursor]!=255:
            self.assertNotEqual(enemies[cursor]&15,14,'3-2 must not invent a bonus branch')
            cursor+=2
        self.assertEqual(cursor,len(enemies)-1)

    def test_map_capture_complete_and_identified(self):
        manifest=json.loads((ROOT/'assets/world32/map-manifest.json').read_text())
        self.assertEqual((manifest['world'],manifest['stage'],manifest['area_pointer']),(3,2,53))
        self.assertEqual(manifest['columns'],223)
        self.assertTrue(manifest['fixture_player_above_terrain'])
        path=ROOT/manifest['output']
        self.assertEqual(hashlib.sha256(path.read_bytes()).hexdigest(),manifest['output_sha256'])

if __name__=='__main__':unittest.main()
