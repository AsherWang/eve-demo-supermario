// World 4-2 data/interface foundation. No strict acceptance is claimed here.
dofile("scripts/generated/world42_data.nut");
dofile("scripts/generated/world42_intro_map.nut");
dofile("scripts/generated/world42_underground_map.nut");
dofile("scripts/generated/world42_bonus_map.nut");
dofile("scripts/generated/world42_vine_warp_map.nut");
dofile("scripts/generated/world42_exit_map.nut");
dofile("scripts/generated/world12_strict_underground_map.nut");
dofile("scripts/generated/world12_strict_bonus_map.nut");

function isWorld12Strict(g) {return (g.world==1 && g.level==2 && "world12Strict" in g && g.world12Strict) || ("world12WarpPending" in g && g.world12WarpPending);}
function isWorld42(g) {return (g.world==4 && g.level==2) || ("world42WarpPending" in g && g.world42WarpPending) || isWorld12Strict(g);}
function world42SourceWorld(g) {return ("world42SourceWorld" in g && g.world42SourceWorld!=null)?g.world42SourceWorld:(isWorld12Strict(g)?1:4);}

function world42AreaDescriptor(stage,sourceWorld=4) {
    if(sourceWorld==1) {
        local descriptors12={
            intro={pointer=0x29,firstPage=0,width=24,
                area=ROM_WORLD_4_2_INTRO_AREA,enemies=ROM_WORLD_4_2_INTRO_ENEMIES},
            underground={pointer=0xc0,firstPage=0,width=208,
                area=ROM_WORLD_1_2_AREA,enemies=ROM_WORLD_1_2_ENEMIES},
            bonus={pointer=0xc2,firstPage=2,width=32,
                area=ROM_WORLD_1_2_BONUS,enemies=ROM_WORLD_4_2_BONUS_ENEMIES},
            exit={pointer=0x25,firstPage=11,width=48,
                area=ROM_WORLD_4_2_EXIT_AREA,enemies=ROM_WORLD_4_2_EXIT_ENEMIES}
        };
        if(!(stage in descriptors12)) throw "Unknown World 1-2 area";
        return descriptors12[stage];
    }
    local descriptors={
        intro={pointer=0x29,firstPage=0,width=24,
            area=ROM_WORLD_4_2_INTRO_AREA,enemies=ROM_WORLD_4_2_INTRO_ENEMIES},
        underground={pointer=0x41,firstPage=0,width=240,
            area=ROM_WORLD_4_2_UNDERGROUND_AREA,enemies=ROM_WORLD_4_2_UNDERGROUND_ENEMIES},
        bonus={pointer=0x42,firstPage=8,width=32,
            area=ROM_WORLD_4_2_BONUS_AREA,enemies=ROM_WORLD_4_2_BONUS_ENEMIES},
        vineWarp={pointer=0x2f,firstPage=0,width=80,
            area=ROM_WORLD_4_2_VINE_WARP_AREA,enemies=ROM_WORLD_4_2_VINE_WARP_ENEMIES},
        exit={pointer=0x25,firstPage=11,width=48,
            area=ROM_WORLD_4_2_EXIT_AREA,enemies=ROM_WORLD_4_2_EXIT_ENEMIES}
    };
    if(!(stage in descriptors)) throw "Unknown World 4-2 area";
    return descriptors[stage];
}

function world42EnemyStream(stage,sourceWorld=4) {
    local descriptor=world42AreaDescriptor(stage,sourceWorld),data=descriptor.enemies;
    local records=[],page=0,selected=false,cursor=0;
    while(cursor<data.len() && data[cursor]!=0xff) {
        local a=data[cursor],b=data[cursor+1],row=a&15;
        if((b&128)!=0 && !selected) {page+=1;selected=true;}
        if(row==15 && !selected) {page=b&63;selected=true;cursor+=2;continue;}
        local record={column=page*16+(a>>4),row=row,offset=cursor};
        if(row==14) {
            record.kind <- "areaLink";record.pointer <- b&127;
            record.world <- (data[cursor+2]>>5)+1;
            record.entryPage <- data[cursor+2]&31;cursor+=3;
        } else {
            record.kind <- "enemy";record.id <- b&63;
            record.hardOnly <- (b&64)!=0;cursor+=2;
        }
        records.append(record);selected=false;
    }
    return records;
}

