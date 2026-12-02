// Isolated scenarios; never loaded by runtime. No whole-level acceptance claim.
eve_init <- function() {};eve_update <- function(dt) {};eve_render <- function() {};eve_quit <- function() {};
dofile("main.nut");
loadTexture=function(path) {return path;};loadAssets();
dofile("scripts/hammer_bros.nut");loadHammerBrosAssets();
dofile("tests/fixtures/hammer_bros_gravity.nut");
local checks=0;
foreach(c in HAMMER_BROS_GRAVITY) {
    local e={y=120,nesYSpeed=c.speed,nesYMoveForce=0,nesYDummy=0};
    foreach(row in c.rows) {
        hammerBrosGravity(e,c.force,c.maximum);
        requireSelfTest(e.y==row[0] && e.nesYSpeed==row[1] &&
            e.nesYMoveForce==row[2] && e.nesYDummy==row[3],"original CPU gravity vector");
        checks+=1;
    }
}
function hbScenario() {
    local g=createGame();g.world=3;g.level=1;g.state="playing";
    g.goombas=[];g.fireballs=[];g.cameraX=1600.0;g.player.x=1620.0;
    initializeHammerBros(g,[0x0f,7,0x17,5,0x4b,5,255]);
    g.hammerBros.externalRandom=true;g.hammerBros.random=[0,3,0,0,0,0,0];
    return g;
}
local g=hbScenario();
requireSelfTest(g.hammerBros.enemies.len()==2,"ID5 stream count");
requireSelfTest(g.hammerBros.enemies[0].x==113*16 && g.hammerBros.enemies[0].y==120 &&
    g.hammerBros.enemies[1].x==116*16 && g.hammerBros.enemies[1].y==184,"31 ROM spawn coordinates");
