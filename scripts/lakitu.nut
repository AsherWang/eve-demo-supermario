// NTSC SMB $11/$12. See assets/lakitu/provenance.json for original sources.
// Integration contract (the level owns stream parsing and the global NMI LFSR):
// initializeLakitu(g, sharedRandom): bind the EXISTING seven-byte RNG by reference.
// activateLakitu(g,x,y,slot): stream $11, raw sprite origin (row*16+8).
// lakituFrenzySlot(g,slot,camera): only on an empty slot's frenzy parser branch.
// endLakituFrenzy(g): stream EndFrenzy ($18), not an area teardown.
// tickLakituTimer(g): once in the shared frame-timer bank, respecting TimerControl.
// stepLakituEnemy / drawLakituEnemy: shared normal-enemy dispatch and OAM queue.
// Optional g.lakitu.enemyPass(g,camera) supplies the level's lazy slot generator.
// No RNG step, seed, level stream, input movie, or ROM dependency lives here.

function isLakituEnemy(e) {return e.kind=="lakitu" || e.kind=="spiny";}
function isLakituArea(g) {return "lakitu" in g && g.lakitu.enabled && g.area=="main";}
function lakituSigned(n) {n=n&255;return n>=128?n-256:n;}

function initializeLakitu(g,sharedRandom) {
    if(sharedRandom.len()!=7) throw "Lakitu requires the shared seven-byte NMI RNG";
    for(local i=g.goombas.len()-1;i>=0;i-=1)
        if(isLakituEnemy(g.goombas[i])) g.goombas.remove(i);
    g.lakitu <- {enabled=true,random=sharedRandom,frenzy=0,timer=0,reappear=0,
        enemyPass=null,hard=isPrimaryHardMode(g)};
}

function lakituSlotActor(g,slot) {
    foreach(e in g.goombas) if(e.alive && e.awake && e.slot==slot) return e;
    return null;
}
function lakituSlotOccupied(g,slot) {
    if(lakituSlotActor(g,slot)!=null) return true;
    foreach(p in g.plants) if(p.active && p.awake && p.slot==slot) return true;
    if(usesGroundObjectRuntime(g)) foreach(s in groundObjectState(g).springs)
        if(s.active && s.slot==slot) return true;
    return false;
}

function makeLakituEnemy(g,kind,x,y,slot) {
    local e=makeEnemyAt(x.tofloat(),0,kind);
    e.y=y.tofloat();e.width=16.0;e.height=24.0;
    e.previousY=e.y;e.preparedY=e.y;e.displayY=e.y;
    e.previousHeight=24.0;e.preparedHeight=24.0;e.displayHeight=24.0;
    e.rawState <- 0;e.xSpeed <- 0;e.xForce <- 0;e.facing <- 2;
    if(!allocateEnemySlot(g,e,slot)) return null;
    e.xForce=floor((e.x-floor(e.x))*256).tointeger();e.x=floor(e.x);
    e.previousX=e.x;e.preparedX=e.x;e.displayX=e.x;
    local previousBox=null;
    if(usesGroundObjectRuntime(g) && "slotLakituBoxes" in groundObjectState(g))
        previousBox=groundObjectState(g).slotLakituBoxes[slot];
    e.fireCollision <- previousBox!=null?previousBox:{box=[0,0,1,1],visible=true};
    e.awake=true;e.vx=0.0;g.goombas.append(e);return e;
}

function activateLakitu(g,x,y,slot) {
    if(!isLakituArea(g) || g.lakitu.frenzy!=0 || lakituSlotOccupied(g,slot)) return null;
    local e=makeLakituEnemy(g,"lakitu",x,y,slot);
    if(e!=null) g.lakitu.reappear=0;
    return e;
}

function tickLakituTimer(g) {
    if(isLakituArea(g) && g.lakitu.timer>0) g.lakitu.timer-=1;
}

