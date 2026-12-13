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
