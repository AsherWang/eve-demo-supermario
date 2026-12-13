// Explicit unit state construction, never route or strict acceptance evidence.
function runWorld44SelfTest() {
    foreach(page in [5,9]) foreach(heightDelta in [-1,0,1]) foreach(grounded in [false,true]) {
        local g=createGame();startLevel(g,4,4);
        g.world44.loopCommand=true;g.world44.currentColumn=page*16;
        g.world44.parserColumn=page*16-2;g.vramAreaParserTask=0;
        g.cameraX=(page-1)*256.0;g.displayCameraX=g.cameraX-2;
        g.player.x=g.cameraX+112;g.player.previousX=g.player.x-2;
        g.player.y=(page==5?64:176)+16+heightDelta;g.player.grounded=grounded;
        g.world44.bowser.flameTimerCtrl=5;g.world44.ambientFlameTimer=91;
        g.time=231;g.lives=2;g.player.nesXSpeed=40;g.player.nesXMoveForce=127;
        local x=g.player.x,camera=g.cameraX;
        requireSelfTest(world44ProcessLoopCommand(g),"matching maze decision must execute");
        local correct=heightDelta==0 && grounded;
        requireSelfTest(g.world44.loopDecisions[0].correct==correct,"exact height and grounded predicate");
        requireSelfTest(g.player.x==x-(correct?0:1024) && g.cameraX==camera-(correct?0:1024),"four-page rewind");
        requireSelfTest(g.time==231 && g.lives==2 && g.player.nesXSpeed==40 && g.player.nesXMoveForce==127,"loop preserves time/lives/motion");
        requireSelfTest(!g.world44.loopCommand,"loop command consumed");
        requireSelfTest(g.world44.bowser.flameTimerCtrl==5 && g.world44.ambientFlameTimer==91,"loop retains global flame counters");
        if(!correct) requireSelfTest(g.world44.areaDataOffset==(page==5?0x12:0x36),"ROM parser restart offset");
    }
    local g=createGame();startLevel(g,4,4);
    requireSelfTest(g.world44.firebars.len()==5 && g.world44.podoboos.len()==1,"complete normal enemy stream");
    requireSelfTest(g.world44.bowser.originX==167*16 && g.world44.retainer.x==185*16,"Bowser/retainer stream placement");
    requireSelfTest(g.plants.len()==1 && g.plants[0].x==648 && g.plants[0].baseY==160,"pipe-generated plant");
    requireSelfTest(g.time==400,"castle ROM timer header");
    requireSelfTest(g.world44.axeX==173*16 && g.world44.bridgeRight==172,"authentic final room");
    g.player.x=100;g.player.y=116;g.player.big=false;g.player.crouching=false;
    local boss={x=100,y=110,movingDir=2};
    g.nesFrameCounter=2;
    requireSelfTest(world44BowserHitsPlayer(g,boss),"Bowser collision on even ROM frames");
    g.nesFrameCounter=3;
    requireSelfTest(!world44BowserHitsPlayer(g,boss),"Bowser collision skips odd ROM frames");
    local oldCollecting=oamCollecting,oldEntries=oamEntries;
    oamCollecting=true;oamEntries={};g.cameraX=0;g.displayCameraX=0;
    world44CollectPodobooBlankRow(g,{x=100,drawY=111,slot=1});
    requireSelfTest(oamEntries.len()==2,"transparent Podoboo row consumes two OAM slots");
    foreach(key,entry in oamEntries) requireSelfTest(entry.y==112,"blank OAM uses original top row Y");
    oamCollecting=oldCollecting;oamEntries=oldEntries;
    print("WORLD44_SELF_TEST_PASS\n");
}