function world42BranchMatrix() {
    return [
        {name="main",from="intro",via="underground",to="exit",destinationWorld=4,destinationStage=3},
        {name="coin-room",from="underground",column=84,row=10,to="bonus",entryPage=8,
            returnArea="underground",returnPage=8},
        {name="vine",from="underground",column=64,row=5,to="vineWarp",entryPage=0},
        {name="warp-5",from="underground",column=214,row=10,destinationWorld=5,destinationStage=1},
        {name="warp-8",from="vineWarp",column=50,row=10,destinationWorld=8,destinationStage=1},
        {name="warp-7",from="vineWarp",column=54,row=10,destinationWorld=7,destinationStage=1},
        {name="warp-6",from="vineWarp",column=58,row=10,destinationWorld=6,destinationStage=1}
    ];
}

// Integration must supply actual destination loaders; a selected warp is not
// an accepted completed route and must never silently load a different world.
function world42DestinationAvailable(world,stage) {
    foreach(definition in LEVEL_DATA)
        if(definition.world==world && definition.stage==stage) return true;
    return false;
}

function world42Map(stage,sourceWorld=4) {
    if(sourceWorld==1) {
        switch(stage) {
        case "intro":return [ROM_WORLD_4_2_INTRO_METATILES,ROM_WORLD_4_2_INTRO_BLOCKS];
        case "underground":return [ROM_WORLD_1_2_STRICT_UNDERGROUND_METATILES,ROM_WORLD_1_2_STRICT_UNDERGROUND_BLOCKS];
        case "bonus":return [ROM_WORLD_1_2_STRICT_BONUS_METATILES,ROM_WORLD_1_2_STRICT_BONUS_BLOCKS];
        case "exit":return [ROM_WORLD_4_2_EXIT_METATILES,ROM_WORLD_4_2_EXIT_BLOCKS];
        }
        throw "Unknown World 1-2 map";
    }
    switch(stage) {
    case "intro":return [ROM_WORLD_4_2_INTRO_METATILES,ROM_WORLD_4_2_INTRO_BLOCKS];
    case "underground":return [ROM_WORLD_4_2_UNDERGROUND_METATILES,ROM_WORLD_4_2_UNDERGROUND_BLOCKS];
    case "bonus":return [ROM_WORLD_4_2_BONUS_METATILES,ROM_WORLD_4_2_BONUS_BLOCKS];
    case "vineWarp":return [ROM_WORLD_4_2_VINE_WARP_METATILES,ROM_WORLD_4_2_VINE_WARP_BLOCKS];
    case "exit":return [ROM_WORLD_4_2_EXIT_METATILES,ROM_WORLD_4_2_EXIT_BLOCKS];
    }
    throw "Unknown World 4-2 map";
}