function lakituFrenzySlot(g,slot,camera) {
    if(!isLakituArea(g) || g.lakitu.frenzy!=18 || g.lakitu.timer!=0 ||
       slot>=5 || lakituSlotOccupied(g,slot)) return null;
    local s=g.lakitu;s.timer=128;
    local owner=null;
    for(local n=4;n>=0;n-=1) {
        local e=lakituSlotActor(g,n);
        if(e!=null && e.kind=="lakitu") {owner=e;break;}
    }
    if(owner==null) {
        s.reappear=(s.reappear+1)&255;
        if(s.reappear<7) return null;
        for(local n=4;n>=0;n-=1) if(!lakituSlotOccupied(g,n)) {
            local e=makeLakituEnemy(g,"lakitu",camera+255+32,32,n);
            if(e!=null) s.reappear=0;
            return e;
        }
        return null;
    }
    local playerY=(g.player.y-(g.player.big?0:16)).tointeger()&255;
    if(playerY<44 || owner.rawState!=0) return null;
    local e=makeLakituEnemy(g,"spiny",owner.x,((owner.y.tointeger()-8)&255),slot);
    if(e==null) return null;
    // Original computes random throw adjustments, then InitSmallBBox loses A.
    // X speed is ALWAYS zero, direction ALWAYS right. Do not repair this bug.
    e.rawState=5;e.state="egg";e.xSpeed=0;e.facing=1;e.nesYSpeed=-3;
    return e;
}

function endLakituFrenzy(g) {
    if(!("lakitu" in g)) return;
    foreach(e in g.goombas) if(e.alive && e.awake && e.kind=="lakitu") e.rawState=1;
    g.lakitu.frenzy=0;
}

function lakituChaseSpeed(e,playerX,playerSpeed,scroll) {
    // PlayerEnemyDiff uses a signed high byte, then an 8-bit absolute LOW byte.
    local diff=(e.x.tointeger()-playerX.tointeger())&65535,side=diff>=32768?1:0;
    local distance=side?(-(diff&255))&255:diff&255;
    if(distance>=60) {
        distance=60;
        if(side!=(e.nesYSpeed&255)) {
            if((e.nesYSpeed&255)!=0) {
                e.xSpeed=lakituSigned(e.xSpeed-1);
                if(e.xSpeed!=0) return e.xSpeed;
            }
            e.nesYSpeed=side;
        }
    }
    local index=0;
    if((playerSpeed&255)!=0 && scroll!=0) {
        index=1;
        if((playerSpeed&255)>=0x19 && scroll>=2) index=2;
        // LakituMoveDirection aliases Enemy_Y_Speed ($a0+x).
        if(e.nesYSpeed==0) index=0;
    }
    return [0x15,0x30,0x40][index]-((distance&60)>>2)-1;
}

function lakituGravity(e,force) {
    local sum=e.nesYDummy+e.nesYMoveForce;
    e.nesYDummy=sum&255;e.y+=e.nesYSpeed+(sum>>8);
    sum=e.nesYMoveForce+force;e.nesYMoveForce=sum&255;e.nesYSpeed=lakituSigned(e.nesYSpeed+(sum>>8));
    if(e.nesYSpeed>=3 && e.nesYMoveForce>=128) {e.nesYSpeed=3;e.nesYMoveForce=0;}
}
function lakituMoveX(e) {
    local sum=e.xForce+e.xSpeed*16,dx=floor(sum/256.0).tointeger();
    e.xForce=sum-dx*256;e.x=(e.x+dx+65536)%65536;
}
function moveLakitu(g,e,camera) {
    if(e.rawState&32) {lakituGravity(e,0x3d);return;}
    if(e.rawState!=0) {e.nesYSpeed=0;g.lakitu.frenzy=0;e.xSpeed=16;}
    else {
        g.lakitu.frenzy=18;
        e.xSpeed=lakituChaseSpeed(e,g.player.x,g.player.nesXSpeed,camera-g.cameraX);
    }
    e.facing=(e.nesYSpeed&1)?1:2;
    if(e.facing==2) e.xSpeed=lakituSigned(-e.xSpeed);
    lakituMoveX(e);
}

