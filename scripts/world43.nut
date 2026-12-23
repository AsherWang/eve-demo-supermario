// World 4-3: ROM mushroom course; World 3-3 supplies shared platform mechanics.
dofile("scripts/generated/world43_data.nut");
dofile("scripts/generated/world43_map.nut");
dofile("scripts/generated/world43_oam.nut");
function isWorld43(g) {return g.world==4 && g.level==3;}
function loadWorld43Assets() {
    loadWorld33Assets();
    if("world43" in assets) return;
    foreach(entry in WORLD43_OAM_CELLS) {
        local found=false;
        foreach(existing in OAM_TEXTURE_CELLS) if(existing[0]==entry[0]) {found=true;break;}
        if(!found) OAM_TEXTURE_CELLS.append(entry);
    }
    local metatiles={},questions=[],coins=[];
    foreach(col in ROM_WORLD_4_3_METATILES) foreach(meta in col)
        if(meta!=0 && !(meta in metatiles))
            metatiles[meta] <- loadTexture("assets/world43/metatile-"+meta+".png");
    for(local i=0;i<6;i+=1) {
        questions.append(loadTexture("assets/world43/question-"+i+".png"));
        coins.append(loadTexture("assets/world43/coin-"+i+".png"));
    }
    assets.world43 <- {metatiles=metatiles,questions=questions,coins=coins,
        growth=[],spriteZeroMasks=[],score1000=loadTexture("assets/world43/score-1000.png"),
        platform=assets.world33.platform,
        ropes=[metatiles[0x44],loadTexture("assets/world43/rope-top.png"),
               loadTexture("assets/world43/rope-bottom.png"),metatiles[0x40]]};
    for(local i=0;i<3;i+=1) assets.world43.growth.append([
        loadTexture("assets/world43/grow-"+i+"-right.png"),loadTexture("assets/world43/grow-"+i+"-left.png")]);
    for(local i=0;i<6;i+=1) assets.world43.spriteZeroMasks.append(
        loadTexture("assets/world21/hud-sprite0-"+i+".png"));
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
        if((b&64)!=0 && !isPrimaryHardMode(g)) {cursor+=2;continue;}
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
            applySecondQuestEnemy(g,e);
            g.goombas.append(e);
        } else if(id==0x24 || id==0x29) {
            local py=row*16-(id==0x24?2:0);
            g.platforms.append({x=x,y=py.tofloat(),initialY=py.tofloat(),
                previousX=x,previousY=py.tofloat(),id=id,motion=id==0x24?"balance":"drop",
                width=movingPlatformWidth(g,48.0),awake=false,retired=false,slot=-1,lastSlot=-1,
                verticalY=py,verticalSpeed=0,verticalForce=0,verticalDummy=0,
                partner=null,falling=false,rider=false});
        } else if(id==0x25) {
            local platformY=row*16;
            g.platforms.append({x=x,y=platformY.tofloat(),initialY=platformY.tofloat(),
                previousX=x,previousY=platformY.tofloat(),id=id,motion="vertical",
                width=movingPlatformWidth(g,48.0),awake=false,retired=false,slot=-1,lastSlot=-1,
                verticalY=platformY,
                verticalSpeed=0,verticalForce=0,verticalDummy=0});
        } else if(id==0x26 || id==0x27) {
            local up=id==0x26;
            g.platforms.append({x=x+12.0,y=row*16.0,initialY=row*16.0,
                previousX=x+12.0,previousY=row*16.0,id=id,motion="lift",
                width=movingPlatformWidth(g,48.0),awake=false,retired=false,slot=-1,lastSlot=-1,
                speed=up?-240.0/256.0:240.0/256.0});
        } else if(id==0x28) {
            g.platforms.append({x=x,y=row*16.0,initialY=row*16.0,
                previousX=x,previousY=row*16.0,id=id,motion="horizontal",
                width=movingPlatformWidth(g,48.0),awake=false,retired=false,slot=-1,lastSlot=-1,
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
    // OAM shuffling is observed one pass earlier than the RAM snapshot.
    g.world33OamPhase <- 1;
    g.world43SlotYDummy <- array(5,0);
    applyWorld43Map(g);
    decodeWorld43Enemies(g);world33LinkPlatforms(g);
    g.world43RopeRows <- {};
    g.world43RopeQueued <- [];
    foreach(p in g.platforms) if(p.motion=="balance") {
        local col=floor((p.x+24)/16).tointeger(),rows=array(30,false);
        for(local row=2;row<15;row+=1) if(ROM_WORLD_4_3_METATILES[col][row-2]==0x40) {
            rows[row*2]=true;rows[row*2+1]=true;
        }
        g.world43RopeRows[col] <- rows;
    }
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
    if((meta==0x40 || meta==0x44) && tx in g.world43RopeRows) {
        local rows=g.world43RopeRows[tx];
        return assets.world43.ropes[(rows[ty*2]?1:0)|(rows[ty*2+1]?2:0)];
    }
    if(meta==0 || meta==0x24 || meta==0x25 || meta==0xc2 || meta==0xc3) return null;
    if(tile!=g.world13BaseTiles[tileIndex(tx,ty)]) return tileTexture(g,tile);
    if(meta==0xc0 || meta==0xc1) return assets.world43.questions[g.displayColorPhase%6];
    return meta in assets.world43.metatiles?assets.world43.metatiles[meta]:null;
}
function updateWorld43Platforms(g) {
    local p=g.player;
    local projectedCameraX=g.cameraX+(p.nesXScroll>0?p.nesXScroll:0);
    foreach(platform in g.platforms) {
        if(platform.retired) continue;
        local retireAfterMove=platform.awake && platform.x<=projectedCameraX-73.0;
        local newlyAwake=false;
        if(!platform.awake) {
            if((g.vramAreaParserTask & 7)==7) continue;
            local boundary=floor((projectedCameraX+LOGICAL_WIDTH-1.0+48.0)/16.0)*16.0;
            if(platform.x>boundary) continue;
            platform.awake=true;
            newlyAwake=true;
        }
        if(platform.slot<0) for(local slot=0;slot<5;slot+=1) {
            local occupied=false;
            foreach(e in g.goombas)
                if(e.alive && e.awake && e.slot==slot) {occupied=true;break;}
            foreach(other in g.platforms)
                if(other!=platform && other.awake && !other.retired &&
                   other.slot==slot) {occupied=true;break;}
            foreach(bullet in g.world13Bullets)
                if(bullet.active && bullet.slot==slot) {occupied=true;break;}
            if(!occupied) {
                platform.slot=slot;
                // InitVStf resets speed/force, but retains the slot Y fraction.
                platform.verticalDummy=g.world43SlotYDummy[slot];
                if(platform.motion=="horizontal") platform.fraction=g.world33SlotFractions[slot].tofloat();
                break;
            }
        }
        if(platform.slot<0) continue;
        // The parser's allocation pass only initializes the vertical actor;
        // EnemyMovementSubs begins on its following pass.
        if(newlyAwake && platform.motion=="vertical") continue;
        world33PlatformContact(g,platform);
        platform.previousX=platform.x;platform.previousY=platform.y;
        // Slots render in ascending order. The first scale is drawn before
        // its higher-slot owner moves the pair; retain that pre-move sample.
        if(platform.motion=="balance" && platform.partner!=null &&
           platform.x<platform.partner.x && platform.slot<platform.partner.slot) {
            platform.previousY=("world43PreMoveY" in platform)?platform.world43PreMoveY:platform.y;
            platform.world43PreMoveY <- platform.y;
        }
        local oldX=platform.x,oldY=platform.y,newX=oldX,newY=oldY;
        if(platform.motion=="vertical") {
            local center=platform.initialY+64.0;
            if((platform.verticalSpeed|platform.verticalForce)==0) {
                platform.verticalDummy=0;
                if(platform.verticalY<platform.initialY.tointeger()) {
                    if((g.nesFrameCounter&7)==0) platform.verticalY+=1;
                } else {
                    world13ImposeGravity(platform,5,10,3,
                        platform.verticalY>=center);
                }
            } else {
                world13ImposeGravity(platform,5,10,3,
                    platform.verticalY>=center);
            }
            newY=platform.verticalY.tofloat();
        } else if(platform.motion=="horizontal") {
            if((g.nesFrameCounter&3)==0) {
                if((platform.primaryCounter&1)==0) {
                    if(platform.secondaryCounter==14)
                        platform.primaryCounter=(platform.primaryCounter+1)&0xff;
                    else platform.secondaryCounter+=1;
                } else {
                    if(platform.secondaryCounter==0)
                        platform.primaryCounter=(platform.primaryCounter+1)&0xff;
                    else platform.secondaryCounter-=1;
                }
            }
            // MoveWithXMCntrs stores the two's complement of the secondary
            // counter while moving unless primary-counter bit 1 is set.
            // MoveObjectHorizontally then treats that byte as 8.8 movement:
            // the low nibble contributes low-nibble*16 to the force, while
            // the signed high nibble contributes whole pixels. The force
            // carry is added to the pixel movement in the same step.
            local moveCounter=platform.secondaryCounter;
            if((platform.primaryCounter&2)==0)
                moveCounter=(-moveCounter)&0xff;
            local lowNibble=(moveCounter&0x0f)*16;
            local highNibble=moveCounter>>4;
            if(highNibble>=8) highNibble-=16;
            platform.fraction+=lowNibble;
            local movementCarry=0;
            while(platform.fraction>=256.0) {
                platform.fraction-=256.0;
                movementCarry+=1;
            }
            newX+=highNibble+movementCarry;
        } else if(platform.motion=="balance" || platform.motion=="drop") {
            // Pair movement is handled once after allocation and ordinary movers.
            if(retireAfterMove) {platform.retired=true;platform.slot=-1;}
            continue;
        } else {
            platform.fraction+=platform.speed;
            while(platform.fraction<0.0) {platform.fraction+=1.0;newY-=1.0;}
            while(platform.fraction>=1.0) {platform.fraction-=1.0;newY+=1.0;}
            if(newY<0.0) newY+=256.0;
            if(newY>=256.0) newY-=256.0;
        }
        platform.x=newX;platform.y=newY;
        // OffscreenBoundsCheck runs after movement. A right-moving platform
        // can cross back inside the boundary during its final candidate pass.
        retireAfterMove=platform.x<=projectedCameraX-73.0;
        if(platform.motion=="horizontal") g.world33SlotFractions[platform.slot]=platform.fraction.tointeger();
        world33PlatformRider(g,platform,oldX,oldY,newX,newY);
        g.world43SlotYDummy[platform.slot]=platform.verticalDummy;
        // Erase only after the final movement pass so both horizontal and
        // vertical fractional bytes survive for the next object in this slot.
        if(retireAfterMove) {
            platform.retired=true;platform.lastSlot=platform.slot;platform.slot=-1;
        }
    }
    updateWorld33Scales(g);
    foreach(p in g.platforms) if(p.motion=="balance" && p.awake && !p.retired && !p.falling) {
        local q=p.partner;
        if(q==null || p.x<q.x || !q.awake || q.retired ||
           (p.verticalSpeed|p.verticalForce)==0 || g.vramPrimaryBytes>=0x20) continue;
        local up=world13SignedByte(p.verticalSpeed)<0;
        world43QueueRope(g,p,up,!up);
        world43QueueRope(g,q,!up,up);
        g.vramPrimaryBytes+=10;
    }
    foreach(platform in g.platforms) if(platform.awake && platform.slot>=0)
        g.world43SlotYDummy[platform.slot]=platform.verticalDummy;
}


function updateWorld43Actors(g) {
    // Visible OAM is two gameplay passes behind the RAM shuffler.
    g.world33OamPhase=(g.world33OamPhase+1)%3;
    if(g.player.transformFrames>0) {
        foreach(p in g.platforms) {p.previousX=p.x;p.previousY=p.y;}
        return;
    }
    foreach(e in g.goombas) {
        local slot=e.slot>=0?e.slot:("world33LastSlot" in e?e.world33LastSlot:-1);
        if(slot>=0) g.world43SlotYDummy[slot]=("paratroopa" in e && e.paratroopa)?e.verticalDummy:e.nesYDummy;
    }
    world33RememberEnemyFractions(g);
    foreach(e in g.goombas) {
        if(!e.alive || !("paratroopa" in e) || !e.paratroopa) continue;
        if(("world13Facing" in e) && e.vx<0.0) e.world13Facing=-1;
        if(("world13Facing" in e) && e.vx>0.0) e.world13Facing=1;
        if(!e.awake || e.state!="walking") {
            e.anchorX=e.x;e.verticalY=e.y.tointeger();
            e.verticalSpeed=0;e.verticalForce=0;e.verticalDummy=0;
            continue;
        }
        // ProcMoveRedPTroopa has no horizontal movement routine. updateGoombas
        // runs first for shared collisions, so undo its generic walk step.
        local newlyAwake=e.vx!=0.0;
        e.x=e.anchorX;e.vx=0.0;
        if(newlyAwake) continue;
        if((e.verticalSpeed|e.verticalForce)==0) {
            e.verticalDummy=0;
            if(e.verticalY<e.originalY && (g.nesFrameCounter&7)==0)
                e.verticalY+=1;
            else if(e.verticalY>=e.originalY)
                world13ImposeGravity(e,3,6,2,e.verticalY>=e.centerY);
        } else {
            world13ImposeGravity(e,3,6,2,e.verticalY>=e.centerY);
        }
        e.y=e.verticalY.tofloat();e.vy=0.0;e.grounded=false;
    }
    updateWorld43Platforms(g);
    updateWorld13Bullets(g);
}


function drawWorld43Actors(g,behind) {drawWorld33Actors(g,behind);}
function drawWorld43MovingBlock(g) {
    if(!g.bump.active || g.bump.frame<=1) return;
    local offsets=[-1,-3,-5,-6,-6,-7,-7,-7,-6,-5,-4,-3,-1,1,0];
    local index=g.bump.frame-2;if(index>=offsets.len()) index=offsets.len()-1;
    local texture=world43TileTexture(g,g.bump.tx,g.bump.ty,getTile(g,g.bump.tx,g.bump.ty));
    if(texture!=null) worldTexture(g,texture,g.bump.tx*16.0,g.bump.ty*16.0+offsets[index],16,16);
}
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

// SetupPlatformRope writes a two-character row. NMI chooses one buffer; the
// video frame observes the previous NMI, matching the shared HUD staging.
function world43QueueRope(g,p,up,filled) {
    local row=floor((p.y+(up?8:0))/8).tointeger();
    if(row<0 || row>=30) return;
    g.world43RopeQueued.append({column=floor((p.x+24)/16).tointeger(),row=row,filled=filled});
}
function consumeWorld43Ropes(g,secondaryBufferWasSelected) {
    if(secondaryBufferWasSelected) return;
    foreach(update in g.world43RopeQueued)
        g.world43RopeRows[update.column][update.row]=update.filled;
    g.world43RopeQueued.clear();
}

function collectWorld43Mushroom(g,item) {
    local p=g.player;
    item.active=false;
    item.visualErasePending <- true; // Last prepared mushroom OAM survives collection.
    parityRecordEvent(g,"gameplay","powerup_collect",",\"kind\":\"mushroom\"");
    emitSound(g,"powerup");
    // SetPRout selects task 9 and TimerControl=$ff without clearing motion.
    p.big=true;p.crouching=false;p.height=32;p.y-=16;
    p.romSizeRaw <- 1;p.grounded=true;p.entranceFalling=false;
    p.transformFrames=59;p.transformTimer=59*FIXED_DT;
    p.transformKind="grow";p.transformToBig=true;
    p.world43GrowthJump <- g.input.jumpDown;p.world43GrowthFlag <- false;
    local owner={kind="powerup",state="walking",x=item.x,y=item.romY+((isWorld53(g) || isWorld61(g) || isWorld63(g))?10:11),
                 alive=true,slot=5,erasedSlot=5};
    awardStomp(g,owner,6);
    g.floatingScores.top().x=floor(item.x-projectedEnemyCameraX(g)).tofloat();
}

function updateWorld43Growth(g) {
    local p=g.player;
    p.transformFrames-=1;p.transformTimer=p.transformFrames*FIXED_DT;
    p.nesXScroll=0;g.input.jumpDown=p.world43GrowthJump;
    // PlayerChangeSize toggles PlayerSize at TimerControl=$f8 and
    // DonePlayerTask resumes control at $c4 (59 subsequent NMIs).
    if(p.transformFrames==52) {p.romSizeRaw=0;p.world43GrowthFlag=true;p.playerAnimCtrl=0;}
    if(p.transformFrames==0) p.transformKind="none";
}

function world43GrowthAnimation(g) {
    local p=g.player;
    if(!("world43GrowthFlag" in p) || !p.world43GrowthFlag) return false;
    if((g.nesFrameCounter&3)==0) {
        p.playerAnimCtrl+=1;
        if(p.playerAnimCtrl>=10) {p.playerAnimCtrl=0;p.world43GrowthFlag=false;}
    }
    p.animationFrame=-30-[0,1,0,1,0,1,2,0,1,2][p.playerAnimCtrl];
    return true;
}
