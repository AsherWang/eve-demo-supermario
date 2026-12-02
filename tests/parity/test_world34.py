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
from world34_reference import build_world34_origin_lua

class World34DataTests(unittest.TestCase):
    def test_stream_provenance(self):
        manifest = json.loads((ROOT/'assets/world34/manifest.json').read_text())
        source = (ROOT/'scripts/generated/world34_data.nut').read_text()
        for key, address, length in [('AREA','0xa302',109), ('ENEMY','0x9ddf',43)]:
            data = bytes(json.loads(re.search('ROM_WORLD_3_4_'+key+r' <- (\[.*?\]);', source)[1]))
            expected = manifest['streams'][key]
            self.assertEqual(len(data), length)
            self.assertEqual(expected['cpu_address'], address)
            self.assertEqual(hashlib.sha256(data).hexdigest(), expected['sha256'])
        self.assertEqual(manifest['internal_area'],3)
        self.assertEqual(manifest['area_pointer'],'0x63')

    def test_map_and_texture_coverage(self):
        path=ROOT/'scripts/generated/world34_map.nut'
        columns=json.loads(path.read_text().split('<-',1)[1].split(';',1)[0])
        self.assertEqual(len(columns),160)
        self.assertTrue(all(len(c)==13 for c in columns))
        self.assertEqual([(x,y) for x,c in enumerate(columns) for y,t in enumerate(c) if t==0xc5],[(141,6)])
        self.assertEqual([x for x,c in enumerate(columns) if 0x89 in c],list(range(128,141)))
        for tile in {t for c in columns for t in c if t}:
            self.assertTrue((ROOT/f'assets/world34/metatile-{tile}.png').is_file(),tile)
        manifest=json.loads((ROOT/'assets/world34/manifest.json').read_text())
        self.assertEqual(manifest['map']['sha256'],hashlib.sha256(path.read_bytes()).hexdigest())
        guard=json.loads(path.read_text().split('ROM_WORLD_3_4_RIGHT_GUARD <-',1)[1].strip().rstrip(';'))
        self.assertEqual(len(guard),16)
        self.assertTrue(all(len(c)==13 for c in guard))
        self.assertEqual(guard[0][0],0x62)

    def test_oam_cells_reconstruct_sprite_pixels(self):
        source=(ROOT/'scripts/generated/world34_oam.nut').read_text()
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

    def test_movie_is_controller_only(self):
        movie=load_movie(ROOT/'tests/parity/movies/world-3-4-host-route.json')
        self.assertEqual((movie['world'],movie['level'],movie['frames']),(3,4,1618))
        self.assertEqual(len(expand_input_masks(movie)),1618)
        self.assertFalse(set(movie)&{'checkpoint_page','test_state','teleport','invulnerable'})
        self.assertTrue(all(set(section)=={'start','end','buttons'} for section in movie['inputs']))

    def test_origin_selects_correct_internal_area(self):
        lua=build_world34_origin_lua()
        for needle in ['emu.write(0x075f, 2,','emu.write(0x075c, 3,',
                       'emu.write(0x0760, 3,','emu.write(0x0750, 99,']:
            self.assertIn(needle,lua)
        with self.assertRaises(ValueError):build_world34_origin_lua(1)

if __name__=='__main__':unittest.main()
