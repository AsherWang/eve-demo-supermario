// Initialization fixtures, separate from continuous route acceptance.
eve_init <- function() {};eve_update <- function(dt) {};eve_render <- function() {};eve_quit <- function() {};
dofile("main.nut");loadTexture=function(path) {return path;};loadAssets();PARITY_MOVIE_ENABLED=false;
local g=createGame();startLevel(g,4,3);
g.cameraX=624;g.player.nesXScroll=1;
updateWorld43Platforms(g);
local found=false;
foreach(p in g.platforms) if(p.x==928) found=p.awake;
requireSelfTest(found,"World43 platform parser must use the current scrolling boundary");
g=createGame();startLevel(g,4,3);
local owner=null,partner=null;
foreach(p in g.platforms) {
    p.retired=true;
    if(p.x==1536) owner=p;
    if(p.x==1456) partner=p;
}
owner.retired=false;partner.retired=false;partner.awake=true;partner.slot=0;
g.world43SlotYDummy[1]=141;
g.cameraX=1233;g.player.nesXScroll=0;
updateWorld43Platforms(g);
requireSelfTest(owner.slot==1 && owner.verticalDummy==141,
    "World43 scale must inherit the reused slot's vertical fraction");
print("WORLD43_REGRESSION_OK\n");
