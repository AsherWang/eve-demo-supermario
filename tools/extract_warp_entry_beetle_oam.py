"""Extend existing beetle assets with CPU-executed shell/flip OAM and cells.

Reuses World 4-2's walking textures; never edits its extractor or assets.
"""
import argparse
import json
from pathlib import Path
from PIL import Image
from extract_lakitu import Original, ROM_SHA
from extract_smb_assets import find_once,tile_image

ROOT=Path(__file__).resolve().parents[1]

def original_oam(original,state,direction,frame,interval=0,stopped=0,x=64,y=80):
    cpu=original.cpu();m=cpu.memory
    m[0x16]=2;m[0x1e]=state;m[0x46]=direction;m[9]=frame
    m[0xcf]=y;m[0xb6]=1;m[0x3ae]=x;m[0x6e5]=0x30
    m[0x796]=interval;m[0x747]=stopped
    original.call(cpu,'render')
    return [m[0x230+i:0x234+i] for i in range(0,24,4)]

def extract(rom,root=ROOT):
    original=Original(rom);out=root/'assets/warp_entries/beetle-oam';out.mkdir(parents=True,exist_ok=True)
    palettes={}
    for area,signature in [('ground','3f00200f291a0f0f36170f0f30210f0f27170f'),
                            ('underground','3f00200f291a090f3c1c0f0f30211c0f27170f')]:
        # Underground packet's first sixteen bytes differ from sprite colors.
        if area=='underground':signature='3f00200f291a090f3c1c0f0f30211c0f27171c'
        offset=find_once(original.prg,bytes.fromhex(signature),area+' palette')
        palettes[area]=list(original.prg[offset+3+28:offset+3+32])
    poses={}
    for name,state,direction,frame in [(f'walk-{direction}-{phase}',0,direction,8 if phase==0 else 0)
            for direction in (1,2) for phase in (0,1)]+[('shell',4,1,8),('flipped',0x22,1,8)]:
        rows=original_oam(original,state,direction,frame)
        top=rows[0][0];poses[name]=dict(y_offset=top-80,cells=[[y-top,tile,attr,x-64] for y,tile,attr,x in rows],textures={})
        for area,colors in palettes.items():
            preview=Image.new('RGBA',(16,24));cell_paths=[]
            for n,(y,tile,attr,x) in enumerate(rows):
                cell=tile_image(original.chr,tile,colors,0,True,bool(attr&64),bool(attr&128))
                target=out/f'{area}-{tile:02x}-{attr:02x}.png';cell.save(target)
                cell_paths.append(target.relative_to(root).as_posix())
                preview.alpha_composite(cell,(x-64,y-top))
            if name.startswith('walk'):
                direction,phase=map(int,name.split('-')[1:]);side='right' if direction==1 else 'left'
                target=root/(f'assets/world42/beetle-{phase}-{side}.png' if area=='underground'
                    else f'assets/warp_entries/81/beetle-{side}-{phase}.png')
                # Reuse existing image bytes, proving the new OAM agrees with
                # their CHR/palette rather than introducing another walk atlas.
                if Image.open(target).convert('RGBA').tobytes()!=preview.tobytes():
                    raise ValueError(f'Existing walk asset disagrees with original OAM: {target}')
            else:
                target=out/f'{area}-{name}.png';preview.save(target)
            poses[name]['textures'][area]=dict(path=target.relative_to(root).as_posix(),cells=cell_paths)
    source='// Executed original ID2 OAM. Offline only; no ROM needed at runtime.\nROM_BEETLE_POSES <- {\n'
    for name,pose in poses.items():
        source+=f'    ["{name}"]={{yOffset={pose["y_offset"]},cells='+json.dumps(pose['cells'])+',textures={\n'
        for area,texture in pose['textures'].items():
            source+=f'        {area}={{path='+json.dumps(texture['path'])+',cells='+json.dumps(texture['cells'])+'},\n'
        source+='    }},\n'
    source+='};\n'
    (root/'scripts/generated/warp_entry_beetle_oam.nut').write_text(source,encoding='utf-8',newline='\n')
    fixtures=[]
    for state in (0,1,2,3,4,0x20,0x22,0x23,0x80,0x82,0x84):
        for direction in (1,2):
            for frame in (0,7,8,15):
                for interval in (0,4,5,16):
                    for stopped in (0,1):
                        fixtures.append([[state,direction,frame,interval,stopped],original_oam(original,state,direction,frame,interval,stopped)])
    fixture_source='ROM_BEETLE_OAM_FIXTURES <- '+json.dumps(fixtures)+';\n'
    import hashlib
    manifest=dict(rom_sha256=ROM_SHA,engine='py65 MPU6502',routine=original.addresses['render'],
        palette=palettes,poses=poses,fixture_count=len(fixtures),
        fixture_sha256=hashlib.sha256(fixture_source.encode()).hexdigest())
    (out/'provenance.json').write_text(json.dumps(manifest,indent=2)+'\n',encoding='utf-8',newline='\n')
    (root/'tests/fixtures/warp_entry_beetle_oam.nut').write_text(fixture_source,encoding='utf-8',newline='\n')
    return manifest

if __name__=='__main__':
    parser=argparse.ArgumentParser(description=__doc__);parser.add_argument('--rom',type=Path,required=True)
    args=parser.parse_args();result=extract(args.rom);print('Original OAM fixtures:',result['fixture_count'])
