"""ROM topology and normal-entry contracts for both World 5-4 corridors."""
import hashlib
import json
from pathlib import Path
import re
import sys
import unittest

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / 'tools/parity'))
from world54_reference import build_world54_origin_lua


class World54DataTests(unittest.TestCase):
    def test_complete_castle_streams_and_hard_objects(self):
        source = (ROOT / 'scripts/generated/world54_data.nut').read_text()
        area = bytes(json.loads(re.search(r'ROM_WORLD_5_4_AREA <- (\[[^;]+)', source)[1]))
        enemy = bytes(json.loads(re.search(r'ROM_WORLD_5_4_ENEMY <- (\[[^;]+)', source)[1]))
        topology = json.loads((ROOT / 'tests/fixtures/world54_branch_matrix.json').read_text())
        self.assertEqual(hashlib.sha256(area).hexdigest(), topology['area_sha256'])
        self.assertEqual(hashlib.sha256(enemy).hexdigest(), topology['enemy_sha256'])
        self.assertEqual(area[-1], 0xfd)
        self.assertEqual(enemy[-1], 0xff)
        self.assertEqual(len(area), 115)
        self.assertEqual(len(enemy), 47)
        self.assertEqual(topology['bonus_links'], [])
        objects = topology['objects']
        self.assertEqual(sum(o['id'] == '0xc' for o in objects), 6)
        self.assertEqual(sum(0x1b <= int(o['id'], 16) <= 0x1f for o in objects), 11)
        self.assertEqual(sum(o['id'] in ['0x28', '0x2b', '0x2c'] for o in objects), 3)
        self.assertIn(dict(column=23, row=7, id='0x1f', hard_only=True), objects)

    def test_same_complete_geometry_as_castle_area_three(self):
        def columns(level):
            source = (ROOT / f'scripts/generated/world{level}_map.nut').read_text()
            return json.loads(re.search(r'METATILES <- (\[.*?\]);', source, re.S)[1])
        original = columns('24')
        target = columns('54')
        self.assertEqual(target, original)
        self.assertEqual(len(target), 160)
        self.assertTrue(all(len(column) == 13 for column in target))
        self.assertEqual(target[141][6], 0xc5)

    def test_normal_selector_uses_world_five_area_index(self):
        source = build_world54_origin_lua()
        for address, value in [('0x075f', 4), ('0x075c', 3), ('0x0760', 3), ('0x0750', 98)]:
            self.assertIn(f'emu.write({address}, {value},', source)
        with self.assertRaises(ValueError):
            build_world54_origin_lua(1)


if __name__ == '__main__':
    unittest.main()