function turnSpiny(e) {e.xSpeed=lakituSigned(-e.xSpeed);e.facing=e.facing^3;e.vx=e.xSpeed/16.0*NES_FRAME_RATE;}
function spinyLand(e) {e.y=((e.y.tointeger()&~15)|8).tofloat();e.nesYSpeed=0;e.nesYMoveForce=0;e.grounded=true;}
function spinyBackground(g,e) {
    if((e.rawState&32) || (((e.y.tointeger()+62)&255)<68) || (e.y.tointeger()&255)<37) return;
    local col=floor((e.x+8)/16).tointeger(),row=floor((e.y+24)/16).tointeger();
    local solid=isSolidAt(g,col,row),phase=e.y.tointeger()&15;
    if(solid && phase>=8 && phase<13) {
        if(e.rawState==2) {e.intervalTimer=0;e.rawState=3;spinyLand(e);return;}
        if(e.rawState==1 || e.rawState==5) {
            e.facing=1;e.xSpeed=isPrimaryHardMode(g)?12:8;
            if((g.nesFrameCounter&7)!=0 && e.x>=g.player.x) turnSpiny(e);
            spinyLand(e);e.rawState=0;
            return;
        }
        if(e.rawState>=3) return;
    } else {
        local states=[1,1,2,2,2,5];
        if(e.rawState<6) e.rawState=states[e.rawState];
        e.grounded=false;
    }
    // Block-buffer side probes: left +0/right +16, Y +20.
    local side=e.x+(e.facing==1?16:0);
    if(e.y>=32 && isSolidAt(g,floor(side/16).tointeger(),floor((e.y+20)/16).tointeger())) turnSpiny(e);
}
function moveSpiny(g,e) {
    if((e.rawState&32) || e.rawState==1 || e.rawState==2 || e.rawState==5)
        lakituGravity(e,e.rawState==5?0x20:0x3d);
    else if(e.rawState>=3) {
        if(e.intervalTimer==0) {
            e.rawState=0;e.facing=(g.nesFrameCounter&1)+1;
            e.xSpeed=e.facing==1?(g.lakitu.hard?12:8):(g.lakitu.hard?-12:-8);
        }
        return;
    }
    lakituMoveX(e);
}

function defeatLakituEnemy(g,e,cause="fireball",scoreControl=-1) {
    if(!e.alive || !e.awake || (e.rawState&32)) return false;
    if(e.kind=="spiny" && cause=="stomp") {hurtPlayer(g,e);return false;}
    local originalFacing=e.facing;
    e.y-=2;e.grounded=false;e.rawState=(e.rawState&0xf0)|2;
    e.nesYSpeed=-3;e.facing=e.x>=g.player.x?1:2;e.xSpeed=e.facing==1?16:-16;
    if(cause=="stomp") {
        e.facing=originalFacing;
        e.rawState=32;e.nesYSpeed=0;e.nesYMoveForce=0;e.xSpeed=0;
        g.player.nesYSpeed=-3;g.player.vy=-3.0*NES_FRAME_RATE;g.player.grounded=false;
    } else if(cause!="block") e.rawState=(e.rawState&31)|32;
    e.state=(e.rawState&32)?"flipped":"stunned";
    e.vx=e.xSpeed/16.0*NES_FRAME_RATE;e.vy=e.nesYSpeed*NES_FRAME_RATE;
    if(scoreControl<0) scoreControl=cause=="stomp"?5:(cause=="block"?1:2);
    awardStomp(g,e,scoreControl);emitSound(g,cause=="stomp"?"stomp":"kick");return true;
}

