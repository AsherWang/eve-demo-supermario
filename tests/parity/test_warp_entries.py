"""ROM and offline map provenance for entrance dependencies, not full courses."""
import hashlib
import json
import os
from pathlib import Path
import re
import sys
import unittest
from PIL import Image

ROOT=Path(__file__).resolve().parents[2]
sys.path.insert(0,str(ROOT/'tools'))
from extract_warp_entries import POINTERS, SHA256, read_rom, streams

def assignments(path):
    return {name:json.loads(value) for name,value in
        re.findall(r'(ROM_\w+)\s*<-\s*(\[.*\]);',path.read_text(encoding='utf-8'))}

class WarpEntries(unittest.TestCase):
    def test_exact_entrance_extent_and_collision(self):
        for world in POINTERS:
            values=assignments(ROOT/f'scripts/generated/warp_entry{world}1_map.nut')
            for kind in ('METATILES','BLOCKS'):
                columns=values[f'ROM_WARP_ENTRY_{world}1_{kind}']
                self.assertEqual(len(columns),48)
                self.assertTrue(all(len(column)==13 for column in columns))
            manifest=json.loads((ROOT/f'assets/warp_entries/{world}1/map-manifest.json').read_text())
            self.assertEqual(manifest['width'],48)
            self.assertEqual(manifest['rom_sha256'],SHA256)
            self.assertEqual(manifest['map_sha256'],hashlib.sha256((ROOT/f'scripts/generated/warp_entry{world}1_map.nut').read_bytes()).hexdigest())

    def test_streams_palette_and_runtime_assets(self):
        for world,pointer in POINTERS.items():
            asset=ROOT/f'assets/warp_entries/{world}1'
            manifest=json.loads((asset/'manifest.json').read_text())
            self.assertEqual(manifest['area_pointer'],pointer)
            self.assertEqual(manifest['rom_sha256'],SHA256)
            values=assignments(ROOT/f'scripts/generated/warp_entry{world}1_data.nut')
            for name,terminator in [('AREA',253),('ENEMIES',255)]:
                data=values[f'ROM_WARP_ENTRY_{world}1_{name}']
                self.assertEqual(data,manifest['streams'][name]['data'])
                self.assertEqual(data[-1],terminator)
            maps=assignments(ROOT/f'scripts/generated/warp_entry{world}1_map.nut')
            for meta in {m for column in maps[f'ROM_WARP_ENTRY_{world}1_METATILES'] for m in column}:
                with Image.open(asset/f'metatile-{meta}.png') as image:
                    self.assertEqual(image.size,(16,16))
            self.assertEqual(len(manifest['palette']),32)
            if world==7:
                self.assertEqual(manifest['area_style'],2)
                self.assertEqual(manifest['palette'][:4],[0x22,0x30,0,0x10])

    @unittest.skipUnless(os.environ.get('SMB_ROM'),'Set SMB_ROM for offline source verification')
    def test_verified_rom_pointer_tables_and_streams(self):
        prg,_=read_rom(os.environ['SMB_ROM'])
        for world in POINTERS:
            manifest=json.loads((ROOT/f'assets/warp_entries/{world}1/manifest.json').read_text())
            self.assertEqual(streams(prg,world),manifest['streams'])

if __name__=='__main__':unittest.main()
