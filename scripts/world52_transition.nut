// Normal pipe and vine transitions for World 5-2.
function tryWorld52BonusPipe(g) {
    if(!("bonusPipeColumn" in groundObjectState(g).descriptor)) return false;
    local p=g.player;
    local descriptor=groundObjectState(g).descriptor;
    local column=descriptor.bonusPipeColumn,row=descriptor.bonusPipeRow-2;
    // HandlePipeEntry requires the actual $10/$11 entrance metatiles.
    // Ordinary $12/$13 pipe rims look identical but cannot enter a bonus.
    local entranceRim=row>=0 && column>=0 && column+1<descriptor.metatiles.len() &&
        row<descriptor.metatiles[column].len() && row<descriptor.metatiles[column+1].len() &&
        descriptor.metatiles[column][row]==0x10 && descriptor.metatiles[column+1][row]==0x11;
    local entering=g.area=="main" && entranceRim && g.input.down && p.grounded &&
        floor((p.x+3)/16)==column && floor((p.x+12)/16)==column+1 &&
        abs(p.y+p.height-descriptor.bonusPipeRow*16)<1;
    local leaving=g.area=="water" && p.grounded && g.input.right &&
        // ROM block probes use integer X and the inclusive X+13 edge.
        p.facing>0 && floor(p.x)+13>=g.sidePipeX*16 && p.x<g.sidePipeX*16+16 && p.y>=112 && abs(p.y+p.height-144)<1;
    if(!entering && !leaving) return false;
    g.transitionTimer=0;g.areaTransitionFrames=0;
    g.areaReloadTarget=entering?"water":"main";
    g.state=entering?"pipeDown":"pipeSide";
    emitSound(g,"pipe");return true;
}
function restoreWorld52Main(g,page=7) {
    local main=g[groundObjectStateKey(g)+"Main"],actors=main.savedActors;
    loadSavedMainArea(g);g.areaWidth=main.descriptor.metatiles.len();
    g.flagX=main.descriptor.goal.flagColumn*16.0;g.castleX=main.descriptor.goal.castleColumn*16.0;
    g[groundObjectStateKey(g)]=main;g.plants=actors.plants;g.checkpointPage=actors.checkpoint;
    delete main.savedActors;delete g[groundObjectStateKey(g)+"Main"];
    // InitializeArea clears enemy objects/OAM; only modified terrain survives
    // the bonus round trip. A grown vine is not persistent map geometry.
    g[groundObjectStateKey(g)].vines=[];
    g.cameraX=page*256.0;g.displayCameraX=g.cameraX;
    // Area initialization reparses enemy slots, even when retaining changed
    // main terrain. A plant frozen at its old raised Y must not greet Mario
    // inside the return pipe.
    g.goombas=[];decodeWorld11Enemies(g,g[groundObjectStateKey(g)].descriptor.enemies);
    initializeWorld52EnemySchedule(g);
    initializeCannons(g,g.world52Random,ROM_WORLD_5_2_METATILES,page*16);

    foreach(plant in g.plants) {
        plant.y=plant.baseY;plant.direction=1;plant.moving=false;plant.timer=0;
        plant.active=false;plant.awake=false;plant.retired=false;plant.slot=-1;
        if("previousY" in plant) delete plant.previousY;
        if("displayY" in plant) delete plant.displayY;
        if("preparedGfxFrame" in plant) delete plant.preparedGfxFrame;
        if("displayGfxFrame" in plant) delete plant.displayGfxFrame;
    }
    g[groundObjectStateKey(g)].slotXFractions=[0.0,0.0,0.0,0.0,0.0];
    g[groundObjectStateKey(g)].slotYRegisters <- array(5,null);
    local checkpoint=g.checkpointPage;initializeWorld21Checkpoint(g,page,0);
    g.checkpointPage=checkpoint;
}
function updateWorld52BonusReload(g) {
    g.areaReloadFrames+=1;local frame=g.areaReloadFrames;
    if(frame==1) {
        resetWorld21SpriteShuffle(g);
        g.cameraX=0;g.displayCameraX=0;
        g.player.nesXForce=0;g.player.nesXMoveForce=0;g.player.nesXScroll=0;
        g.player.nesYMoveForce=0;g.player.nesYDummy=0;
        g.colorRotateOffset=0;g.displayColorPhase=0;g.pendingColorPhase=0;
        g.colorPhasePending=false;g.vramScrollThirtyTwo=0;
        g.vramAreaParserTask=0;g.vramBufferAddrCtrl=0;
    } else if(frame==2) {
        if(g.areaReloadTarget=="water") loadWorld52Water(g);
        else if(g.areaReloadTarget=="sky") loadWorld52Sky(g);
        else {
            local fromSky=g.area=="sky";
            local page=fromSky?groundObjectState(g).descriptor.skyReturnPage:groundObjectState(g).descriptor.bonusReturnPage;
            restoreWorld52Main(g,page);
            g[groundObjectStateKey(g)].returnPage <- page;
            g[groundObjectStateKey(g)].returnFromSky <- fromSky;
        }
        g[groundObjectStateKey(g)].hudTimeHidden <- true;
        resetWorld21SpriteShuffle(g);
        resetPlayerForArea(g,0,0);g.nesFrameCounter=0;
        parityRecordEvent(g,"music","silence");g.soundEvents.append("silence_music");
    } else if(frame==25) {
        parityRecordEvent(g,"music",g.area=="water"?"water":(g.area=="sky"?"cloud":"overworld"));
        g.soundEvents.append("resume_music");
    } else if(frame==26) {
        local returnPage="returnPage" in g[groundObjectStateKey(g)]?g[groundObjectStateKey(g)].returnPage:7;
        resetPlayerForArea(g,g.area=="water"?g.cameraX+24:(g.area=="sky"?56:returnPage*256+56),
            g.area=="water"?0:240);
        if(g.area=="water") {
            initializeWorld52Swimmer(g);
            local bubble=g.world52Water.bubbles[0];
            bubble.x=g.player.x+9;bubble.y=248;
            bubble.force=(256-ROM_WORLD_2_2_BUBBLE_ENTRANCE[0])&255;
            g.world52Water.bubbleTimer=ROM_WORLD_2_2_BUBBLE_ENTRANCE[1];
            updateWorld52WaterBubbles(g,false);
        }
        g.player.parityOriginFriction=true;g.player.fallForce=0x28;
        g.areaEntranceFrames=0;
        if(g.area=="sky") {
            g.player.vineClimbing <- true;g.player.vineAuto <- false;
            g.player.vineX <- 64.0;g.player.grounded=false;g.state="skyEntrance";
            emitWorld21VineSound(g);
        } else if(world21ReturningFromSky(g)) {
            resetPlayerForArea(g,returnPage*256+40,0);g.player.entranceFalling=true;
            g.player.fallForce=0x28;g.player.parityOriginFriction=true;
            g.state="areaEntrance";
        } else g.state=g.area=="water"?"areaEntrance":"areaExitEntrance";
    }
    if(frame==3) g.vramBufferAddrCtrl=3;
    else if(frame==21 && g.areaReloadTarget=="water") g.vramBufferAddrCtrl=1;
    else if(frame==21) g.vramBufferAddrCtrl=2;
    else if(frame>=9 && frame<=20) g.vramBufferAddrCtrl=6;
    else if(frame==22 && g.area=="main") g.vramBufferAddrCtrl=9;
}