function lakituEnemyBox(e,previous=false) {
    local x=floor(previous?e.previousX:e.x),y=floor(previous?e.previousY:e.y);
    return e.kind=="lakitu"?[x+2,y+9,13,13]:[x+3,y+14,11,7];
}
function lakituBoxOverlap(a,b) {return overlaps(a[0],a[1],a[2],a[3],b[0],b[1],b[2],b[3]);}
function lakituCombatBox(e,previous=false) {
    if(isLakituEnemy(e)) return lakituEnemyBox(e,previous);
    local x=floor(previous?e.previousX:e.x),y=floor(previous?e.previousY:e.y);
    local koopa=e.kind=="koopa",shell=koopa && (e.state=="shell" || e.state=="shellMoving");
    return [x+(koopa?2:3),y-(shell?10:0)+(koopa?8:4),koopa?13:11,koopa?25:7];
}
function lakituCollisionVisible(e,camera) {
    local relative=(e.x.tointeger()-camera.tointeger())&65535;
    if(relative>=32768) relative-=65536;
    return relative>-8 && relative<256 && e.y>=-8 && e.y<240;
}
function cacheLakituCollision(g,e,camera) {
    local box=lakituEnemyBox(e);
    local left=box[0]-camera,right=left+box[2]-1;
    if(left<0) left=0;if(right<0) right=0;
    if(left>255) left=255;if(right>255) right=255;
    box[0]=left;box[2]=right-left+1;
    e.fireCollision={box=box,visible=lakituCollisionVisible(e,camera)};
    if(usesGroundObjectRuntime(g) && e.slot>=0) {
        if(!("slotLakituBoxes" in groundObjectState(g))) groundObjectState(g).slotLakituBoxes <- array(5,null);
        groundObjectState(g).slotLakituBoxes[e.slot]=e.fireCollision;
    }
}
function collideLakituPlayer(g,e,camera) {
    if((e.rawState&32) || (g.nesFrameCounter&1)!=0 || g.state!="playing" || g.player.dead) return;
    if(!lakituCollisionVisible(e,camera)) return;
    local p=g.player,tall=p.big && !p.crouching;
    local box=[floor(p.x)+(tall?2:3),floor(p.y)+(tall?8:4),tall?13:11,tall?25:13];
    local contact=lakituBoxOverlap(box,lakituEnemyBox(e));
    if(!contact) {e.playerContact=false;return;}
    if(p.starTimer>0) {defeatLakituEnemy(g,e,"star");return;}
    if(e.playerContact) return;
    e.playerContact=true;
    local stomp=p.nesYSpeed>0 || p.y-(p.big?0:16)+12<e.y;
    if(stomp) defeatLakituEnemy(g,e,"stomp");
    else {
        if(e.kind=="spiny" && p.nesYSpeed<=0 && p.invulnerable<=0 &&
           (p.x>=e.x?e.facing==2:e.facing==1)) turnSpiny(e);
        hurtPlayer(g,e);
    }
}
function collideLakituFireball(g,e,f) {
    if(!e.alive || !e.awake || (e.rawState&32) || (g.nesFrameCounter&1)!=0) return false;
    local camera=projectedEnemyCameraX(g);
    // ProcessFireballs precedes RunNormalEnemies. Its comparison uses the
    // preceding enemy pass's RELATIVE bounding box, including prior scroll.
    if(!e.fireCollision.visible) return false;
    if(!lakituBoxOverlap(e.fireCollision.box,[floor(f.x)-camera,floor(f.y),9,9])) return false;
    defeatLakituEnemy(g,e,"fireball");explodeFireball(f);return true;
}

