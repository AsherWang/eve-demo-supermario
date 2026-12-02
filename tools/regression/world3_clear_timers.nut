// Bounded flag/settlement regressions; no route-specific runtime constants.
eve_init <- function() {};eve_update <- function(dt) {};eve_render <- function() {};eve_quit <- function() {};
dofile("main.nut");loadTexture=function(path){return path;};loadAssets();PARITY_MOVIE_ENABLED=false;
local flag=createGame();startLevel(flag,3,3);flag.state="flagSlide";
flag.player.runningTimer=10;flag.player.y=80;flag.flagY=48;
for(local n=0;n<10;n+=1) simulateFixed(flag,FIXED_DT);
requireSelfTest(flag.player.runningTimer==0,"NMI RunningTimer expires during flag slide");
local pure=createGame();pure.player.runningTimer=8;pure.player.parityOriginFriction=false;
updateNesHorizontalPhysics(pure,pure.player,1);updateNesHorizontalPhysics(pure,pure.player,1);
requireSelfTest(pure.player.runningTimer==8,"physics must not independently tick global timer");
for(local divider=0;divider<21;divider+=1) {
    local g=createGame();startLevel(g,3,3);g.state="raiseFlag";
    g.castleFlagY=113;g.fireworksRemaining=0;g.intervalTimerControl=divider;
    updateCourseClear(g,FIXED_DT);
    requireSelfTest(g.clearDelayFrames==5*21+divider+1,"six ticks retain current divider phase");
    local count=g.clearDelayFrames;
    for(local n=0;n<count-1;n+=1) updateCourseClear(g,FIXED_DT);
    requireSelfTest(g.state=="postClearDelay","delay cannot end before sixth divider edge");
    updateCourseClear(g,FIXED_DT);requireSelfTest(g.state=="levelComplete","sixth edge finishes delay");
}
local fireworks=createGame();startLevel(fireworks,3,3);fireworks.state="fireworks";
fireworks.fireworksRemaining=1;fireworks.fireworkSpawnFrames=0;fireworks.intervalTimerControl=7;
fireworks.fireworksOffsetState=5;
updateCourseClear(fireworks,FIXED_DT);local duration=fireworks.clearDelayFrames;
for(local n=0;n<10;n+=1) updateCourseClear(fireworks,FIXED_DT);
requireSelfTest(fireworks.fireworks.len()==1 && fireworks.clearDelayFrames==duration-10,
    "last explosion lifetime overlaps star-flag interval delay");
local score=fireworks.score;
for(local n=0;n<22;n+=1) updateFireworks(fireworks,FIXED_DT);
requireSelfTest(fireworks.score==score && fireworks.fireworks.len()==1,"explosion has not expired early");
updateFireworks(fireworks,FIXED_DT);
requireSelfTest(fireworks.score==score+500 && fireworks.fireworks.len()==0,
    "integrated explosion awards points after 23 remaining passes");
foreach(world in [1,3]) {
    local clear=createGame();startLevel(clear,world,3);
    local enemy=makeEnemy(8,8,"goomba");enemy.awake=true;enemy.slot=0;
    enemy.state="defeated";enemy.intervalTimer=0x0e;clear.goombas=[enemy];
    updateGoombas(clear,FIXED_DT);
    requireSelfTest(enemy.alive==(world==1),"legacy World 1-3 erase delay stays scoped to its world");
}
local handoff=createGame();startLevel(handoff,3,3);handoff.state="levelComplete";
local p=handoff.player;p.x=handoff.castleX+34;p.y=192;p.grounded=true;
p.nesXSpeed=4;p.nesXForce=128;p.nesXMoveForce=240;p.nesXSpeedAbsolute=3;
p.movingDir=1;p.parityOriginFriction=false;p.runningTimer=0;p.runningSpeed=0;
local origin=p.x;beginNextStageLoad(handoff,FIXED_DT);
requireSelfTest(p.x==origin && p.nesXSpeed==0 && (p.collisionBits&1)==0,
    "last PlayerEndLevel pass still runs castle-side collision");
print("WORLD3_CLEAR_TIMERS_OK\n");

// Original tall-castle star-flag origin is2528, first three-firework X2512.
local tallCastle=createGame();startLevel(tallCastle,3,3);
tallCastle.state="fireworks";tallCastle.fireworksRemaining=3;
tallCastle.fireworksOffsetState=3;tallCastle.fireworkSpawnFrames=0;
updateCourseClear(tallCastle,FIXED_DT);
requireSelfTest(tallCastle.fireworks[0].x==2512 && tallCastle.fireworks[0].y==48,
    "large castle launches fireworks relative to its parser star-flag column");
local departing=createGame();startLevel(departing,3,3);
departing.state="endLevel";departing.player.endLevelClimbing=false;
departing.player.grounded=true;departing.player.nesXSpeed=0;
departing.player.nesXSpeedAbsolute=40;departing.player.facing=-1;departing.player.movingDir=1;
updatePlayerAnimationState(departing);
requireSelfTest(departing.player.animationFrame==-4,
    "pole departure retains skid graphics while facing opposes latched speed");
print("WORLD3_CLEAR_PRESENTATION_OK\n");
