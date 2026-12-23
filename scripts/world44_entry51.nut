// World 5-1 course and underground bonus; strict acceptance tracked separately.
dofile("scripts/generated/world44_entry51_data.nut");
dofile("scripts/generated/world51_map.nut");
dofile("scripts/generated/world51_branch_maps.nut");
function isWorld51(g) {return g.world==5 && g.level==1 && !isWorld42(g);}
function world51LevelDescriptor() {
    return {world=5,level=1,stage="world51",metatiles=ROM_WORLD_5_1_METATILES,
        blocks=ROM_WORLD_5_1_BLOCKS,enemies=ROM_WORLD_5_1_ENEMIES,
        entry={x=40,y=176},goal={flagColumn=199,castleColumn=203},time=300,groundObjectRuntime=true,checkpoint={cameraThreshold=1536,page=6},
        undergroundMetatiles=ROM_WORLD_5_1_UNDERGROUND_METATILES,undergroundBlocks=ROM_WORLD_5_1_UNDERGROUND_BLOCKS,
        undergroundEntrancePage=8,bonusPipeColumn=156,bonusPipeRow=7,bonusReturnPage=10};
}
function loadWorld51Assets() {
    loadWorld21Assets();
    if("world51" in assets) return;
    local metatiles={};
    foreach(column in ROM_WORLD_5_1_METATILES) foreach(meta in column)
        if(meta!=0 && !(meta in metatiles)) metatiles[meta] <- loadTexture("assets/world44/entry51/metatile-"+meta+".png");
    assets.world51 <- {metatiles=metatiles};
}
function startWorld51(g) {
    loadWorld51Assets();
    if("world51Main" in g) delete g.world51Main;
    local descriptor=world51LevelDescriptor();
    g.world=descriptor.world;g.level=descriptor.level;g.stage=descriptor.stage;g.area="main";
    g.areaWidth=descriptor.metatiles.len();g.romBackgroundCollision=true;
    clearAreaObjects(g);g.plants=[];g.platforms=[];g.enterablePipes=[];
    g.sidePipeX=-1;g.cameraX=0.0;g.displayCameraX=0.0;
    local state={descriptor=descriptor,baseTiles=[],vines=[],springs=[],
        slotXFractions=[0.0,0.0,0.0,0.0,0.0]};
    if("world51" in g) g.world51=state; else g.world51 <- state;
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
        local meta=ROM_WORLD_5_1_METATILES[x][row],block=ROM_WORLD_5_1_BLOCKS[x][row];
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
    initializeWorld51EnemySchedule(g);
    initializeCannons(g,world51SharedRandom(g),descriptor.metatiles);
    g.flagX=descriptor.goal.flagColumn*16.0;g.castleX=descriptor.goal.castleColumn*16.0;g.flagY=48.0;
    g.preparedFlagY=48.0;g.displayFlagY=48.0;g.castleFlagVisible=false;
    g.preparedCastleFlagY=144.0;g.displayCastleFlagY=144.0;
    resetPlayerForArea(g,descriptor.entry.x,descriptor.entry.y);g.player.grounded=true;g.player.entranceFalling=false;
    // InitializeGame leaves the entrance horizontal profile active until movement.
    g.player.parityOriginFriction=true;
    g.state="playing";g.stateTimer=0.0;g.checkpointPage=0;
    g.time=descriptor.time;g.displayTime=descriptor.time;g.gameTimerControl=23;g.hurryActive=false;
    g.soundEvents.append("resume_music");
}

function world51TileTexture(g,tx,ty,tile) {
    if(ty<2 || ty>=15 || tx<0 || tx>=g.areaWidth) return null;
    if(g.area=="underground") {
        local x=tx-g.world51.descriptor.undergroundEntrancePage*16;
        if(x<0 || x>=ROM_WORLD_5_1_UNDERGROUND_METATILES.len()) return null;
        local meta=ROM_WORLD_5_1_UNDERGROUND_METATILES[x][ty-2];
        if(meta==0 || meta==0xc2) return null;
        return meta in assets.world12.metatiles?assets.world12.metatiles[meta]:tileTexture(g,tile);
    }
    local meta=ROM_WORLD_5_1_METATILES[tx][ty-2];
    if(meta==0 || meta==0x24 || meta==0x25 || meta==0x5f || meta==0x60) return null;
    if(tile!=g.world51.baseTiles[tileIndex(tx,ty)]) return tileTexture(g,tile);
    if(meta==0xc0 || meta==0xc1) return assets.tiles.questions[g.displayColorPhase];
    return meta in assets.world51.metatiles?assets.world51.metatiles[meta]:null;
}


