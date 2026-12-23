// World 5-2 main course and ROM-derived water/cloud bonus topology.
// Work in progress: full-route strict evidence is required before acceptance.
dofile("scripts/generated/world52_data.nut");
dofile("scripts/generated/world52_map.nut");
dofile("scripts/generated/world52_branch_maps.nut");
function isWorld52(g) {return g.world==5 && g.level==2;}
function world52LevelDescriptor() {
    return {world=5,level=2,stage="world52",metatiles=ROM_WORLD_5_2_METATILES,
        blocks=ROM_WORLD_5_2_BLOCKS,enemies=ROM_WORLD_5_2_ENEMIES,
        entry={x=40,y=176},goal={flagColumn=200,castleColumn=204},time=400,
        groundObjectRuntime=true,checkpoint={cameraThreshold=1536,page=6},
        
        skyMetatiles=ROM_WORLD_5_2_SKY_METATILES,skyBlocks=ROM_WORLD_5_2_SKY_BLOCKS,
        bonusPipeColumn=55,bonusPipeRow=10,bonusReturnPage=7,skyReturnPage=8,skyScrollLockColumn=84};
}
function loadWorld52Assets() {
    loadWorld21Assets();loadWorld13Assets();
    loadHammerBrosAssets();loadBuzzyBeetleAssets();
    if("world52" in assets) return;
    local metatiles={};
    foreach(map in [ROM_WORLD_5_2_METATILES,ROM_WORLD_5_2_SKY_METATILES]) foreach(column in map) foreach(meta in column)
        if(meta!=0 && !(meta in metatiles)) metatiles[meta] <- loadTexture("assets/world52/metatile-"+meta+".png");
    local redShell=[];
    for(local idx=0;idx<2;idx+=1) {
        local prefix="assets/world52/red-shell-"+idx,tex=loadTexture(prefix+".png"),cells=[];
        for(local cell=0;cell<6;cell+=1) cells.append(loadTexture(prefix+"-cell-"+cell+".png"));
        oamTextureCells[tex] <- {columns=2,rows=3,cells=cells};
        redShell.append(tex);
    }
    local score1000=loadTexture("assets/world43/score-1000.png");
    oamTextureCells[score1000] <- {columns=2,rows=1,cells=[
        loadTexture("assets/world52/score-1000-cell-0.png"),
        loadTexture("assets/world52/score-1000-cell-1.png")]};
    assets.world52 <- {metatiles=metatiles,score1000=score1000,
        redShell=redShell};
}
function startWorld52(g) {
    loadWorld52Assets();
    if("world52Main" in g) delete g.world52Main;
    local descriptor=world52LevelDescriptor();
    g.world=descriptor.world;g.level=descriptor.level;g.stage=descriptor.stage;g.area="main";
    g.areaWidth=descriptor.metatiles.len();g.romBackgroundCollision=true;
    clearAreaObjects(g);g.plants=[];g.platforms=[];g.enterablePipes=[];
    g.sidePipeX=-1;g.cameraX=0.0;g.displayCameraX=0.0;
    local state={descriptor=descriptor,baseTiles=[],vines=[],springs=[],
        slotXFractions=[0.0,0.0,0.0,0.0,0.0]};
    if("world52" in g) g.world52=state; else g.world52 <- state;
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
        local meta=ROM_WORLD_5_2_METATILES[x][row],block=ROM_WORLD_5_2_BLOCKS[x][row];
        local tile=meta in mapping?mapping[meta]:(block!=0?TILE_SOLID:TILE_EMPTY);
        if(meta==0xc2 || meta==0xc3) {tile=TILE_EMPTY;g.levelCoins.append({x=x*16.0,y=(row+2)*16.0,width=16.0,height=16.0,active=true});}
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
    initializeWorld52EnemySchedule(g);
    initializeCannons(g,g.world52Random,ROM_WORLD_5_2_METATILES);
    g.flagX=descriptor.goal.flagColumn*16.0;g.castleX=descriptor.goal.castleColumn*16.0;g.flagY=48.0;
    g.preparedFlagY=48.0;g.displayFlagY=48.0;g.castleFlagVisible=false;
    g.preparedCastleFlagY=144.0;g.displayCastleFlagY=144.0;
    resetPlayerForArea(g,descriptor.entry.x,descriptor.entry.y);g.player.grounded=true;g.player.entranceFalling=false;
    g.player.parityOriginFriction=true;
    g.state="playing";g.stateTimer=0.0;g.checkpointPage=0;
    g.time=descriptor.time;g.displayTime=descriptor.time;g.gameTimerControl=23;g.hurryActive=false;
    g.soundEvents.append("resume_music");
}

