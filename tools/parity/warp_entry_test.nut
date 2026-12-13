eve_init <- function() {};eve_update <- function(dt) {};eve_render <- function() {};eve_quit <- function() {};
dofile("main.nut");loadTexture=function(path){return path;};loadAssets();PARITY_MOVIE_ENABLED=false;
foreach(world in [6,7,8]) foreach(power in [0,1,2]) {
    local g=createGame();g.player.big=power>0;g.player.fire=power==2;g.player.height=power>0?32.0:16.0;
    g.score=12300;g.coins=21;g.lives=3;startLevel(g,world,1);
    requireSelfTest(isWarpDestinationEntry(g) && g.areaWidth==48 && g.warpEntry.descriptor.entryOnly &&
        g.player.big==(power>0) && g.player.fire==(power==2) && g.score==12300 && g.coins==21 && g.lives==3,
        "warp entrance preserves powers/progress and declares only 48 columns");
    local x=g.player.x;g.input.right=true;
    for(local f=0;f<40;f+=1) simulateFixed(g,FIXED_DT);
    requireSelfTest(g.state=="playing" && !g.player.dead && g.player.x>x && g.world==world,
        "all authentic destination entries accept forty right-input frames");
    if(world==8) requireSelfTest(g.goombas.len()>0 && isWarpEntryBeetle(g.goombas[0]) && g.goombas[0].awake,
        "8-1 early Buzzy Beetle must be parsed and active, never suppressed");
    print("WARP_ENTRY_PASS "+world+" power="+power+" x="+g.player.x+"\n");
}
print("WARP_ENTRIES_OK\n");
