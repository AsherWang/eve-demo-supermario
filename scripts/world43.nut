// World 4-3: ROM mushroom course; World 3-3 supplies shared platform mechanics.
dofile("scripts/generated/world43_data.nut");
dofile("scripts/generated/world43_map.nut");
function isWorld43(g) {return g.world==4 && g.level==3;}
function loadWorld43Assets() {
    loadWorld33Assets();
    if("world43" in assets) return;
    local metatiles={},questions=[],coins=[];
    foreach(col in ROM_WORLD_4_3_METATILES) foreach(meta in col)
        if(meta!=0 && !(meta in metatiles))
            metatiles[meta] <- loadTexture("assets/world43/metatile-"+meta+".png");
    for(local i=0;i<6;i+=1) {
        questions.append(loadTexture("assets/world43/question-"+i+".png"));
        coins.append(loadTexture("assets/world43/coin-"+i+".png"));
    }
    assets.world43 <- {metatiles=metatiles,questions=questions,coins=coins,
        platform=assets.world33.platform};
}
function applyWorld43Map(g) {
    g.world13Metatiles=array(TILE_STRIDE*LEVEL_HEIGHT,0);
    g.world13Blocks=array(TILE_STRIDE*LEVEL_HEIGHT,0);
    g.levelCoins=[];
    // The camera can expose four continuation columns beyond the nominal
    // 160-column course. Capture them from the ROM parser as well: the ground
    // and castle artwork continue into that final screen.
    local mapWidth=ROM_WORLD_4_3_METATILES.len();
    for(local x=0;x<mapWidth;x+=1) for(local row=0;row<13;row+=1) {
        local y=row+2, index=tileIndex(x,y);
        local meta=ROM_WORLD_4_3_METATILES[x][row];
        local block=ROM_WORLD_4_3_BLOCKS[x][row];
        g.world13Metatiles[index]=meta;g.world13Blocks[index]=block;
        setTile(g,x,y,world13TileFor(meta,block));
        if(meta==0xc2 || meta==0xc3)
            g.levelCoins.append({x=x*16.0,y=y*16.0,width=16.0,height=16.0,active=true});
    }
    g.world13BaseTiles=clone g.tiles;
    g.flagX=147.0*TILE_SIZE;g.flagY=48.0;g.preparedFlagY=48.0;
    g.displayFlagY=48.0;g.castleX=150.0*TILE_SIZE;
}

function decodeWorld43Enemies(g) {
    local data=ROM_WORLD_4_3_ENEMIES,page=0,cursor=0;
    g.world13BulletSources=[];
    g.world13Bullets=[];
    while(cursor+1<data.len() && data[cursor]!=255) {
        local a=data[cursor],b=data[cursor+1],row=a&15;
        if((b&128)!=0) page+=1;
        if(row==14) {cursor+=3;continue;}
        // Secondary-hard-mode objects remain in the stream but are not
        // instantiated during a normal game.
        if((b&64)!=0) {cursor+=2;continue;}
        local id=b&63;
        local x=(page*16+(a>>4))*16.0;
        if(row==15) {page=b&63;cursor+=2;continue;}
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
        } else if(id==0x24 || id==0x29) {
            local py=row*16-(id==0x24?2:0);
            g.platforms.append({x=x,y=py.tofloat(),initialY=py.tofloat(),
                previousX=x,previousY=py.tofloat(),id=id,motion=id==0x24?"balance":"drop",
                width=48.0,awake=false,retired=false,slot=-1,lastSlot=-1,
                verticalY=py,verticalSpeed=0,verticalForce=0,verticalDummy=0,
                partner=null,falling=false,rider=false});
        } else if(id==0x25) {
            local platformY=row*16;
            g.platforms.append({x=x,y=platformY.tofloat(),initialY=platformY.tofloat(),
                previousX=x,previousY=platformY.tofloat(),id=id,motion="vertical",
                width=48.0,awake=false,retired=false,slot=-1,lastSlot=-1,
                verticalY=platformY,
                verticalSpeed=0,verticalForce=0,verticalDummy=0});
        } else if(id==0x26 || id==0x27) {
            local up=id==0x26;
            g.platforms.append({x=x+12.0,y=row*16.0,initialY=row*16.0,
                previousX=x+12.0,previousY=row*16.0,id=id,motion="lift",
                width=48.0,awake=false,retired=false,slot=-1,lastSlot=-1,
                speed=up?-240.0/256.0:240.0/256.0});
        } else if(id==0x28) {
            g.platforms.append({x=x,y=row*16.0,initialY=row*16.0,
                previousX=x,previousY=row*16.0,id=id,motion="horizontal",
                width=48.0,awake=false,retired=false,slot=-1,lastSlot=-1,
                fraction=0.0,
                secondaryCounter=0,primaryCounter=0});
        } else if(id==0x17) {
            g.world13BulletSources.append({x=x,y=row*16.0,awake=false,timer=0});
        }
        cursor+=2;
    }
}

