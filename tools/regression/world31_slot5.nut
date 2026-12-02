// Original route, no terrain patches, teleports or damage exemptions.
eve_init <- function() {};eve_update <- function(dt) {};eve_render <- function() {};eve_quit <- function() {};
dofile("main.nut");loadTexture=function(path){return path;};loadAssets();PARITY_MOVIE_ENABLED=false;
dofile("tests/fixtures/world31_slot5.nut");
local g=createGame();startLevel(g,3,1);initializeWorld31Parity(g);
g.player.parityOriginFriction=true;parityInitialize(g);
for(local f=0;f<WORLD31_SLOT5_MASKS.len();f+=1) {
    parityApplyMask(g,WORLD31_SLOT5_MASKS[f]);
    if(f==0) g.nesFrameCounter=(g.nesFrameCounter+1)&255;
    else simulateFixed(g,FIXED_DT);
    g.input.jumpQueued=false;g.input.fireQueued=false;g.input.resetQueued=false;
    requireSelfTest(!g.player.dead && g.lives==3,"original route stays alive "+f);
    if(f in WORLD31_SLOT5_CHECKS) {
        local expected=WORLD31_SLOT5_CHECKS[f],item=null,p=g.player;
        foreach(e in g.powerups) if(e.active) item=e;
        local actual=[floor(p.x),p.y-(p.big && !p.crouching?0:16),p.nesXSpeed,p.nesYSpeed,
            g.score,g.state=="playing"?8:(g.state=="flagSlide"?4:(g.state=="nextStageLoad"?0:5)),
            item!=null,item!=null?item.romY:0,item!=null?item.nesXSpeed:0,
            expected[9]>=0?g.flagY:-1,expected[10]>=0?groundObjectState(g).slot5YDummy:-1];
        for(local i=0;i<actual.len();i+=1)
            requireSelfTest(actual[i]==expected[i],"slot5 route frame "+f+" field "+i);
    }
    if(f==1353) requireSelfTest(g.state=="flagSlide","flag continues until original threshold pass");
    if(f==1354) requireSelfTest(g.state=="endLevel","flag score and task advance together");
    if(f==2117) requireSelfTest(g.vramBufferAddrCtrl==10,"night snow palette packet");
}
requireSelfTest(g.world==3 && g.level==2 && g.state=="playing","normal 3-2 entry");
print("WORLD31_SLOT5_OK frames=2193 lives=3\n");
