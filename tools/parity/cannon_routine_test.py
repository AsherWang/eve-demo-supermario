"""Differential tests: execute original 6502 ProcessCannons against runtime .nut.

Synthetic RAM is used only for isolated routine tests, not normal-route evidence.
No reference implementation supplies expected answers: the verified ROM runs.
"""
import argparse
import json
import random
import subprocess
from pathlib import Path
from cannon_original import CannonOriginal
from common import tool_path
from search_world51_route import PRELUDE, prepare


def cases():
    rng=random.Random(5033)
    result=[]
    # camera, player X/raw Y/speed, frame, freeze, hard, star; RNG; cannon table;
    # occupied ordinary slots; raw bullet rows (same order as snapshot()).
    for n in range(1500):
        cam=rng.choice([0,256,511,1024,4090]);px=cam+rng.randrange(256)
        base=[cam,px,160,rng.choice([0,2,253]),n&255,n%13==0,n%3==0,0]
        rand=[rng.randrange(256) for _ in range(7)]
        pages=[(cam//256+1)&255]*6;xs=[rng.randrange(256) for _ in range(6)]
        ys=[rng.choice([96,128,176,208]) for _ in range(6)]
        timers=[rng.randrange(4) for _ in range(6)]
        occupied=[];actors=[]
        for slot in range(3):
            mode=rng.randrange(3)
            if mode==1:occupied.append(slot)
            if mode==2:
                state=rng.choice([0,1,32,34]);x=(cam+rng.randrange(-100,350))&65535
                actors.append([slot,state,x,rng.choice([72,104,168,220,250]),rng.choice([24,232,0]),
                    rng.randrange(256),rng.choice([0,1,2,253]),rng.randrange(256),rng.randrange(256),rng.choice([1,2]),rng.randrange(11)])
        result.append(base+[rand,pages,xs,ys,timers,occupied,actors])
    # Explicit player collisions, both directions, upward/downward/resting.
    for speed in [0,1,2,253]:
        for py in [140,152,160,168]:
            for star in [0,8]:
                result.append([1024,1120,py,speed,0,False,False,star,[0]*7,[0]*6,[0]*6,[0]*6,[0]*6,[],
                    [[0,1,1120,168,0,0,0,0,64,2,0]]])
    for rel in range(-80,330):
        for state in [0,1,32]:
            result.append([1024,1152,32,0,1,False,False,0,[0]*7,[0]*6,[0]*6,[0]*6,[0]*6,[],
                [[0,state,1024+rel,168,232,128,0,0,64,2,0]]])
    return result


def original_case(original,c):
    cpu=original.cpu();m=cpu.memory
    cam,px,py,speed,frame,freeze,hard,star,rand,pages,xs,ys,timers,occupied,actors=c
    m[0x74e]=1;m[0x747]=int(freeze);m[0x6cc]=int(hard);m[9]=frame;m[0xe]=8
    m[0x71a]=cam>>8;m[0x71c]=cam&255;m[0x71b]=(cam+255)>>8;m[0x71d]=(cam+255)&255
    m[0x6d]=px>>8;m[0x86]=px&255;m[0xce]=py;m[0xb5]=1;m[0x9f]=speed;m[0x756]=0;m[0x754]=1
    m[0x3ad]=(px-cam)&255;m[0x3b8]=py;m[0x79f]=star
    # The shared player pass prepares the small-player bbox before ProcessCannons.
    m[0x4ac:0x4b0]=[(px-cam+3)&255,(py+20)&255,(px-cam+13)&255,(py+32)&255]
    m[0x7a7:0x7ae]=rand;m[0x46b:0x471]=pages;m[0x471:0x477]=xs;m[0x477:0x47d]=ys;m[0x47d:0x483]=timers
    for s in occupied:m[15+s]=1;m[22+s]=6
    for s,state,x,y,xspeed,xf,yspeed,yf,yd,direction,timer in actors:
        m[15+s]=1;m[22+s]=51;m[30+s]=state;m[0x6e+s]=x>>8;m[0x87+s]=x&255
        m[0xcf+s]=y&255;m[0xb6+s]=(y+256)>>8;m[0x58+s]=xspeed;m[0x401+s]=xf
        m[0xa0+s]=yspeed;m[0x434+s]=yf;m[0x417+s]=yd;m[0x46+s]=direction;m[0x78a+s]=timer
        m[0x499+s]=9;m[0x6e5+s]=0x30+24*s
    original.call(cpu,'cannons')
    snap=original.snapshot(m);snap['player']=[m[0x9f],m[0xe]==11]
    snap['sound']=[m[0xff],m[0xfe]]
    return snap


HARNESS=r'''
function arr(a) {local s="[";foreach(i,n in a) s+=(i?",":"")+(typeof n=="array"?arr(n):n);return s+"]";}
foreach(index,c in CASES) {
 local g=createGame();startLevel(g,5,2);g.goombas=[];g.plants=[];g.world52.springs=[];
 initializeCannons(g,c[8],[]);local s=g.cannons;
 g.cameraX=c[0];g.player.x=c[1];g.player.y=c[2]+16;g.player.nesYSpeed=lakituSigned(c[3]);
 g.nesFrameCounter=c[4];g.player.transformFrames=c[5]?1:0;s.hard=c[6];g.player.starTimer=c[7];
 s.pages=c[9];s.xs=c[10];s.ys=c[11];s.timers=c[12];
 foreach(slot in c[13]) {local e=makeEnemyAt(0,0,"goomba");e.slot=slot;e.awake=true;g.goombas.append(e);}
 foreach(row in c[14]) {
  local e=makeCannonBullet(g,0,row[0]);e.rawState=row[1];e.x=row[2];e.y=row[3];
  e.xSpeed=lakituSigned(row[4]);e.xForce=row[5];e.nesYSpeed=lakituSigned(row[6]);
  e.nesYMoveForce=row[7];e.nesYDummy=row[8];e.facing=row[9];e.frameTimer=row[10];
 }
 g.soundEvents.clear();processCannons(g,c[0]);local rows=[];
 for(local slot=0;slot<3;slot+=1) {local e=cannonSlotActor(g,slot);if(e!=null && isCannonBullet(e))
  rows.append([slot,e.rawState,e.x.tointeger(),e.y.tointeger(),e.xSpeed&255,e.xForce,
   e.nesYSpeed&255,e.nesYMoveForce,e.nesYDummy,e.facing,e.frameTimer]);}
 local sq1=0,sq2=0;foreach(ev in g.soundEvents) {if(ev=="blast")sq2=8;if(ev=="stomp")sq1=4;if(ev=="kick")sq1=8;}
 print("CASE {\"index\":"+index+",\"offset\":"+s.offset+",\"pages\":"+arr(s.pages)+
  ",\"xs\":"+arr(s.xs)+",\"ys\":"+arr(s.ys)+",\"timers\":"+arr(s.timers)+
  ",\"actors\":"+arr(rows)+",\"player\":["+(g.player.nesYSpeed&255)+","+(g.player.dead?"true":"false")+
  "],\"sound\":["+sq1+","+sq2+"]}\n");
}

local g=createGame();startLevel(g,5,2);g.goombas=[];g.plants=[];g.world52.springs=[];
initializeCannons(g,[0,0,0,0,0,0,0],[]);g.cannons.timers=[1,2,3,4,5,6];
foreach(i,pair in REGISTRATIONS) {
 local map=array(pair[0]+1,null);map[pair[0]]=array(13,0);map[pair[0]][pair[1]]=0x64;
 g.cannons.map=map;registerCannonColumn(g,pair[0]);local s=g.cannons;
 print("REGISTER ["+s.offset+","+arr(s.pages)+","+arr(s.xs)+","+arr(s.ys)+","+arr(s.timers)+"]\n");
}
// Fireball collision explodes the projectile but ID $33 rejects damage.
local e=makeCannonBullet(g,0,0);e.x=100;e.y=104;e.rawState=1;
e.fireCollision={visible=true,box=[103,118,11,7]};g.cameraX=0;g.nesFrameCounter=0;
local fire={active=true,exploding=false,x=103,y=118,vx=1,vy=1,explosionFrames=0};
requireSelfTest(collideCannonFireball(g,e,fire) && fire.exploding && e.rawState==1,"$33 is fireproof but the projectile explodes");
// The later cannon pass can reuse slots retired by the normal enemy pass.
g.world52.releasedSlots <- [false,true,false,false,false];
local reused=makeCannonBullet(g,0,1);
requireSelfTest(reused!=null && reused.slot==1,"cannon pass reuses normal-pass retired slots");
// Inactive EnemyFrameTimer bytes continue counting down before slot reuse.
e.frameTimer=10;rememberCannonSlotMotion(g,e);retireCannonBullet(g,e);
tickCannonFrameTimers(g);requireSelfTest(g.cannons.slotMotion[0].timer==9,"empty slot frame timer");
// Bonus areas and unrelated stages must never inherit an enabled cannon pass.
g.area="water";requireSelfTest(!isCannonArea(g),"water bonus disabled");
g.area="sky";requireSelfTest(!isCannonArea(g),"cloud bonus disabled");
g.area="main";g.level=3;requireSelfTest(!isCannonArea(g),"5-3 does not inherit cannons");
g.level=2;startLevel(g,3,1);requireSelfTest(!g.cannons.enabled,"generic stage load disables cannons");
print("CANNON_ROUTINE_COMPLETE\n");
'''


def run(rom,output):
    output.mkdir(parents=True,exist_ok=True);original=CannonOriginal(rom);inputs=cases()
    expected=[original_case(original,c) for c in inputs]
    registrations=[[i*19,(i*7)%13] for i in range(25)]
    cpu=original.cpu();m=cpu.memory;m[0x47d:0x483]=[1,2,3,4,5,6];registered=[]
    for col,row in registrations:
        m[7]=row;m[0x725]=col//16;m[0x726]=col%16
        original.call(cpu,'register_cannon')
        registered.append([m[0x46a],list(m[0x46b:0x471]),list(m[0x471:0x477]),list(m[0x477:0x47d]),list(m[0x47d:0x483])])
    # Original handler rejects $33 damage after FireballEnemyCollision explodes the shot.
    cpu=original.cpu();cpu.memory[22]=51;cpu.memory[30]=1
    original.call(cpu,'fireball_enemy_type_check',a=51)
    assert cpu.memory[30]==1
    script=output/'routine.nut';script.write_text(PRELUDE+'\nCASES <- '+json.dumps(inputs)+';\nREGISTRATIONS <- '+json.dumps(registrations)+';\n'+HARNESS)
    r=subprocess.run([str(tool_path('eve')),'run','--no-window','-r',str(script)],cwd=prepare(output/'runtime'),
                     capture_output=True,text=True,timeout=180)
    (output/'engine.log').write_text(r.stdout+'\n'+r.stderr)
    actual=[json.loads(s[5:]) for s in r.stdout.splitlines() if s.startswith('CASE ')]
    failures=[]
    for i,(exp,act) in enumerate(zip(expected,actual)):
        for k in exp:
            if exp[k]!=act[k]:failures.append(dict(case=i,input=inputs[i],field=k,expected=exp[k],actual=act[k]))
    parsed=[json.loads(s[9:]) for s in r.stdout.splitlines() if s.startswith('REGISTER ')]
    parser_ok=parsed==registered
    report=dict(passed=len(actual)==len(expected) and not failures and parser_ok and 'CANNON_ROUTINE_COMPLETE' in r.stdout,
        registration_cases=len(registered),registration_passed=parser_ok,fireball_and_lifecycle_passed='CANNON_ROUTINE_COMPLETE' in r.stdout,
        cases=len(expected),completed=len(actual),
        mismatches=len(failures),first_mismatches=failures[:20],scope='Original ROM routine differential, not normal-route evidence')
    (output/'report.json').write_text(json.dumps(report,indent=2)+'\n')
    print(json.dumps({k:v for k,v in report.items() if k!="first_mismatches"},indent=2));return report

if __name__=='__main__':
    p=argparse.ArgumentParser(description=__doc__);p.add_argument('--rom',type=Path,required=True)
    p.add_argument('--output',type=Path,required=True);a=p.parse_args()
    raise SystemExit(0 if run(a.rom,a.output.resolve())['passed'] else 1)
