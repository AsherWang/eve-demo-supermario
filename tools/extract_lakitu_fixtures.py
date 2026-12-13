"""Execute original ROM entry points to generate independent component vectors."""
from __future__ import annotations
import argparse
import json
from pathlib import Path
import random
from extract_lakitu import Original, ROOT, ROM_SHA


def seed_actor(cpu, row):
    ident,state,x,y,xs,ys,xf,yf,yd,direction,slot=row;m=cpu.memory
    for address,value in ((0x16,ident),(0x1e,state),(0x6e,x>>8),(0x87,x&255),
            (0xb6,(y+256)>>8),(0xcf,y&255),(0x58,xs),(0xa0,ys),(0x401,xf),
            (0x434,yf),(0x417,yd),(0x46,direction),(0xf,1)):
        m[address+slot]=value&255


def actor(cpu,slot):
    m=cpu.memory
    return [m[0x16+slot],m[0x1e+slot],m[0x6e+slot]*256+m[0x87+slot],
            m[0xb6+slot]*256+m[0xcf+slot]-256,m[0x58+slot],m[0xa0+slot],
            m[0x401+slot],m[0x434+slot],m[0x417+slot],m[0x46+slot],slot]


def set_camera(cpu,camera):
    for side,x in enumerate((camera,camera+255)):
        cpu.memory[0x71a+side]=x>>8;cpu.memory[0x71c+side]=x&255


