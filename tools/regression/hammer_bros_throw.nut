// Continuous original-route prefix; only controller input changes after initialization.
eve_init <- function() {};eve_update <- function(dt) {};eve_render <- function() {};eve_quit <- function() {};
dofile("main.nut");loadTexture=function(path){return path;};loadAssets();PARITY_MOVIE_ENABLED=false;
dofile("tests/fixtures/hammer_bros_throw.nut");
local g=createGame();startLevel(g,3,1);initializeWorld31Parity(g);
g.player.parityOriginFriction=true;parityInitialize(g);
foreach(f,mask in HAMMER_THROW_MASKS) {
    parityApplyMask(g,mask);
    if(f==0) g.nesFrameCounter=(g.nesFrameCounter+1)&255;else simulateFixed(g,FIXED_DT);
    g.input.jumpQueued=false;g.input.fireQueued=false;g.input.resetQueued=false;
    local expected=array(9,null);
    if(f in HAMMER_THROW_RAM) foreach(row in HAMMER_THROW_RAM[f]) expected[row[0]]=row;
    foreach(slot,h in g.hammerBros.hammers) {
        local row=expected[slot];
        requireSelfTest((h==null)==(row==null),"original misc occupancy "+f+" slot "+slot);
        if(h!=null) requireSelfTest(h.state==row[1] && h.x==row[2] && h.y==row[3],
            "original misc state/position "+f+" slot "+slot);
    }
    requireSelfTest(!g.player.dead && g.lives==3,"no injury on original prefix "+f);
}
print("HAMMER_THROW_ROUTE_OK frames=1100 spawn=682,698\n");
