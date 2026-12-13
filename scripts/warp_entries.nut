// Original 6/7/8-1 entrance dependencies ONLY. No complete course/bonus claim.
dofile("scripts/generated/warp_entry61_data.nut");
dofile("scripts/generated/warp_entry61_map.nut");
dofile("scripts/generated/warp_entry71_data.nut");
dofile("scripts/generated/warp_entry71_map.nut");
dofile("scripts/generated/warp_entry81_data.nut");
dofile("scripts/generated/warp_entry81_map.nut");
function isWarpDestinationEntry(g) {return g.world>=6 && g.world<=8 && g.level==1;}
function warpDestinationDescriptor(world) {
    if(world<6 || world>8) throw "Unsupported warp entry";
    local root=getroottable(),prefix="ROM_WARP_ENTRY_"+world+"1_";
    return {world=world,level=1,stage="world"+world+"1",areaPointer=[0x2e,0x33,0x30][world-6],
        metatiles=root[prefix+"METATILES"],blocks=root[prefix+"BLOCKS"],enemies=root[prefix+"ENEMIES"],
        groundObjectRuntime=true,entryOnly=true,branchesPlayable=false,
        checkpoint={cameraThreshold=100000,page=0},
        entry={x=40,y=176},goal={flagColumn=10000,castleColumn=10004},time=world==8?300:400};
}
function loadWarpDestinationAssets(world) {
    loadWorld21Assets();loadLakituAssets();
    local key="warpEntry"+world,descriptor=warpDestinationDescriptor(world);
    if(key in assets) return;
    local metatiles={};
    foreach(column in descriptor.metatiles) foreach(meta in column)
        if(meta!=0 && !(meta in metatiles)) metatiles[meta] <- loadTexture("assets/warp_entries/"+world+"1/metatile-"+meta+".png");
    local path="assets/warp_entries/"+world+"1/";
    assets[key] <- {metatiles=metatiles,beetleLeft=[],beetleRight=[],beetleShell=loadTexture(path+"beetle-shell.png")};
    for(local phase=0;phase<2;phase+=1) {
        assets[key].beetleLeft.append(loadTexture(path+"beetle-left-"+phase+".png"));
        assets[key].beetleRight.append(loadTexture(path+"beetle-right-"+phase+".png"));
    }
}
function startWarpDestination(g,world) {
    loadWarpDestinationAssets(world);
    local descriptor=warpDestinationDescriptor(world);
    g.world=descriptor.world;g.level=descriptor.level;g.stage=descriptor.stage;g.area="main";
    g.areaWidth=descriptor.metatiles.len();g.romBackgroundCollision=true;
    clearAreaObjects(g);g.plants=[];g.platforms=[];g.enterablePipes=[];
    g.sidePipeX=-1;g.cameraX=0.0;g.displayCameraX=0.0;
    local state={descriptor=descriptor,baseTiles=[],vines=[],springs=[],
        slotXFractions=[0.0,0.0,0.0,0.0,0.0]};
    g[groundObjectStateKey(g)] <- state;
    g.warpEntry <- state;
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
        local meta=descriptor.metatiles[x][row],block=descriptor.blocks[x][row];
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
    initializeWarpDestinationEnemies(g);
    g.flagX=descriptor.goal.flagColumn*16.0;g.castleX=descriptor.goal.castleColumn*16.0;g.flagY=48.0;
    g.preparedFlagY=48.0;g.displayFlagY=48.0;g.castleFlagVisible=false;
    g.preparedCastleFlagY=144.0;g.displayCastleFlagY=144.0;
    resetPlayerForArea(g,descriptor.entry.x,descriptor.entry.y);g.player.grounded=true;g.player.entranceFalling=false;
    g.state="playing";g.stateTimer=0.0;g.checkpointPage=0;
    g.time=descriptor.time;g.displayTime=descriptor.time;g.gameTimerControl=23;g.hurryActive=false;
    g.soundEvents.append("resume_music");
    primeWarpDestinationEnemyEntry(g);
}

function primeWarpDestinationEnemyEntry(g) {
    // InitializeGame, PlayerEntrance, then the first control observation each
    // run the ordinary enemy-slot dispatcher. Admit the ROM's x=288 beetle and
    // let its real two movement passes happen before presenting the entrance.
    // This is loader behavior for every destination, not a movie-time patch.
    local counter=g.nesFrameCounter;
    for(local pass=0;pass<3;pass+=1) {
        g.nesFrameCounter=(counter+254+pass)&255;
        updateGoombas(g,FIXED_DT);
    }
    g.nesFrameCounter=counter;
}

function warpDestinationTileTexture(g,tx,ty,tile) {
    local descriptor=g.warpEntry.descriptor,key="warpEntry"+g.world;
    if(ty<2 || ty>=15 || tx<0 || tx>=g.areaWidth) return null;
    local meta=descriptor.metatiles[tx][ty-2];
    if(meta==0 || meta==0x24 || meta==0x25 || meta==0x5f || meta==0x60) return null;
    if(tile!=g.warpEntry.baseTiles[tileIndex(tx,ty)]) return tileTexture(g,tile);
    if(meta==0xc0 || meta==0xc1) return assets.tiles.questions[g.displayColorPhase];
    return meta in assets[key].metatiles?assets[key].metatiles[meta]:null;
}