function loadWorld42Assets() {
    loadWorld21Assets();
    if("world42" in assets) return;
    dofile("scripts/generated/world42_oam_cells.nut");
    foreach(entry in WORLD42_OAM_CELLS) OAM_TEXTURE_CELLS.append(entry);
    dofile("scripts/generated/world12_oam_cells.nut");
    foreach(entry in WORLD12_OAM_CELLS) OAM_TEXTURE_CELLS.append(entry);
    local ground={};
    foreach(stage in ["intro","vineWarp","exit"]) foreach(column in world42Map(stage)[0]) foreach(meta in column)
        if(meta!=0 && !(meta in ground)) ground[meta] <- loadTexture("assets/world13/metatile-"+meta+".png");
    local underground={};
    foreach(sw in [4,1]) foreach(stage in ["underground","bonus"]) foreach(column in world42Map(stage,sw)[0]) foreach(meta in column)
        if(!(meta in underground)) underground[meta] <- loadTexture("assets/world12/metatile-"+meta+".png");
    underground[0xc4] <- loadTexture("assets/world42/used-underground-bg.png");
    local mushroom={};
    foreach(column in world42Map("vineWarp")[0]) foreach(meta in column)
        if(meta<64 && !(meta in mushroom)) mushroom[meta] <- loadTexture("assets/world42/mushroom-metatile-"+meta+".png");
    local actors={};
    foreach(kind in ["beetle","koopa"]) {
        local frames=[];
        for(local frame=0;frame<2;frame+=1) frames.append({
            right=loadTexture("assets/world42/"+kind+"-"+frame+"-right.png"),
            left=loadTexture("assets/world42/"+kind+"-"+frame+"-left.png"),
            shell=loadTexture("assets/world42/"+kind+"-shell-"+frame+".png")});
        actors[kind] <- frames;
    }
    assets.world42 <- {ground=ground,underground=underground,mushroom=mushroom,actors=actors,blocks={},
        vineTop=loadTexture("assets/world42/vine-top-underground.png"),
        vineBody=loadTexture("assets/world42/vine-body-underground.png"),
        vineBodyFlipped=loadTexture("assets/world42/vine-body-flipped-underground.png"),
        goombas=[loadTexture("assets/world42/goomba-0.png"),loadTexture("assets/world42/goomba-1.png")],
        goombaDefeated=loadTexture("assets/world42/goomba-defeated.png"),
        plants=[loadTexture("assets/world42/piranha-0.png"),loadTexture("assets/world42/piranha-1.png")],
        redShell=[loadTexture("assets/world12/red-shell-0.png"),loadTexture("assets/world12/red-shell-1.png")],
        platform=loadTexture("assets/world42/platform.png")};
    assets.world42.spriteZeroMasks <- [];
    for(local phase=0;phase<6;phase+=1) assets.world42.spriteZeroMasks.append(loadTexture("assets/world42/hud-sprite0-underground-"+phase+".png"));
    foreach(area in ["ground","underground"]) foreach(kind in ["brick","used"])
        assets.world42.blocks[area+kind] <- loadTexture("assets/world42/block-"+area+"-"+kind+".png");
}

