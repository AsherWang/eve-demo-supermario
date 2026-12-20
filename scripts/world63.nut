dofile("scripts/generated/world63_data.nut");
dofile("scripts/generated/world63_map.nut");
dofile("scripts/generated/world63_oam.nut");

// World 6-3: monochrome treetop course (area $2d) with SecondaryHardMode platforms,
// balance/falling platforms, springs, and Bullet Bill frenzy.
function isWorld63(g) {return g.world==6 && g.level==3;}

function loadWorld63Assets() {
    loadWorld13Assets();
    loadWorld43Assets();
    if("world63" in assets) return;
    foreach(entry in WORLD63_OAM_CELLS) {
        local found=false;
        foreach(existing in OAM_TEXTURE_CELLS) if(existing[0]==entry[0]) {found=true;break;}
        if(!found) OAM_TEXTURE_CELLS.append(entry);
    }
    local metatiles={},questions=[],coins=[],hudCoins=[],spriteZeroMasks=[];
    foreach(col in ROM_WORLD_6_3_METATILES) foreach(meta in col)
        if(meta!=0 && !(meta in metatiles))
            metatiles[meta] <- loadTexture("assets/world63/metatile-"+meta+".png");
    foreach(extra in [0x40, 0x44, 0xc4])
        if(!(extra in metatiles))
            metatiles[extra] <- loadTexture("assets/world63/metatile-"+extra+".png");
    for(local i=0;i<6;i+=1) {
        questions.append(loadTexture("assets/world63/question-"+i+".png"));
        coins.append(loadTexture("assets/world63/coin-"+i+".png"));
        hudCoins.append(loadTexture("assets/world63/hud-coin-"+i+".png"));
        spriteZeroMasks.append(loadTexture("assets/world63/hud-sprite0-"+i+".png"));
    }
    assets.world63 <- {
        metatiles=metatiles,
        questions=questions,
        coins=coins,
        hudCoins=hudCoins,
        spriteZeroMasks=spriteZeroMasks,
        platform=loadTexture("assets/world63/platform.png"),
        bulletBill=loadTexture("assets/world63/bullet-bill.png"),
        ropes=[metatiles[0x44], loadTexture("assets/world63/rope-top.png"),
               loadTexture("assets/world63/rope-bottom.png"), metatiles[0x40]]
    };
}

function applyWorld63Map(g) {
    g.world13Metatiles=array(TILE_STRIDE*LEVEL_HEIGHT,0);
    g.world13Blocks=array(TILE_STRIDE*LEVEL_HEIGHT,0);
    g.levelCoins=[];
    local mapWidth=ROM_WORLD_6_3_METATILES.len();
    for(local x=0;x<mapWidth;x+=1) for(local row=0;row<13;row+=1) {
        local y=row+2, index=tileIndex(x,y);
        local meta=ROM_WORLD_6_3_METATILES[x][row];
        local block=ROM_WORLD_6_3_BLOCKS[x][row];
        g.world13Metatiles[index]=meta;
        g.world13Blocks[index]=block;
        setTile(g,x,y,world13TileFor(meta,block));
        if(meta==0xc2 || meta==0xc3)
            g.levelCoins.append({x=x*16.0,y=y*16.0,width=16.0,height=16.0,active=true});
    }
    g.world13BaseTiles=clone g.tiles;
    g.flagX=167.0*TILE_SIZE;g.flagY=48.0;g.preparedFlagY=48.0;
    g.displayFlagY=48.0;g.castleX=170.0*TILE_SIZE;
}

