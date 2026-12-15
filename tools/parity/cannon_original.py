"""Verified ROM execution oracle and deterministic CHR extraction, offline only."""
import argparse
import json
import sys
from pathlib import Path
from PIL import Image
sys.path.insert(0,str(Path(__file__).resolve().parents[1]))
from extract_lakitu import Original, ROM_SHA
from extract_smb_assets import find_once, tile_image


class CannonOriginal(Original):
    def __init__(self,path):
        super().__init__(path)
        self.addresses['cannons']=self.find('a2028608b50f')-5
        self.addresses['register_cannon']=self.find('9d7704ad')-6
        self.addresses['fireball_enemy_type_check']=self.find('c908f036c90cf032c915b02e')

    def snapshot(self,m):
        return dict(offset=m[0x46a],pages=list(m[0x46b:0x471]),xs=list(m[0x471:0x477]),
            ys=list(m[0x477:0x47d]),timers=list(m[0x47d:0x483]),
            actors=[[s,m[0x1e+s],m[0x6e+s]*256+m[0x87+s],m[0xb6+s]*256+m[0xcf+s]-256,
                m[0x58+s],m[0x401+s],m[0xa0+s],m[0x434+s],m[0x417+s],m[0x46+s],m[0x78a+s]]
                for s in range(3) if m[0xf+s] and m[0x16+s]==51])


def extract(rom,output):
    original=CannonOriginal(rom);prg=original.prg
    p=find_once(prg,bytes.fromhex('3f00200f291a0f0f36170f0f30210f0f27170f'),'ground palette')
    palettes=[list(prg[p+3+i:p+7+i]) for i in range(0,32,4)]
    output.mkdir(parents=True,exist_ok=True);records={}
    for direction in (1,2):
        cells=original.oam(51,direction=direction);records[str(direction)]=cells
        preview=Image.new('RGBA',(16,24))
        for i,(y,tile,attr,x) in enumerate(cells):
            cell=tile_image(original.chr,tile,palettes[4+(attr&3)],0,True,bool(attr&64),bool(attr&128))
            cell.save(output/f'bullet-{direction}-cell-{i}.png')
            if y!=248:preview.alpha_composite(cell,(x-64,y-79))
        preview.save(output/f'bullet-{direction}.png')
    evidence=dict(rom_sha256=ROM_SHA,routines=original.addresses,oam=records,palettes=palettes[4:],
        sources=['game/objects/dynamic.asm','game/level/terrain_objects.asm','game/collisions/actors.asm',
                 'rendering/actors/enemies.asm'],engine='py65 MPU6502; original ROM routines and CHR')
    (output/'provenance.json').write_text(json.dumps(evidence,indent=2)+'\n')
    return evidence

if __name__=='__main__':
    p=argparse.ArgumentParser(description=__doc__);p.add_argument('--rom',type=Path,required=True)
    p.add_argument('--output',type=Path,default=Path('assets/cannons'))
    a=p.parse_args();print(json.dumps(extract(a.rom,a.output)['routines']))
