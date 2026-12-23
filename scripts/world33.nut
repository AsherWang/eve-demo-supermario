// World 3-3. Shared world13 helpers must be loaded first.
dofile("scripts/generated/world33_data.nut");
dofile("scripts/generated/world33_map.nut");
function isWorld33(g) {return g.world==3 && g.level==3;}
function loadWorld33Assets() {
    if (assets == null) loadAssets();
    if ("world33" in assets) return;
    local metatiles = {};
    foreach(meta in world33UsedMetatiles())
        metatiles[meta] <- loadTexture("assets/world33/metatile-" + meta + ".png");
    assets.world33 <- {
        metatiles = metatiles,
        questions = [loadTexture("assets/world33/question-0.png"),
            loadTexture("assets/world33/question-1.png"),
            loadTexture("assets/world33/question-2.png"),
            loadTexture("assets/world33/question-3.png"),
            loadTexture("assets/world33/question-4.png"),
            loadTexture("assets/world33/question-5.png")],
        platform = loadTexture("assets/world33/platform.png"),
        coins = [loadTexture("assets/world33/coin-0.png"),
            loadTexture("assets/world33/coin-1.png"),
            loadTexture("assets/world33/coin-2.png"),
            loadTexture("assets/world33/coin-3.png"),
            loadTexture("assets/world33/coin-4.png"),
            loadTexture("assets/world33/coin-5.png")],
        bulletBill = loadTexture("assets/world33/bullet-bill.png"),
        redKoopaRight = [loadTexture("assets/world33/red-koopa-0-right.png"),
            loadTexture("assets/world33/red-koopa-1-right.png")],
        redKoopaLeft = [loadTexture("assets/world33/red-koopa-0-left.png"),
            loadTexture("assets/world33/red-koopa-1-left.png")],
        redParatroopaRight = [loadTexture("assets/world33/red-paratroopa-0-right.png"),
            loadTexture("assets/world33/red-paratroopa-1-right.png")],
        redParatroopaLeft = [loadTexture("assets/world33/red-paratroopa-0-left.png"),
            loadTexture("assets/world33/red-paratroopa-1-left.png")],
        redShell = [loadTexture("assets/world33/red-shell-0.png"),
            loadTexture("assets/world33/red-shell-1.png")]
    };
}

function applyWorld33Map(g) {
    g.world13Metatiles=array(TILE_STRIDE*LEVEL_HEIGHT,0);
    g.world13Blocks=array(TILE_STRIDE*LEVEL_HEIGHT,0);
    g.levelCoins=[];
    // The camera can expose four continuation columns beyond the nominal
    // 160-column course. Capture them from the ROM parser as well: the ground
    // and castle artwork continue into that final screen.
    local mapWidth=ROM_WORLD_3_3_METATILES.len();
    for(local x=0;x<mapWidth;x+=1) for(local row=0;row<13;row+=1) {
        local y=row+2, index=tileIndex(x,y);
        local meta=ROM_WORLD_3_3_METATILES[x][row];
        local block=ROM_WORLD_3_3_BLOCKS[x][row];
        g.world13Metatiles[index]=meta;g.world13Blocks[index]=block;
        setTile(g,x,y,world13TileFor(meta,block));
        if(meta==0xc2 || meta==0xc3)
            g.levelCoins.append({x=x*16.0,y=y*16.0,width=16.0,height=16.0,active=true});
    }
    g.world13BaseTiles=clone g.tiles;
    g.flagX=151.0*TILE_SIZE;g.flagY=48.0;g.preparedFlagY=48.0;
    g.displayFlagY=48.0;g.castleX=154.0*TILE_SIZE;
}

