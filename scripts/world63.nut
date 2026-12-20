dofile("scripts/generated/world63_data.nut");
dofile("scripts/generated/world63_map.nut");
dofile("scripts/generated/world63_oam.nut");

// World 6-3: monochrome treetop course (area $2d) with SecondaryHardMode platforms,
// balance/falling platforms, springs, and Bullet Bill frenzy.
function isWorld63(g) {return g.world==6 && g.level==3;}

function loadWorld63Assets() {
    loadWorld13Assets();
    loadWorld21Assets();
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
        usedBump=loadTexture("assets/world63/used-bump.png"),
        flag=loadTexture("assets/world63/flag.png"),
        flagScores=[
            loadTexture("assets/world63/flag-score-5000.png"),
            loadTexture("assets/world63/flag-score-2000.png"),
            loadTexture("assets/world63/flag-score-800.png"),
            loadTexture("assets/world63/flag-score-400.png"),
            loadTexture("assets/world63/flag-score-100.png")
        ],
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
            local px=id==0x24?x+8.0:x;
            g.platforms.append({x=px,y=py.tofloat(),initialY=py.tofloat(),
                previousX=px,previousY=py.tofloat(),id=id,motion=id==0x24?"balance":"drop",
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
    local springs=[];
    local mapWidth=ROM_WORLD_6_3_METATILES.len();
    for(local x=0;x<mapWidth;x+=1) for(local row=0;row<13;row+=1)
        if(ROM_WORLD_6_3_METATILES[x][row]==0x67)
            springs.append({x=x*16.0,y=(row+2)*16.0,control=0,timer=0,force=0,
                slot=-1,awake=false,active=false,retired=false});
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
    g.world33OamPhase <- 2;
    g.world63 <- {random=[200,173,60,102,30,210,239],timer=0,filter=0,frenzy=false,
        cursor=0,commands=[],springs=springs,parserColumn=0,slot5YDummy=0};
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

function world63SpringControl(g) {
    if(!isWorld63(g) || !("world63" in g)) return 0;
    foreach(spring in g.world63.springs) if(spring.control>0) return spring.control;
    return 0;
}

function world63AnimatedSpringTile(g,tx,ty) {
    if(!isWorld63(g) || !("world63" in g)) return false;
    foreach(spring in g.world63.springs)
        if(spring.control>0 && tx==floor(spring.x/16).tointeger() &&
           (ty==floor(spring.y/16).tointeger() || ty==floor(spring.y/16).tointeger()+1)) return true;
    return false;
}

function world63SlotOccupied(g,slot) {
    foreach(p in g.platforms) if(p.awake && !p.retired && p.slot==slot) return true;
    foreach(b in g.world13Bullets) if(b.active && b.slot==slot) return true;
    foreach(sp in g.world63.springs) if(sp.active && sp.slot==slot) return true;
    return false;
}

function parseWorld63Column(g,task) {
    if(!isWorld63(g) || !("world63" in g)) return;
    if(task==7) g.world63.parserColumn = floor(g.cameraX/32).tointeger()*2+22;
    if(task!=7 && task!=3) return;
    local column=g.world63.parserColumn+(task==3?1:0);
    if(column==104) g.world63.frenzy=true;
    if(column==137) g.world63.frenzy=false;
    foreach(spring in g.world63.springs) if(!spring.awake && !spring.retired &&
        floor(spring.x/16).tointeger()==column) {
        spring.retired=true;
        for(local slot=0;slot<5;slot+=1) if(!world63SlotOccupied(g,slot)) {
            spring.slot=slot;spring.awake=true;spring.active=true;spring.retired=false;
            break;
        }
    }
}

function drawWorld63Background(g) {
    screenRect(0.0,0.0,LOGICAL_WIDTH,LOGICAL_HEIGHT,0.0,0.0,0.0);
}

function world63FlagStep(g) {
    local sum=g.world63.slot5YDummy+0xff;
    g.world63.slot5YDummy=sum&255;
    return 1.0+(sum>=256?1.0:0.0);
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
    worldTexture(g,assets.world63.usedBump,g.bump.tx*16.0,g.bump.ty*16.0+offsets[index],16,16);
}

function drawWorld63Actors(g,behind) {
    if(behind) return;
    foreach(spring in g.world63.springs) if(spring.active && spring.slot>=0) {
        oamBase=world33OamOffset(g,spring.slot);
        local frame="displayFrame" in spring?spring.displayFrame:0;
        local offset="displayOffset" in spring?spring.displayOffset:0;
        screenOamTexture(assets.world21.springs[frame],
            spring.x-visualCameraX(g),spring.y+offset+1,16,24);
    }
    foreach(p in g.platforms) if(p.awake && !p.retired && p.slot>=0) {
        oamBase=world33OamOffset(g,p.slot);
        screenOamTexture(assets.world63.platform,p.previousX-visualCameraX(g),p.previousY+1,32,8,p.previousX-visualCameraX(g));
    }
    foreach(b in g.world13Bullets) if(b.active) {
        oamBase=world33OamOffset(g,b.slot);
        screenOamTexture(assets.world63.bulletBill,floor(b.displayX)-visualCameraX(g),b.displayY+1,16,24,floor(b.displayX)-visualCameraX(g));
    }
}

function world63SpawnBullet(g,slot,camera) {
    local s=g.world63;if(!s.frenzy || s.timer>0) return false;
    foreach(b in g.world13Bullets) if(b.active) return false;
    if(s.filter==255) s.filter=0;
    local index=s.random[slot]&7;while(s.filter&(1<<index)) index=(index+1)&7;
    s.filter=s.filter|(1<<index);s.timer=32;
    local y=[0x40,0x30,0x90,0x50,0x20,0x60,0xa0,0x70][index]+8;
    g.world13Bullets.append({x=camera+287.0,y=y.tofloat(),
        previousX=camera+287.0,previousY=y.tofloat(),displayX=camera+287.0,displayY=y.tofloat(),
        kind="bullet",state="walking",alive=true,verticalY=y,active=true,slot=slot,dead=false,
        verticalSpeed=0,verticalForce=0,verticalDummy=0});
    emitSound(g,"blast");return true;
}

function world63QueueRope(g,p,up,filled) {
    local row=floor((p.y+(up?8:0))/8).tointeger();
    if(row<0 || row>=30) return;
    local col=floor((p.x+16)/16).tointeger();
    if(col in g.world43RopeRows)
        g.world43RopeQueued.append({column=col,row=row,filled=filled});
}

function world63StepPlatform(g,selected) {
    if(selected.motion!="vertical") {world53StepPlatform(g,selected);return;}
    if(g.player.dead || g.player.transformFrames>0) {selected.previousX=selected.x;selected.previousY=selected.y;return;}
    local p=g.player;
    local projectedCameraX=g.cameraX+(p.nesXScroll>0?p.nesXScroll:0);
    if(selected.retired) return;
    local retireAfterMove=selected.awake && selected.x<=projectedCameraX-73.0;
    if(selected.slot<0) return;
    world53PlatformContact(g,selected);
    selected.previousX=selected.x;selected.previousY=selected.y;
    local oldX=selected.x,oldY=selected.y;
    local center=selected.initialY>=128.0?selected.initialY-64.0:selected.initialY+64.0;
    local topBound=selected.initialY>=128.0?selected.initialY-128.0:selected.initialY;
    if((selected.verticalSpeed|selected.verticalForce)==0) {
        selected.verticalDummy=0;
        if(selected.verticalY<topBound.tointeger()) {
            if((g.nesFrameCounter&7)==0) selected.verticalY+=1;
        } else {
            world13ImposeGravity(selected,5,10,3,selected.verticalY>=center);
        }
    } else {
        world13ImposeGravity(selected,5,10,3,selected.verticalY>=center);
    }
    local newY=selected.verticalY.tofloat();
    selected.y=newY;
    retireAfterMove=selected.x<=projectedCameraX-73.0;
    world33PlatformRider(g,selected,oldX,oldY,oldX,newY);
    g.world43SlotYDummy[selected.slot]=selected.verticalDummy;
    if(retireAfterMove) {
        selected.retired=true;selected.lastSlot=selected.slot;selected.slot=-1;
    }
}

function world63ImposeDropGravity(actor) {
    local forceBefore=actor.verticalForce;
    local dummySum=actor.verticalDummy+forceBefore;
    local yCarry=dummySum>>8;
    actor.verticalDummy=dummySum&0xff;
    local forceSum=forceBefore+0x7f;
    local speedCarry=forceSum>>8;
    actor.verticalY+=world13SignedByte(actor.verticalSpeed)+yCarry;
    actor.verticalForce=forceSum&0xff;
    actor.verticalSpeed=(actor.verticalSpeed+speedCarry)&0xff;
    if(world13SignedByte(actor.verticalSpeed)>=2 && actor.verticalForce>=0x80) {
        actor.verticalSpeed=2;
        actor.verticalForce=0;
    }
}

function world63UpdateScales(g) {
    foreach(p in g.platforms) {
        if(!p.awake || p.retired) continue;
        if(p.motion=="drop") {
            local riding=world33Riding(g,p),old=p.y;
            if(riding) world63ImposeDropGravity(p);
            world33Carry(g,p,old);
            if(p.y>=512) {p.retired=true;p.slot=-1;}
        } else if(p.motion=="balance") {
            local q=p.partner;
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

function world63EnemyPass(g,camera) {
    local s=g.world63,p=g.player;
    g.world33OamPhase=(g.world33OamPhase+1)%3;
    if(!p.dead && p.transformFrames==0 && s.timer>0) s.timer-=1;
    for(local slot=0;slot<5;slot+=1) {
        local springOccupied=false;
        foreach(sp in s.springs) if(sp.active && sp.slot==slot) {springOccupied=true;break;}
        if(springOccupied) continue;
        local actor=null;
        foreach(b in g.world13Bullets) if(b.active && b.slot==slot) {actor=b;break;}
        if(actor!=null) {world53StepBullet(g,actor,camera);continue;}
        foreach(q in g.platforms) if(q.awake && !q.retired && q.slot==slot) {actor=q;break;}
        if(actor!=null) {world63StepPlatform(g,actor);continue;}
        if(p.dead || p.transformFrames>0 || (g.vramAreaParserTask&7)==7) continue;
        if(s.cursor>=s.commands.len()) {world63SpawnBullet(g,slot,camera);continue;}
        local c=s.commands[s.cursor];
        if(c.x<camera+255) {if(c.actor!=null) c.actor.retired=true;s.cursor+=1;continue;}
        if(c.x>floor((camera+303)/16)*16) {world63SpawnBullet(g,slot,camera);continue;}
        s.cursor+=1;
        actor=c.actor;
        if(actor!=null) {
            actor.slot=slot;actor.awake=true;
            actor.verticalDummy=g.world43SlotYDummy[slot];
            if(actor.motion=="horizontal") actor.fraction=g.world33SlotFractions[slot].tofloat();
            else if(actor.motion=="vertical") g.world33SlotFractions[slot]=(actor.initialY>=128.0?(256-actor.initialY.tointeger()):actor.initialY.tointeger())&255;
        }
    }
    if(!p.dead && p.transformFrames==0) {
        world63UpdateScales(g);
        foreach(q in g.platforms) if(q.motion=="balance" && q.awake && !q.retired && !q.falling) {
            local partner=q.partner;
            if(partner==null || q.x<partner.x || !partner.awake || partner.retired ||
               (q.verticalSpeed|q.verticalForce)==0 || g.vramPrimaryBytes>=0x20) continue;
            local up=world13SignedByte(q.verticalSpeed)<0;
            world63QueueRope(g,q,up,!up);
            world63QueueRope(g,partner,!up,up);
            g.vramPrimaryBytes+=10;
        }
        foreach(q in g.platforms) if(q.awake && q.slot>=0)
            g.world43SlotYDummy[q.slot]=q.verticalDummy;
    }
    return [];
}

function updateWorld63Actors(g) {
    local p=g.player;
    foreach(spring in g.world63.springs) if(spring.active && spring.x<g.cameraX-72) {
        spring.active=false;spring.slot=-1;spring.retired=true;
    }
    if(p.transformFrames>0) return;
    foreach(spring in g.world63.springs) {
        spring.displayFrame <- "preparedFrame" in spring?spring.preparedFrame:0;
        spring.displayOffset <- "preparedOffset" in spring?spring.preparedOffset:0;
        if(p.dead) continue;
        local started=false;
        if(spring.control==0 && p.grounded && p.nesYSpeed>=0 &&
           abs(p.y+p.height-spring.y)<1.0 &&
           p.x+12>spring.x && p.x<spring.x+16) {
            spring.control=1;spring.timer=3;spring.force=-7;started=true;
            p.jumpForce=0x70;
        }
        local frames=[0,1,2,1,0],offsets=[0,8,16,8,0];
        spring.preparedFrame <- frames[spring.control];
        spring.preparedOffset <- offsets[spring.control];
        if(spring.control==0) continue;
        if(!started && spring.timer>0) spring.timer-=1;
        p.y+=spring.control<=2?2.0:-2.0;
        if(spring.control>=2 && g.input.jumpQueued) spring.force=-12;
        if(spring.control==4) {
            spring.control=0;p.nesYSpeed=spring.force;
            p.springReleasePending <- true;
            p.jumpGravityActive=false;p.vy=p.nesYSpeed*NES_FRAME_RATE;
        } else if(spring.timer==0) {spring.control+=1;spring.timer=4;}
    }
}

function advanceWorld63Random(g) {
    if("world63" in g) hammerBrosAdvanceRandom(g.world63.random);
}