function decodeWorld63Enemies(g) {
    local data=ROM_WORLD_6_3_ENEMIES,page=0,cursor=0;
    g.world13BulletSources=[];
    g.world13Bullets=[];
    while(cursor+1<data.len() && data[cursor]!=255) {
        local a=data[cursor],b=data[cursor+1],row=a&15;
        if((b&128)!=0) page+=1;
        if(row==14) {cursor+=3;continue;}
        if(row==15) {page=b&63;cursor+=2;continue;}
        local id=b&63;
        local x=(page*16+(a>>4))*16.0;
        if(id==0x24 || id==0x29) {
            local py=row*16-(id==0x24?2:0);
            g.platforms.append({x=x,y=py.tofloat(),initialY=py.tofloat(),
                previousX=x,previousY=py.tofloat(),id=id,motion=id==0x24?"balance":"drop",
                width=32.0,awake=false,retired=false,slot=-1,lastSlot=-1,
                verticalY=py,verticalSpeed=0,verticalForce=0,verticalDummy=0,
                partner=null,falling=false,rider=false});
        } else if(id==0x25) {
            local platformY=row*16;
            g.platforms.append({x=x,y=platformY.tofloat(),initialY=platformY.tofloat(),
                previousX=x,previousY=platformY.tofloat(),id=id,motion="vertical",
                width=32.0,awake=false,retired=false,slot=-1,lastSlot=-1,
                verticalY=platformY,
                verticalSpeed=0,verticalForce=0,verticalDummy=0});
        } else if(id==0x28) {
            g.platforms.append({x=x,y=row*16.0,initialY=row*16.0,
                previousX=x,previousY=row*16.0,id=id,motion="horizontal",
                width=32.0,awake=false,retired=false,slot=-1,lastSlot=-1,
                fraction=0.0,verticalDummy=0,
                secondaryCounter=0,primaryCounter=0});
        }
        cursor+=2;
    }
}

function startWorld63(g) {
    loadWorld63Assets();
    g.world=6;
    local big=g.player.big,fire=g.player.fire;
    if(!("world13Metatiles" in g)) g.world13Metatiles <- [];
    if(!("world13Blocks" in g)) g.world13Blocks <- [];
    if(!("world13BaseTiles" in g)) g.world13BaseTiles <- [];
    if(!("world13BulletSources" in g)) g.world13BulletSources <- [];
    if(!("world13Bullets" in g)) g.world13Bullets <- [];
    g.level=3;g.stage="world63";g.area="main";g.areaWidth=ROM_WORLD_6_3_METATILES.len();
    g.romBackgroundCollision=true;
    g.cameraX=0.0;g.displayCameraX=0.0;
    world13ResetObjects(g);
    applyWorld63Map(g);
    decodeWorld63Enemies(g);
    world33LinkPlatforms(g);
    g.world43RopeRows <- {};
    g.world43RopeQueued <- [];
    foreach(p in g.platforms) if(p.motion=="balance") {
        local col=floor((p.x+16)/16).tointeger(),rows=array(30,false);
        for(local row=2;row<15;row+=1) if(col>=0 && col<ROM_WORLD_6_3_METATILES.len() && ROM_WORLD_6_3_METATILES[col][row-2]==0x40) {
            rows[row*2]=true;rows[row*2+1]=true;
        }
        g.world43RopeRows[col] <- rows;
    }
    resetPlayerForArea(g,40,176);
    g.player.big=big;g.player.fire=fire;
    g.player.height=big?32.0:16.0;
    g.player.grounded=true;g.player.entranceFalling=false;
    g.player.vy=0.0;g.player.nesYSpeed=0;g.player.nesYMoveForce=0;
    g.player.fallForce=0x28;
    g.time=300;g.displayTime=300;g.gameTimerControl=23;
    g.hurryActive=false;g.nesFrameCounter=0x1a;
    g.intervalTimerControl=1;g.colorRotateOffset=1;
    g.displayColorPhase=0;g.pendingColorPhase=0;g.colorPhasePending=false;
    g.vramAreaParserTask=0;g.vramBufferAddrCtrl=0;
    g.world33SlotFractions <- array(5,0);
    g.world43SlotYDummy <- array(5,0);
    g.world33OamPhase <- 1;
    g.world63 <- {random=[145,90,120,204,61,165,222],timer=0,filter=0,frenzy=false,cursor=0,commands=[]};
    local data=ROM_WORLD_6_3_ENEMIES,page=0,platform=0;
    for(local i=0;i<data.len()-1;i+=2) {
        local a=data[i],b=data[i+1],row=a&15;
        if((b&128)!=0) page+=1;
        if(row==14) {i+=1;continue;}
        if(row==15) {page=b&63;continue;}
        local id=b&63;
        local x=(page*16+(a>>4))*16;
        local actor=null;
        if(id>=0x24 && id<=0x29) actor=g.platforms[platform++];
        g.world63.commands.append({x=x,id=id,actor=actor});
    }
    g.player.movingDir=0;g.player.parityOriginFriction=true;
    g.state="playing";g.stateTimer=0.0;g.checkpointPage=0;
    g.soundEvents.append("resume_music");
}

