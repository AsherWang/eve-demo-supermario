// World 4-1 course and ROM-derived underground bonus room.
// Whole-course acceptance remains pending while Lakitu/Spiny is integrated.
dofile("scripts/generated/world41_data.nut");
dofile("scripts/generated/world41_map.nut");
dofile("scripts/generated/world41_branch_maps.nut");
function isWorld41(g) {return g.world==4 && g.level==1 && !isWorld42(g);}
function world41LevelDescriptor() {
    return {world=4,level=1,stage="world41",metatiles=ROM_WORLD_4_1_METATILES,
        blocks=ROM_WORLD_4_1_BLOCKS,enemies=ROM_WORLD_4_1_ENEMIES,
        entry={x=40,y=176},goal={flagColumn=225,castleColumn=229},time=400,
        groundObjectRuntime=true,checkpoint={cameraThreshold=1536,page=6},
        undergroundMetatiles=ROM_WORLD_4_1_UNDERGROUND_METATILES,
        undergroundBlocks=ROM_WORLD_4_1_UNDERGROUND_BLOCKS,
        undergroundEntrancePage=6,bonusPipeColumn=132,bonusPipeRow=9,bonusReturnPage=10};
}
function loadWorld41Assets() {
    loadWorld21Assets();
    loadLakituAssets();
    if("world41" in assets) return;
    local metatiles={};
    foreach(column in ROM_WORLD_4_1_METATILES) foreach(meta in column)
        if(meta!=0 && !(meta in metatiles)) metatiles[meta] <- loadTexture("assets/world41/metatile-"+meta+".png");
    assets.world41 <- {metatiles=metatiles};
}
function startWorld41(g) {
    loadWorld41Assets();
    if("world41Main" in g) delete g.world41Main;
    local descriptor=world41LevelDescriptor();
    g.world=descriptor.world;g.level=descriptor.level;g.stage=descriptor.stage;g.area="main";
    g.areaWidth=descriptor.metatiles.len();g.romBackgroundCollision=true;
    clearAreaObjects(g);g.plants=[];g.platforms=[];g.enterablePipes=[];
    g.sidePipeX=-1;g.cameraX=0.0;g.displayCameraX=0.0;
    local state={descriptor=descriptor,baseTiles=[],vines=[],springs=[],
        slotXFractions=[0.0,0.0,0.0,0.0,0.0]};
    if("world41" in g) g.world41=state; else g.world41 <- state;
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
        local meta=ROM_WORLD_4_1_METATILES[x][row],block=ROM_WORLD_4_1_BLOCKS[x][row];
        local tile=meta in mapping?mapping[meta]:(block!=0?TILE_SOLID:TILE_EMPTY);
        // Coin metatiles retain $c2 in the ROM block buffer, but are handled
        // by CoinChk before solid-background collision. Use the shared coin
        // actors so collection also queues the original VRAM erase/HUD update.
        if(meta==0xc2 || meta==0xc3) {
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
    initializeWorld41EnemySchedule(g);
    g.flagX=descriptor.goal.flagColumn*16.0;g.castleX=descriptor.goal.castleColumn*16.0;g.flagY=48.0;
    g.preparedFlagY=48.0;g.displayFlagY=48.0;g.castleFlagVisible=false;
    g.preparedCastleFlagY=144.0;g.displayCastleFlagY=144.0;
    resetPlayerForArea(g,descriptor.entry.x,descriptor.entry.y);g.player.grounded=true;g.player.entranceFalling=false;
    g.state="playing";g.stateTimer=0.0;g.checkpointPage=0;
    g.time=descriptor.time;g.displayTime=descriptor.time;g.gameTimerControl=23;g.hurryActive=false;
    initializeWorld21Checkpoint(g,0,(g.nesFrameCounter+255)&255);
    g.soundEvents.append("resume_music");
}

function world41TileTexture(g,tx,ty,tile) {
    if(ty<2 || ty>=15 || tx<0 || tx>=g.areaWidth) return null;
    if(g.area=="underground") {
        local localX=tx-g.world41.descriptor.undergroundEntrancePage*16;
        if(localX<0 || localX>=ROM_WORLD_4_1_UNDERGROUND_METATILES.len()) return null;
        local meta=ROM_WORLD_4_1_UNDERGROUND_METATILES[localX][ty-2];
        if(meta==0 || meta==0xc2) return null;
        return meta in assets.world12.metatiles?assets.world12.metatiles[meta]:tileTexture(g,tile);
    }
    local meta=ROM_WORLD_4_1_METATILES[tx][ty-2];
    if(meta==0 || meta==0x24 || meta==0x25 || meta==0x5f || meta==0x60 || meta==0xc2 || meta==0xc3) return null;
    if(tile!=g.world41.baseTiles[tileIndex(tx,ty)]) return tileTexture(g,tile);
    if(meta==0xc0 || meta==0xc1) return assets.tiles.questions[g.displayColorPhase];
    return meta in assets.world41.metatiles?assets.world41.metatiles[meta]:null;
}


// Offline origin fields checked against World 4-1's first controllable ROM
// frame. Normal campaign entry uses the loader rather than this test adapter.
function initializeWorld41Parity(g) {
    initializeWorld21Parity(g);
    // Reference origin only; gameplay never reseeds on an egg, branch or death.
    g.nesRandom <- [200,173,60,102,30,210,239];g.lakitu.random=g.nesRandom;
    initializeWorld21Checkpoint(g,0,(g.nesFrameCounter+255)&255);
    // The ROM has already consumed the initial area-link command at origin.
    foreach(e in world41EnemyPass(g,g.cameraX)) {}
}

function world41SharedRandom(g) {
    if(!("nesRandom" in g)) {
        // Campaign handoff keeps the same RAM bytes used by the preceding
        // castle. A fresh direct loader starts from the ROM's cold LFSR seed.
        if("world34" in g && "random" in g.world34) g.nesRandom <- g.world34.random;
        else if("world31Random" in g) g.nesRandom <- g.world31Random;
        else g.nesRandom <- [0xa5,0,0,0,0,0,0];
    }
    return g.nesRandom;
}

function initializeWorld41EnemySchedule(g) {
    initializeLakitu(g,world41SharedRandom(g));
    // A global function reference, not a closure over this particular game.
    // Memoized deepcopy preserves the RNG alias and needs no closure rebinding.
    g.lakitu.enemyPass=world41EnemyPass;
    g.world41.enemyOffset <- 0;g.world41.enemyPage <- 0;g.world41.enemyPageSelected <- false;
    local page=0,commands=[],data=ROM_WORLD_4_1_AREA;
    for(local i=2;i+1<data.len() && data[i]!=253;i+=2) {
        local a=data[i],b=data[i+1],v=b&127;
        if(b&128) page+=1;
        if((a&15)==13 && !(v&64)) {page=v&31;continue;}
        if((a&15)==13 && v==0x4a) commands.append(page*16+(a>>4));
    }
    g.world41.stopFrenzyColumns <- commands;
    g.world41.stopFrenzyCursor <- 0;g.world41.stopFrenzyQueued <- false;
}

function deactivateWorld41Enemies(g) {
    if("lakitu" in g) g.lakitu.enabled=false;
}

function resetWorld41EnemyArea(g) {
    initializeWorld41EnemySchedule(g);
    g.world41.slotXFractions=[0.0,0.0,0.0,0.0,0.0];g.world41.slotYRegisters <- array(5,null);
    g.world41.slotLakituBoxes <- array(5,null);
    foreach(p in g.plants) {
        p.y=p.baseY;p.direction=1;p.moving=false;p.timer=0;
        p.active=false;p.awake=false;p.retired=false;p.slot=-1;p.enemyCollisionMask=0;
        foreach(key in ["previousY","displayY","preparedGfxFrame","displayGfxFrame"])
            if(key in p) delete p[key];
    }
}

function world41AdvanceEnemyStream(s,count) {
    s.enemyOffset+=count;s.enemyPageSelected=false;
}

function world41ParseEnemySlot(g,slot,camera) {
    local s=g.world41,data=s.descriptor.enemies,right=camera.tointeger()+255;
    local boundary=(right+48)&~15;
    while(s.enemyOffset<data.len()) {
        local a=data[s.enemyOffset];
        if(a==255) {lakituFrenzySlot(g,slot,camera);return;}
        local b=data[s.enemyOffset+1],row=a&15;
        if((b&128) && !s.enemyPageSelected) {s.enemyPage+=1;s.enemyPageSelected=true;}
        if(row==15 && !s.enemyPageSelected) {
            s.enemyPage=b&63;s.enemyOffset+=2;s.enemyPageSelected=true;continue;
        }
        local x=s.enemyPage*256+(a&240);
        if(x>boundary) {lakituFrenzySlot(g,slot,camera);return;}
        if(row==14) {
            local third=data[s.enemyOffset+2];
            if((third>>5)==g.world-1) {
                s.streamAreaPointer <- b;s.streamEntrancePage <- third&31;
            }
            world41AdvanceEnemyStream(s,3);return;
        }
        if(x<right || ((b&64) && !g.lakitu.hard)) {world41AdvanceEnemyStream(s,2);return;}
        local id=b&63;
        if(id==17) {
            local e=activateLakitu(g,x,row*16+8,slot);
            if(e!=null) {e.streamOffset <- s.enemyOffset;world41AdvanceEnemyStream(s,2);}
            // InitLakitu erases a duplicate, leaving the stream cursor in
            // place until the command falls behind ScreenRight.
        } else if(id==24) endLakituFrenzy(g);
        else if(id==18) {
            g.lakitu.frenzy=18;
            local e=lakituFrenzySlot(g,slot,camera);
            if(e!=null && e.slot==slot) world41AdvanceEnemyStream(s,2);
        } else throw "unsupported World 4-1 enemy stream ID "+id;
        return;
    }
}

function world41EnemyPass(g,camera) {
    local s=g.world41;
    if(g.vramAreaParserTask==6) {
        local column=floor(g.cameraX/32).tointeger()*2+22;
        while(s.stopFrenzyCursor<s.stopFrenzyColumns.len() &&
              s.stopFrenzyColumns[s.stopFrenzyCursor]<=column) {
            s.stopFrenzyQueued=true;s.stopFrenzyCursor+=1;
        }
    }
    for(local slot=0;slot<5;slot+=1) {
        local actor=lakituSlotActor(g,slot);
        if(actor!=null) {yield actor;continue;}
        if(lakituSlotOccupied(g,slot) || (g.vramAreaParserTask&7)==7 ||
           g.player.dead || g.player.transformFrames>0) continue;
        // Area-object frenzy commands are consumed by the next empty enemy
        // slot, after any earlier slots have completed their movement.
        if(s.stopFrenzyQueued) {
            endLakituFrenzy(g);s.stopFrenzyQueued=false;continue;
        }
        world41ParseEnemySlot(g,slot,camera);
    }
}
