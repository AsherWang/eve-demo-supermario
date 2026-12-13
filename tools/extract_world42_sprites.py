"""Extract original underground Buzzy Beetle/Koopa palettes and CHR frames."""
import argparse
import hashlib
import json
from pathlib import Path
from PIL import Image
from extract_smb_assets import find_once, compose_sprite, compose_koopa_shell
from extract_world42 import EXPECTED

ROOT=Path(__file__).resolve().parents[1]


def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--rom',type=Path,required=True)
    args=parser.parse_args();raw=args.rom.read_bytes()
    if hashlib.sha256(raw).hexdigest()!=EXPECTED:parser.error('unverified ROM')
    prg,chr_data=raw[16:32784],raw[32784:40976]
    graphics=find_once(prg,bytes.fromhex('fcfcaaabacadfcfcaeafb0b1'),'EnemyGraphicsTable')
    palette=find_once(prg,bytes.fromhex('3f00200f291a090f3c1c0f0f30211c0f27171c'),'underground palette')
    out=ROOT/'assets/world42';out.mkdir(parents=True,exist_ok=True)
    outputs={}
    for name,indices,palette_index,shell_indices in [('beetle',(0,1),3,(19,20)),('koopa',(2,3),1,(17,18))]:
        colors=list(prg[palette+3+16+palette_index*4:palette+3+20+palette_index*4])
        for frame,index in enumerate(indices):
            tiles=prg[graphics+index*6:graphics+(index+1)*6]
            picture=compose_sprite(chr_data,tiles,colors,3)
            for direction,img in [('right',picture),('left',picture.transpose(Image.Transpose.FLIP_LEFT_RIGHT))]:
                path=out/f'{name}-{frame}-{direction}.png';img.save(path)
                outputs[path.name]=dict(graphics_index=index,palette=colors,sha256=hashlib.sha256(path.read_bytes()).hexdigest())
        for frame,index in enumerate(shell_indices):
            tiles=prg[graphics+index*6:graphics+(index+1)*6]
            path=out/f'{name}-shell-{frame}.png'
            compose_koopa_shell(chr_data,tiles,colors,right_side_up=name=="koopa").save(path)
            outputs[path.name]=dict(graphics_index=index,palette=colors,sha256=hashlib.sha256(path.read_bytes()).hexdigest())
    (out/'sprites-manifest.json').write_text(json.dumps(dict(rom_sha256=EXPECTED,
        graphics_cpu_address=hex(graphics+0x8000),palette_cpu_address=hex(palette+0x8000),
        outputs=outputs),indent=2)+'\n',encoding='utf-8')


if __name__=='__main__':main()
