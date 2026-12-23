// World 3-1 main course and ROM-derived underground/cloud bonus areas.
// Whole-course parity acceptance is tracked independently of feature availability.
dofile("scripts/generated/world31_data.nut");
dofile("scripts/generated/world31_map.nut");
dofile("scripts/generated/world31_branch_maps.nut");
function isWorld31(g) {return g.world==3 && g.level==1 && !isWorld42(g);}
function world31LevelDescriptor() {
    return {world=3,level=1,stage="world31",metatiles=ROM_WORLD_3_1_METATILES,
        blocks=ROM_WORLD_3_1_BLOCKS,enemies=ROM_WORLD_3_1_ENEMIES,
        entry={x=40,y=176},goal={flagColumn=200,castleColumn=204},time=400,
        groundObjectRuntime=true,checkpoint={cameraThreshold=1536,page=6},
        undergroundMetatiles=ROM_WORLD_3_1_UNDERGROUND_METATILES,undergroundBlocks=ROM_WORLD_3_1_UNDERGROUND_BLOCKS,
        skyMetatiles=ROM_WORLD_3_1_SKY_METATILES,skyBlocks=ROM_WORLD_3_1_SKY_BLOCKS,
        undergroundEntrancePage=4,bonusPipeColumn=38,bonusPipeRow=9,bonusReturnPage=4,skyReturnPage=10,skyScrollLockColumn=100};
}
function loadWorld31Assets() {
    loadWorld21Assets();
    loadHammerBrosAssets();
    if("world31" in assets) return;
    local metatiles={};
    foreach(map in [ROM_WORLD_3_1_METATILES,ROM_WORLD_3_1_SKY_METATILES]) foreach(column in map) foreach(meta in column)
        if(meta!=0 && !(meta in metatiles)) metatiles[meta] <- loadTexture("assets/world31/metatile-"+meta+".png");
    assets.world31 <- {metatiles=metatiles};
}
function startWorld31(g) {
    loadWorld31Assets();
    if("world31Main" in g) delete g.world31Main;
    local descriptor=world31LevelDescriptor();
    g.world=descriptor.world;g.level=descriptor.level;g.stage=descriptor.stage;g.area="main";
    g.areaWidth=descriptor.metatiles.len();g.romBackgroundCollision=true;
    clearAreaObjects(g);g.plants=[];g.platforms=[];g.enterablePipes=[];
    g.sidePipeX=-1;g.cameraX=0.0;g.displayCameraX=0.0;
    local state={descriptor=descriptor,baseTiles=[],vines=[],springs=[],
        slotXFractions=[0.0,0.0,0.0,0.0,0.0]};
    if("world31" in g) g.world31=state; else g.world31 <- state;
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
        local meta=ROM_WORLD_3_1_METATILES[x][row],block=ROM_WORLD_3_1_BLOCKS[x][row];
        local tile=meta in mapping?mapping[meta]:(block!=0?TILE_SOLID:TILE_EMPTY);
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
    initializeWorld31EnemySchedule(g);
    g.flagX=descriptor.goal.flagColumn*16.0;g.castleX=descriptor.goal.castleColumn*16.0;g.flagY=48.0;
    g.preparedFlagY=48.0;g.displayFlagY=48.0;g.castleFlagVisible=false;
    g.preparedCastleFlagY=144.0;g.displayCastleFlagY=144.0;
    resetPlayerForArea(g,descriptor.entry.x,descriptor.entry.y);g.player.grounded=true;g.player.entranceFalling=false;
    g.state="playing";g.stateTimer=0.0;g.checkpointPage=0;
    g.time=descriptor.time;g.displayTime=descriptor.time;g.gameTimerControl=23;g.hurryActive=false;
    g.soundEvents.append("resume_music");
}