function world52TileTexture(g,tx,ty,tile) {
    if(ty<2 || ty>=15 || tx<0 || tx>=g.areaWidth) return null;
    if(g.area=="sky") {
        local meta=ROM_WORLD_5_2_SKY_METATILES[tx][ty-2];
        if(meta==0 || meta==0xc2) return null;
        return meta in assets.world52.metatiles?assets.world52.metatiles[meta]:null;
    }
    if("returnFromSky" in g.world52 && g.world52.returnFromSky && tx==128 && (ty==13 || ty==14)) return assets.world52.metatiles[0x54];
    local meta=ROM_WORLD_5_2_METATILES[tx][ty-2];
    if(meta==0 || meta==0x24 || meta==0x25 || meta==0x5f || meta==0x60 || meta==0xc2) return tile==TILE_USED?assets.tiles.used:null;
    if(tile!=g.world52.baseTiles[tileIndex(tx,ty)]) return tileTexture(g,tile);
    if(meta==0xc0 || meta==0xc1) return assets.tiles.questions[g.displayColorPhase];
    return meta in assets.world52.metatiles?assets.world52.metatiles[meta]:null;
}

// Offline fixture origin observed in the World 5-2 ROM entrance RAM trace.
// This is only called by the parity adapter, never during campaign loading.
function initializeWorld52Parity(g) {
    g.world52Random <- [200,173,60,102,30,210,239];
    g.hammerBros.random=g.world52Random;g.cannons.random=g.world52Random;
    g.nesFrameCounter=0x1a;g.intervalTimerControl=1;g.gameTimerControl=23;
    g.colorRotateOffset=1;g.displayColorPhase=0;g.pendingColorPhase=0;
    g.colorPhasePending=false;g.player.movingDir=0;
}

// $07a7..$07ad at frame0 of the verified 3-1 entrance RAM trace.
// Keep this root-level LFSR across bonus loads and deaths, like the NES RAM.
function initializeWorld52EnemySchedule(g) {
    if(!("world52Random" in g)) g.world52Random <- [200,173,60,102,30,210,239];
    local normal=clone g.goombas;
    initializeHammerBros(g,g.world52.descriptor.enemies);
    local s=g.hammerBros;
    s.integrated=true;s.externalRandom=true;s.random=g.world52Random;
    s.oamOffset=function(offset) {return world21ShuffledOamOffset(g,offset);};
    s.miscAvailable=function(slot,alias) {return world52MiscAvailable(g,slot,alias);};
    local commands=[],ordered=[],ni=0,hi=0,page=0,data=g.world52.descriptor.enemies;
    for(local i=0;i<data.len() && data[i]!=255;) {
        local a=data[i],b=data[i+1],row=a&15;
        if(b&128) page+=1;
        if(row==15 && !(b&128)) {page=b&63;i+=2;continue;}
        if(row==14) {i+=3;continue;}
        local id=b&63,entries=[];
        if(!(b&64) || isPrimaryHardMode(g)) {
            if(id==5) entries.append(s.enemies[hi++]);
            else if(id==0 || id==6 || id==14) entries.append(normal[ni++]);
            else if(id==2 || id==3) {
                local e=makeEnemy(page*16+(a>>4),row+1,"koopa");
                if(id==2) e.buzzyBeetle <- true;
                if(id==3) e.red <- true;
                applySecondQuestEnemy(g,e);
                entries.append(e);
            }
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
    g.goombas=ordered;g.world52.enemyCommands <- commands;g.world52.enemyCursor <- 0;
}

function world52SlotOccupied(g,slot) {
    foreach(e in g.goombas) if(e.alive && e.awake && e.slot==slot) return true;
    foreach(p in g.plants) if(p.active && p.awake && p.slot==slot) return true;
    foreach(s in g.world52.springs) if(s.active && s.slot==slot) return true;
    return false;
}

function world52ActivateEnemy(g,e,slot) {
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
function world52EnemyPass(g,camera) {
    local state=g.world52,right=camera+255,boundary=floor((right+48)/16)*16;
    for(local slot=0;slot<5;slot+=1) {
        local actor=null;
        foreach(e in g.goombas) if(e.alive && e.awake && e.slot==slot) {actor=e;break;}
        if(actor!=null) {yield actor;continue;}
        if(world52SlotOccupied(g,slot) || (g.vramAreaParserTask&7)==7 || g.player.dead) continue;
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
                    for(local n=0;n<5;n+=1) if(!world52SlotOccupied(g,n)) {target=n;break;}
                    if(target<0) {e.alive=false;continue;}
                    e.x=right+member*24;member+=1;
                    e.groupCommand.started=true;
                    // Group commands may initialize a lower, already visited
                    // empty slot; requested-slot allocation avoids reordering.
                    local released=state.releasedSlots[target];state.releasedSlots[target]=false;
                    world52ActivateEnemy(g,e,target);state.releasedSlots[target]=released;
                }
            } else world52ActivateEnemy(g,remaining[0],slot);
            state.enemyCursor+=1;break;
        }
    }
}

