// Explicit unit fixtures: player/actor mutation here is NOT a route movie.
function runWorld34SelfTest() {
    local g=createGame();startLevel(g,3,4);
    requireSelfTest(isWorld34(g) && g.areaWidth==160 && g.time==300 && g.checkpointPage==0,
        "3-4 identity, width, time, no midpoint");
    requireSelfTest(ROM_WORLD_3_4_AREA.len()==109 && ROM_WORLD_3_4_ENEMY.len()==43,
        "CastleArea4 streams");
    requireSelfTest(g.world34.firebars.len()==9 && g.world34.podoboos.len()==6 && g.platforms.len()==1,
        "all normal-mode hazards and moving platform");
    requireSelfTest(g.world34.metatiles[141][6]==0xc5 && g.world34.bowser.x==2160 &&
        g.world34.retainer.x==2448 && g.platforms[0].spawnX==2208,
        "original axe/Bowser/platform/retainer positions");
    foreach(bar in g.world34.firebars) {
        local origin=clone bar;
        for(local i=0;i<1024;i+=1) world34TickFirebar(bar);
        requireSelfTest(bar.spinLow==origin.spinLow && bar.spinHigh==origin.spinHigh,
            "short firebar completes five rotations in 1024 ticks");
    }
    local reused=createGame();startLevel(reused,3,4);
    local pod=reused.world34.podoboos[4];
    reused.world34.podoboos=[pod];reused.world34.firebars=[];reused.platforms=[];
    reused.world34.bowser=null;reused.world34.flameSourceX=-1;
    reused.world34.firebarSlots=array(5,null);reused.world34.slotVerticalDummy[0]=110;
    reused.cameraX=1600;
    updateWorld34Actors(reused);
    requireSelfTest(pod.awake && pod.slot==0 && pod.verticalDummy==110,
        "Podoboo inherits reused enemy slot vertical fraction");
    foreach(page in [0,5,8]) {
        local dead=createGame();startLevel(dead,3,4);dead.cameraX=page*256.0;
        dead.score=12300;dead.coins=7;dead.player.big=true;dead.player.fire=true;
        finishPlayerDeath(dead);
        for(local f=0;f<166;f+=1) updateWorld34DeathReload(dead);
        requireSelfTest(isWorld34(dead) && dead.checkpointPage==0 && dead.cameraX==0 &&
            dead.player.x==40 && dead.player.y==96 && dead.lives==2 && !dead.player.dead &&
            !dead.player.big && !dead.player.fire && dead.score==12300 && dead.coins==7,
            "death from any page returns to castle entrance preserving progress");
    }
    foreach(fireDefeat in [false,true]) {
        local clear=createGame();startLevel(clear,3,4);
        clear.cameraX=2027;clear.displayCameraX=2027;
        if(fireDefeat) for(local i=0;i<5;i+=1) world34HurtBowser(clear);
        clear.player.x=2256;clear.player.y=114;clear.player.nesYSpeed=1;
        updateWorld34Actors(clear);
        requireSelfTest(clear.state=="world34Axe","downward axe foot probe starts clear");
        for(local f=0;f<2200 && clear.state!="nextStageLoad";f+=1) simulateFixed(clear,FIXED_DT);
        requireSelfTest(clear.world==4 && clear.level==1 && clear.state=="nextStageLoad" &&
            clear.world34.bridgeOffset==(fireDefeat?0:15) && clear.world34.rescued &&
            clear.world34.primaryMsgCounter==4 && clear.world34.bowser.hidden,
            "axe and fire defeat branches finish rescue and request next world");
    }
    local erase=createGame();startLevel(erase,3,4);
    erase.player.x=2245;erase.player.y=112;erase.player.nesYSpeed=1;
    requireSelfTest(world34CheckAxeContact(erase),"right foot contacts axe cell");
    requireSelfTest(world34TileTexture(erase,141,8,TILE_EMPTY)!=null,"axe remains in queued contact frame");
    world34PrepareActorGraphics(erase);
    requireSelfTest(world34TileTexture(erase,141,8,TILE_EMPTY)!=null,"axe survives first presentation pass");
    world34PrepareActorGraphics(erase);
    requireSelfTest(world34TileTexture(erase,141,8,TILE_EMPTY)==null && erase.world34.bridgeOffset==0,
        "right probe VRAM erase appears before bridge collapse");
    local lava=createGame();startLevel(lava,3,4);
    lava.player.x=129*16.0;lava.player.y=202;lava.player.grounded=false;
    updateWorld34Actors(lava);requireSelfTest(lava.player.dead,"lava remains fatal");
    foreach(power in [0,1,2]) {
        local transition=createGame();startLevel(transition,3,4);
        transition.player.big=power>0;transition.player.fire=power==2;
        transition.time=211;transition.score=1200;transition.coins=5;
        beginWorld41Load(transition);
        requireSelfTest(transition.loadingPlayerBig==(power>0) && transition.loadingPlayerFire==(power==2) &&
            transition.loadingRemainingTime==211 && transition.score==1200 && transition.coins==5 &&
            transition.loadingScene.world==3 && transition.loadingScene.level==4,
            "next-world load retains power/progress and source scene");
    }
    local rescue=createGame();startLevel(rescue,3,4);rescue.state="world34Rescue";rescue.time=255;rescue.score=600;
    for(local f=0;f<256;f+=1) updateWorld34Transition(rescue);
    requireSelfTest(rescue.time==255 && rescue.score==600,"castle messages award no timer bonus");
    print("World 3-4 mechanics self-test passed.\n");
}