function world31TileTexture(g,tx,ty,tile) {
    if(ty<2 || ty>=15 || tx<0 || tx>=g.areaWidth) return null;
    if(g.area=="underground") {
        local localX=tx-groundObjectState(g).descriptor.undergroundEntrancePage*16;
        if(localX<0 || localX>=ROM_WORLD_3_1_UNDERGROUND_METATILES.len()) return null;
        local meta=ROM_WORLD_3_1_UNDERGROUND_METATILES[localX][ty-2];
        if(meta==0 || meta==0xc2) return null;
        return meta in assets.world12.metatiles?assets.world12.metatiles[meta]:tileTexture(g,tile);
    }
    if(g.area=="sky") {
        local meta=ROM_WORLD_3_1_SKY_METATILES[tx][ty-2];
        if(meta==0 || meta==0xc2) return null;
        return meta in assets.world31.metatiles?assets.world31.metatiles[meta]:null;
    }
    local meta=ROM_WORLD_3_1_METATILES[tx][ty-2];
    if(meta==0 || meta==0x24 || meta==0x25 || meta==0x5f || meta==0x60) return tile==TILE_USED?assets.tiles.used:null;
    if(tile!=g.world31.baseTiles[tileIndex(tx,ty)]) return tileTexture(g,tile);
    if(meta==0xc0 || meta==0xc1) return assets.tiles.questions[g.displayColorPhase];
    return meta in assets.world31.metatiles?assets.world31.metatiles[meta]:null;
}

function beginWorld31Load(g) {
    local scene=clone g;
    scene.player=clone g.player;scene.world24=clone g.world24;
    g.loadingScene <- scene;
    g.loadingWorldTransition <- true;
    g.loadingWaited <- false;
    g.loadingRenderWorld <- g.world;
    g.loadingRenderLevel <- g.level;
    g.loadingRenderCameraX <- g.cameraX;
    g.loadingPlayerBig <- g.player.big;
    g.loadingPlayerFire <- g.player.fire;
    g.loadingRemainingTime <- g.time;
    g.world=3;g.level=1;g.state="nextStageLoad";g.stageLoadFrames=0;
}

// Offline fixture origin observed in the World 3-1 ROM entrance RAM trace.
// This is only called by the parity adapter, never during campaign loading.
function initializeWorld31Parity(g) {
    g.world31Random <- [200,173,60,102,30,210,239];
    g.hammerBros.random=g.world31Random;
    g.nesFrameCounter=0x1a;g.intervalTimerControl=1;g.gameTimerControl=23;
    g.colorRotateOffset=1;g.displayColorPhase=0;g.pendingColorPhase=0;
    g.colorPhasePending=false;g.player.movingDir=0;
}

// $07a7..$07ad at frame0 of the verified 3-1 entrance RAM trace.
// Keep this root-level LFSR across bonus loads and deaths, like the NES RAM.
function initializeWorld31EnemySchedule(g) {
    if(!("world31Random" in g)) g.world31Random <- [200,173,60,102,30,210,239];
    local normal=clone g.goombas;
    initializeHammerBros(g,g.world31.descriptor.enemies);
    local s=g.hammerBros;
    s.integrated=true;s.externalRandom=true;s.random=g.world31Random;
    s.oamOffset=function(offset) {return world21ShuffledOamOffset(g,offset);};
    s.miscAvailable=function(slot,alias) {return world31MiscAvailable(g,slot,alias);};
    local commands=[],ordered=[],ni=0,hi=0,page=0,data=g.world31.descriptor.enemies;
    for(local i=0;i<data.len() && data[i]!=255;) {
        local a=data[i],b=data[i+1],row=a&15;
        if(b&128) page+=1;
        if(row==15 && !(b&128)) {page=b&63;i+=2;continue;}
        if(row==14) {i+=3;continue;}
        local id=b&63,entries=[];
        if(!(b&64) || isPrimaryHardMode(g)) {
            if(id==5) entries.append(s.enemies[hi++]);
            else if(id==0 || id==6 || id==14) entries.append(normal[ni++]);
            else if(id>=0x37 && id<0x3f) {
                local count=((id-0x37)&1)?3:2;
                for(local n=0;n<count;n+=1) entries.append(normal[ni++]);
            }
        }
        if(entries.len()>0) {
            foreach(e in entries) {e.streamOffset <- i;ordered.append(e);}
            commands.append({offset=i,x=(page*16+(a>>4))*16,entries=entries,group=id>=0x37});
        }
        i+=2;
    }
    g.goombas=ordered;g.world31.enemyCommands <- commands;g.world31.enemyCursor <- 0;
}

function world31SlotOccupied(g,slot) {
    foreach(e in g.goombas) if(e.alive && e.awake && e.slot==slot) return true;
    foreach(p in g.plants) if(p.active && p.awake && p.slot==slot) return true;
    foreach(s in g.world31.springs) if(s.active && s.slot==slot) return true;
    return false;
}