function world63LevelDescriptor() {
    return {world=6,level=3,stage="world63",areaPointer=0x2d,
        entry={x=40,y=176},goal={flagColumn=167,castleColumn=170,starFlagColumn=174},
        checkpoint={page=6,cameraThreshold=1536},time=300,branches=[]};
}

function drawWorld63Background(g) {
    screenRect(0.0,0.0,LOGICAL_WIDTH,LOGICAL_HEIGHT,0.0,0.0,0.0);
}

function world63TileTexture(g,tx,ty,tile) {
    if(ty<2 || ty>=15 || tx<0 || tx>=g.areaWidth) return null;
    local meta=ROM_WORLD_6_3_METATILES[tx][ty-2];
    if((meta==0x40 || meta==0x44) && tx in g.world43RopeRows) {
        local rows=g.world43RopeRows[tx];
        return assets.world63.ropes[(rows[ty*2]?1:0)|(rows[ty*2+1]?2:0)];
    }
    if(meta==0 || meta==0x24 || meta==0x25 || meta==0xc2 || meta==0xc3) return null;
    if(tile!=g.world13BaseTiles[tileIndex(tx,ty)]) {
        if(tile==TILE_USED) return assets.world63.metatiles[0xc4];
        return tileTexture(g,tile);
    }
    if(meta==0xc0 || meta==0xc1) return assets.world63.questions[g.displayColorPhase%6];
    return meta in assets.world63.metatiles?assets.world63.metatiles[meta]:null;
}

function drawWorld63MovingBlock(g) {
    if(!g.bump.active || g.bump.frame<=1 || g.bump.frame>=16) return;
    local offsets=[-1,-3,-5,-6,-6,-7,-7,-7,-6,-5,-4,-3,-1,1,0];
    local index=g.bump.frame-2;if(index>=offsets.len()) index=offsets.len()-1;
    local texture=world63TileTexture(g,g.bump.tx,g.bump.ty,getTile(g,g.bump.tx,g.bump.ty));
    if(texture!=null) worldTexture(g,texture,g.bump.tx*16.0,g.bump.ty*16.0+offsets[index],16,16);
}

function drawWorld63Actors(g,behind) {
    if(behind) return;
    foreach(p in g.platforms) if(p.awake && !p.retired && p.slot>=0) {
        oamBase=world33OamOffset(g,p.slot);
        screenOamTexture(assets.world63.platform,p.previousX-visualCameraX(g),p.previousY+1,32,8,p.previousX-visualCameraX(g));
    }
    foreach(b in g.world13Bullets) if(b.active) {
        oamBase=world33OamOffset(g,b.slot);
        screenOamTexture(assets.world63.bulletBill,floor(b.displayX)-visualCameraX(g),b.displayY+1,16,24,floor(b.displayX)-visualCameraX(g));
    }
}

function world63EnemyPass(g,camera) {
    local s=g.world63,p=g.player;
    g.world33OamPhase=(g.world33OamPhase+1)%3;
    if(!p.dead && p.transformFrames==0 && s.timer>0) s.timer-=1;
    for(local slot=0;slot<5;slot+=1) {
        local actor=null;
        foreach(b in g.world13Bullets) if(b.active && b.slot==slot) {actor=b;break;}
        if(actor!=null) {world53StepBullet(g,actor,camera);continue;}
        foreach(q in g.platforms) if(q.awake && !q.retired && q.slot==slot) {actor=q;break;}
        if(actor!=null) {world53StepPlatform(g,actor);continue;}
        if(p.dead || p.transformFrames>0 || (g.vramAreaParserTask&7)==7) continue;
        if(s.cursor>=s.commands.len()) continue;
        local c=s.commands[s.cursor];
        if(c.x<camera+255) {if(c.actor!=null) c.actor.retired=true;s.cursor+=1;continue;}
        if(c.x>floor((camera+303)/16)*16) continue;
        s.cursor+=1;
        actor=c.actor;
        if(actor!=null) {
            actor.slot=slot;actor.awake=true;
            actor.verticalDummy=g.world43SlotYDummy[slot];
            if(actor.motion=="horizontal") actor.fraction=g.world33SlotFractions[slot].tofloat();
            else if(actor.motion=="vertical") g.world33SlotFractions[slot]=actor.initialY.tointeger()&255;
        }
    }
    return [];
}

function updateWorld63Actors(g) {
    if(g.player.transformFrames>0) return;
}