function buildWorld42Area(g,stage) {
    local sw=world42SourceWorld(g);
    local descriptor=world42AreaDescriptor(stage,sw),maps=world42Map(stage,sw);
    descriptor.metatiles <- maps[0];descriptor.blocks <- maps[1];
    descriptor.groundObjectRuntime <- stage!="intro";
    descriptor.checkpoint <- {cameraThreshold=1536,page=6};
    descriptor.undergroundEntrancePage <- descriptor.firstPage;
    g.world=sw;g.level=2;g.stage=stage;
    g.area=(stage=="underground" || stage=="bonus")?"underground":"main";
    g.areaWidth=descriptor.firstPage*16+descriptor.width;
    world12ResetObjects(g);g.romBackgroundCollision=true;
    // InitializeArea clears both block slots, including retained Y fractions.
    g.bump.slotYDummies <- [0,0];
    local state={descriptor=descriptor,baseTiles=[],springs=[],vines=[],
        slotXFractions=[0.0,0.0,0.0,0.0,0.0],enemyCommands=[],enemyCursor=0,warpActive=false,warpDisplay=false,scrollLocked=false,scrollLockedForFrame=false,warpController=null};
    if("world42" in g) g.world42=state;else g.world42 <- state;
    local mapping={};
    foreach(pair in [[0x24,TILE_EMPTY],[0x25,TILE_EMPTY],
        [0x51,TILE_BRICK],[0x52,TILE_BRICK],[0x54,TILE_GROUND],
        [0x55,TILE_BRICK_POWERUP],[0x56,TILE_BRICK_VINE],[0x57,TILE_BRICK_STAR],
        [0x58,TILE_BRICK_COIN],[0x59,TILE_BRICK_ONEUP],[0x5a,TILE_BRICK_POWERUP],
        [0x5b,TILE_BRICK_VINE],[0x5c,TILE_BRICK_STAR],[0x5d,TILE_BRICK_COIN],
        [0x5e,TILE_BRICK_ONEUP],[0x5f,TILE_HIDDEN_COIN],[0x60,TILE_HIDDEN_ONEUP],
        [0xc0,TILE_QUESTION],[0xc1,TILE_POWERUP_BLOCK],[0xc4,TILE_USED],
        [0x10,TILE_PIPE_TOP_LEFT],[0x11,TILE_PIPE_TOP_RIGHT],
        [0x12,TILE_PIPE_TOP_LEFT],[0x13,TILE_PIPE_TOP_RIGHT],
        [0x14,TILE_PIPE_SHAFT_LEFT],[0x15,TILE_PIPE_SHAFT_RIGHT],
        [0x1c,TILE_SIDE_PIPE_TOP_END],[0x1d,TILE_SIDE_PIPE_TOP_SHAFT],
        [0x1e,TILE_SIDE_PIPE_TOP_JOINT],[0x1f,TILE_SIDE_PIPE_BOTTOM_END],
        [0x20,TILE_SIDE_PIPE_BOTTOM_SHAFT],[0x21,TILE_SIDE_PIPE_BOTTOM_JOINT]]) mapping[pair[0]]<-pair[1];
    g.world12Metatiles=array(TILE_STRIDE*LEVEL_HEIGHT,0);
    for(local localX=0;localX<maps[0].len();localX+=1) for(local r=0;r<13;r+=1) {
        local x=localX+descriptor.firstPage*16,meta=maps[0][localX][r];
        local tile=meta in mapping?mapping[meta]:(maps[1][localX][r]!=0?TILE_SOLID:TILE_EMPTY);
        if(meta==0xc2 || meta==0xc3) {
            tile=TILE_EMPTY;g.levelCoins.append({x=x*16.0,y=(r+2)*16.0,width=16.0,height=16.0,active=true});
        }
        setTile(g,x,r+2,tile);g.world12Metatiles[tileIndex(x,r+2)]=meta;
        if(meta==0x10 || meta==0x12) {
            if(meta==0x10) g.enterablePipes.append({x=x,row=r+2});
            if(stage!="intro") g.plants.append({x=x*16.0+8,y=(r+2)*16.0,baseY=(r+2)*16.0,
                direction=1,moving=false,timer=0,active=false,awake=false,
                retired=false,slot=-1,enemyCollisionMask=0});
        }
        if(meta==0x1c) {g.sidePipeX=x;g.world12SidePipeBottomRow <- r+3;}
    }
    state.baseTiles=clone g.tiles;g.world12BaseTiles=clone g.tiles;
    foreach(record in world42EnemyStream(stage,sw)) {
        if(record.kind!="enemy" || (record.hardOnly && !isPrimaryHardMode(g))) continue;
        local first=g.goombas.len(),firstPlatform=g.platforms.len();
        local id=record.id,x=record.column*16.0;
        if(id>=0x37 && id<0x3f) appendEnemyGroup(g,record.column,id);
        else if(id==0 || id==2 || id==3 || id==6) {
            local e=makeEnemyAt(x,record.row+1,id==6?"goomba":"koopa");
            e.romEnemyId <- id;e.beetle <- id==2;if(id==3) e.red <- true;
            applySecondQuestEnemy(g,e);
            g.goombas.append(e);
        } else if(id==0x26 || id==0x27) {
            local y=record.row*16.0;
            g.platforms.append({x=x+12,y=y,initialY=y,previousY=y,id=id,
                direction=id==0x26?-1:1,speed=id==0x26?-240.0/256:240.0/256,
                width=movingPlatformWidth(g,48.0),awake=false,retired=false,slot=-1});
        }
        local command={x=x,walkers=[],platform=null,id=id};
        for(local i=first;i<g.goombas.len();i+=1) command.walkers.append(g.goombas[i]);
        if(g.platforms.len()>firstPlatform) command.platform=g.platforms.top();
        state.enemyCommands.append(command);
    }
    if(stage=="exit") {g.flagX=198*16.0;g.castleX=202*16.0;}
    g.cameraX=descriptor.firstPage*256.0;g.displayCameraX=g.cameraX;
    world42PrimeLoadedActors(g);
}

