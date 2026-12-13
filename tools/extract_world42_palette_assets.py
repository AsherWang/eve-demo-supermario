"""ROM-derived 4-2 retained block attributes, underground vine and mushroom palette."""
import argparse, hashlib, json
from pathlib import Path
from PIL import Image
from extract_smb_assets import find_once, compose_metatile, tile_image, METATILE_COUNTS, decode_tile
from extract_world42 import EXPECTED
ROOT=Path(__file__).resolve().parents[1]
def main():
 p=argparse.ArgumentParser(description=__doc__);p.add_argument('--rom',type=Path,required=True);a=p.parse_args()
 raw=a.rom.read_bytes()
 if hashlib.sha256(raw).hexdigest()!=EXPECTED:p.error('unverified ROM')
 prg,chr_data=raw[16:32784],raw[32784:40976];out=ROOT/'assets/world42';records={}
 ug=find_once(prg,bytes.fromhex('3f00200f291a090f3c1c0f0f30211c0f27171c'),'underground palette')
 bg=find_once(prg,bytes.fromhex('242424242727272724242435'),'metatile table')
 def save(name,im,**data):
  dest=out/name;im.save(dest);records[name]=dict(**data,sha256=hashlib.sha256(dest.read_bytes()).hexdigest())
 # The replacement tile changes CHR but retains its brick's attribute quadrant.
 tiles=prg[bg+sum(METATILE_COUNTS[:3])*4+16:bg+sum(METATILE_COUNTS[:3])*4+20]
 pal=list(prg[ug+7:ug+11]);save('used-underground-bg.png',compose_metatile(chr_data,tiles,pal),tiles=list(tiles),palette=pal)
 pal=list(prg[ug+23:ug+27])
 for name,tile in [('vine-top',0xe0),('vine-body',0xe1)]:
  im=tile_image(chr_data,tile,pal,0,True);save(name+'-underground.png',im,tile=tile,palette=pal)
  if name=='vine-body':save(name+'-flipped-underground.png',im.transpose(Image.Transpose.FLIP_LEFT_RIGHT),tile=tile,palette=pal,flip_x=True)
 patch=find_once(prg,bytes.fromhex('3f00042227160f00'),'mushroom palette');pal=list(prg[patch+3:patch+7])
 for meta in range(METATILE_COUNTS[0]):
  tiles=prg[bg+meta*4:bg+meta*4+4];save(f'mushroom-metatile-{meta}.png',compose_metatile(chr_data,tiles,pal),tiles=list(tiles),palette=pal)
 zero=decode_tile(chr_data,0xff,0)
 for phase in range(6):
  coin=Image.open(ROOT/f'assets/items/hud-coin-underground-{phase}.png').convert('RGBA');im=Image.new('RGBA',(8,8))
  for y in range(8):
   for x in range(8):
    if zero[y*8+x]:
     color=coin.getpixel((x,y+1)) if y<7 else (0,0,0,0)
     im.putpixel((x,y),color if color[3] else (0,0,0,255))
  save(f'hud-sprite0-underground-{phase}.png',im,tile=255)
 (out/'palette-assets-manifest.json').write_text(json.dumps(dict(rom_sha256=EXPECTED,outputs=records),indent=2)+'\n')
if __name__=='__main__':main()
