dofile("scripts/generated/world53_map.nut");
dofile("scripts/generated/world53_oam.nut");
// World 5-3 uses GroundArea7 with SecondaryHardMode enabled.
function isWorld53(g) {return g.world==5 && g.level==3;}
function loadWorld53Assets() {
    loadWorld13Assets();loadWorld43Assets();if("world53" in assets) return;
    foreach(entry in WORLD53_OAM_CELLS) OAM_TEXTURE_CELLS.append(entry);
    assets.world53 <- {platform=loadTexture("assets/world53/platform.png"),bulletBill=loadTexture("assets/world53/bullet-bill.png")};
}
function decodeWorld53Enemies(g) {
    local data=ROM_WORLD_1_3_ENEMIES,page=0,cursor=0;
    g.world13BulletSources=[];
    g.world13Bullets=[];
    while(cursor+1<data.len() && data[cursor]!=255) {
        local a=data[cursor],b=data[cursor+1],row=a&15;
        if((b&128)!=0) page+=1;
        if(row==14) {cursor+=3;continue;}
        // Secondary hard mode keeps the two frenzy records.
        local id=b&63;
        local x=(page*16+(a>>4))*16.0;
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
        } else if(id==0x25) {
            local platformY=row*16;
            g.platforms.append({x=x,y=platformY.tofloat(),initialY=platformY.tofloat(),
                previousX=x,previousY=platformY.tofloat(),id=id,motion="vertical",
                width=32.0,awake=false,retired=false,slot=-1,lastSlot=-1,
                verticalY=platformY,
                verticalSpeed=0,verticalForce=0,verticalDummy=0});
        } else if(id==0x26 || id==0x27) {
            local up=id==0x26;
            g.platforms.append({x=x+12.0,y=row*16.0,initialY=row*16.0,
                previousX=x+12.0,previousY=row*16.0,id=id,motion="lift",
                width=32.0,awake=false,retired=false,slot=-1,lastSlot=-1,
                speed=up?-240.0/256.0:240.0/256.0});
        } else if(id==0x28) {
            // Enemy_X_MoveForce is inherited when the actual slot is allocated.
            g.platforms.append({x=x,y=row*16.0,initialY=row*16.0,
                previousX=x,previousY=row*16.0,id=id,motion="horizontal",
                width=32.0,awake=false,retired=false,slot=-1,lastSlot=-1,
                fraction=0.0,verticalDummy=0,
                secondaryCounter=0,primaryCounter=0});
        } else if(id==0x17) {
            g.world13BulletSources.append({x=x,y=row*16.0,awake=false,timer=0});
        }
        cursor+=2;
    }
}
function startWorld53(g) {
    local loading="levelLoadFromTransition" in g && g.levelLoadFromTransition;
    loadWorld53Assets();g.world=5;
    local big=g.player.big,fire=g.player.fire;
    if (!("world13Metatiles" in g)) g.world13Metatiles <- [];
    if (!("world13Blocks" in g)) g.world13Blocks <- [];
    if (!("world13BaseTiles" in g)) g.world13BaseTiles <- [];
    if (!("world13BulletSources" in g)) g.world13BulletSources <- [];
    if (!("world13Bullets" in g)) g.world13Bullets <- [];
    // The ROM's scroll boundary extends four metatiles beyond the captured
    // 160-column course map. Course clear advances the camera through those
    // empty columns and clamps at X=$0940 / 2368 before the next area loads.
    g.level=3;g.stage="world53";g.area="main";g.areaWidth=ROM_WORLD_5_3_METATILES.len();
    g.romBackgroundCollision=true;
    g.cameraX=0.0;g.displayCameraX=0.0;
    world13ResetObjects(g);
    applyWorld53Map(g);
    decodeWorld53Enemies(g);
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
    g.world33SlotFractions <- array(5,0);g.world43SlotYDummy <- array(5,0);g.world33OamPhase <- 0;
    local random=loading && "world52Random" in g?g.world52Random:[200,173,60,102,30,210,239];
    g.world53 <- {random=random,timer=loading?0:30,filter=loading?0:4,frenzy=true,cursor=0,commands=[],controllers=[]};
    // InitializeGame and PlayerEntrance have processed the first $17 command.
    if(!loading) {
    g.world13BulletSources[0].awake=true;
    g.world13Bullets.append({x=284.0,y=152.0,previousX=285.0,previousY=152.0,
        displayX=287.0,displayY=152.0,kind="bullet",state="walking",alive=true,verticalY=152,active=true,slot=0,dead=false,verticalSpeed=0,verticalForce=0,verticalDummy=0});
    }
    local data=ROM_WORLD_1_3_ENEMIES,page=0,enemy=0,platform=0;
    for(local i=0;i<data.len()-1;i+=2) {
        local a=data[i],b=data[i+1],id=b&63;if(b&128) page+=1;
        local x=(page*16+(a>>4))*16;
        local actor=null;
        if(id==0x17) {if(i==0 && !loading) continue;}
        else if(id>=0x24 && id<=0x29) actor=g.platforms[platform++];
        else actor=g.goombas[enemy++];
        g.world53.commands.append({x=x,id=id,actor=actor});
    }
    g.player.movingDir=0;g.player.parityOriginFriction=true;
    g.state="playing";g.stateTimer=0.0;g.checkpointPage=0;
    g.soundEvents.append("resume_music");
}
function world53LevelDescriptor() {
    return {world=5,level=3,stage="world53",areaPointer=0x26,
        entry={x=40,y=176},goal={flagColumn=152,castleColumn=155,starFlagColumn=159},
        checkpoint={page=4,cameraThreshold=1024},time=300,branches=[]};
}
function updateWorld53Actors(g) {
    if(g.player.transformFrames>0) return;
    // Slot fractions are retained in stream order by world53EnemyPass.
    foreach(e in g.goombas) {
        if(!e.alive || !("paratroopa" in e) || !e.paratroopa) continue;
        if(!e.awake || e.state!="walking") {e.anchorX=e.x;continue;}
        local fresh=e.vx!=0;e.x=e.anchorX;e.vx=0;
        if(fresh) continue;
        if((e.verticalSpeed|e.verticalForce)==0) {
            e.verticalDummy=0;
            if(e.verticalY<e.originalY) {if((g.nesFrameCounter&7)==0) e.verticalY+=1;}
            else world13ImposeGravity(e,3,6,2,e.verticalY>=e.centerY);
        } else world13ImposeGravity(e,3,6,2,e.verticalY>=e.centerY);
        e.y=e.verticalY.tofloat();e.vy=0;e.grounded=false;
    }
}
function drawWorld53MovingBlock(g) {
    if(!g.bump.active || g.bump.frame<=1 || g.bump.frame>=16) return;
    local offsets=[-1,-3,-5,-6,-6,-7,-7,-7,-6,-5,-4,-3,-1,1,0];
    local index=g.bump.frame-2;if(index>=offsets.len()) index=offsets.len()-1;
    local texture=world13TileTexture(g,g.bump.tx,g.bump.ty,getTile(g,g.bump.tx,g.bump.ty));
    if(texture!=null) worldTexture(g,texture,g.bump.tx*16.0,g.bump.ty*16.0+offsets[index],16,16);
}
function drawWorld53Actors(g,behind) {
    if(behind) return;
    foreach(p in g.platforms) if(p.awake && !p.retired && p.slot>=0) {
        oamBase=world33OamOffset(g,p.slot);
        screenOamTexture(assets.world53.platform,p.previousX-visualCameraX(g),p.previousY+1,32,8,p.previousX-visualCameraX(g));
    }
    foreach(b in g.world13Bullets) if(b.active) {
        oamBase=world33OamOffset(g,b.slot);
        screenOamTexture(assets.world53.bulletBill,floor(b.displayX)-visualCameraX(g),b.displayY+1,16,24,floor(b.displayX)-visualCameraX(g));
    }
}
function world53StepPlatform(g,selected) {
    if(g.player.dead || g.player.transformFrames>0) {selected.previousX=selected.x;selected.previousY=selected.y;return;}
    local p=g.player;
    local projectedCameraX=g.cameraX+(p.nesXScroll>0?p.nesXScroll:0);
    foreach(platform in [selected]) {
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
                else if(platform.motion=="vertical") g.world33SlotFractions[slot]=platform.initialY.tointeger()&255;
                break;
            }
        }
        if(platform.slot<0) continue;
        // The parser's allocation pass only initializes the vertical actor;
        // EnemyMovementSubs begins on its following pass.
        if(newlyAwake && platform.motion=="vertical") continue;
        world53PlatformContact(g,platform);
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
}
function world53PlatformContact(g,platform) {
    local p=g.player;
    if(p.dead || platform.retired || platform.slot<0 || platform.y<0 || platform.y>=240) return;
    local small=!p.big || p.crouching;
    local left=floor(p.x)+(small?3:2),right=floor(p.x)+(small?13:14);
    local top=floor(p.y)+(small?4:8),bottom=floor(p.y)+p.height;
    local px=floor(platform.x),py=floor(platform.y);
    if(right<px || left>px+platform.width || bottom<py || top>py+13) return;
    local underside=py+13-top;
    if(underside>=0 && underside<4 && p.nesYSpeed<0) {p.nesYSpeed=1;p.vy=60.0;}
    local feet=bottom-py;
    if(feet>=0 && feet<6 && p.nesYSpeed>=0) return;
    local side=right-px;
    if(side>=0 && side<8) impedePlayerMove(g,p,1);
    else {side=px+platform.width-left-1;if(side>=0 && side<9) impedePlayerMove(g,p,2);}
}

