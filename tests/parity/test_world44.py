"""Castle data/provenance checks; engine mechanics live in explicit fixtures."""
import hashlib
import json
from pathlib import Path
import re
import sys
import unittest
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / 'tools/parity'))
from common import load_movie, expand_input_masks
from world44_reference import build_world44_origin_lua

class World44DataTests(unittest.TestCase):
    def test_stream_provenance(self):
        manifest = json.loads((ROOT/'assets/world44/manifest.json').read_text())
        source = (ROOT/'scripts/generated/world44_data.nut').read_text()
        for key, address, length in [('AREA','0xa210',127), ('ENEMY','0x9d97',25)]:
            data = bytes(json.loads(re.search('ROM_WORLD_4_4_'+key+r' <- (\[.*?\]);', source)[1]))
            expected = manifest['streams'][key]
            self.assertEqual(len(data), length)
            self.assertEqual(expected['cpu_address'], address)
            self.assertEqual(hashlib.sha256(data).hexdigest(), expected['sha256'])
        self.assertEqual(manifest['internal_area'],4)
        self.assertEqual(manifest['area_pointer'],'0x61')

    def test_oam_cells_reconstruct_sprite_pixels(self):
        source=(ROOT/'scripts/generated/world44_oam.nut').read_text()
        entries=json.loads(source.split('<-',1)[1].strip().rstrip(';'))
        self.assertEqual(len({entry[0] for entry in entries}),len(entries))
        for path,columns,rows,cells in entries:
            canvas=Image.new('RGBA',(columns*8,rows*8))
            self.assertEqual(len(cells),columns*rows)
            for index,cell in enumerate(cells):
                tile=Image.open(ROOT/cell).convert('RGBA')
                self.assertEqual(tile.size,(8,8))
                canvas.paste(tile,((index%columns)*8,(index//columns)*8))
            self.assertEqual(canvas.tobytes(),Image.open(ROOT/path).convert('RGBA').tobytes())

    def test_origin_selects_correct_internal_area(self):
        lua=build_world44_origin_lua()
        for needle in ['emu.write(0x075f, 3,','emu.write(0x075c, 3,',
                       'emu.write(0x0760, 4,','emu.write(0x0750, 97,']:
            self.assertIn(needle,lua)
        with self.assertRaises(ValueError):build_world44_origin_lua(1)

if __name__=='__main__':unittest.main()
