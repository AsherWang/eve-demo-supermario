"""Original-stream boundary tests, not route acceptance."""
import importlib.util
import json
from pathlib import Path
import unittest

ROOT=Path(__file__).resolve().parents[2]
spec=importlib.util.spec_from_file_location('extract_world42',ROOT/'tools/extract_world42.py')
extractor=importlib.util.module_from_spec(spec)
spec.loader.exec_module(extractor)


class World42Data(unittest.TestCase):
    def test_explicit_page_then_high_bit_does_not_double_advance(self):
        records=extractor.decode_enemies(bytes.fromhex('0f02 1e2f60 e03a a5a7 ff'))
        self.assertEqual([r['column'] for r in records],[33,46,58])
        self.assertEqual(records[0]['entry_page'],0)
        self.assertEqual(records[0]['world'],4)

    def test_world_four_links_do_not_include_other_worlds_in_shared_bonus(self):
        manifest=json.loads((ROOT/'assets/world42/manifest.json').read_text())
        main=manifest['areas']['underground']['enemies']['records']
        self.assertEqual([(r['column'],r['area_pointer'],r['entry_page']) for r in main if r['kind']=='area_link'],
                         [(33,0x2f,0),(95,0x42,8),(190,0x25,11)])
        bonus=manifest['areas']['bonus']['enemies']['records']
        matches=[r for r in bonus if r['kind']=='area_link' and r['world']==4 and r['column']>=128]
        self.assertEqual([(r['column'],r['area_pointer'],r['entry_page']) for r in matches],[(145,0x41,8)])
        self.assertFalse(manifest['accepted'])

    def test_bonus_and_warps_are_backed_by_actual_objects(self):
        manifest=json.loads((ROOT/'assets/world42/manifest.json').read_text())
        main=manifest['areas']['underground']['area']['records']
        warp=manifest['areas']['vine_warp']['area']['records']
        self.assertIn((64,3,5),[(r['column'],r['row'],r['value']) for r in main])
        self.assertEqual([r['column'] for r in main if r['row']<12 and r['value']==0x7a],[84,214])
        self.assertEqual([r['column'] for r in warp if r['row']<12 and r['value']==0x7a],[50,54,58])


if __name__=='__main__':unittest.main()
