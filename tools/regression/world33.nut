// Isolated contact fixtures: deliberate placement here is NOT route evidence.
eve_init <- function() {};eve_update <- function(dt) {};eve_render <- function() {};eve_quit <- function() {};
dofile("main.nut");loadTexture=function(path) {return path;};loadAssets();PARITY_MOVIE_ENABLED=false;
dofile("tools/regression/world33_hooks.nut");loadWorld33Assets();
local g=createGame();initializeWorld33Diagnostic(g);
requireSelfTest(g.world==3 && g.level==3 && g.time==300 && g.flagX==2416,"world33 entry");
// The first simulated pass represents the captured original control frame:
// countdown $0787=23, interval divider $077f=1; first second ticks at frame 23.
local timerGame=createGame();initializeWorld33Diagnostic(timerGame);
for(local f=0;f<24;f+=1) {
    parityApplyMask(timerGame,0);simulateFixed(timerGame,FIXED_DT);
    if(f==0) requireSelfTest(timerGame.gameTimerControl==23 && timerGame.intervalTimerControl==1,"ROM initial timer phase");
    requireSelfTest(timerGame.time==(f<23?300:299),"ROM first countdown frame");
}
// Waiting at the normal entrance must preserve the ROM entrance profile.
for(local i=0;i<8;i+=1) {parityApplyMask(g,0);simulateFixed(g,FIXED_DT);}
parityApplyMask(g,130);simulateFixed(g,FIXED_DT);
requireSelfTest(g.player.nesXSpeed==1 && g.player.nesXForce==48 &&
    g.player.nesXMoveForce==16,"first direction uses ROM entrance acceleration after idle");
startWorld33(g);
local scales=[],drops=[],horizontal=[];
foreach(p in g.platforms) {
    if(p.motion=="balance") scales.append(p);
    if(p.motion=="drop") drops.append(p);
    if(p.motion=="horizontal") horizontal.append(p);
}
requireSelfTest(scales.len()==4 && drops.len()==1 && horizontal.len()==6,"ROM platform inventory");
requireSelfTest(g.goombas.len()==7,"ROM enemy inventory");
requireSelfTest(scales[0].y==94 && scales[1].y==126 && drops[0].y==96,"ROM initializer coordinates");
local a=scales[0],b=scales[1],sum=a.y+b.y;
a.awake=true;b.awake=true;
g.player.x=a.x+16;g.player.y=a.y-16;g.player.previousY=g.player.y;g.player.grounded=true;
for(local i=0;i<80;i+=1) {
    a.previousY=a.y;b.previousY=b.y;g.player.previousY=g.player.y;
    updateWorld33Scales(g);
    requireSelfTest(a.y+b.y==sum,"attached scale pair conserves rope length");
    requireSelfTest(g.player.y+16==a.y,"rider is carried by scale");
}
requireSelfTest(a.y>94 && b.y<126,"loaded scale descends; opposite scale rises");
// Stop applying a rider and ensure friction settles the pair.
g.player.x=0;g.player.y=0;g.player.previousY=0;g.player.grounded=false;
for(local i=0;i<160;i+=1) {a.previousY=a.y;b.previousY=b.y;updateWorld33Scales(g);}
requireSelfTest(b.verticalSpeed==0 && b.verticalForce==0,"unloaded scale comes to rest");
// Explicitly place the opposite platform at top stop and load the lower one.
a.verticalY=180;a.y=180;a.previousY=180;b.verticalY=45;b.y=45;b.previousY=45;
g.player.x=a.x+16;g.player.y=164;g.player.previousY=164;g.player.grounded=true;
updateWorld33Scales(g);
requireSelfTest(a.falling && b.falling && g.floatingScores.len()==1,"continued load breaks rope and schedules 1000");
local oldA=a.y,oldB=b.y;
for(local i=0;i<20;i+=1) {a.previousY=a.y;b.previousY=b.y;g.player.previousY=g.player.y;updateWorld33Scales(g);}
requireSelfTest(a.y>oldA && b.y>oldB,"broken pair falls together");
local d=drops[0];d.awake=true;g.player.x=d.x+12;g.player.y=d.y-16;g.player.previousY=g.player.y;g.player.grounded=true;
for(local i=0;i<12;i+=1) {d.previousY=d.y;g.player.previousY=g.player.y;updateWorld33Scales(g);}
requireSelfTest(d.y>96 && g.player.y+16==d.y,"drop platform carries descending rider");
local dropY=d.y;g.player.x=0;g.player.y=0;g.player.previousY=0;
for(local i=0;i<10;i+=1) {d.previousY=d.y;updateWorld33Scales(g);}
requireSelfTest(d.y==dropY,"unoccupied drop platform does not move");
// Actual death state machine; fixture only selects the screen under test.
foreach(page in [0,4]) {
    startWorld33(g);g.lives=3;g.cameraX=page*256.0;g.player.dead=true;
    g.state="deathReload";g.deathReloadFrames=0;
    for(local i=0;i<166;i+=1) updateWorld33DeathReload(g);
    requireSelfTest(g.world==3 && g.level==3 && g.state=="playing" && g.lives==2 &&
        g.player.x==page*256+40 && !g.player.big,"death reload retains 3-3 checkpoint");
}
// Side and underside fixture reproduces the first reference divergence at frame 205.
startWorld33(g);local platform=g.platforms[0];platform.awake=true;platform.slot=1;
platform.x=451;platform.y=64;g.player.x=439;g.player.y=68;g.player.nesXSpeed=40;g.player.nesYSpeed=-4;
world33PlatformContact(g,platform);
requireSelfTest(g.player.x==438 && g.player.nesXSpeed==0 && (g.player.collisionBits&1)==0,
    "ROM first-platform side contact stops horizontal motion");
