// World 3-2: verified night ground course, no optional area links.
dofile("scripts/generated/world32_data.nut");
dofile("scripts/generated/world32_map.nut");
function isWorld32(g) {return g.world==3 && g.level==2;}
function initializeWorld32Parity(g) {
    // Offline reference origin only; never called by startWorld32 gameplay.
    // Verified 3-2 first-control RAM: $09=1a,$077f=01,$0787=17,$06d4=01.
    g.nesFrameCounter=0x1a;g.intervalTimerControl=1;
    g.gameTimerControl=23;g.colorRotateOffset=1;g.displayColorPhase=0;
    g.pendingColorPhase=0;g.colorPhasePending=false;g.player.movingDir=0;
    // The first stream object is already active at normal-control origin.
    // Reproduce admission and its two pre-origin movement passes; do not
    // assign actor coordinates or patch any later gameplay frame.
    for(local pass=0;pass<3;pass+=1) {
        g.nesFrameCounter=0x18+pass;
        updateGoombas(g,FIXED_DT);
    }
    g.nesFrameCounter=0x1a;
}
function rememberWorld32ShellSpeed(enemy) {
    // Stopping shell motion does not clear the ROM Enemy_X_Speed register.
    enemy.world32ShellXSpeed <- floor(enemy.vx/NES_FRAME_RATE*16.0).tointeger();
}
function world32WalkerStateJson(g) {
    local result="[",separator="";
    foreach(e in g.goombas) if(e.awake && e.alive && e.slot>=0) {
        local shortBody=e.kind=="goomba" || e.state=="shell" || e.state=="shellMoving";
        local speed=e.state=="shell" && "world32ShellXSpeed" in e?
            e.world32ShellXSpeed:floor(e.vx/NES_FRAME_RATE*16.0).tointeger();
        result+=separator+"{\"slot\":"+e.slot+",\"x\":"+floor(e.x)+
            ",\"y\":"+(floor(e.y)-(shortBody?10:0))+
            ",\"x_speed_raw\":"+speed+"}";
        separator=",";
    }
    return result+"]";
}
function world32FlagAnimationTimer(g) {
    // Contact occurs after this pass's player movement/animation-speed setup.
    // Only the following forced-down movement selects climbing reload $04.
    return g.stateTimer==0.0?g.player.playerAnimTimerSet:4;
}
function world32CourseClearDelay(g) {
    // DelayToAreaEnd uses six interval-bank ticks, not a fresh 126 frames.
    // Same ROM divider rule already used by the accepted 2-2/2-3 routes.
    return 5*21+g.intervalTimerControl+1;
}
function world32LevelDescriptor() {
    return {world=3,level=2,stage="world32",metatiles=ROM_WORLD_3_2_METATILES,
        blocks=ROM_WORLD_3_2_BLOCKS,enemies=ROM_WORLD_3_2_ENEMIES,
        entry={x=40,y=176},goal={flagColumn=209,castleColumn=213},time=300,groundObjectRuntime=true,areaPointer=0x35,checkpoint={cameraThreshold=1536,page=6},areaLinks=[],branchesPlayable=true,palette="night-snow",music="overworld"};
}
function loadWorld32Assets() {
    loadWorld21Assets();
    if("world32" in assets) return;
    local metatiles={};
    foreach(column in ROM_WORLD_3_2_METATILES) foreach(meta in column)
        if(meta!=0 && !(meta in metatiles)) metatiles[meta] <- loadTexture("assets/world32/metatile-"+meta+".png");
    local coins=[];
    for(local phase=0;phase<6;phase+=1) coins.append(loadTexture("assets/world32/coin-"+phase+".png"));
    assets.world32 <- {metatiles=metatiles,coins=coins};
}
function world32CoinTexture(g) {return assets.world32.coins[g.displayColorPhase];}
function world32FlagpoleTexture(ball) {return assets.world32.metatiles[ball?0x24:0x25];}
function startWorld32(g) {
    loadWorld32Assets();
    if("world32Main" in g) delete g.world32Main;
    local descriptor=world32LevelDescriptor();
    g.world=descriptor.world;g.level=descriptor.level;g.stage=descriptor.stage;g.area="main";
    g.areaWidth=descriptor.metatiles.len();g.romBackgroundCollision=true;
    clearAreaObjects(g);g.plants=[];g.platforms=[];g.enterablePipes=[];
    g.sidePipeX=-1;g.cameraX=0.0;g.displayCameraX=0.0;
    local state={descriptor=descriptor,baseTiles=[],vines=[],springs=[],
        slotXFractions=[0.0,0.0,0.0,0.0,0.0]};
    if("world32" in g) g.world32=state; else g.world32 <- state;
    local mapping={};
    foreach(pair in [[0x24,TILE_EMPTY],[0x25,TILE_EMPTY],
        [0x51,TILE_BRICK],[0x52,TILE_BRICK],[0x54,TILE_GROUND],
        [0x55,TILE_BRICK_POWERUP],[0x56,TILE_BRICK_VINE],[0x57,TILE_BRICK_STAR],
        [0x58,TILE_BRICK_COIN],[0x59,TILE_BRICK_ONEUP],[0x5f,TILE_HIDDEN_COIN],
        [0x60,TILE_HIDDEN_ONEUP],[0xc0,TILE_QUESTION],[0xc1,TILE_POWERUP_BLOCK],
        [0xc4,TILE_USED],[0x10,TILE_PIPE_TOP_LEFT],[0x11,TILE_PIPE_TOP_RIGHT],
        [0x12,TILE_PIPE_TOP_LEFT],[0x13,TILE_PIPE_TOP_RIGHT],
        [0x14,TILE_PIPE_SHAFT_LEFT],[0x15,TILE_PIPE_SHAFT_RIGHT]]) mapping[pair[0]]<-pair[1];
    for(local x=0;x<g.areaWidth;x+=1) for(local row=0;row<13;row+=1) {
        local meta=ROM_WORLD_3_2_METATILES[x][row],block=ROM_WORLD_3_2_BLOCKS[x][row];
        local tile=meta in mapping?mapping[meta]:(block!=0?TILE_SOLID:TILE_EMPTY);
        if(meta==0xc2) {
            tile=TILE_EMPTY;
            g.levelCoins.append({x=x*16.0,y=(row+2)*16.0,width=16.0,height=16.0,active=true});
        }
        setTile(g,x,row+2,tile);
        if(meta==0x10 || meta==0x12)
            g.plants.append({x=x*16.0+8.0,y=(row+2)*16.0,baseY=(row+2)*16.0,
                direction=1,moving=false,timer=0,active=false,awake=false,
                retired=false,slot=-1,enemyCollisionMask=0});
        if(meta==0x67) state.springs.append({x=x*16.0,y=(row+2)*16.0,control=0,timer=0,force=-7,
            awake=false,active=false,retired=false,slot=-1,enemyCollisionMask=0});
    }
    state.baseTiles=clone g.tiles;
    decodeWorld11Enemies(g,descriptor.enemies);
    g.flagX=descriptor.goal.flagColumn*16.0;g.castleX=descriptor.goal.castleColumn*16.0;g.flagY=48.0;
    g.preparedFlagY=48.0;g.displayFlagY=48.0;g.castleFlagVisible=false;
    g.preparedCastleFlagY=144.0;g.displayCastleFlagY=144.0;
    resetPlayerForArea(g,descriptor.entry.x,descriptor.entry.y);g.player.grounded=true;g.player.entranceFalling=false;
    g.state="playing";g.stateTimer=0.0;g.checkpointPage=0;
    g.time=descriptor.time;g.displayTime=descriptor.time;g.gameTimerControl=23;g.hurryActive=false;
    g.soundEvents.append("resume_music");
}