function world52MiscAvailable(g,slot,alias) {
    if(world52SlotOccupied(g,alias)) return false;
    if(alias==5) {
        foreach(p in g.powerups) if(p.active) return false;
        foreach(v in g.world52.vines) if(!("oamRetired" in v) || !v.oamRetired) return false;
    }
    if(g.coinEffect.active && "miscSlot" in g.coinEffect && g.coinEffect.miscSlot==slot) return false;
    foreach(c in g.archivedCoinEffects)
        if(c.active && "miscSlot" in c && c.miscSlot==slot) return false;
    return true;
}

function world52AllocateCoinSlot(g) {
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

function deactivateWorld52HammerBros(g) {
    if(!isWorld52(g) || !("hammerBros" in g)) return;
    g.hammerBros.enabled=false;g.hammerBros.hammers=array(9,null);
    g.hammerBros.preparedHammers=[];g.hammerBros.displayHammers=[];
}

dofile("scripts/world52_water.nut");
dofile("scripts/world52_transition.nut");

function world52EnemyTexture(g,e,state) {
    if(e.kind!="koopa" || !("red" in e) || !e.red) return null;
    if(state=="shell" || state=="shellMoving" || state=="flipped")
        return assets.world52.redShell[state=="shell"?e.displayShellFrame:0];
    return e.displayFacing<0?assets.world13.redKoopaLeft[e.displayGfxFrame]:assets.world13.redKoopaRight[e.displayGfxFrame];
}

// PlayerHammerCollision consumes the preceding misc bounding box, before
// GetMiscBoundBox refreshes it. SMB small-Mario box is [3,20,13,32].
function world52HammerContact(g,x,y) {
    local p=g.player,small=!p.big || p.crouching,canonical=p.y-(small?16:0);
    local left=p.x+(small?3:2),right=p.x+(small?13:14);
    local top=canonical+(small?20:8),bottom=canonical+32;
    return x<=right && x+8>=left && y<=bottom && y+8>=top;
}

// Hammer Bro BoundBoxCtrl $0b is [4,4,12,28] inclusive against Mario's box.
function world52HammerBroContact(g,e) {
    local p=g.player,small=!p.big || p.crouching,canonical=p.y-(small?16:0);
    local left=p.x+(small?3:2),right=p.x+(small?13:14);
    local top=canonical+(small?20:8),bottom=canonical+32;
    return e.x+4<=right && e.x+12>=left && e.y+4<=bottom && e.y+28>=top;
}