function startWorld43(g,page=0) {
    loadWorld43Assets();
    g.world=4;
    local big=g.player.big,fire=g.player.fire;
    if (!("world13Metatiles" in g)) g.world13Metatiles <- [];
    if (!("world13Blocks" in g)) g.world13Blocks <- [];
    if (!("world13BaseTiles" in g)) g.world13BaseTiles <- [];
    if (!("world13BulletSources" in g)) g.world13BulletSources <- [];
    if (!("world13Bullets" in g)) g.world13Bullets <- [];
    // The ROM's scroll boundary extends four metatiles beyond the captured
    // 160-column course map. Course clear advances the camera through those
    // empty columns and clamps at X=$0940 / 2368 before the next area loads.
    g.level=3;g.stage="world43";g.area="main";g.areaWidth=ROM_WORLD_4_3_METATILES.len();
    g.romBackgroundCollision=true;
    g.cameraX=page*256.0;g.displayCameraX=g.cameraX;
    world13ResetObjects(g);
    if("world33SlotFractions" in g) g.world33SlotFractions=array(5,0);else g.world33SlotFractions<-array(5,0);
    g.world33OamPhase <- 0;
    applyWorld43Map(g);
    decodeWorld43Enemies(g);world33LinkPlatforms(g);
    foreach(e in g.goombas) if(e.x<g.cameraX) e.alive=false;
    foreach(p in g.platforms) if(p.x+48<g.cameraX) p.retired=true;
    resetPlayerForArea(g,page*256+40,176);
    g.player.big=big;g.player.fire=fire;
    g.player.height=big?32.0:16.0;
    g.player.grounded=true;g.player.entranceFalling=false;
    g.player.vy=0.0;g.player.nesYSpeed=0;g.player.nesYMoveForce=0;
    g.player.fallForce=0x28;
    // Normal ROM entry retains the entrance acceleration profile until the
    // first directional input ($0130), even after waiting at the start.
    g.player.movingDir=0;g.player.parityOriginFriction=true;
    g.time=300;g.displayTime=300;g.gameTimerControl=24;
    g.hurryActive=false;g.nesFrameCounter=0x1a;
    g.intervalTimerControl=2;g.colorRotateOffset=1;
    g.displayColorPhase=0;g.pendingColorPhase=0;g.colorPhasePending=false;
    g.vramAreaParserTask=0;g.vramBufferAddrCtrl=0;
    g.state="playing";g.stateTimer=0.0;g.checkpointPage=page;
    g.soundEvents.append("resume_music");
}

function world43TileTexture(g,tx,ty,tile) {
    if(ty<2 || ty>=15 || tx<0 || tx>=g.areaWidth) return null;
    local meta=ROM_WORLD_4_3_METATILES[tx][ty-2];
    // Replace static rope body by the current pair's displayed rope length.
    if(meta==0x40 || meta==0x44) foreach(p in g.platforms)
        if(p.motion=="balance" && tx==floor((p.x+24)/16).tointeger() && ty>=3)
            return p.awake && !p.falling && ty*16<p.previousY?assets.world43.metatiles[0x40]:
                (!p.awake && meta==0x40?assets.world43.metatiles[0x40]:null);
    if(meta==0 || meta==0x24 || meta==0x25 || meta==0xc2 || meta==0xc3) return null;
    if(tile!=g.world13BaseTiles[tileIndex(tx,ty)]) return tileTexture(g,tile);
    if(meta==0xc0 || meta==0xc1) return assets.world43.questions[g.displayColorPhase%6];
    return meta in assets.world43.metatiles?assets.world43.metatiles[meta]:null;
}
function updateWorld43Actors(g) {updateWorld33Actors(g);}
function drawWorld43Actors(g,behind) {drawWorld33Actors(g,behind);}
function drawWorld43Background(g) {drawWorld13Background(g);}
function world43LevelDescriptor() {
    return {world=4,level=3,stage="world43",areaPointer=0x2c,
        entry={x=40,y=176},goal={flagColumn=147,castleColumn=150,starFlagColumn=154},
        checkpoint={page=4,cameraThreshold=1024},time=300,branches=[]};
}
function updateWorld43DeathReload(g) {
    g.deathReloadFrames+=1;
    if(g.deathReloadFrames==1) {
        g.checkpointPage=g.cameraX>=1024?4:0;g.lives-=1;
        if(g.lives<=0) {g.lives=0;g.state="gameOver";emitSound(g,"game_over");return;}
    }
    if(g.deathReloadFrames>=166) {g.player=createPlayer();startWorld43(g,g.checkpointPage);}
}