// SecondaryHardMode is on from 5-3 onward, including these three entrances.
// Keep actual stream order and skip records left of ScreenRight, as the ROM
// does during initial area parsing. Do not erase enemies for a replay.
function initializeWarpDestinationEnemies(g) {
    local s=g.warpEntry,data=s.descriptor.enemies,page=0;
    s.enemyCommands <- [];s.enemyCursor <- 0;
    s.releasedSlots <- [false,false,false,false,false];
    for(local i=0;i<data.len() && data[i]!=255;) {
        local a=data[i],b=data[i+1],row=a&15;
        if(b&128) page+=1;
        if(row==15 && !(b&128)) {page=b&63;i+=2;continue;}
        if(row==14) {i+=3;continue;}
        local x=(page*16+(a>>4))*16,id=b&63,entries=[];
        if(x>=g.areaWidth*16) break; // Authored entrance ends at column 48.
        if(id==0 || id==2 || id==6 || id==14) {
            local e=makeEnemyAt(x.tofloat(),row+1,id==6?"goomba":"koopa");
            e.vx=-8.0/16*NES_FRAME_RATE;
            if(id==14) e.greenJump <- true;
            if(id==2) e.buzzyBeetle <- true;
            entries.append(e);g.goombas.append(e);
        } else if(id>=0x37 && id<0x3f) {
            local first=g.goombas.len();appendEnemyGroup(g,x/16,id);
            for(local n=first;n<g.goombas.len();n+=1) {
                g.goombas[n].vx=-8.0/16*NES_FRAME_RATE;entries.append(g.goombas[n]);
            }
        } else if(id!=17 && id!=24) throw "Unsupported enemy inside warp entrance: "+id;
        s.enemyCommands.append({x=x,y=row*16+8,id=id,entries=entries,group=id>=0x37});
        i+=2;
    }
    // The host advances the existing global NMI register once per frame.
    // Parent integration supplies that shared register; never seed by movie.
    if("world42Transition" in g && g.world42Transition.target=="warp")
        g.nesRandom <- g.world42Transition.random;
    g.warpEntryRandom <- world41SharedRandom(g);
    initializeLakitu(g,g.warpEntryRandom);g.lakitu.hard=true;
    g.lakitu.enemyPass=warpDestinationEnemyPass;
}

function warpDestinationEnemyPass(g,camera) {
    local s=g.warpEntry,right=camera+255,boundary=floor((right+48)/16)*16;
    for(local slot=0;slot<5;slot+=1) {
        local e=lakituSlotActor(g,slot);
        if(e!=null) {yield e;continue;}
        if(lakituSlotOccupied(g,slot) || (g.vramAreaParserTask&7)==7 || g.player.dead || g.player.transformFrames>0) continue;
        if(s.enemyCursor>=s.enemyCommands.len()) {lakituFrenzySlot(g,slot,camera);continue;}
        local c=s.enemyCommands[s.enemyCursor];
        if(c.x<right) {
            foreach(actor in c.entries) actor.alive=false;
            s.enemyCursor+=1;continue;
        }
        if(c.x>boundary) {lakituFrenzySlot(g,slot,camera);continue;}
        if(c.id==17 && activateLakitu(g,c.x,c.y,slot)==null) continue;
        else if(c.id==24) endLakituFrenzy(g);
        else if(c.group) {
            local member=0;
            foreach(actor in c.entries) {
                local target=-1;
                for(local n=0;n<5;n+=1) if(!lakituSlotOccupied(g,n)) {target=n;break;}
                if(target<0) {actor.alive=false;continue;}
                actor.x=right+member*24;member+=1;actor.groupCommand.started=true;
                if(allocateEnemySlot(g,actor,target)) actor.awake=true;
            }
        } else if(c.entries.len()>0 && allocateEnemySlot(g,c.entries[0],slot)) c.entries[0].awake=true;
        s.enemyCursor+=1;
    }
}

function drawWarpDestinationBackground(g) {
    if(g.world==6) screenRect(0,0,256,240,0,0,0);
    else screenRect(0,0,256,240,146.0/255,144.0/255,1.0);
}

function isWarpEntryBeetle(e) {return "buzzyBeetle" in e && e.buzzyBeetle;}

// Beetle shares the original ordinary-enemy movement/shell path with Koopa.
// Its CHR and fire immunity are selected by the hooks; both use TallBBox.
function drawWarpEntryBeetle(g,e) {
    if(!e.displayGraphicsVisible || (!e.alive && e.erasedDisplayFrames<=0)) return;
    local a=assets["warpEntry"+g.world],state=e.displayState;
    local shell=state=="shell" || state=="shellMoving" || state=="flipped";
    local texture=shell?a.beetleShell:(e.displayFacing<0?a.beetleLeft[e.displayGfxFrame]:a.beetleRight[e.displayGfxFrame]);
    oamBase=world21OamOffset(g,e.slot>=0?e.slot:e.erasedSlot);
    screenOamTexture(texture,floor(e.displayX)-visualCameraX(g),
        floor(e.displayY+e.displayHeight-24.0+1.0),16,24,
        floor(e.displayX)-visualCameraX(g));
}