function world53StepBullet(g,b,camera) {
    b.displayX=b.previousX;b.displayY=b.previousY;b.previousX=b.x;b.previousY=b.y;
    local p=g.player;
    if(p.dead || p.transformFrames>0) return;
    if(!b.dead && (g.nesFrameCounter&1)==0 && b.x-camera>=0 && b.x-camera<248 &&
       overlaps(floor(p.x)+(p.big?2:3),floor(p.y)+(p.big?8:4),p.big?13:11,p.big?25:13,
                floor(b.x)+3,b.y+14,11,7)) {
        if(p.nesYSpeed>0 || (p.y-(p.big?0:16))+12<b.y) {
            awardStomp(g,b,2);g.floatingScores.top().x=floor(b.x-projectedEnemyCameraX(g)).tofloat();
            b.dead=true;b.state="flipped";b.y-=2;b.verticalY=b.y.tointeger();b.verticalSpeed=0;b.verticalForce=0;
            p.nesYSpeed=-3;p.vy=-3*NES_FRAME_RATE;p.grounded=false;
            parityRecordEvent(g,"gameplay","enemy_stomp",",\"kind\":\"bullet\"");emitSound(g,"stomp");
        } else hurtPlayer(g);
        if(p.dead) return;
    }
    local oldY=b.y;
    if(!b.dead) b.x-=1.5;
    else {
        // MoveJ_EnemyVertically clamps only once the fractional force reaches $80.
        local sum=b.verticalDummy+b.verticalForce;b.verticalDummy=sum&255;
        b.verticalY+=b.verticalSpeed+(sum>>8);
        sum=b.verticalForce+0x1c;b.verticalForce=sum&255;b.verticalSpeed+=sum>>8;
        if(b.verticalSpeed>=3 && b.verticalForce>=0x80) {b.verticalSpeed=3;b.verticalForce=0;}
        b.y=b.verticalY.tofloat();
    }
    g.world33SlotFractions[b.slot]=floor((b.x-floor(b.x))*256).tointeger();
    g.world43SlotYDummy[b.slot]=b.verticalDummy;
    if(b.x<camera-73 || oldY>=256) {b.active=false;b.alive=false;b.slot=-1;}
}
function world53SpawnBullet(g,slot,camera) {
    local s=g.world53;if(!s.frenzy || s.timer>0) return false;
    foreach(b in g.world13Bullets) if(b.active) return false;
    if(s.filter==255) s.filter=0;
    local index=s.random[slot]&7;while(s.filter&(1<<index)) index=(index+1)&7;
    s.filter=s.filter|(1<<index);s.timer=32;
    local y=[0x40,0x30,0x90,0x50,0x20,0x60,0xa0,0x70][index]+8;
    g.world13Bullets.append({x=camera+287.0,y=y.tofloat(),
        previousX=camera+287.0,previousY=y.tofloat(),displayX=camera+287.0,displayY=y.tofloat(),
        kind="bullet",state="walking",alive=true,verticalY=y,active=true,slot=slot,dead=false,verticalSpeed=0,verticalForce=0,verticalDummy=0});
    emitSound(g,"blast");return true;
}
function world53EnemyPass(g,camera) {
    local s=g.world53,p=g.player;
    // L_GroundArea7 row-$d/$4a clears the frenzy once its column is parsed.
    local parsedColumn=floor(g.cameraX/32).tointeger()*2+22;
    if(g.vramAreaParserTask==6 && parsedColumn>=141) s.frenzy=false;
    g.world33OamPhase=(g.world33OamPhase+1)%3;
    if(!p.dead && p.transformFrames==0 && s.timer>0) s.timer-=1;
    for(local slot=0;slot<5;slot+=1) {
        local controller=false;foreach(c in s.controllers) if(c.slot==slot) controller=true;
        if(controller) continue;
        local actor=null;
        foreach(e in g.goombas) if(e.alive && e.awake && e.slot==slot) {actor=e;break;}
        if(actor!=null) {
            local oldY=actor.y-(actor.kind=="goomba"?10:0);
            yield actor;
            local flying=("paratroopa" in actor) && actor.paratroopa;
            g.world33SlotFractions[slot]=flying?actor.originalY&255:floor((actor.x-floor(actor.x))*256).tointeger();
            g.world43SlotYDummy[slot]=flying?actor.verticalDummy:actor.nesYDummy;
            if(oldY>=256) {actor.alive=false;actor.slot=-1;}
            continue;
        }
        foreach(b in g.world13Bullets) if(b.active && b.slot==slot) {actor=b;break;}
        if(actor!=null) {world53StepBullet(g,actor,camera);continue;}
        foreach(q in g.platforms) if(q.awake && !q.retired && q.slot==slot) {actor=q;break;}
        if(actor!=null) {world53StepPlatform(g,actor);continue;}
        if(p.dead || p.transformFrames>0 || (g.vramAreaParserTask&7)==7) continue;
        if(s.cursor>=s.commands.len()) {world53SpawnBullet(g,slot,camera);continue;}
        local c=s.commands[s.cursor];
        if(c.x<camera+255) {if(c.actor!=null) {if("alive" in c.actor) c.actor.alive=false;else c.actor.retired=true;}s.cursor+=1;continue;}
        if(c.x>floor((camera+303)/16)*16) {world53SpawnBullet(g,slot,camera);continue;}
        s.cursor+=1;
        if(c.id==0x17) {s.frenzy=true;if(!world53SpawnBullet(g,slot,camera)) s.controllers.append({slot=slot,x=c.x,y=176});continue;}
        actor=c.actor;
        if("alive" in actor) {
            allocateEnemySlot(g,actor,slot);actor.awake=true;
            actor.x=floor(actor.x)+g.world33SlotFractions[slot]/256.0;
            actor.nesYDummy=g.world43SlotYDummy[slot];
            if(("paratroopa" in actor) && actor.paratroopa) actor.verticalDummy=g.world43SlotYDummy[slot];
        }
        else {
            actor.slot=slot;actor.awake=true;
            actor.verticalDummy=g.world43SlotYDummy[slot];
            if(actor.motion=="horizontal") actor.fraction=g.world33SlotFractions[slot].tofloat();
            else if(actor.motion=="vertical") g.world33SlotFractions[slot]=actor.initialY.tointeger()&255;
        }
    }
}