function isWorld52Water(g) {return isWorld52(g) && g.area=="water";}
function isWaterArea(g) {return isWorld22Water(g) || isWorld52Water(g);}
function waterAreaState(g) {return isWorld52Water(g)?g.world52Water:g.world22;}
function loadWorld52Sky(g) {g.cannons.enabled=false;deactivateWorld52HammerBros(g);loadWorld21Sky(g);}
function loadWorld52Water(g) {
    loadWorld22Assets();loadWorld13Assets();g.cannons.enabled=false;deactivateWorld52HammerBros(g);
    saveWorld21MainForSky(g);
    local descriptor=g.world52.descriptor;
    clearAreaObjects(g);g.plants=[];g.platforms=[];g.enterablePipes=[];
    g.area="water";g.areaWidth=ROM_WORLD_5_2_WATER_METATILES.len();
    g.cameraX=0;g.displayCameraX=0;g.sidePipeX=62;g.world12SidePipeBottomRow <- 8;
    g.world52={descriptor=descriptor,baseTiles=[],vines=[],springs=[],slotXFractions=[0.0,0.0,0.0,0.0,0.0]};
    g.world52Water <- {whirlpools=world52WaterWhirlpoolData(),scrollLocked=false,scrollColumns={}};
    initializeWorld52WaterEnemies(g);
    g.world52Water.bubbles <- [];g.world52Water.bubbleTimer <- 0;
    g.world52Water.oamPhase <- 0;g.world52Water.displayOamPhase <- 0;
    for(local i=0;i<3;i+=1) g.world52Water.bubbles.append({x=0.0,y=0,force=0,drawX=0.0,drawY=248});
    g.flagX=100000.0;g.castleX=100000.0;
    for(local x=0;x<g.areaWidth;x+=1) for(local r=0;r<13;r+=1) {
        local meta=ROM_WORLD_5_2_WATER_METATILES[x][r],coin=meta==0xc3;
        if(!(meta in assets.world22.metatiles)) assets.world22.metatiles[meta] <- loadTexture("assets/world22/metatile-"+meta+".png");
        setTile(g,x,r+2,(!coin && ROM_WORLD_5_2_WATER_BLOCKS[x][r]!=0)?TILE_SOLID:TILE_EMPTY);
        if(coin) g.levelCoins.append({x=x*16.0,y=(r+2)*16.0,width=16.0,height=16.0,active=true});
    }
    g.world52.baseTiles=clone g.tiles;
}
function initializeWorld52Swimmer(g) {
    local p=g.player;
    p.swimTimer <- 0;p.swimPreviousA <- false;p.swimGravity <- 0x28;p.swimWhirlpool <- false;p.fallForce=0x28;
}
function updateWaterAreaSwimming(g,dt) {return isWorld52Water(g)?updateWorld52WaterSwimming(g,dt):updateWorld22Swimming(g,dt);}
function parseWaterAreaColumn(g,task) {return isWorld52Water(g)?parseWorld52WaterAreaColumn(g,task):parseWorld22AreaColumn(g,task);}
function updateWaterAreaEnemies(g) {return isWorld52Water(g)?updateWorld52WaterEnemies(g):updateWorld22Enemies(g);}
function updateWaterAreaWhirlpools(g) {return isWorld52Water(g)?updateWorld52WaterWhirlpools(g):updateWorld22Whirlpools(g);}
function drawWaterAreaEnemies(g) {return isWorld52Water(g)?drawWorld52WaterEnemies(g):drawWorld22Enemies(g);}
function waterAreaTileTexture(g,tx,ty) {return isWorld52Water(g)?world52WaterTileTexture(g,tx,ty):world22TileTexture(g,tx,ty);}

function updateWorld52WaterEntrance(g) {
    local p=g.player,y=p.y-(p.big?0:16);
    g.areaEntranceFrames+=1;
    if(y>=48) {g.state="playing";p.entranceFalling=false;}
    else if(g.areaEntranceFrames==1) {p.grounded=false;p.entranceFalling=false;}
    else {
        p.swimGravity=y<20?24:40;
        p.y+=world52WaterVerticalDelta(p,p.swimGravity,4);p.vy=p.nesYSpeed*NES_FRAME_RATE;
    }
    updateWorld52WaterEnemies(g);
}
