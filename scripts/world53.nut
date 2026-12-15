// World 5-3 uses GroundArea7 with SecondaryHardMode enabled.
function isWorld53(g) {return g.world==5 && g.level==3;}
function loadWorld53Assets() {loadWorld13Assets();}
function decodeWorld53Enemies(g) {
    local data=ROM_WORLD_1_3_ENEMIES,page=0,cursor=0;
    local horizontalPlatformCount=0;
    local horizontalMoveFractions=[0x80,0x00,0x60];
    g.world13BulletSources=[];
    g.world13Bullets=[];
    while(cursor+1<data.len() && data[cursor]!=255) {
        local a=data[cursor],b=data[cursor+1],row=a&15;
        if((b&128)!=0) page+=1;
        if(row==14) {cursor+=3;continue;}
        // Secondary-hard-mode objects remain in the stream but are not
        // instantiated during a normal game. Both World 1-3 Bullet Bill
        // frenzy sources carry this bit.
        // Secondary hard mode keeps the two frenzy records.
        local id=b&63;
        local x=(page*16+(a>>4))*16.0;
        if(id==0x0f) {
            local e=makeEnemyAt(x,row+1,"koopa");
            e.red <- true;e.paratroopa <- true;e.world13Facing <- -1;
            e.previousParatroopa=true;e.preparedParatroopa=true;e.displayParatroopa=true;
            local enemyY=e.y.tointeger();
            e.anchorX <- x;e.verticalY <- enemyY;
            e.originalY <- enemyY;
            e.centerY <- (e.originalY < 0x80 ? e.originalY+0x30 : e.originalY-0x20);
            e.verticalSpeed <- 0;e.verticalForce <- 0;e.verticalDummy <- 0;
            g.goombas.append(e);
        } else if(id==0x00 || id==0x03 || id==0x06) {
            local e=makeEnemyAt(x,row+1,id==0x06?"goomba":"koopa");
            e.red <- id==0x03;
            if(e.red) e.world13Facing <- -1;
            g.goombas.append(e);
        } else if(id==0x25) {
            local platformY=row*16;
            g.platforms.append({x=x,y=platformY.tofloat(),initialY=platformY.tofloat(),
                previousX=x,previousY=platformY.tofloat(),id=id,motion="vertical",
                width=32.0,awake=false,retired=false,slot=-1,lastSlot=-1,
                verticalY=platformY,
                verticalSpeed=0,verticalForce=0,verticalDummy=0});
        } else if(id==0x26 || id==0x27) {
            local up=id==0x26;
            g.platforms.append({x=x+12.0,y=row*16.0,initialY=row*16.0,
                previousX=x+12.0,previousY=row*16.0,id=id,motion="lift",
                width=32.0,awake=false,retired=false,slot=-1,lastSlot=-1,
                speed=up?-240.0/256.0:240.0/256.0});
        } else if(id==0x28) {
            // InitHoriPlatform clears the secondary counter but intentionally
            // preserves Enemy_X_MoveForce. These three platforms inherit $80,
            // $00 and $60 from their verified ROM object-slot history. The
            // force is at $0401+slot because MoveEnemyHorizontally increments
            // X before calling MoveObjectHorizontally.
            local moveFraction=horizontalPlatformCount<horizontalMoveFractions.len() ?
                horizontalMoveFractions[horizontalPlatformCount] : 0;
            g.platforms.append({x=x,y=row*16.0,initialY=row*16.0,
                previousX=x,previousY=row*16.0,id=id,motion="horizontal",
                width=32.0,awake=false,retired=false,slot=-1,lastSlot=-1,
                fraction=0.0,
                secondaryCounter=0,primaryCounter=0});
            horizontalPlatformCount+=1;
        } else if(id==0x17) {
            g.world13BulletSources.append({x=x,y=row*16.0,awake=false,timer=0});
        }
        cursor+=2;
    }
}
function startWorld53(g) {
    loadWorld53Assets();g.world=5;
    local big=g.player.big,fire=g.player.fire;
    if (!("world13Metatiles" in g)) g.world13Metatiles <- [];
    if (!("world13Blocks" in g)) g.world13Blocks <- [];
    if (!("world13BaseTiles" in g)) g.world13BaseTiles <- [];
    if (!("world13BulletSources" in g)) g.world13BulletSources <- [];
    if (!("world13Bullets" in g)) g.world13Bullets <- [];
    // The ROM's scroll boundary extends four metatiles beyond the captured
    // 160-column course map. Course clear advances the camera through those
    // empty columns and clamps at X=$0940 / 2368 before the next area loads.
    g.level=3;g.stage="world53";g.area="main";g.areaWidth=164;
    g.romBackgroundCollision=true;
    g.cameraX=0.0;g.displayCameraX=0.0;
    world13ResetObjects(g);
    applyWorld13Map(g);
    decodeWorld53Enemies(g);
    resetPlayerForArea(g,40,176);
    g.player.big=big;g.player.fire=fire;
    g.player.height=big?32.0:16.0;
    g.player.grounded=true;g.player.entranceFalling=false;
    g.player.vy=0.0;g.player.nesYSpeed=0;g.player.nesYMoveForce=0;
    g.player.fallForce=0x28;
    g.time=300;g.displayTime=300;g.gameTimerControl=23;
    g.hurryActive=false;g.nesFrameCounter=0x1a;
    g.intervalTimerControl=0;g.colorRotateOffset=1;
    g.displayColorPhase=0;g.pendingColorPhase=0;g.colorPhasePending=false;
    g.vramAreaParserTask=0;g.vramBufferAddrCtrl=0;
    g.state="playing";g.stateTimer=0.0;g.checkpointPage=0;
    g.soundEvents.append("resume_music");
}
function world53LevelDescriptor() {
    return {world=5,level=3,stage="world53",areaPointer=0x26,
        entry={x=40,y=176},goal={flagColumn=152,castleColumn=155,starFlagColumn=159},
        checkpoint={page=4,cameraThreshold=1024},time=300,branches=[]};
}
function updateWorld53Actors(g) {updateWorld13Actors(g);}
function drawWorld53Actors(g,behind) {drawWorld13Actors(g,behind);}
