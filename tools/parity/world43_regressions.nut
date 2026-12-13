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
// OffscreenBoundsCheck releases each scale independently, even while its
// partner remains onscreen. This admits the next enemy into the freed slot.
g=createGame();startLevel(g,4,3);
foreach(p in g.platforms) {
    p.retired=true;
    if(p.x==880) owner=p;
    if(p.x==768) partner=p;
}
owner.retired=false;partner.retired=false;
owner.awake=true;owner.slot=1;partner.awake=true;partner.slot=0;
g.cameraX=841;g.player.nesXScroll=0;
updateWorld43Platforms(g);
requireSelfTest(partner.retired && partner.slot<0 && !owner.retired,
    "Each scale must retire at its own left boundary");

// Primary rope writes survive a secondary-buffer NMI and become visible
// only when that primary buffer is consumed.
g=createGame();startLevel(g,4,3);
local column=49,row=10;
g.world43RopeQueued.append({column=column,row=row,filled=true});
consumeWorld43Ropes(g,true);
requireSelfTest(g.world43RopeQueued.len()==1 && !g.world43RopeRows[column][row],
    "Secondary NMI must retain pending rope writes");
consumeWorld43Ropes(g,false);
requireSelfTest(g.world43RopeQueued.len()==0 && g.world43RopeRows[column][row],
    "Primary NMI must consume the rope packet");
print("WORLD43_REGRESSION_OK\n");