function retireLakituEnemy(g,e) {
    e.erasedSlot=e.slot;e.erasedDisplayFrames=2;e.alive=false;e.awake=false;
    if(usesGroundObjectRuntime(g) && e.slot>=0 && "releasedSlots" in groundObjectState(g))
        groundObjectState(g).releasedSlots[e.slot]=true;
    releaseEnemySlot(e,g);
}
function lakituOffscreen(e,camera) {
    // CPY #$0d leaves carry set for both IDs. Preserve SBC/ADC carry chain.
    local left=camera.tointeger()-72;
    local right=camera.tointeger()+255+72+(camera.tointeger()>=72?1:0);
    return ((e.x.tointeger()-left)&65535)>=32768 ||
        (((e.x.tointeger()-right)&65535)<32768 && e.rawState!=5);
}
function stepLakituEnemy(g,e,camera=null) {
    if(camera==null) camera=projectedEnemyCameraX(g);
    e.previousX=e.x;e.previousY=e.y;e.previousHeight=24.0;
    e.previousFacing=e.facing==1?1:-1;e.previousGraphicsVisible=e.alive && e.awake;
    local stopped=g.player.dead || g.player.transformFrames>0;
    e.previousGfxFrame=(e.rawState&32)?2:(e.kind=="lakitu"?
        (g.lakitu.timer<16?1:0):(!stopped && e.intervalTimer<5 && (g.nesFrameCounter&8)==0?1:0));
    e.queuedState=e.rawState==5?"egg":e.state;
    // Renderer erases actors below page 1 before the physics dispatch.
    if(e.y>=256) {retireLakituEnemy(g,e);return;}
    cacheLakituCollision(g,e,camera);
    if(!stopped) {
        if(e.kind=="spiny") spinyBackground(g,e);
        if(e.kind=="spiny") updateNormalEnemyCollisions(g,e);
        collideLakituPlayer(g,e,camera);
        if(!g.player.dead && g.player.transformFrames<=0) {
            if(e.kind=="lakitu") moveLakitu(g,e,camera);else moveSpiny(g,e);
        }
    }
    e.state=(e.rawState&32)?"flipped":(e.rawState==5?"egg":(e.rawState>=2?"stunned":(e.rawState==1?"falling":"walking")));
    e.vx=e.xSpeed/16.0*NES_FRAME_RATE;e.vy=e.nesYSpeed*NES_FRAME_RATE;
    if(usesGroundObjectRuntime(g) && e.slot>=0) {
        groundObjectState(g).slotXFractions[e.slot]=e.xForce/256.0;
        rememberWorld21EnemyMotion(g,e);
    }
    if(lakituOffscreen(e,camera)) retireLakituEnemy(g,e);
}

function loadLakituAssets() {
    if("lakitu" in assets) return;
    local a={};
    foreach(kind in ["lakitu","spiny","egg"]) for(local dir=1;dir<=2;dir+=1)
        for(local phase=0;phase<3;phase+=1) {
            local name=kind+"-"+dir+"-"+phase,path="assets/lakitu/"+name,cells=[];
            local texture=loadTexture(path+".png");
            for(local n=0;n<6;n+=1) cells.append(loadTexture(path+"-cell-"+n+".png"));
            oamTextureCells[texture] <- {columns=2,rows=3,cells=cells};a[name] <- texture;
        }
    assets.lakitu <- a;
}
function drawLakituEnemy(g,e) {
    if(!isLakituArea(g) || !e.displayGraphicsVisible || (!e.alive && e.erasedDisplayFrames<=0)) return;
    local slot=e.slot>=0?e.slot:e.erasedSlot;
    oamBase=usesGroundObjectRuntime(g)?world21ShuffledOamOffset(g,0x30+slot*24):0x30+slot*24;
    local kind=e.displayState=="egg"?"egg":e.kind,dir=e.displayFacing>0?1:2;
    screenOamTexture(assets.lakitu[kind+"-"+dir+"-"+e.displayGfxFrame],
        e.displayX-visualCameraX(g),e.displayY+1,16,24);
}

function lakituRamRow(e) {
    return [e.kind=="lakitu"?17:18,e.rawState,e.x.tointeger(),e.y.tointeger(),
        e.xSpeed&255,e.nesYSpeed&255,e.xForce,e.nesYMoveForce,e.nesYDummy,e.facing,e.slot];
}
