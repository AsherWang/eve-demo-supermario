"""Check the original entrance/bonus topology independently of gameplay fixtures."""
import hashlib
import json
from pathlib import Path
import re
import sys
import unittest

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / 'tools'))
sys.path.insert(0, str(ROOT / 'tools/parity'))
from extract_world21_branches import links
from common import require_supported_stage
from run_reference import build_movie_origin_lua


def array(path, name):
    source = (ROOT / path).read_text(encoding='utf-8')
    return json.loads(re.search(name + r' <- (\[.*?\]);', source, re.S)[1])


class World41DataTests(unittest.TestCase):
    def test_branch_contract(self):
        matrix = json.loads((ROOT / 'tests/fixtures/world41_branch_matrix.json').read_text())
        data = bytes(array('scripts/generated/world41_data.nut', 'ROM_WORLD_4_1_ENEMIES'))
        self.assertEqual(hashlib.sha256(data).hexdigest(), matrix['source_enemy_sha256'])
        self.assertEqual(links(data, 4), matrix['source_links'])
        self.assertEqual(len(matrix['branches']), 1)
        self.assertEqual(matrix['sky_branches'], [])
        main = array('scripts/generated/world41_map.nut', 'ROM_WORLD_4_1_METATILES')
        self.assertEqual(main[132][7], 0x10)
        self.assertEqual(main[133][7], 0x11)
        self.assertEqual(main[116][7], 0x12)

    def test_terminal_camera_has_complete_floor(self):
        main = array('scripts/generated/world41_map.nut', 'ROM_WORLD_4_1_METATILES')
        manifest = json.loads((ROOT / 'assets/world41/map-manifest.json').read_text())
        self.assertEqual(manifest['world'], 4)
        self.assertEqual(len(main), manifest['width'])
        # The castle locks the camera at X3561, exposing column238 at the right.
        self.assertGreater(len(main) * 16, 3561 + 255)
        self.assertEqual(main[238][-2:], [0x54, 0x54])
        self.assertEqual(hashlib.sha256((ROOT / manifest['output']).read_bytes()).hexdigest(),
                         manifest['output_sha256'])

    def test_bonus_capture(self):
        manifest = json.loads((ROOT / 'assets/world41/branch-maps-manifest.json').read_text())
        source = ROOT / 'scripts/generated/world41_branch_maps.nut'
        self.assertEqual(hashlib.sha256(source.read_bytes()).hexdigest(), manifest['output_sha256'])
        self.assertEqual(manifest['captures'][0]['entrance_page'], 6)
        tiles = array(str(source.relative_to(ROOT)), 'ROM_WORLD_4_1_UNDERGROUND_METATILES')
        self.assertEqual(len(tiles), 16)
        self.assertTrue(all(len(col) == 13 for col in tiles))
        self.assertEqual(tiles[13][9], 0x1c)
        self.assertEqual(tiles[13][10], 0x1f)

    def test_reference_dispatch(self):
        movie = dict(world=4, level=1)
        self.assertEqual(require_supported_stage(movie), (4, 1))
        lua = build_movie_origin_lua(movie)
        self.assertIn('emu.write(0x075f,3,ram)', lua)
        self.assertIn('emu.write(0x0750,0x22,ram)', lua)
        self.assertNotIn('emu.write', lua.split('elseif selected')[1])


if __name__ == '__main__':
    unittest.main()