def extract(rom, dest):
    original=Original(rom);rng=random.Random(41)
    data={"rom_sha256":ROM_SHA,"engine":"py65 MPU6502","routines":original.addresses,
          "row_fields":["id","state","x","y","x_speed","y_speed_alias_direction","x_fraction","y_force","y_dummy","facing","slot"]}
    movement=[]
    # The fixture RNG generates offline test inputs, not gameplay randomness.
    for index in range(1800):
        ident=17 if index<1200 else 18;slot=index%5
        state=rng.choice([0,0,0,1,0x20,0x22] if ident==17 else [0,1,2,3,5,0x22])
        px=rng.randrange(256,2048);x=px+rng.choice([-512,-257,-256,-255,-80,-60,-59,-4,-1,0,1,4,59,60,80,255,256,257,512])
        row=[ident,state,x&65535,rng.randrange(24,220),rng.randrange(256),
             rng.choice([0,1]) if ident==17 and state<32 else rng.choice([0,1,3,253]),
             rng.randrange(256),rng.randrange(256),rng.randrange(256),rng.choice([1,2]),slot]
        speed=rng.choice([0,1,8,24,25,40,248,216]);scroll=rng.choice([0,1,2,3]);frame=rng.randrange(256)
        cpu=original.cpu();seed_actor(cpu,row);m=cpu.memory
        m[0x6d]=px>>8;m[0x86]=px&255;m[0x57]=speed;m[0x775]=scroll;m[9]=frame
        m[0x76a]=index&1
        original.call(cpu,"move_lakitu" if ident==17 else "normal_move",slot)
        movement.append([row,[px,speed,scroll,frame,index&1],actor(cpu,slot),m[0x6cb]])
    data["motion"]=movement
    spawn=[]
    for slot in range(5):
        for player_y in (43,44,128,224):
            for owner_state in (0,1,0x20):
                for bits in (0,1,2,3):
                    owner_slot=(slot+1)%5;cpu=original.cpu();m=cpu.memory
                    owner=[17,owner_state,720,48,0,0,0,0,0,2,owner_slot]
                    seed_actor(cpu,owner);m[0x16+slot]=18;m[0xce]=player_y
                    m[0x6d]=2;m[0x86]=100;m[0x57]=40
                    for i in range(7): m[0x7a7+i]=(bits+i)&255
                    m[0x401+slot]=117;m[0x417+slot]=213;m[0x434+slot]=99
                    original.call(cpu,"spawn",slot)
                    spawn.append([[slot,player_y,owner_state,bits],actor(cpu,slot),m[0xf+slot],m[0x78f]])
    data["spawn"]=spawn
    background=[]
    for state in (0,1,2,3,5,0x22):
        for y in (24,36,37,170,183,184,185,188,189,191,192,193,194,210):
            for frame in (0,1,7,8):
                for px in (96,180):
                    row=[18,state,128,y,0 if state==5 else 8,3,64,121,93,1,0]
                    cpu=original.cpu();seed_actor(cpu,row);m=cpu.memory
                    m[0x86]=px;m[0xb5]=1;m[0x74e]=1;m[9]=frame
                    for base in (0x500,0x5d0):
                        for n in range(11*16,13*16):m[base+n]=0x54
                    original.call(cpu,"background")
                    background.append([row,[px,frame],actor(cpu,0),m[0x796]])
    data["background"]=background
    offscreen=[]
    for camera in (0,64,71,72,73,255,256,511,512,767):
        for ident in (17,18):
            for state in (0,5,0x22):
                for delta in (-74,-73,-72,-71,0,326,327,328,329,330):
                    row=[ident,state,(camera+delta)&65535,80,8,0,0,0,0,1,0]
                    cpu=original.cpu();seed_actor(cpu,row);set_camera(cpu,camera)
                    original.call(cpu,"offscreen")
                    offscreen.append([row,camera,cpu.memory[0xf]])
    data["offscreen"]=offscreen
    original.addresses["stomp"]=original.find("02060506b516c912")+4
    original.addresses["defeat"]=original.find("b51e291f0920951ea902")-3
    original.addresses["stun"]=original.find("b51e29f00902951ed6cfd6cf")
    defeat=[]
    for kind in (17,18):
        for state in (0,1,5):
            for cause in ("stomp","defeat","stun"):
                for px in (100,200):
                    cpu=original.cpu();row=[kind,state,144,128,8,0,80,71,22,2,0];seed_actor(cpu,row);m=cpu.memory
                    m[0x86]=px;m[0x74e]=1;m[0xb5]=1;m[0xce]=100;m[0x754]=1
                    original.call(cpu,cause)
                    defeat.append([row,[cause,px],actor(cpu,0),m[0x110],m[0x9f],m[0x7a0]])
    data["defeat"]=defeat
    rendering=[]
    for ident,state in ((17,0),(17,0x22),(18,0),(18,5),(18,0x22)):
        for direction in (1,2):
            for frame,timer in ((0,8),(8,32)):
                for x,y in [(x,80) for x in (-24,-16,-8,-1,0,1,8,247,248,255,256,264)]+[(64,y) for y in (-24,-16,-8,-1,0,8,216,223,224,231,232,238,239,240,248,255,256)]:
                    cpu=original.cpu();m=cpu.memory
                    row=[ident,state,x+512,y,0,0,0,0,0,direction,0];seed_actor(cpu,row);set_camera(cpu,512)
                    m[9]=frame;m[0x78f]=timer;m[0x6e5]=0x30
                    original.call(cpu,"offscreen_bits");original.call(cpu,"relative");original.call(cpu,"render")
                    rendering.append([row,[frame,timer],[m[0x230+i:0x234+i] for i in range(0,24,4)]])
    data["render"]=rendering
    contacts=[]
    for ident,state in ((17,0),(18,0),(18,5)):
        for frame in (0,1):
            for speed in (0,3,253):
                for py in (104,116,128,140):
                    for px in (120,132,145):
                        for power in (0,1,2):
                            cpu=original.cpu();m=cpu.memory
                            row=[ident,state,128,128,8,0,0,0,0,1,0];seed_actor(cpu,row)
                            m[9]=frame;m[0x74e]=1;m[0xe]=8;m[0xb5]=1;m[0xce]=py-16;m[0x86]=px
                            m[0x9f]=speed;m[0x3ad]=px;m[0x3ae]=128;m[0x754]=1
                            m[0x79e]=1 if power==1 else 0;m[0x79f]=1 if power==2 else 0
                            m[0x4ac:0x4b0]=[px+3,py+4,px+13,py+16]
                            m[0x49a]=3 if ident==17 else 9;set_camera(cpu,0)
                            original.call(cpu,"offscreen_bits");original.call(cpu,"relative");original.call(cpu,"bbox")
                            original.call(cpu,"player_collision")
                            contacts.append([row,[frame,speed,px,py,power],actor(cpu,0),m[0xe],m[0x491],m[0x110],m[0x9f]])
    data["contacts"]=contacts
    original.addresses["fireball_collision"]=original.find("8a0a0a18691ca8a204")-12
    shots=[]
    for ident,state in ((17,0),(17,0x20),(18,0),(18,5),(18,0x22)):
        for frame in (0,1):
            for fx in (118,121,122,127,128,140,142,143):
                for fy in (80,81,85,89,94,100,101,102):
                    cpu=original.cpu();m=cpu.memory;row=[ident,state,128,80,8,0,0,71,22,1,0]
                    seed_actor(cpu,row);set_camera(cpu,0);m[0x49a]=3 if ident==17 else 9
                    m[9]=frame;m[0x74e]=1;m[0x86]=100;m[0x24]=1
                    original.call(cpu,"offscreen_bits");original.call(cpu,"relative");original.call(cpu,"bbox")
                    m[0x4c8:0x4cc]=[fx,fy,fx+8,fy+8]
                    original.call(cpu,"fireball_collision")
                    shots.append([row,[frame,fx,fy],actor(cpu,0),m[0x24],m[0x110]])
    data["fireballs"]=shots
    cpu=original.cpu();m=cpu.memory
    seed_actor(cpu,[17,0,720,40,0,0,0,0,0,2,1])
    m[0xf]=1;m[0x16]=13  # A piranha reserves normal slot zero.
    m[0x74e]=1;m[0xb5]=1;m[0xce]=176
    for base in (0x500,0x5d0):
        for n in range(11*16,13*16):m[base+n]=0x54
    schedule=[];camera=512;player_x=600
    for frame in range(1500):
        scroll=2 if frame<350 else 0;camera+=scroll;player_x+=scroll
        m[9]=frame&255;m[0x775]=scroll;m[0x57]=32 if scroll else 0
        m[0x6d]=player_x>>8;m[0x86]=player_x&255;set_camera(cpu,camera)
        if m[0x78f]:m[0x78f]-=1
        action=1 if frame==160 else 0
        if action:original.call(cpu,"defeat",1)
        for slot in range(5):
            if m[0xf+slot]:
                if m[0x16+slot] not in (17,18):continue
                m[0x6e5+slot]=0x30+slot*24
                original.call(cpu,"offscreen_bits",slot);original.call(cpu,"relative",slot);original.call(cpu,"render",slot)
                if not m[0xf+slot]:continue
                original.call(cpu,"background",slot)
                original.call(cpu,"move_lakitu" if m[0x16+slot]==17 else "normal_move",slot)
                original.call(cpu,"offscreen",slot)
            elif m[0x6cb]==18:
                m[0x16+slot]=18;original.call(cpu,"spawn",slot)
        schedule.append([[player_x,camera,scroll,frame&255,action],
            [actor(cpu,s) if m[0xf+s] and m[0x16+s] in (17,18) else None for s in range(5)],
            [m[0x6cb],m[0x78f],m[0x6d1]]])
    data["schedule"]=schedule
    dest=Path(dest);dest.parent.mkdir(parents=True,exist_ok=True)
    dest.write_text(json.dumps(data,separators=(",",":"))+"\n",newline="\n")
    # Data-only Squirrel; generated from identical CPU results.
    def nut(value):
        if isinstance(value,dict):return "{"+",".join(k+"="+nut(v) for k,v in value.items())+"}"
        if isinstance(value,list):return "["+",".join(nut(v) for v in value)+"]"
        return json.dumps(value)
    dest.with_suffix(".nut").write_text("// Executed verified NTSC ROM; never loaded by the game.\nLAKITU_CPU <- "+nut(data)+";\n",newline="\n")
    return {key:len(value) for key,value in data.items() if isinstance(value,list)}


if __name__=="__main__":
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--rom",type=Path,default=ROOT/"roms/Super Mario Bros. (World).nes")
    parser.add_argument("--output",type=Path,default=ROOT/"tests/fixtures/lakitu_cpu.json")
    args=parser.parse_args();print(json.dumps(extract(args.rom,args.output)))