function world31ActivateEnemy(g,e,slot) {
    if(!allocateEnemySlot(g,e,slot)) return false;
    e.awake=true;
    if(e.kind=="hammerBro") {
        e.intervalTimer=g.hammerBros.hard?0x50:0x80;
        e.xForce=floor((e.x-floor(e.x))*256).tointeger();e.x=floor(e.x);
        e.nesYSpeed=0;e.nesYMoveForce=0;
    }
    return true;
}

// Lazy generator: movement of a yielded actor finishes before the next slot
// is examined. A retired slot is never revisited in this pass. Parser order
// comes from byte offsets, independent of mutable positions and actor kinds.
function world31EnemyPass(g,camera) {
    local state=g.world31,right=camera+255,boundary=floor((right+48)/16)*16;
    for(local slot=0;slot<5;slot+=1) {
        local actor=null;
        foreach(e in g.goombas) if(e.alive && e.awake && e.slot==slot) {actor=e;break;}
        if(actor!=null) {yield actor;continue;}
        if(world31SlotOccupied(g,slot) || (g.vramAreaParserTask&7)==7 || g.player.dead) continue;
        while(state.enemyCursor<state.enemyCommands.len()) {
            local command=state.enemyCommands[state.enemyCursor];
            local remaining=[];
            foreach(e in command.entries)
                if(e.alive && !e.awake && g.goombas.find(e)!=null) remaining.append(e);
            if(remaining.len()==0) {state.enemyCursor+=1;continue;}
            if(command.x<right) {
                foreach(e in remaining) e.alive=false;
                state.enemyCursor+=1;
                // AdvanceEnemyStream returns to the slot loop; the next slot
                // handles the following command, not this already visited one.
                break;
            }
            if(command.x>boundary) break;
            if(command.group) {
                local member=0;
                foreach(e in remaining) {
                    local target=-1;
                    for(local n=0;n<5;n+=1) if(!world31SlotOccupied(g,n)) {target=n;break;}
                    if(target<0) {e.alive=false;continue;}
                    e.x=right+member*24;member+=1;
                    e.groupCommand.started=true;
                    // Group commands may initialize a lower, already visited
                    // empty slot; requested-slot allocation avoids reordering.
                    local released=state.releasedSlots[target];state.releasedSlots[target]=false;
                    world31ActivateEnemy(g,e,target);state.releasedSlots[target]=released;
                }
            } else world31ActivateEnemy(g,remaining[0],slot);
            state.enemyCursor+=1;break;
        }
    }
}

function world31MiscAvailable(g,slot,alias) {
    if(world31SlotOccupied(g,alias)) return false;
    if(alias==5) {
        foreach(p in g.powerups) if(p.active) return false;
        foreach(v in g.world31.vines) if(!("oamRetired" in v) || !v.oamRetired) return false;
    }
    if(g.coinEffect.active && "miscSlot" in g.coinEffect && g.coinEffect.miscSlot==slot) return false;
    foreach(c in g.archivedCoinEffects)
        if(c.active && "miscSlot" in c && c.miscSlot==slot) return false;
    return true;
}

function world31AllocateCoinSlot(g) {
    local selected=8;
    for(local slot=8;slot>=6;slot-=1) {
        local busy=g.hammerBros.hammers[slot]!=null;
        if(g.coinEffect.active && "miscSlot" in g.coinEffect && g.coinEffect.miscSlot==slot) busy=true;
        foreach(c in g.archivedCoinEffects)
            if(c.active && "miscSlot" in c && c.miscSlot==slot) busy=true;
        if(!busy) {selected=slot;break;}
    }
    // FindEmptyMiscSlot replaces slot8 if all three coin slots are occupied.
    g.hammerBros.hammers[selected]=null;
    if(g.coinEffect.active && "miscSlot" in g.coinEffect && g.coinEffect.miscSlot==selected) g.coinEffect.active=false;
    foreach(c in g.archivedCoinEffects)
        if(c.active && "miscSlot" in c && c.miscSlot==selected) c.active=false;
    return selected;
}

function deactivateWorld31HammerBros(g) {
    if(!isWorld31(g) || !("hammerBros" in g)) return;
    g.hammerBros.enabled=false;g.hammerBros.hammers=array(9,null);
    g.hammerBros.preparedHammers=[];g.hammerBros.displayHammers=[];
}
