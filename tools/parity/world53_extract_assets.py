"""Derive World 5-3 sprites and native OAM cells from the verified local ROM."""
from pathlib import Path
import sys,json,hashlib,argparse
from PIL import Image
ROOT=Path(__file__).resolve().parents[2]
sys.path.insert(0,str(ROOT/'tools'))
from extract_smb_assets import find_once,compose_sprite,tile_image
from run_reference import EXPECTED_ROM_SHA256

def main():
    p=argparse.ArgumentParser(description=__doc__);p.add_argument('--rom',type=Path,default=ROOT/'roms/Super Mario Bros. (World).nes');a=p.parse_args()
    raw=a.rom.read_bytes()
    if hashlib.sha256(raw).hexdigest()!=EXPECTED_ROM_SHA256:p.error('verified ROM required')
    prg,chr_data=raw[16:32784],raw[32784:40976]
    pal=find_once(prg,bytes.fromhex('3f00200f291a0f0f36170f0f30210f0f27170f'),'ground palette')
    palettes=prg[pal+3:pal+35];sprite=[list(palettes[i:i+4]) for i in range(16,32,4)]
    gfx=find_once(prg,bytes.fromhex('fcfcaaabacadfcfcaeafb0b1'),'enemy graphics')
    out=ROOT/'assets/world53';out.mkdir(parents=True,exist_ok=True)
    platform=Image.new('RGBA',(32,8))
    for i in range(4):platform.alpha_composite(tile_image(chr_data,0x5b,sprite[2],0,True),(i*8,0))
    platform.save(out/'platform.png')
    compose_sprite(chr_data,prg[gfx+39*6:gfx+40*6],sprite[3],3).transpose(Image.Transpose.FLIP_LEFT_RIGHT).save(out/'bullet-bill.png')
    entries=[]
    for name in ['platform','bullet-bill']:
        path=out/(name+'.png');im=Image.open(path);columns,rows=im.width//8,im.height//8;cells=[]
        directory=out/'oam-cells'/name;directory.mkdir(parents=True,exist_ok=True)
        for y in range(rows):
            for x in range(columns):
                cell=directory/f'{y}-{x}.png';im.crop((x*8,y*8,x*8+8,y*8+8)).save(cell);cells.append(cell.relative_to(ROOT).as_posix())
        entries.append([path.relative_to(ROOT).as_posix(),columns,rows,cells])
    (ROOT/'scripts/generated/world53_oam.nut').write_text('// Generated native 8x8 cells from the verified ROM.\nWORLD53_OAM_CELLS <- '+json.dumps(entries,indent=2)+';\n',encoding='utf8')
    (out/'manifest.json').write_text(json.dumps(dict(rom_sha256=EXPECTED_ROM_SHA256,platform_width=32,platform_chr=0x5b,bullet_graphics_address=hex(0x8000+gfx+39*6),bullet_sprite_palette=sprite[3],bullet_facing='left',files={f.relative_to(out).as_posix():hashlib.sha256(f.read_bytes()).hexdigest() for f in out.rglob('*.png')}),indent=2)+'\n',encoding='utf8')
if __name__=='__main__':main()