function world32TileTexture(g,tx,ty,tile) {
    if(ty<2 || ty>=15 || tx<0 || tx>=g.areaWidth) return null;
    local meta=ROM_WORLD_3_2_METATILES[tx][ty-2];
    if(meta==0xc2) return null; // Mutable collectible, drawn by level-coin sprites.
    if(meta==0 || meta==0x24 || meta==0x25 || meta==0x5f || meta==0x60)
        return tile==TILE_USED?assets.tiles.used:null;
    if(tile!=g.world32.baseTiles[tileIndex(tx,ty)]) return tileTexture(g,tile);
    if(meta==0xc0 || meta==0xc1) return assets.tiles.questions[g.displayColorPhase];
    return meta in assets.world32.metatiles?assets.world32.metatiles[meta]:null;
}


function initializeWorld32Checkpoint(g,page,entryCounter=null) {
    g.cameraX=page*256.0;g.displayCameraX=g.cameraX;
    resetPlayerForArea(g,page*256+40,176);g.player.grounded=true;
    g.player.movingDir=0;g.checkpointPage=page;
    foreach(e in g.goombas) {
        local trigger=e.groupIndex>=0?e.groupCommandX:e.x;
        // The enemy stream skips commands left of ScreenRight, not just
        // those left of the camera, when loading a checkpoint.
        if(trigger<g.cameraX+LOGICAL_WIDTH-1) e.alive=false;
    }
    // The initial twelve half-column tasks parse 24 metatile columns before
    // control starts. Pipe objects reserve slots during those loading passes.
    foreach(plant in g.plants) {
        if(plant.x<g.cameraX) plant.retired=true;
        else if(plant.x<g.cameraX+24*16 && allocateEnemySlot(g,plant)) {
            plant.awake=true;plant.active=true;
        }
    }
    // The entry-control pass immediately preceding the observable origin
    // also runs enemy motion. Reproduce it rather than supplying Y offsets.
    local counter=g.nesFrameCounter;
    if(entryCounter!=null) g.nesFrameCounter=entryCounter;
    updateWorld12Actors(g);g.nesFrameCounter=counter;
}


