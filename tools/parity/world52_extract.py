"""Extract verified 5-2 streams, topology and ground palettes offline."""
from pathlib import Path
import hashlib,json,sys
ROOT=Path(__file__).resolve().parents[2]
sys.path.insert(0,str(ROOT/'tools'))
from extract_world21_branches import stream,links
from extract_smb_assets import METATILE_COUNTS,compose_metatile,find_once
from run_reference import EXPECTED_ROM_SHA256

def main():
 raw=(ROOT/'roms/Super Mario Bros. (World).nes').read_bytes()
 assert hashlib.sha256(raw).hexdigest()==EXPECTED_ROM_SHA256
 prg,chr_data=raw[16:32784],raw[32784:40976]
 ground=find_once(prg,bytes.fromhex('3f00200f291a0f0f36170f0f30210f0f27170f'),'ground palette')
 snow=find_once(prg,bytes.fromhex('3f00042230001000'),'snow palette')
 palette=list(prg[ground+3:ground+35]);palette[:4]=prg[snow+3:snow+7]
 graphics=find_once(prg,bytes.fromhex('242424242727272724242435'),'MetatileGraphics')
 out=ROOT/'assets/world52';out.mkdir(parents=True,exist_ok=True)
 cursor=graphics
 for group,count in enumerate(METATILE_COUNTS):
  for i in range(count):
   compose_metatile(chr_data,prg[cursor+i*4:cursor+i*4+4],palette[group*4:group*4+4]).save(out/f'metatile-{group*64+i}.png')
  cursor+=count*4
 lines=['// Verified World 5-2 ROM data; offline generated, not route acceptance.'];records=[]
 for name,pointer in [('MAIN',0x31),('WATER',0),('SKY',0x2b)]:
  record=dict(name=name.lower(),area_pointer=pointer,streams={})
  for label,enemy in [('AREA',False),('ENEMIES',True)]:
   address,data=stream(prg,pointer,enemy)
   key='' if name=='MAIN' else name+'_'
   lines.append('ROM_WORLD_5_2_'+key+label+' <- ['+','.join(map(str,data))+'];')
   record['streams'][label.lower()]=dict(address=hex(address),length=len(data),sha256=hashlib.sha256(data).hexdigest())
   if enemy:record['links']=links(data,5)
  records.append(record)
 (ROOT/'scripts/generated/world52_data.nut').write_text('\n'.join(lines)+'\n',encoding='utf8',newline='\n')
 manifest=dict(rom_sha256=EXPECTED_ROM_SHA256,palette=palette,areas=records,strict_accepted=False)
 (out/'manifest.json').write_text(json.dumps(manifest,indent=2)+'\n',encoding='utf8')
 matrix=dict(schema='world52-route-matrix-v1',main=dict(pointer=0x31,address='0xaa94',goal_column=200,destination=[5,3]),
  branches=[dict(name='water',trigger=dict(kind='down-pipe',column=55,row=10),pointer=0,address='0xae08',entry_page=0,return_pointer=0x31,return_page=7),
            dict(name='sky',trigger=dict(kind='vine-brick',column=85,row=5),pointer=0x2b,address='0xa87c',entry_page=0,return_pointer=0x31,return_page=8)],
  required_routes=['main','water','sky'],
  topology_note='The water return is page 7, beyond the vine at column 85. Each bonus has a separate normal-entrance complete route to 5-3. Link command columns are not physical entrances.',strict_accepted=False)
 (ROOT/'tests/fixtures/world52_branch_matrix.json').write_text(json.dumps(matrix,indent=2)+'\n',encoding='utf8')
 print(json.dumps(manifest,indent=2))
if __name__=='__main__':main()
