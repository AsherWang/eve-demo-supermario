// Isolated component contract; NOT a normal-entry whole-level acceptance claim.
eve_init <- function() {};eve_update <- function(dt) {};eve_render <- function() {};eve_quit <- function() {};
dofile("main.nut");loadTexture=function(path) {return path;};loadAssets();PARITY_MOVIE_ENABLED=false;
dofile("scripts/lakitu.nut");loadLakituAssets();
function lakituScenario() {
    local g=createGame();startLevel(g,2,1);g.goombas=[];g.plants=[];g.world21.springs=[];
    g.cameraX=512.0;g.player.x=600.0;g.player.y=176.0;g.player.nesXSpeed=0;
    g.state="playing";initializeLakitu(g,[0xa5,0,0,0,0,0,0]);return g;
}
local g=lakituScenario(),e=activateLakitu(g,700,40,0);
requireSelfTest(e!=null && e.slot==0,"shared slot activation");
moveLakitu(g,e,g.cameraX);
requireSelfTest(g.lakitu.frenzy==18 && e.xSpeed==-5,"ROM chase starts frenzy");
local egg=lakituFrenzySlot(g,1,g.cameraX);
requireSelfTest(egg!=null && egg.rawState==5 && egg.xSpeed==0 && egg.nesYSpeed==-3 &&
    egg.facing==1 && g.lakitu.timer==128,"ROM egg initialization bug retained");
