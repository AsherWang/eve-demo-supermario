eve_init <- function() {};eve_update <- function(dt) {};eve_render <- function() {};eve_quit <- function() {};
dofile("main.nut");loadTexture=function(path){return path;};loadAssets();PARITY_MOVIE_ENABLED=false;
foreach(world in [6,7,8]) foreach(power in [0,1,2]) {
    local g=createGame();g.player.big=power>0;g.player.fire=power==2;g.player.height=power>0?32.0:16.0;
    g.score=12300;g.coins=21;g.lives=3;startLevel(g,world,1);
    requireSelfTest(isWarpDestinationEntry(g) && g.areaWidth==48 && g.warpEntry.descriptor.entryOnly &&
        g.player.big==(power>0) && g.player.fire==(power==2) && g.score==12300 && g.coins==21 && g.lives==3,
        "warp entrance preserves powers/progress and declares only 48 columns");
    if(world==8) requireSelfTest(g.goombas[0].awake && g.goombas[0].slot==0 && g.goombas[0].x==287,
        "original first-control origin has already admitted and moved its Buzzy Beetle");
    local x=g.player.x;g.input.right=true;
    for(local f=0;f<40;f+=1) simulateFixed(g,FIXED_DT);
    requireSelfTest(g.state=="playing" && !g.player.dead && g.player.x>x && g.world==world,
        "all authentic destination entries accept forty right-input frames");
    if(world==8) requireSelfTest(g.goombas.len()>0 && isWarpEntryBeetle(g.goombas[0]) && g.goombas[0].awake,
        "8-1 early Buzzy Beetle must be parsed and active, never suppressed");
    print("WARP_ENTRY_PASS "+world+" power="+power+" x="+g.player.x+"\n");
}
// Integration from the actual 4-2 pipe handler. This is a focused transition
// fixture, NOT a successful traversal of the whole course or vine branch.
foreach(entry in [{column=50,world=8},{column=54,world=7},{column=58,world=6}]) foreach(power in [0,1,2]) {
    local g=createGame();startLevel(g,4,2);buildWorld42Area(g,"vineWarp");
    g.world42.warpActive=true;g.world42Transition.phase="done";g.state="playing";
    g.score=43200;g.coins=19;g.player.big=power>0;g.player.fire=power==2;g.player.height=power>0?32.0:16.0;
    local pipe=null;foreach(p in g.enterablePipes) if(p.x==entry.column) pipe=p;
    requireSelfTest(pipe!=null,"real warp pipe exists in ROM map");
    resetPlayerForArea(g,entry.column*16+8,pipe.row*16-32);g.player.grounded=true;g.input.down=true;
    requireSelfTest(tryWorld42Pipe(g) && g.warpWorld==entry.world,"left8 middle7 right6 pipe dispatch");
    local random=g.world42Transition.random;
    for(local f=0;f<250 && !isWarpDestinationEntry(g);f+=1) simulateFixed(g,FIXED_DT);
    requireSelfTest(g.world==entry.world && g.state=="playing" && g.areaWidth==48 &&
        g.player.big==(power>0) && g.player.fire==(power==2) && g.score==43200 && g.coins==19,
        "real 4-2 warp handoff restores target entrance and progress");
    requireSelfTest(g.lakitu.random==random && g.warpEntryRandom==g.nesRandom,
        "warp handoff retains preceding NMI random register by alias");
    local x=g.player.x;g.input.down=false;g.input.right=true;
    for(local f=0;f<40;f+=1) simulateFixed(g,FIXED_DT);
    requireSelfTest(g.player.x>x && !g.player.dead && g.state=="playing","warp recovery accepts 40 right frames");
    print("WARP_HANDOFF_PASS "+entry.world+" power="+power+" x="+g.player.x+"\n");
}
print("WARP_ENTRIES_OK\n");