function world42PrimeLoadedActors(g) {
    foreach(e in g.goombas) if(e.x<g.cameraX+255) e.alive=false;
    foreach(plant in g.plants) {
        if(plant.x<g.cameraX) plant.retired=true;
        else if(plant.x<=g.cameraX+255 && allocateEnemySlot(g,plant)) {
            plant.awake=true;plant.active=true;
        }
    }
}

function startWorld42(g) {
    loadWorld42Assets();
    g.world42SourceWorld <- 4;
    buildWorld42Area(g,"intro");
    resetPlayerForArea(g,40,176);g.player.grounded=true;g.player.movingDir=0;
    g.player.parityOriginFriction=false;g.state="world12Intro";
    g.checkpointPage=0;g.time=401;g.displayTime=401;g.gameTimerControl=0;
    g.hurryActive=false;g.nesFrameCounter=24;
    initializeWorld42Transition(g,"underground","intro");
    g.soundEvents.append("resume_music");
}

function startWorld12Strict(g) {
    loadWorld42Assets();
    g.world12Strict <- true;
    g.world42SourceWorld <- 1;
    buildWorld42Area(g,"intro");
    resetPlayerForArea(g,40,176);g.player.grounded=true;g.player.movingDir=0;
    g.player.parityOriginFriction=false;g.state="world12Intro";
    g.checkpointPage=0;g.time=401;g.displayTime=401;g.gameTimerControl=0;
    g.hurryActive=false;g.nesFrameCounter=24;
    initializeWorld42Transition(g,"underground","intro");
    g.soundEvents.append("resume_music");
}

function initializeWorld12StrictParity(g) {
    startWorld12Strict(g);g.intervalTimerControl=3;
    updateWorld42Transition(g);
    g.world42Transition.random=[145,90,120,204,61,165,222];
}

function world42TileTexture(g,tx,ty,tile) {
    local d=g.world42.descriptor,x=tx-d.firstPage*16;
    if(ty<2 || ty>=15 || x<0 || x>=d.metatiles.len()) return null;
    local meta=d.metatiles[x][ty-2];
    if(tile==TILE_USED && g.area=="underground") return assets.world42.underground[0xc4];
    if(meta==0 || meta==0x24 || meta==0x25 || meta==0x5f || meta==0x60)
        return tile==TILE_USED?assets.tiles.used:null;
    if(tile!=g.world42.baseTiles[tileIndex(tx,ty)]) return tileTexture(g,tile);
    if(meta==0xc2 || meta==0xc3) return null;
    if(meta==0xc0 || meta==0xc1) return g.area=="underground"?assets.world12.questions[g.displayColorPhase]:assets.tiles.questions[g.displayColorPhase];
    if(g.stage=="vineWarp" && meta<64 && meta in assets.world42.mushroom) return assets.world42.mushroom[meta];
    local textures=g.area=="underground"?assets.world42.underground:assets.world42.ground;
    return meta in textures?textures[meta]:null;
}

