"""Original ID2 OAM vectors and offline CHR/palette integrity."""
import hashlib
import json
import os
from pathlib import Path
import sys
import shutil
import tempfile
import unittest
from PIL import Image

ROOT=Path(__file__).resolve().parents[2]
sys.path.insert(0,str(ROOT/'tools'))
from extract_warp_entry_beetle_oam import Original, original_oam
from extract_smb_assets import tile_image


class BeetleOam(unittest.TestCase):
    def setUp(self):
        self.manifest=json.loads((ROOT/'assets/warp_entries/beetle-oam/provenance.json').read_text())
        self.fixture=ROOT/'tests/fixtures/warp_entry_beetle_oam.nut'

    def test_offline_cells_and_reused_walk_composites(self):
        self.assertEqual(hashlib.sha256(self.fixture.read_bytes()).hexdigest(),self.manifest['fixture_sha256'])
        for name,pose in self.manifest['poses'].items():
            self.assertEqual(pose['y_offset'],2 if name=='shell' else 1 if name=='flipped' else 0)
            for area,source in pose['textures'].items():
                composed=Image.new('RGBA',(16,24))
                for row,path in zip(pose['cells'],source['cells']):
                    with Image.open(ROOT/path) as cell:composed.alpha_composite(cell,(row[3],row[0]))
                with Image.open(ROOT/source['path']) as asset:self.assertEqual(asset.convert('RGBA').tobytes(),composed.tobytes())
                if area=='underground' and name.startswith('walk'):
                    self.assertTrue(source['path'].startswith('assets/world42/'))

    def test_snapshot_preserves_integrated_fireball_hook(self):
        sys.path.insert(0,str(ROOT/'tools/parity'))
        from warp_entry_hooks import apply
        with tempfile.TemporaryDirectory() as directory:
            root=Path(directory);(root/'scripts').mkdir()
            files=['main.nut','scripts/level_data.nut','scripts/render.nut','scripts/simulation.nut']
            for name in files:shutil.copy2(ROOT/name,root/name)
            apply(root);first={name:(root/name).read_bytes() for name in files}
            apply(root);self.assertEqual(first,{name:(root/name).read_bytes() for name in files})
            source=(root/'scripts/simulation.nut').read_text(encoding='utf-8')
            self.assertEqual(source.count('if(isWarpEntryBeetle(enemy)'),1)
            self.assertIn('explodeFireball(fireball);break;}',source)

    @unittest.skipUnless(os.environ.get('SMB_ROM'),'Set SMB_ROM to execute original CPU code')
    def test_original_oam_and_chr(self):
        original=Original(Path(os.environ['SMB_ROM']))
        vectors=json.loads(self.fixture.read_text().split('<- ',1)[1].rstrip(';\n'))
        self.assertEqual(len(vectors),704)
        for args,expected in vectors:self.assertEqual(original_oam(original,*args),expected)
        for pose in self.manifest['poses'].values():
            for area,source in pose['textures'].items():
                for (_,tile,attr,_),path in zip(pose['cells'],source['cells']):
                    expected=tile_image(original.chr,tile,self.manifest['palette'][area],0,True,bool(attr&64),bool(attr&128))
                    with Image.open(ROOT/path) as cell:self.assertEqual(cell.tobytes(),expected.tobytes())


if __name__=='__main__':unittest.main()
