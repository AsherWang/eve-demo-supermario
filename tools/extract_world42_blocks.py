"""Extract DrawBlock sprite cells, whose CHR/palette differs from BG bricks."""
import argparse
import hashlib
import json
from pathlib import Path
from PIL import Image
from extract_smb_assets import find_once, tile_image
from extract_world42 import EXPECTED
ROOT=Path(__file__).resolve().parents[1]

def main():
    p=argparse.ArgumentParser(description=__doc__);p.add_argument('--rom',type=Path,required=True)
    args=p.parse_args();raw=args.rom.read_bytes()
    if hashlib.sha256(raw).hexdigest()!=EXPECTED:p.error('unverified ROM')
    prg,chr_data=raw[16:32784],raw[32784:40976];out=ROOT/'assets/world42';records={}
    for area,signature in [('ground','3f00200f291a0f0f36170f0f30210f0f27170f'),('underground','3f00200f291a090f3c1c0f0f30211c0f27171c')]:
        address=find_once(prg,bytes.fromhex(signature),area+' palette');packet=prg[address+3:address+35]
        for kind in ['brick','used']:
            palette_id=1 if kind=='used' and area=='underground' else 3
            palette=list(packet[16+palette_id*4:20+palette_id*4])
            tiles=[0x87]*4 if kind=='used' else ([0x85,0x85,0x86,0x86] if area=='ground' else [0x86]*4)
            picture=Image.new('RGBA',(16,16))
            for cell,tile in enumerate(tiles):
                picture.alpha_composite(tile_image(chr_data,tile,palette,0,True,kind=='used' and bool(cell&1),kind=='used' and bool(cell&2)),((cell&1)*8,(cell>>1)*8))
            path=out/f'block-{area}-{kind}.png';picture.save(path)
            records[path.name]=dict(tiles=tiles,palette_id=palette_id,palette=palette,sha256=hashlib.sha256(path.read_bytes()).hexdigest())
    (out/'block-sprites-manifest.json').write_text(json.dumps(dict(rom_sha256=EXPECTED,outputs=records),indent=2)+'\n',encoding='utf-8')
if __name__=='__main__':main()