function world42EnemyTexture(g,e,state) {
    if(e.kind!="koopa" || g.area!="underground") return null;
    if("red" in e && e.red) {
        if(state=="shell" || state=="shellMoving")
            return assets.world42.redShell[state=="shellMoving"?0:e.displayShellFrame];
        return e.displayFacing<0?assets.world13.redKoopaLeft[e.displayGfxFrame]:assets.world13.redKoopaRight[e.displayGfxFrame];
    }
    local kind="beetle" in e && e.beetle?"beetle":"koopa";
    local frames=assets.world42.actors[kind];
    if(state=="shell" || state=="shellMoving")
        return frames[state=="shellMoving"?0:e.displayShellFrame].shell;
    return e.displayFacing<0?frames[e.displayGfxFrame].left:frames[e.displayGfxFrame].right;
}

function drawWorld42Actors(g) {
    foreach(platform in g.platforms) if(platform.awake && !platform.retired) {
        if("previousVisible" in platform && !platform.previousVisible) continue;
        oamBase=world21OamOffset(g,platform.slot);
        local pTex=platform.width<=32.0?narrowPlatformTexture():assets.world42.platform;
        screenOamTexture(pTex,floor(platform.x)-visualCameraX(g),floor(platform.previousY)+1,platform.width,8);
    }
    if(!g.world42.warpDisplay) return;
    local sw=world42SourceWorld(g);
    drawHudGlyphs([0x20,0x0e,0x15,0x0c,0x18,0x16,0x0e,0x24,0x1d,0x18,0x24,
        0x20,0x0a,0x1b,0x19,0x24,0x23,0x18,0x17,0x0e,0x2b],sw==1?(2848-visualCameraX(g)):32,96);
    local entries=sw==1?[[178,4],[182,3],[186,2]]:(g.stage=="underground"?[[214,5]]:[[50,8],[54,7],[58,6]]);
    foreach(entry in entries) worldTexture(g,assets.hudFont[entry[1]],entry[0]*16+8,136,8,8);
}

function world42BlockSpriteTexture(g,tile) {
    local area=g.area=="underground"?"underground":"ground";
    return assets.world42.blocks[area+(tile==TILE_USED?"used":"brick")];
}

function world42SlotOccupied(g,slot) {
    if(g.world42.warpController!=null && g.world42.warpController.slot==slot) return true;
    foreach(e in g.goombas) if(e.alive && e.awake && e.slot==slot) return true;
    foreach(p in g.plants) if(p.active && p.slot==slot) return true;
    foreach(p in g.platforms) if(p.awake && !p.retired && p.slot==slot) return true;
    return false;
}

function world42EnemyPass(g,camera) {
    local s=g.world42,right=floor(camera).tointeger()+255,boundary=(right+48)&~15;
    local retiredSlots=array(5,false);
    foreach(p in g.platforms) if(p.awake && !p.retired && p.x<camera-72) {
        if(!("slotYRegisters" in s)) s.slotYRegisters <- array(5,null);
        s.slotYRegisters[p.slot]={speed=p.direction<0?-1:0,force=p.direction<0?16:240,
            dummy=(p.verticalDummy+(p.direction<0?16:240))&255};
        retiredSlots[p.slot]=true;p.retired=true;p.slot=-1;
    }
    for(local slot=0;slot<5;slot+=1) {
        if(retiredSlots[slot]) continue;
        if(s.warpController!=null && s.warpController.slot==slot) {
            local y=g.player.y-(g.player.big && !g.player.crouching?0:16);
            if(s.scrollLocked && ((y.tointeger()&255)&((floor(y/256.0).tointeger()+1)&255))==0) {
                s.scrollLocked=false;s.warpController=null;
            }
            continue;
        }
        local active=null;
        foreach(e in g.goombas) if(e.alive && e.awake && e.slot==slot) {active=e;break;}
        if(active!=null) {yield active;continue;}
        if(world42SlotOccupied(g,slot) || (g.vramAreaParserTask&7)==7 || g.player.dead) continue;
        if(s.enemyCursor>=s.enemyCommands.len()) continue;
        local c=s.enemyCommands[s.enemyCursor];
        if(c.x>boundary) continue;
        s.enemyCursor+=1;
        if(c.x<right) {
            foreach(e in c.walkers) e.alive=false;
            if(c.platform!=null) c.platform.retired=true;
            continue;
        }
        if(c.id==0x34) {s.warpController={slot=slot};continue;}
        if(c.platform!=null) {c.platform.awake=true;c.platform.slot=slot;c.platform.justSpawned <- true;
            c.platform.verticalDummy <- ("slotYRegisters" in s && s.slotYRegisters[slot]!=null)?s.slotYRegisters[slot].dummy:0;
            continue;}
        foreach(e in c.walkers) {
            if(e.groupIndex>=0) e.x=right+e.groupIndex*24.0;
            if(!allocateEnemySlot(g,e)) {e.alive=false;continue;}
            e.awake=true;
        }
    }
}

