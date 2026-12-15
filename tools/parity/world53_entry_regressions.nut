eve_init <- function() {};eve_update <- function(dt) {};eve_render <- function() {};eve_quit <- function() {};
dofile("main.nut");loadTexture=function(path){return path;};loadAssets();loadWorld13Assets();
foreach(seed in [[200,173,60,102,30,210,239],[1,2,3,4,5,6,7]]) {
    local g=createGame();g.world=5;g.level=3;g.state="nextStageLoad";g.stageLoadFrames=0;
    g.loadingRenderLevel <- 2;g.loadingPlayerBig <- false;g.loadingPlayerFire <- false;
    g.loadingWorldTransition <- false;g.world52Random <- clone seed;
    local shared=g.world52Random,expected=clone seed;
    for(local i=0;i<167;i+=1) {hammerBrosAdvanceRandom(expected);simulateFixed(g,FIXED_DT);}
    requireSelfTest(g.world53.random==shared,"5-2 RNG array must remain shared");
    for(local i=0;i<7;i+=1) requireSelfTest(shared[i]==expected[i],"exactly one NMI RNG shift per load frame");
    requireSelfTest(g.world==5 && g.level==3 && g.state=="playing","5-3 genuine control after loading");
    requireSelfTest(g.world13Bullets.len()==1,"loader must initialize one frenzy bullet");
    print("WORLD53_ENTRY_TRANSITION x="+g.player.x+" bulletY="+g.world13Bullets[0].y+"\n");
}