function initializeWorld51Parity(g) {
    initializeWorld21Parity(g);
    g.world51Random <- [200,173,60,102,30,210,239];g.cannons.random=g.world51Random;
    // Original cold entry admits the first walker during the three pre-control passes.
    for(local pass=0;pass<3;pass+=1) {
        g.nesFrameCounter=0x18+pass;updateGoombas(g,FIXED_DT);
    }
    foreach(e in g.goombas) if(e.awake) {
        e.preparedX=e.previousX;
        e.preparedGfxFrame=e.previousGfxFrame;e.displayGfxFrame=e.previousGfxFrame;
        e.preparedGraphicsVisible=e.previousGraphicsVisible;e.displayGraphicsVisible=e.previousGraphicsVisible;
    }
    g.nesFrameCounter=0x1a;
}

function initializeWorld51EnemySchedule(g) {
    local normal=clone g.goombas;
    local commands=[],ordered=[],ni=0,page=0,data=g.world51.descriptor.enemies;
    for(local i=0;i<data.len() && data[i]!=255;) {
        local a=data[i],b=data[i+1],row=a&15;
        if(b&128) page+=1;
        if(row==15 && !(b&128)) {page=b&63;i+=2;continue;}
        if(row==14) {i+=3;continue;}
        local id=b&63,entries=[];
        if(!(b&64) || isPrimaryHardMode(g)) {
            if(id==0 || id==6 || id==14) entries.append(normal[ni++]);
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
    g.goombas=ordered;g.world51.enemyCommands <- commands;g.world51.enemyCursor <- 0;
}

function world51SlotOccupied(g,slot) {
    foreach(e in g.goombas) if(e.alive && e.awake && e.slot==slot) return true;
    foreach(p in g.plants) if(p.active && p.awake && p.slot==slot) return true;
    foreach(s in g.world51.springs) if(s.active && s.slot==slot) return true;
    return false;
}

function world51ActivateEnemy(g,e,slot) {
    if(!allocateEnemySlot(g,e,slot)) return false;
    e.awake=true;
    return true;
}

// Lazy generator: movement of a yielded actor finishes before the next slot
// is examined. A retired slot is never revisited in this pass. Parser order
// comes from byte offsets, independent of mutable positions and actor kinds.
function world51EnemyPass(g,camera) {
    local state=g.world51,right=camera+255,boundary=floor((right+48)/16)*16;
    for(local slot=0;slot<5;slot+=1) {
        local actor=null;
        foreach(e in g.goombas) if(e.alive && e.awake && e.slot==slot) {actor=e;break;}
        if(actor!=null) {yield actor;continue;}
        if(world51SlotOccupied(g,slot) || (g.vramAreaParserTask&7)==7 || g.player.dead) continue;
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
                    for(local n=0;n<5;n+=1) if(!world51SlotOccupied(g,n)) {target=n;break;}
                    if(target<0) {e.alive=false;continue;}
                    e.x=right+member*24;member+=1;
                    e.groupCommand.started=true;
                    // Group commands may initialize a lower, already visited
                    // empty slot; requested-slot allocation avoids reordering.
                    local released=state.releasedSlots[target];state.releasedSlots[target]=false;
                    world51ActivateEnemy(g,e,target);state.releasedSlots[target]=released;
                }
            } else world51ActivateEnemy(g,remaining[0],slot);
            state.enemyCursor+=1;break;
        }
    }
}


function world51SharedRandom(g) {
    if(!("world51Random" in g)) {
        if("world44" in g) g.world51Random <- g.world44.random;
        else if("nesRandom" in g) g.world51Random <- g.nesRandom;
        else g.world51Random <- [0xa5,0,0,0,0,0,0];
    }
    return g.world51Random;
}