g.player.x=470;g.player.y=72;g.player.nesYSpeed=-4;
world33PlatformContact(g,platform);
requireSelfTest(g.player.nesYSpeed==1,"platform underside kills ascending jump");
// First platform edge: x+13 is inclusive, even when width=12 would miss.
g.player.x=419;g.player.y=50;g.player.nesYSpeed=4;g.player.grounded=false;
platform.x=432;platform.y=64;
world33PlatformRider(g,platform,432,64,432,64);
requireSelfTest(g.player.y==48 && g.player.grounded && g.player.nesYSpeed==0,
    "ROM inclusive right edge lands on first platform without one-frame delay");
// Reuse a released slot's fraction without a route-specific phase table.
startWorld33(g);local previous=g.goombas[0];previous.awake=true;previous.slot=0;
previous.world33LastSlot <- 0;previous.x=100.625;world33RememberEnemyFractions(g);
previous.slot=-1;previous.alive=false;world33RememberEnemyFractions(g);
foreach(e in g.goombas) {e.alive=false;e.slot=-1;}
foreach(pf in g.platforms) pf.retired=true;
local next=g.platforms[0];next.retired=false;next.x=100;next.awake=false;next.slot=-1;
g.nesFrameCounter=1;updateWorld33Platforms(g);
requireSelfTest(next.slot==0 && next.fraction==160,"horizontal platform inherits released slot fractional byte");
// Shared corpse geometry is integral; the ROM slot fraction survives it.
startWorld33(g);local corpse=g.goombas[0];corpse.slot=0;corpse.awake=true;
corpse.world33LastSlot <- 0;corpse.x=384.5;world33RememberEnemyFractions(g);
corpse.x=384;corpse.state="defeated";world33RememberEnemyFractions(g);
requireSelfTest(g.world33SlotFractions[0]==128,"stomp retains slot fractional byte");
// OffscreenBoundsCheck erases at the inclusive camera-minus-73 boundary.
startWorld33(g);foreach(e in g.goombas) {e.alive=false;e.slot=-1;}
foreach(pf in g.platforms) pf.retired=true;
local retiring=g.platforms[0];retiring.retired=false;retiring.awake=true;
retiring.slot=0;retiring.x=100;g.cameraX=173;g.player.nesXScroll=0;
updateWorld33Platforms(g);
requireSelfTest(retiring.retired,"platform retires at inclusive left bound");
retiring.retired=false;retiring.slot=0;retiring.x=100;
retiring.primaryCounter=2;retiring.secondaryCounter=1;retiring.fraction=240;
g.nesFrameCounter=1;updateWorld33Platforms(g);
requireSelfTest(retiring.x==101 && !retiring.retired,
    "retirement tests post-movement X when platform moves inside boundary");
print("WORLD33_REGRESSION_OK\n");
