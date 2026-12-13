// Runtime lifecycle and lazy scheduling contracts; not a whole-course movie.
eve_init <- function() {};eve_update <- function(dt) {};eve_render <- function() {};eve_quit <- function() {};
dofile("main.nut");loadTexture=function(path) {return path;};loadAssets();PARITY_MOVIE_ENABLED=false;
function world41Scenario() {local g=createGame();startLevel(g,4,1);initializeWorld41Parity(g);return g;}
function requireLakituRandom(g,expected,label) {
    foreach(n,v in expected) requireSelfTest(g.nesRandom[n]==v,label+" byte="+n);
    requireSelfTest(g.nesRandom==g.lakitu.random,label+" shares RAM array");
}
local g=world41Scenario();
requireSelfTest(g.plants[0].slot==0 && g.plants[0].awake && g.plants[0].y==159,"origin plant slot");
requireSelfTest(g.world41.enemyOffset==3 && g.world41.enemyPage==1,"origin area-link parsing");
g.cameraX=177;g.player.x=289;g.player.previousX=289;g.player.nesXScroll=0;g.vramAreaParserTask=0;
updateGoombas(g,FIXED_DT);
local owner=lakituSlotActor(g,1);
requireSelfTest(owner!=null && owner.kind=="lakitu" && owner.x==480 && owner.y==40 &&
    g.lakitu.frenzy==0 && g.goombas.len()==1,"stream $11 initializes without same-slot movement");
updateGoombas(g,FIXED_DT);
local egg=lakituSlotActor(g,2);
requireSelfTest(owner.x<480 && egg!=null && egg.rawState==5 && egg.y==32 &&
    egg.nesYSpeed==-3 && g.lakitu.timer==128,"lower slot movement precedes higher slot frenzy spawn");
local held=g.lakitu.timer;
g.cameraX=1489;g.player.x=1601;g.player.previousX=1601;owner.x=1700;
g.world41.enemyOffset=5;g.world41.enemyPage=1;g.world41.enemyPageSelected=false;
world41ParseEnemySlot(g,3,g.cameraX);
requireSelfTest(g.world41.enemyOffset==7 && g.lakitu.timer==held,"duplicate $11 preserves cursor and frenzy delay");
world41ParseEnemySlot(g,3,1538);
requireSelfTest(g.world41.enemyOffset==9,"duplicate command advances only behind ScreenRight");
// Explicit EndFrenzy uses the same stream parser, even though the shipped
// 4-1 stream contains only area links, page commands, and three Lakitus.
local descriptor=clone g.world41.descriptor;descriptor.enemies=[0x08,0x98,255];g.world41.descriptor=descriptor;
g.world41.enemyOffset=0;g.world41.enemyPage=0;g.world41.enemyPageSelected=false;
world41ParseEnemySlot(g,3,0);
requireSelfTest(owner.rawState==1 && g.lakitu.frenzy==0 && g.world41.enemyOffset==0,"EndFrenzy clears buffer and starts retreat");
moveLakitu(g,owner,g.cameraX);requireSelfTest(owner.xSpeed==-16,"EndFrenzy retreats at one pixel per frame");

g=world41Scenario();local random=g.nesRandom;
g.cameraX=2200;g.player.x=2312;g.player.previousX=2312;
activateLakitu(g,2400,40,1);g.lakitu.frenzy=18;g.lakitu.timer=51;
loadWorld21Underground(g);
requireSelfTest(!g.lakitu.enabled && g.nesRandom==random && g.goombas.len()==0,"branch disables actors but preserves NMI bytes");
local next=clone random;hammerBrosAdvanceRandom(next);simulateFixed(g,FIXED_DT);
requireLakituRandom(g,next,"underground NMI");
restoreWorld21Main(g,10);
requireSelfTest(g.lakitu.enabled && g.lakitu.frenzy==0 && g.lakitu.timer==0 &&
    g.goombas.len()==0 && g.cameraX==2560 && g.nesRandom==random,"return resets subsystem without reseeding");
requireSelfTest(g.lakitu.enemyPass==world41EnemyPass,"search callback is a global function, not a closure");
// A memoized copy preserves the shared RNG array exactly as the route search does.
function copyLakituState(value,memo=null) {
    local t=typeof value;if(t!="table" && t!="array") return value;
    if(memo==null) memo={};if(value in memo) return memo[value];
    local out=t=="table"?{}:[];memo[value] <- out;
    if(t=="table") foreach(k,v in value) out[k] <- copyLakituState(v,memo);
    else foreach(v in value) out.append(copyLakituState(v,memo));
    return out;
}
local copy=copyLakituState(g);
requireSelfTest(copy.nesRandom==copy.lakitu.random && copy.nesRandom!=g.nesRandom &&
    copy.lakitu.enemyPass==world41EnemyPass,"deepcopy preserves alias without rebinding");

g=world41Scenario();g.lakitu.timer=51;g.player.dead=true;g.player.deadFrames=0;
next=clone g.nesRandom;hammerBrosAdvanceRandom(next);simulateFixed(g,FIXED_DT);
requireLakituRandom(g,next,"death NMI");
requireSelfTest(g.lakitu.timer==51,"TimerControl freezes frenzy, not global RNG");
g.state="deathReload";g.deathReloadFrames=0;updateWorld21DeathReload(g);
requireSelfTest(!g.lakitu.enabled,"death reload disables old actors");
g=world41Scenario();g.world41.slotXFractions[2]=0.75;g.world41.slotYRegisters <- [null,null,{speed=2,force=44,dummy=81},null,null];
activateLakitu(g,480,40,1);initializeWorld21Checkpoint(g,6);
requireSelfTest(g.goombas.len()==0 && g.world41.slotXFractions[2]==0 && g.world41.slotYRegisters[2]==null,
    "checkpoint clears motion registers and enemy objects");
foreach(p in g.plants) if(p.x<1536) requireSelfTest(!p.active && !p.awake,"checkpoint retires old plants");
startLevel(g,4,3);requireSelfTest(!g.lakitu.enabled,"next-stage dispatch disables Lakitu");
print("LAKITU_INTEGRATION_OK scheduler=lazy rng=shared branch=reset death=freeze checkpoint=clear deepcopy=alias\n");
