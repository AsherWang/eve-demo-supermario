// Isolated scenarios; never loaded by runtime. No whole-level acceptance claim.
eve_init <- function() {};eve_update <- function(dt) {};eve_render <- function() {};eve_quit <- function() {};
dofile("main.nut");
loadTexture=function(path) {return path;};loadAssets();
dofile("scripts/hammer_bros.nut");loadHammerBrosAssets();
dofile("tests/fixtures/hammer_bros_gravity.nut");
dofile("tests/fixtures/hammer_bros_rng.nut");
local checks=0;
local realSolidAt=isSolidAt;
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
isSolidAt=realSolidAt;
// Full runtime hooks, with normal game state and the actual World31 stream.
local integrated=createGame();startLevel(integrated,3,1);
requireSelfTest(integrated.hammerBros.integrated && integrated.hammerBros.enemies.len()==2,
    "surface loader registers both ID5 actors");
local last=-1;
foreach(b in integrated.goombas) {
    requireSelfTest(b.streamOffset>=last,"merged actors retain original byte-stream order");last=b.streamOffset;
}
// Strip earlier commands in this fixture, then leave only one normal slot free.
local bro=integrated.hammerBros.enemies[0],next=integrated.hammerBros.enemies[1];
foreach(b in integrated.goombas) if(b.streamOffset<bro.streamOffset) b.alive=false;
integrated.cameraX=1520;integrated.player.x=1530;integrated.player.y=32;
integrated.player.previousX=1530;integrated.player.nesXScroll=0;integrated.vramAreaParserTask=0;
for(local n=0;n<4;n+=1) {
    local block=makeEnemyAt(1630+n*24,12,"goomba");block.awake=true;block.slot=n;
    integrated.goombas.append(block);
}
updateGoombas(integrated,FIXED_DT);
requireSelfTest(bro.awake && bro.slot==4 && bro.y==120 && bro.jumpTimer==0 && !next.awake,
    "source-order allocation at +48 margin; newborn does not move");
updateGoombas(integrated,FIXED_DT);
requireSelfTest(bro.y!=120 || bro.jumpTimer>0,"newborn begins movement on next pass");
// Releasing slot0 during its update must not make a later command reuse it
// before the next frame. The current empty slot1 owns that admission instead.
local reuse=createGame();startLevel(reuse,3,1);reuse.cameraX=1520;
reuse.player.x=1530;reuse.player.previousX=1530;reuse.player.y=32;
reuse.player.nesXScroll=0;reuse.vramAreaParserTask=0;
local pending=reuse.hammerBros.enemies[0],retiring=makeEnemyAt(1400,12,"goomba");
retiring.awake=true;retiring.slot=0;
reuse.goombas=[retiring,pending];
reuse.world31.enemyCommands=[{offset=19,x=1808,group=false,entries=[pending]}];
reuse.world31.enemyCursor=0;
updateGoombas(reuse,FIXED_DT);
requireSelfTest(!retiring.alive && pending.slot==1 && pending.y==120,
    "visited slot cannot be filled again in the same frame");
// Even if host array order is reversed, one free slot admits the first raw
// stream command (a bro) rather than the following ordinary walker.
local order=createGame();startLevel(order,3,1);order.cameraX=1520;
order.player.x=1530;order.player.previousX=1530;order.player.y=32;
order.player.nesXScroll=0;order.vramAreaParserTask=0;
local firstBro=order.hammerBros.enemies[0],later=makeEnemyAt(1808,12,"goomba");
order.goombas=[later,firstBro];
order.world31.enemyCommands=[{offset=19,x=1808,group=false,entries=[firstBro]},
    {offset=21,x=1808,group=false,entries=[later]}];order.world31.enemyCursor=0;
for(local n=0;n<4;n+=1) {
    local blocker=makeEnemyAt(1630+n*24,12,"goomba");blocker.awake=true;blocker.slot=n;
    order.goombas.append(blocker);
}
updateGoombas(order,FIXED_DT);
requireSelfTest(firstBro.slot==4 && !later.awake,"raw command order beats host array order");
// Generic fireball collision must leave the bro for its own 1000-point handler.
bro.x=1650;bro.y=120;bro.hbState=0;bro.state="walking";bro.playerContact=false;
integrated.fireballs=[{active=true,exploding=false,x=1654.0,y=124.0,vx=0.0,vy=0.0,
    width=8.0,height=8.0,nesYSpeed=0,nesYMoveForce=0,nesYDummy=0,bouncing=false,explosionFrames=0}];
local score=integrated.score;updateFireballs(integrated,FIXED_DT);
requireSelfTest(bro.state=="walking" && integrated.score==score,"generic fireball path skips ID5");
collideHammerBro(integrated,bro);
requireSelfTest(bro.state=="flipped" && integrated.floatingScores.len()==1 &&
    integrated.floatingScores[0].control==6,"integrated fireball single award");
for(local n=0;n<5;n+=1) updateFloatingScores(integrated);
requireSelfTest(integrated.score==score+1000,"fireball gives exactly 1000");
local blockGame=createGame();startLevel(blockGame,3,1);
local victim=blockGame.hammerBros.enemies[0];victim.awake=true;victim.slot=0;
victim.x=1808;victim.y=120;
bumpEnemiesAbove(blockGame,113,9);bumpEnemiesAbove(blockGame,113,9);
requireSelfTest(victim.nesYSpeed==-4 && blockGame.floatingScores.len()==1 && blockGame.score==0,
    "block routes once through hammer defeat without generic 100 points");