g.cameraX=1700;updateHammerBros(g);
local e=g.hammerBros.enemies[0];
requireSelfTest(e.awake && e.slot>=0 && g.hammerBros.enemies[1].slot!=e.slot,"shared enemy slots");
// Walking and jumps: flat support is a fixture-only terrain patch.
isSolidAt=function(g,x,y) {return y>=9;};
e.y=120;e.hbState=0;e.jumpTimer=200;e.throwTimer=200;e.xForce=0;e.x=1808;
for(local f=0;f<64;f+=1) {g.nesFrameCounter=f;stepHammerBro(g,e);}
requireSelfTest(e.x==1824,"positive quarter-pixel gait for 64 frames");
for(local f=64;f<128;f+=1) {g.nesFrameCounter=f;stepHammerBro(g,e);}
requireSelfTest(e.x==1808,"negative quarter-pixel gait for 64 frames");
e.jumpTimer=0;e.y=184;e.hbState=0;e.frameTimer=0;stepHammerBro(g,e);
requireSelfTest(e.nesYSpeed==-6 && e.frameTimer==32 && e.y==178,"lower tier high jump");
e.y=88;e.hbState=0;e.jumpTimer=0;e.frameTimer=0;
isSolidAt=function(g,x,y) {return y>=7;};stepHammerBro(g,e);
requireSelfTest(e.nesYSpeed==-3 && e.y==85,"upper tier short jump");
e.intervalTimer=0;e.jumpTimer=100;g.nesFrameCounter=0;stepHammerBro(g,e);
requireSelfTest(e.xSpeed==-8,"expired walking delay chases left");
// A hammer uses a misc slot, with an attached windup then independent flight.
g.hammerBros.hammers=array(9,null);e.facing=-1;e.y=120;
requireSelfTest(spawnHammerBroHammer(g,e),"spawn hammer");
local h=g.hammerBros.hammers[3];
for(local f=0;f<15;f+=1) updateHammerBroProjectiles(g);
requireSelfTest(h.state==0x81 && h.nesYSpeed==-2 && h.xSpeed==-1,"15-frame windup");
local hx=h.x,hy=h.y;updateHammerBroProjectiles(g);
requireSelfTest(h.x==hx-1 && h.y==hy-2,"released hammer motion");
// Test injury entry with a spy; actual shared hurtPlayer owns power/death logic.
local injuries=0;
local realHurtPlayer=hurtPlayer;
hurtPlayer=function(g,enemy=null) {if(g.player.invulnerable<=0 && g.player.starTimer<=0) injuries+=1;};
g.nesFrameCounter=1;g.player.x=1800;g.player.y=120;
h.x=1801;h.y=122;h.nesYSpeed=0;h.nesYMoveForce=0;h.nesYDummy=0;h.xSpeed=1;h.contact=false;
updateHammerBroProjectiles(g);
requireSelfTest(injuries==1 && h.xSpeed==-1,"hammer damage reverses projectile");
updateHammerBroProjectiles(g);requireSelfTest(injuries==1,"continuous contact latch");
h.contact=false;g.player.starTimer=2;h.xSpeed=1;
updateHammerBroProjectiles(g);requireSelfTest(injuries==1 && h.xSpeed==-1,"star deflects without damage");
g.player.starTimer=0;g.player.invulnerable=1;h.contact=false;h.xSpeed=1;
updateHammerBroProjectiles(g);requireSelfTest(injuries==1,"injury immunity delegates to hurtPlayer");
g.player.invulnerable=0;
// Fresh actor for each defeat mode, using real awardStomp and explodeFireball.
foreach(cause in ["stomp","fireball","star","block","shell"]) {
    local t=hbScenario(),b=t.hammerBros.enemies[0];b.awake=true;b.slot=0;
    t.player.x=b.x+4;t.player.y=b.y+4;t.nesFrameCounter=0;
    if(cause=="stomp") {t.player.nesYSpeed=2;collideHammerBro(t,b);}
    else if(cause=="star") {t.player.starTimer=3;collideHammerBro(t,b);}
    else if(cause=="fireball") {
        t.fireballs=[{active=true,exploding=false,x=b.x+4,y=b.y+4,vx=0,vy=0,explosionFrames=0}];
        collideHammerBro(t,b);
        requireSelfTest(t.fireballs[0].exploding,"fireball consumed");
    } else defeatHammerBro(t,b,cause);
    requireSelfTest((b.hbState&32)!=0 && t.floatingScores.len()==1 &&
        t.floatingScores[0].control==6,"defeat scores 1000 once: "+cause);
    requireSelfTest(!defeatHammerBro(t,b,cause),"cannot kill defeated actor twice");
    if(cause=="stomp") requireSelfTest(b.nesYSpeed==0 && t.player.nesYSpeed==-3,"stomp clears motion and bounces");
}
local t=hbScenario();t.cameraX=1700;
for(local i=0;i<5;i+=1) {local b=makeEnemy(110,8,"goomba");b.awake=true;b.slot=i;t.goombas.append(b);}
updateHammerBros(t);requireSelfTest(!t.hammerBros.enemies[0].awake,"five occupied slots defer spawn");
t.goombas[t.goombas.len()-1].alive=false;updateHammerBros(t);
requireSelfTest(t.hammerBros.enemies[0].awake && t.hammerBros.enemies[0].slot==4,"released slot reused");
t.hammerBros.random[1]=0;requireSelfTest(!spawnHammerBroHammer(t,t.hammerBros.enemies[0]),"misc OAM alias rejects slot4 conflict");
g.cameraX=e.x+57;stepHammerBro(g,e);
requireSelfTest(!e.alive && e.slot==-1,"offscreen actor retires");
h.y=249;updateHammerBroProjectiles(g);requireSelfTest(g.hammerBros.hammers[3]==null,"offscreen hammer retires");
local other=hbScenario();other.world=2;local x=other.hammerBros.enemies[0].x;
updateHammerBros(other);requireSelfTest(other.hammerBros.enemies[0].x==x,"other worlds untouched");
initializeHammerBros(other,[0x17,5,255]);requireSelfTest(other.hammerBros.enemies.len()==0,"initialization is gated");
hurtPlayer=realHurtPlayer;
foreach(big in [false,true]) {
    local damage=hbScenario(),b=damage.hammerBros.enemies[0];
    damage.player.x=b.x+4;damage.player.y=b.y+4;damage.player.big=big;
    damage.player.nesYSpeed=0;damage.nesFrameCounter=0;
    collideHammerBro(damage,b);
    requireSelfTest(big?(!damage.player.big && damage.player.invulnerable>0):
        damage.player.dead,"real shared injury path");
}
// Render collection must contain six actual OAM cells per bro, two per hammer.
local visual=hbScenario();visual.cameraX=1700;visual.displayCameraX=1700;visual.nesFrameCounter=8;
updateHammerBros(visual);visual.hammerBros.random[1]=3;
spawnHammerBroHammer(visual,visual.hammerBros.enemies[0]);
oamCollecting=true;oamEntries={};drawHammerBros(visual,false);oamCollecting=false;
requireSelfTest(oamEntries.len()==14,"two bros and one hammer collect 14 OAM sprites");
print("HAMMER_BROS_REGRESSION_OK cpu_frames="+checks+"\n");