function decodeWorld33Enemies(g) {
    local data=ROM_WORLD_3_3_ENEMIES,page=0,cursor=0;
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

function world33LinkPlatforms(g) {
    local pending=null;
    foreach(p in g.platforms) if(p.motion=="balance") {
        if(pending==null) pending=p;
        else {p.partner=pending;pending.partner=p;pending=null;}
    }
    if(pending!=null) throw "Unpaired World 3-3 scale";
}

function startWorld33(g,page=0) {
    loadWorld33Assets();
    g.world=3;
    local big=g.player.big,fire=g.player.fire;
    if (!("world13Metatiles" in g)) g.world13Metatiles <- [];
    if (!("world13Blocks" in g)) g.world13Blocks <- [];
    if (!("world13BaseTiles" in g)) g.world13BaseTiles <- [];
    if (!("world13BulletSources" in g)) g.world13BulletSources <- [];
    if (!("world13Bullets" in g)) g.world13Bullets <- [];
    // The ROM's scroll boundary extends four metatiles beyond the captured
    // 160-column course map. Course clear advances the camera through those
    // empty columns and clamps at X=$0940 / 2368 before the next area loads.
    g.level=3;g.stage="world33";g.area="main";g.areaWidth=ROM_WORLD_3_3_METATILES.len();
    g.romBackgroundCollision=true;
    g.cameraX=page*256.0;g.displayCameraX=g.cameraX;
    world13ResetObjects(g);
    if("world33SlotFractions" in g) g.world33SlotFractions=array(5,0);else g.world33SlotFractions<-array(5,0);
    g.world33OamPhase <- 0;
    applyWorld33Map(g);
    decodeWorld33Enemies(g);world33LinkPlatforms(g);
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

function updateWorld33Platforms(g) {
    local p=g.player;
    local projectedCameraX=g.cameraX+(p.nesXScroll>0?p.nesXScroll:0);
    foreach(platform in g.platforms) {
        if(platform.retired) continue;
        local retireAfterMove=platform.awake && platform.x<=projectedCameraX-73.0;
        if(platform.motion=="balance" && platform.partner!=null)
            retireAfterMove=retireAfterMove && platform.partner.x<=projectedCameraX-73.0;
        local newlyAwake=false;
        if(!platform.awake) {
            local boundary=floor((g.cameraX+LOGICAL_WIDTH-1.0+48.0)/16.0)*16.0;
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
        // Erase only after the final movement pass so both horizontal and
        // vertical fractional bytes survive for the next object in this slot.
        if(retireAfterMove) {
            platform.retired=true;platform.lastSlot=platform.slot;platform.slot=-1;
        }
    }
    updateWorld33Scales(g);
}

// Shared movement runs first. Capture its final slot fraction before a
// platform can reuse that slot; apply inherited fractions only on admission.
function world33RememberEnemyFractions(g) {
    foreach(e in g.goombas) {
        if(!("world33LastSlot" in e)) e.world33LastSlot <- -1;
        local slot=e.slot>=0?e.slot:e.world33LastSlot;
        if(slot<0) continue;
        local flying=("paratroopa" in e) && e.paratroopa;
        if(e.slot>=0 && e.world33LastSlot<0 && !flying)
            e.x=floor(e.x)+g.world33SlotFractions[slot]/256.0;
        // Shared stomp geometry rounds the stopped Goomba origin, but the
        // ROM retains Enemy_X_MoveForce. Preserve the last moving fraction
        // until another actor inherits this slot; the corpse does not move.
        if(e.state!="defeated")
            g.world33SlotFractions[slot]=flying?(e.originalY&255):
                floor((e.x-floor(e.x))*256.0).tointeger();
        e.world33LastSlot=e.slot;
    }
}
function updateWorld33Actors(g) {
    // Visible OAM is two gameplay passes behind the RAM shuffler.
    g.world33OamPhase=(g.world33OamPhase+1)%3;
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
    updateWorld33Platforms(g);
    updateWorld13Bullets(g);
}

function drawWorld33Background(g) {screenRect(0,0,256,240,0,0,0);}
function world33TileTexture(g,tx,ty,tile) {
    if(ty<2 || ty>=15 || tx<0 || tx>=g.areaWidth) return null;
    local meta=ROM_WORLD_3_3_METATILES[tx][ty-2];
    // Replace static rope body by the current pair's displayed rope length.
    if(meta==0x40 || meta==0x44) foreach(p in g.platforms)
        if(p.motion=="balance" && tx==floor((p.x+24)/16).tointeger() && ty>=3)
            return p.awake && !p.falling && ty*16<p.previousY?assets.world33.metatiles[0x40]:
                (!p.awake && meta==0x40?assets.world33.metatiles[0x40]:null);
    if(meta==0 || meta==0x24 || meta==0x25 || meta==0xc2 || meta==0xc3) return null;
    if(tile!=g.world13BaseTiles[tileIndex(tx,ty)]) return tileTexture(g,tile);
    if(meta==0xc0 || meta==0xc1) return assets.world33.questions[g.displayColorPhase%6];
    return meta in assets.world33.metatiles?assets.world33.metatiles[meta]:null;
}
function world33Riding(g,p) {
    local a=g.player,small=!a.big || a.crouching;
    local feet=floor(a.y)+a.height-p.y;
    return !a.dead && a.nesYSpeed>=0 && floor(a.x)+(small?13:14)>=p.x &&
        floor(a.x)+(small?3:2)<=p.x+p.width && feet>=0 && feet<6;
}
function world33PlatformRider(g,platform,oldX,oldY,newX,newY) {
    local p=g.player,small=!p.big || p.crouching;
    local feet=floor(p.y)+p.height-oldY;
    if(p.dead || p.nesYSpeed<0 || feet<0 || feet>=6 ||
       floor(p.x)+(small?13:14)<oldX || floor(p.x)+(small?3:2)>oldX+platform.width) return;
    p.x+=newX-oldX;p.pendingPlatformXScroll+=(newX-oldX).tointeger();
    p.y=newY-p.height;p.grounded=true;p.entranceFalling=false;
    p.vy=0.0;p.nesYSpeed=0;p.nesYMoveForce=0;
}
function world33StopPlatform(p) {p.verticalSpeed=0;p.verticalForce=0;}
function world33Carry(g,p,oldY) {
    p.y=p.verticalY.tofloat();
    world33PlatformRider(g,p,p.x,oldY,p.x,p.y);
}
function updateWorld33Scales(g) {
    foreach(p in g.platforms) {
        if(!p.awake || p.retired) continue;
        if(p.motion=="drop") {
            local riding=world33Riding(g,p),old=p.y;
            if(riding) world13ImposeGravity(p,0x7f,0,2,false);
            world33Carry(g,p,old);
            if(p.y>=512) {p.retired=true;p.slot=-1;}
        } else if(p.motion=="balance") {
            local q=p.partner;
            // ROM's second platform owns the linked pair's movement.
            if(q==null || p.x<q.x || !q.awake || q.retired) continue;
            local onP=world33Riding(g,p),onQ=world33Riding(g,q),old=p.y,otherOld=q.y;
            if(!p.falling && ((p.y<=45 && onQ) || (q.y<=45 && onP))) {
                p.falling=true;q.falling=true;world33StopPlatform(p);world33StopPlatform(q);
                g.floatingScores.append({frames=5,timer=47,control=6,awarded=false,age=0,
                    owner={alive=true},erasedAge=0,x=floor(g.player.x-g.cameraX).tofloat(),
                    y=g.player.y,displayY=g.player.y});
            }
            if(p.falling) {
                world13ImposeGravity(p,0x20,0,3,false);
                world13ImposeGravity(q,0x20,0,3,false);
            } else if(p.y<=45 || q.y<=45) {
                if(p.y<=45) p.verticalY=47;else q.verticalY=47;
                world33StopPlatform(p);world33StopPlatform(q);
            } else {
                local up=onQ;
                local stop=false;
                if(!onP && !onQ) {
                    local sum=p.verticalForce+5;
                    local speed=world13SignedByte((p.verticalSpeed+(sum>>8))&255);
                    stop=speed==0 && (sum&255)<11;up=speed>=0;
                }
                if(stop) world33StopPlatform(p);else world13ImposeGravity(p,5,10,3,up);
                q.verticalY+=(old-p.verticalY).tointeger();
            }
            world33Carry(g,p,old);world33Carry(g,q,otherOld);
            if(p.y>=512) {p.retired=true;p.slot=-1;}
            if(q.y>=512) {q.retired=true;q.slot=-1;}
        }
    }
}
function world33OamOffset(g,slot) {
    local amounts=[0,0x58,0xa0];
    local offset=0x30+slot*24+amounts[g.world33OamPhase];
    return offset>=256?(offset+0x28)&255:offset;
}
function drawWorld33Actors(g,behind) {
    if(behind) return;
    foreach(p in g.platforms) if(p.awake && !p.retired && p.slot>=0) {
        oamBase=world33OamOffset(g,p.slot);
        local pTex=p.width<=32.0?narrowPlatformTexture():assets.world33.platform;
        screenOamTexture(pTex,p.previousX-visualCameraX(g),p.previousY+1,p.width,8,p.previousX-visualCameraX(g));
    }
}
function world33LevelDescriptor() {
    return {world=3,level=3,stage="world33",areaPointer=0x20,
        entry={x=40,y=176},goal={flagColumn=151,castleColumn=154,starFlagColumn=158},
        checkpoint={page=4,cameraThreshold=1024},time=300,branches=[]};
}
function updateWorld33DeathReload(g) {
    g.deathReloadFrames+=1;
    if(g.deathReloadFrames==1) {
        g.checkpointPage=g.cameraX>=1024?4:0;g.lives-=1;
        if(g.lives<=0) {g.lives=0;g.state="gameOver";emitSound(g,"game_over");return;}
    }
    if(g.deathReloadFrames>=166) {g.player=createPlayer();startWorld33(g,g.checkpointPage);}
}

function world33UsedMetatiles() {
    local seen={},result=[];
    foreach(col in ROM_WORLD_3_3_METATILES) foreach(m in col)
        if(m!=0 && !(m in seen)) {seen[m]<-true;result.append(m);}
    return result;
}

// ProcessLargePlatformCollision: large platforms have a 48x13 collision box,
// including sides and underside; they are not one-way ledges.
function world33PlatformContact(g,platform) {
    local p=g.player;
    if(p.dead || platform.retired || platform.slot<0 || platform.y<0 || platform.y>=240) return;
    local small=!p.big || p.crouching;
    local left=floor(p.x)+(small?3:2),right=floor(p.x)+(small?13:14);
    local top=floor(p.y)+(small?4:8),bottom=floor(p.y)+p.height;
    local px=floor(platform.x),py=floor(platform.y);
    if(right<px || left>px+48 || bottom<py || top>py+13) return;
    local underside=py+13-top;
    if(underside>=0 && underside<4 && p.nesYSpeed<0) {p.nesYSpeed=1;p.vy=60.0;}
    local feet=bottom-py;
    if(feet>=0 && feet<6 && p.nesYSpeed>=0) return;
    local side=right-px;
    if(side>=0 && side<8) impedePlayerMove(g,p,1);
    else {side=px+48-left-1;if(side>=0 && side<9) impedePlayerMove(g,p,2);}
}