print("LAKITU_RUNTIME_SMOKE_OK\n");
dofile("tests/fixtures/lakitu_cpu.nut");
function lakituFromRow(g,r) {
    g.goombas=[];g.world21.slotXFractions=[0.0,0.0,0.0,0.0,0.0];g.lakitu.frenzy=0;
    local e=makeLakituEnemy(g,r[0]==17?"lakitu":"spiny",r[2],r[3],r[10]);
    e.rawState=r[1];e.xSpeed=lakituSigned(r[4]);e.nesYSpeed=lakituSigned(r[5]);
    e.xForce=r[6];e.nesYMoveForce=r[7];e.nesYDummy=r[8];e.facing=r[9];return e;
}
function lakituCheckRow(e,expected,label) {
    local row=lakituRamRow(e);
    foreach(i,v in row) requireSelfTest(v==expected[i],label+" field="+i+" actual="+v+" expected="+expected[i]);
}
foreach(i,c in LAKITU_CPU.motion) {
    local e=lakituFromRow(g,c[0]),input=c[1];
    g.player.x=input[0];g.player.nesXSpeed=lakituSigned(input[1]);g.nesFrameCounter=input[3];g.lakitu.hard=input[4]!=0;
    if(e.kind=="lakitu") moveLakitu(g,e,g.cameraX+input[2]);else moveSpiny(g,e);
    lakituCheckRow(e,c[2],"ROM movement "+i);
    requireSelfTest(g.lakitu.frenzy==c[3],"ROM movement frenzy "+i);
}
print("LAKITU_ROM_MOTION_OK cases="+LAKITU_CPU.motion.len()+"\n");
local solid=isSolidAt;
isSolidAt=function(g,x,y) {return y>=13 && y<=14;};
foreach(i,c in LAKITU_CPU.background) {
    local e=lakituFromRow(g,c[0]);g.player.x=c[1][0];g.nesFrameCounter=c[1][1];
    spinyBackground(g,e);lakituCheckRow(e,c[2],"ROM background "+i);
    requireSelfTest(e.intervalTimer==c[3],"ROM background timer "+i);
}
isSolidAt=solid;
print("LAKITU_ROM_BACKGROUND_OK cases="+LAKITU_CPU.background.len()+"\n");
foreach(i,c in LAKITU_CPU.offscreen) {
    local e=lakituFromRow(g,c[0]);
    requireSelfTest(lakituOffscreen(e,c[1])==(c[2]==0),"ROM offscreen "+i);
}
print("LAKITU_ROM_OFFSCREEN_OK cases="+LAKITU_CPU.offscreen.len()+"\n");
foreach(i,c in LAKITU_CPU.spawn) {
    local r=c[0],slot=r[0],ownerSlot=(slot+1)%5;
    local owner=lakituFromRow(g,[17,r[2],720,48,0,0,0,0,0,2,ownerSlot]);
    g.world21.slotXFractions[slot]=117.0/256.0;
    g.world21.slotYRegisters <- array(5,null);
    g.world21.slotYRegisters[slot]={speed=0,force=99,dummy=213};
    g.player.big=false;g.player.y=r[1]+16;g.player.x=612;g.player.nesXSpeed=40;
    for(local n=0;n<7;n+=1) g.lakitu.random[n]=(r[3]+n)&255;
    g.lakitu.frenzy=18;g.lakitu.timer=0;
    local egg=lakituFrenzySlot(g,slot,g.cameraX);
    requireSelfTest((egg!=null)==(c[2]!=0) && g.lakitu.timer==c[3],"ROM spawn flag/timer "+i);
    if(egg!=null) lakituCheckRow(egg,c[1],"ROM spawn "+i);
}
print("LAKITU_ROM_SPAWN_OK cases="+LAKITU_CPU.spawn.len()+"\n");
foreach(i,c in LAKITU_CPU.defeat) {
    local e=lakituFromRow(g,c[0]);g.player.x=c[1][1];g.player.dead=false;g.player.big=false;
    g.player.invulnerable=0;g.player.nesYSpeed=0;g.state="playing";g.floatingScores=[];
    local cause=c[1][0]=="stun"?"block":(c[1][0]=="defeat"?"fireball":"stomp");
    defeatLakituEnemy(g,e,cause);
    lakituCheckRow(e,c[2],"ROM defeat "+i);
    if(cause!="block") requireSelfTest((g.floatingScores.len()>0?g.floatingScores[0].control:0)==c[3],"ROM defeat score "+i);
    if(cause=="stomp") requireSelfTest((g.player.nesYSpeed&255)==c[4],"ROM stomp bounce "+i);
}
print("LAKITU_ROM_DEFEAT_OK cases="+LAKITU_CPU.defeat.len()+"\n");
foreach(i,c in LAKITU_CPU.contacts) {
    local e=lakituFromRow(g,c[0]),r=c[1];g.cameraX=0;
    g.nesFrameCounter=r[0];g.player.nesYSpeed=lakituSigned(r[1]);g.player.x=r[2];g.player.y=r[3];
    g.player.dead=false;g.player.big=false;g.player.crouching=false;g.player.transformFrames=0;
    g.player.invulnerable=r[4]==1?1:0;g.player.starTimer=r[4]==2?1:0;g.state="playing";g.floatingScores=[];
    collideLakituPlayer(g,e,0);lakituCheckRow(e,c[2],"ROM contact "+i);
    requireSelfTest(g.player.dead==(c[3]==11),"ROM injury "+i);
    requireSelfTest(e.playerContact==(c[4]!=0),"ROM contact latch "+i);
    requireSelfTest((g.floatingScores.len()>0?g.floatingScores[0].control:0)==c[5],"ROM contact score "+i);
    requireSelfTest((g.player.nesYSpeed&255)==c[6],"ROM contact player speed "+i);
}
print("LAKITU_ROM_CONTACT_OK cases="+LAKITU_CPU.contacts.len()+"\n");
g.cameraX=512;g.displayCameraX=512;g.player.dead=false;g.player.starTimer=0;
foreach(i,c in LAKITU_CPU.render) {
    local e=lakituFromRow(g,c[0]);
    e.displayX=e.x;e.displayY=e.y;e.displayFacing=e.facing==1?1:-1;e.displayGraphicsVisible=true;
    e.displayState=e.rawState==5?"egg":((e.rawState&32)?"flipped":"walking");
    e.displayGfxFrame=(e.rawState&32)?2:(e.kind=="lakitu"?(c[1][1]<16?1:0):((c[1][0]&8)==0?1:0));
    oamCollecting=true;oamEntries={};drawLakituEnemy(g,e);oamCollecting=false;
    local oamStart=world21ShuffledOamOffset(g,0x30),count=0;
    foreach(n,cell in c[2]) {
        local visible=cell[0]<239;
        local key=(oamStart+n*4)&255;
        requireSelfTest((key in oamEntries)==visible,"ROM OAM visibility "+i+" cell="+n);
        if(visible) {
            count+=1;local out=oamEntries[key];
            requireSelfTest(out.x==cell[3] && out.y==cell[0]+1,"ROM OAM position "+i+" cell="+n);
        }
    }
    requireSelfTest(oamEntries.len()==count,"ROM OAM cell count "+i);
}
print("LAKITU_ROM_OAM_OK cases="+LAKITU_CPU.render.len()+"\n");
// Scheduling fixture isolates ROM normal-object physics from player/enemy
// contacts (those entry points are tested separately above).
local playerCollision=collideLakituPlayer,enemyCollision=updateNormalEnemyCollisions;
collideLakituPlayer=function(g,e,camera) {};
updateNormalEnemyCollisions=function(g,e=null) {};
isSolidAt=function(g,x,y) {return y>=13 && y<=14;};
g=lakituScenario();g.player.y=192;
g.plants=[{active=true,awake=true,slot=0}];activateLakitu(g,720,40,1);
foreach(i,c in LAKITU_CPU.schedule) {
    local r=c[0];g.player.x=r[0];g.player.nesXSpeed=r[2]>0?32:0;g.nesFrameCounter=r[3];
    tickLakituTimer(g);
    if(r[4]) defeatLakituEnemy(g,lakituSlotActor(g,1),"fireball");
    for(local slot=0;slot<5;slot+=1) {
        local e=lakituSlotActor(g,slot);
        if(e!=null) stepLakituEnemy(g,e,r[1]);
        else if(!lakituSlotOccupied(g,slot)) lakituFrenzySlot(g,slot,r[1]);
    }
    g.cameraX=r[1];
    foreach(slot,expected in c[1]) {
        local actual=lakituSlotActor(g,slot);
        requireSelfTest((actual==null)==(expected==null),"ROM schedule occupancy "+i+" slot="+slot);
        if(actual!=null) lakituCheckRow(actual,expected,"ROM schedule "+i);
    }
    requireSelfTest(g.lakitu.frenzy==c[2][0] && g.lakitu.timer==c[2][1] && g.lakitu.reappear==c[2][2],
        "ROM frenzy/reappear "+i);
}
isSolidAt=solid;collideLakituPlayer=playerCollision;updateNormalEnemyCollisions=enemyCollision;
print("LAKITU_ROM_SCHEDULE_OK frames="+LAKITU_CPU.schedule.len()+"\n");
g=lakituScenario();g.cameraX=0;g.player.x=100;g.player.previousX=100;g.player.nesXScroll=0;
foreach(i,c in LAKITU_CPU.fireballs) {
    local e=lakituFromRow(g,c[0]),r=c[1];g.nesFrameCounter=r[0];g.floatingScores=[];
    cacheLakituCollision(g,e,0);
    local shot={x=r[1],y=r[2],width=8,height=8,active=true,exploding=false,vx=1,vy=0,explosionFrames=0};
    collideLakituFireball(g,e,shot);lakituCheckRow(e,c[2],"ROM fireball "+i);
    requireSelfTest(shot.exploding==(c[3]==128),"ROM fireball explosion "+i);
    requireSelfTest((g.floatingScores.len()>0?g.floatingScores[0].control:0)==c[4],"ROM fireball score "+i);
}
print("LAKITU_ROM_FIREBALL_OK cases="+LAKITU_CPU.fireballs.len()+"\n");
local cached=lakituFromRow(g,[17,0,128,80,8,0,0,0,0,1,0]);
cacheLakituCollision(g,cached,0);cached.x=130;g.nesFrameCounter=0;
local shot={x=122,y=89,width=8,height=8,active=true,exploding=false,vx=1,vy=0,explosionFrames=0};
requireSelfTest(collideLakituFireball(g,cached,shot),"fireball pass consumes preceding enemy bounding box");
g=lakituScenario();g.cameraX=0;g.player.x=100;g.player.previousX=100;g.player.nesXScroll=0;g.nesFrameCounter=0;
local owner=makeLakituEnemy(g,"lakitu",128,80,0),overlapEgg=makeLakituEnemy(g,"spiny",128,72,1);
overlapEgg.rawState=5;cacheLakituCollision(g,owner,0);cacheLakituCollision(g,overlapEgg,0);
g.fireballs=[{x=130.0,y=88.0,width=8,height=8,active=true,exploding=false,vx=0.0,vy=0.0,
    explosionFrames=0,nesYSpeed=0,nesYMoveForce=0,nesYDummy=0,bouncing=false}];
updateFireballs(g,FIXED_DT);
requireSelfTest((owner.rawState&32) && (overlapEgg.rawState&32) && g.fireballs[0].exploding,
    "ROM fireball loop continues through overlapping slots after explosion");