// RunLargePlatform: inclusive 48x13 box before movement, then carry only
// when the player's bottom is within six pixels of its top.
function world42UpdatePlatforms(g) {
 local p=g.player;
 foreach(q in g.platforms) {
  if(!q.awake || q.retired) continue;
  q.previousY=q.y;
  q.previousVisible <- "drawVisible" in q?q.drawVisible:q.y<240;
  q.drawVisible <- q.y<240;
  if("justSpawned" in q && q.justSpawned) {q.justSpawned=false;continue;}
  local small=!p.big || p.crouching;
  local x="world42CollisionX" in p?p.world42CollisionX:p.x;
  local y="world42CollisionY" in p?p.world42CollisionY:p.y;
  local canonical=y-(small?16:0),left=floor(x)+(small?3:2),right=floor(x)+(small?13:14);
  local top=floor(y)+(small?4:8),bottom=floor(y)+p.height,py=floor(q.y),px=floor(q.x);
  local riding=false;
  if(g.state=="playing" && !p.dead && canonical>-32 && canonical<208 && right>=px && left<=px+48 && bottom>=py && top<=py+13) {
   if(py+13-top<4 && p.nesYSpeed<0) {p.nesYSpeed=1;p.vy=60;}
   if(bottom-py<6 && p.nesYSpeed>=0) riding=true;
   else if(right-px<8) impedePlayerMove(g,p,1);
   else if(px+48-left-1>=0 && px+48-left-1<9) impedePlayerMove(g,p,2);
  }
  if(p.dead) continue;
  if(!("verticalDummy" in q)) q.verticalDummy <- 0;
  local force=q.verticalDummy+(q.direction<0?16:240);
  q.verticalDummy=force&255;
  q.y=((py.tointeger()+(q.direction<0?-1:0)+(force>>8))&255).tofloat();
  if(riding) {p.y=q.y-p.height;p.grounded=true;p.entranceFalling=false;p.nesYSpeed=0;p.nesYMoveForce=0;p.vy=0;}
 }
}

function drawWorld42MovingBlock(g) {
    if(!g.bump.active || g.bump.frame<=1 || g.bump.tile==TILE_BRICK_VINE) return;
    local tile=getTile(g,g.bump.tx,g.bump.ty);
    worldTexture(g,world42BlockSpriteTexture(g,tile),g.bump.tx*16.0,
        g.bump.ty*16.0+world21BlockBumpOffset(g),16,16);
}

// PlayerCtrlRoutine clears both directional groups for down+horizontal
// while grounded, before movement and HandlePipeEntry consume them.
function world42FilterController(g) {
    g.world42.scrollLockedForFrame=g.world42.scrollLocked;
    if(g.player.grounded && g.input.down && (g.input.left || g.input.right)) {
        g.input.left=false;g.input.right=false;g.input.down=false;g.input.up=false;
    }
}