local shellGame=createGame();startLevel(shellGame,3,1);
local target=shellGame.hammerBros.enemies[0];target.awake=true;target.slot=0;
local shell=makeEnemyAt(target.x,8,"koopa");shell.y=target.y;shell.state="shellMoving";
shell.awake=true;shell.slot=1;shellGame.goombas=[target,shell];
updateShellEnemyCollisions(shellGame);updateShellEnemyCollisions(shellGame);
requireSelfTest(shellGame.floatingScores.len()==1 && shellGame.floatingScores[0].control==4 &&
    shell.shellChain==1 && shellGame.score==0,"shell keeps single chain award");
// Misc-slot arbitration includes coins, powerups, plants and springs.
local misc=createGame();startLevel(misc,3,1);local owner=misc.hammerBros.enemies[0];
owner.awake=true;owner.slot=0;misc.hammerBros.random[1]=8;
startJumpingCoin(misc,100,8);
requireSelfTest(misc.coinEffect.miscSlot==8 && !spawnHammerBroHammer(misc,owner),"coin owns misc8");
misc.hammerBros.random[1]=3;misc.powerups=[{active=true}];
requireSelfTest(!spawnHammerBroHammer(misc,owner),"powerup owns alias5");misc.powerups=[];
requireSelfTest(spawnHammerBroHammer(misc,owner),"freed alias5 accepts hammer");
// The reference LFSR advances once per simulateFixed, even without any bro awake.
local rng=createGame();startLevel(rng,3,1);initializeWorld31Parity(rng);
simulateFixed(rng,FIXED_DT);
local expected=[100,86,158,51,15,105,119];
foreach(i,value in expected) requireSelfTest(rng.world31Random[i]==value,"reference RNG frame1");
for(local frame=2;frame<HAMMER_BROS_RNG.len();frame+=1) {
    simulateFixed(rng,FIXED_DT);
    foreach(i,value in HAMMER_BROS_RNG[frame])
        requireSelfTest(rng.world31Random[i]==value,"reference RNG frame "+frame);
}
local retained=rng.world31Random;loadWorld21Underground(rng);
requireSelfTest(!rng.hammerBros.enabled && rng.hammerBros.hammers[3]==null,"bonus clears hammers");
restoreWorld21Main(rng,4);
requireSelfTest(rng.hammerBros.enabled && rng.hammerBros.random==retained &&
    rng.hammerBros.enemies.len()==2,"bonus return reparses actors but retains RNG");
loadWorld21Sky(rng);requireSelfTest(!rng.hammerBros.enabled,"sky deactivates hammers");
restoreWorld21Main(rng,10);
foreach(b in rng.hammerBros.enemies) requireSelfTest(!b.alive,"sky return skips past ID5 commands");
local death=createGame();startLevel(death,3,1);death.cameraX=1700;finishPlayerDeath(death);
for(local n=0;n<166;n+=1) updateDeathReload(death);
requireSelfTest(death.hammerBros.enabled && death.hammerBros.enemies.len()==2 &&
    death.hammerBros.hammers[3]==null,"death reload reinitializes surface actors");
firstBro.displayGraphicsVisible=true;firstBro.displayX=1808;firstBro.displayY=120;
order.displayCameraX=1700;oamCollecting=true;oamEntries={};drawEnemy(order,firstBro);oamCollecting=false;
requireSelfTest(oamEntries.len()==6,"shared drawEnemy delegates six bro cells without generic draw");
print("HAMMER_BROS_INTEGRATION_OK\n");
print("HAMMER_BROS_REGRESSION_OK cpu_frames="+checks+"\n");
// ROM GetEnemyOffscreenBits boundaries, including byte/page carries.
foreach(camera in [512,767,768,1007]) for(local relative=-256;relative<=512;relative+=1)
    requireSelfTest(hammerBroCanThrow(camera+relative,camera)==(relative>0 && relative<=247),
        "ROM throw mask boundary");
// Pending scroll, not the preceding screen edge, controls admission.
local edge=hbScenario(),edgeBro=edge.hammerBros.enemies[0];
edgeBro.awake=true;edgeBro.slot=0;edgeBro.x=1948;edgeBro.y=120;
edgeBro.jumpTimer=100;edgeBro.throwTimer=0;edge.player.x=1600;
isSolidAt=function(g,x,y) {return false;};
stepHammerBro(edge,edgeBro,1701);
requireSelfTest(edge.hammerBros.hammers[3]!=null,"projected camera admits relative247");
isSolidAt=realSolidAt;
// Original DrawHammer OAM pairs at reference 745/746, including NES Y+1.
local cells=hbScenario();
cells.hammerBros.integrated=true;
foreach(pose in [0,1,2,3]) {
    cells.cameraX=pose%2==0?1723:1726;cells.displayCameraX=cells.cameraX;
    cells.hammerBros.displayHammers=[{slot=2,x=pose%2==0?1761:1760,
        y=pose%2==0?124:125,frame=pose}];
    oamCollecting=true;oamEntries={};drawHammerBroProjectiles(cells);oamCollecting=false;
    local a=oamEntries[0xa0],b=oamEntries[0xa4];
    requireSelfTest(pose%2==0?(a.x==42 && b.x==42 && a.y==125 && b.y==133):
        (a.x==34 && b.x==42 && a.y==130 && b.y==130),"cumulative hammer OAM pose "+pose);
}
local removal=hbScenario();local ownerRemoval=removal.hammerBros.enemies[0];
ownerRemoval.x=removal.cameraX-2;ownerRemoval.y=120;spawnHammerBroHammer(removal,ownerRemoval);
updateHammerBroProjectiles(removal);
requireSelfTest(removal.hammerBros.hammers[3]==null,"DrawHammer retires at relative zero");
print("HAMMER_BROS_OAM_EDGE_OK\n");