function advanceWorld53Random(g) {
    if("world52Random" in g && "loadingRenderLevel" in g && g.loadingRenderLevel==2)
        hammerBrosAdvanceRandom(g.world52Random);
    else if("world53" in g) hammerBrosAdvanceRandom(g.world53.random);
}
function applyWorld53Map(g) {
    g.world13Metatiles=array(TILE_STRIDE*LEVEL_HEIGHT,0);
    g.world13Blocks=array(TILE_STRIDE*LEVEL_HEIGHT,0);
    g.levelCoins=[];
    // The camera can expose four continuation columns beyond the nominal
    // 160-column course. Capture them from the ROM parser as well: the ground
    // and castle artwork continue into that final screen.
    local mapWidth=ROM_WORLD_5_3_METATILES.len();
    for(local x=0;x<mapWidth;x+=1) for(local row=0;row<13;row+=1) {
        local y=row+2, index=tileIndex(x,y);
        local meta=ROM_WORLD_5_3_METATILES[x][row];
        local block=ROM_WORLD_5_3_BLOCKS[x][row];
        g.world13Metatiles[index]=meta;g.world13Blocks[index]=block;
        setTile(g,x,y,world13TileFor(meta,block));
        if(meta==0xc2 || meta==0xc3)
            g.levelCoins.append({x=x*16.0,y=y*16.0,width=16.0,height=16.0,active=true});
    }
    g.world13BaseTiles=clone g.tiles;
    g.flagX=152.0*TILE_SIZE;g.flagY=48.0;g.preparedFlagY=48.0;
    g.displayFlagY=48.0;g.castleX=155.0*TILE_SIZE;
}