function updateWorld32DeathReload(g) {
    g.deathReloadFrames+=1;
    local frame=g.deathReloadFrames;
    if(frame==1) {
        g.checkpointPage=g.cameraX>=g.world32.descriptor.checkpoint.cameraThreshold?
            g.world32.descriptor.checkpoint.page:0;g.lives-=1;
        parityRecordEvent(g,"music","silence");
        if(g.lives<=0) {
            g.lives=0;g.state="gameOver";
            g.world32.gameOverFrames <- 0;
            return;
        }
        g.world32.masterTimer <- 0;
    } else if(frame==2) {
        g.cameraX=0;g.displayCameraX=0;
        g.player.nesXForce=0;g.player.nesXMoveForce=0;
        g.player.nesYMoveForce=0;g.player.nesYDummy=0;
        g.colorRotateOffset=0;g.displayColorPhase=0;
        g.pendingColorPhase=0;g.colorPhasePending=false;
        g.vramScrollThirtyTwo=0;g.vramAreaParserTask=0;g.vramBufferAddrCtrl=0;
    } else if(frame==3) {
        local page=g.checkpointPage,time=g.time,control=g.gameTimerControl;
        g.player=createPlayer();startWorld32(g);
        g.player.playerAnimTimerSet=0;
        g.checkpointPage=page;g.time=time;g.displayTime=time;g.gameTimerControl=control;
        // InitializeArea restores ScreenLeft from the halfway page before
        // the lives screen finishes, even though rendering stays disabled.
        g.cameraX=page*256.0;g.displayCameraX=g.cameraX;
        g.world32.hudTimeHidden <- true;
        g.soundEvents.clear();g.soundEvents.append("silence_music");
        parityRecordEvent(g,"music","silence");g.state="deathReload";
        g.player.x=0;g.player.previousX=0;g.player.y=16;g.player.previousY=16;
        g.player.movingDir=0;
        g.nesFrameCounter=0;
    }
    // DisplayIntermediate sets ScreenTimer=7 on pass 9. It expires on
    // the next interval-divider edge plus six more 21-frame intervals.
    if(frame==9) g.world32.lifeScreenEnd <- frame+g.intervalTimerControl+1+6*21;
    if(frame==4) g.vramBufferAddrCtrl=3;
    if(!("lifeScreenEnd" in g.world32)) return;
    local end=g.world32.lifeScreenEnd;
    if(frame>end && frame<=end+12) g.vramBufferAddrCtrl=6;
    if(frame==end+13) g.vramBufferAddrCtrl=2;
    if(frame==end+17) {
        parityRecordEvent(g,"music","overworld");g.soundEvents.append("resume_music");
    } else if(frame==end+18) {
        g.player=createPlayer();
        local page=g.checkpointPage;
        initializeWorld32Checkpoint(g,page);
        // InitializeMemory clears PlayerAnimTimerSet; airborne entry does
        // not run GetPlayerAnimSpeed until Mario lands.
        g.player.playerAnimTimerSet=0;
        g.time=301;g.hurryActive=false;g.gameTimerControl=0;g.state="deathEntrance";
    } else if(frame==end+19) {
        g.state="playing";g.stateTimer=0;
        g.respawnPrimeDirection=0;g.respawnPrimeRun=false;
        g.player.parityOriginFriction=true;
        // The entrance override clears the previous A/B latch. Held buttons
        // become a fresh press on the first controllable frame after reload.
        g.input.jumpDown=false;g.input.runDown=false;
    }
}

