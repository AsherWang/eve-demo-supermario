// NTSC SMB ProcessCannons ($33), independently scheduled after normal enemies.
// The caller owns the NMI RNG and advances it once per frame, including freezes.
// initializeCannons(g,rng,map,firstColumn=0): bind, clear area RAM, parse 24 columns.
// parseCannonColumn(g,task): after scrolling, at parser tasks 7/3.
// processCannons(g,camera): AFTER normal enemies/misc, BEFORE OAM staging.
// Actors live in g.goombas for shared slot allocation; skip ordinary movement,
// block, shell, fireball and enemy collision dispatch for kind=="cannonBullet".
function isCannonBullet(e) {return e.kind=="cannonBullet";}
function isCannonArea(g) {return "cannons" in g && g.cannons.enabled && g.area=="main";}
function initializeCannons(g,random,metatiles,firstColumn=0) {
    if(random.len()!=7) throw "Cannons require the shared seven-byte NMI RNG";
    for(local i=g.goombas.len()-1;i>=0;i-=1) if(isCannonBullet(g.goombas[i])) g.goombas.remove(i);
    g.cannons <- {enabled=true,random=random,map=metatiles,offset=0,
        pages=array(6,0),xs=array(6,0),ys=array(6,0),timers=array(6,0),
        hard=false,parserColumn=firstColumn+22,slotMotion=array(5,null)};
    for(local c=firstColumn;c<firstColumn+24;c+=1) registerCannonColumn(g,c);
}
function rememberCannonSlotMotion(g,e) {
    if(!isCannonArea(g) || e.slot<0 || e.slot>=5) return;
    local speed="xSpeed" in e?e.xSpeed:floor(e.vx/NES_FRAME_RATE*16).tointeger();
    local dir="facing" in e?e.facing:(e.vx<0?2:(e.vx>0?1:0));
    g.cannons.slotMotion[e.slot]={speed=speed,dir=dir,timer="frameTimer" in e?e.frameTimer:0};
}
function rememberCannonSlots(g) {
    if(!isCannonArea(g)) return;
    foreach(e in g.goombas) if(e.alive && e.awake) rememberCannonSlotMotion(g,e);
    foreach(p in g.plants) if(p.active && p.awake && p.slot>=0)
        g.cannons.slotMotion[p.slot]={speed=p.direction,dir=0,timer=0};
    if(usesGroundObjectRuntime(g)) foreach(p in groundObjectState(g).springs) if(p.active && p.slot>=0)
        g.cannons.slotMotion[p.slot]={speed=p.y.tointeger()&255,dir=0,timer=0};
}
function registerCannonColumn(g,column) {
    local s=g.cannons;
    if(column<0 || column>=s.map.len()) return;
    foreach(row,meta in s.map[column]) if(meta==0x64) {
        local n=s.offset;s.pages[n]=(column>>4)&255;s.xs[n]=(column*16)&255;
        s.ys[n]=(row+2)*16;s.offset=(n+1)%6;
        // Terrain parsing overwrites coordinates, NOT the old cannon timer.
    }
}
function parseCannonColumn(g,task) {
    if(!isCannonArea(g)) return;
    if(task==7) g.cannons.parserColumn=floor(g.cameraX/32).tointeger()*2+22;
    if(task==7 || task==3) registerCannonColumn(g,g.cannons.parserColumn+(task==3?1:0));
}
function cannonSlotActor(g,slot) {
    foreach(e in g.goombas) if(e.alive && e.awake && e.slot==slot) return e;
    return null;
}
function cannonSlotOccupied(g,slot) {
    if(cannonSlotActor(g,slot)!=null) return true;
    foreach(p in g.plants) if(p.active && p.awake && p.slot==slot) return true;
    if(usesGroundObjectRuntime(g)) foreach(p in groundObjectState(g).springs)
        if(p.active && p.slot==slot) return true;
    return false;
}
function cannonFrozen(g) {
    return g.player.dead || g.player.transformFrames>0 ||
        (usesGroundObjectRuntime(g) && "masterTimer" in groundObjectState(g) && groundObjectState(g).masterTimer>0);
}
function makeCannonBullet(g,n,slot) {
    local s=g.cannons,e=makeEnemyAt((s.pages[n]*256+s.xs[n]).tofloat(),0,"cannonBullet");
    // ProcessCannons writes only flag/id/state/box/X/Y. Physics bytes survive reuse.
    if(!allocateEnemySlot(g,e,slot)) return null;
    e.xForce <- floor((e.x-floor(e.x))*256).tointeger();e.x=floor(e.x);
    if(usesGroundObjectRuntime(g) && "slotYRegisters" in groundObjectState(g)) {
        local r=groundObjectState(g).slotYRegisters[slot];
        if(r!=null) {e.nesYSpeed=r.speed;e.nesYMoveForce=r.force;e.nesYDummy=r.dummy;}
    }
    e.y=((s.ys[n]-8)&255).tofloat();e.height=24.0;e.width=16.0;e.awake=true;
    e.fireCollision <- {box=[0,0,1,1],visible=false};
    e.rawState <- 0;e.xSpeed <- 0;e.facing <- 0;e.frameTimer <- 0;
    local retained=s.slotMotion[slot];
    if(retained!=null) {e.xSpeed=retained.speed;e.facing=retained.dir;e.frameTimer=retained.timer;}
    e.previousX=e.x;e.preparedX=e.x;e.displayX=e.x;
    e.previousY=e.y;e.preparedY=e.y;e.displayY=e.y;
    e.previousHeight=24.0;e.preparedHeight=24.0;e.displayHeight=24.0;
    e.previousBehind <- false;e.preparedBehind <- false;e.displayBehind <- false;
    g.goombas.append(e);return e;
}
function retireCannonBullet(g,e) {
    e.erasedSlot=e.slot;e.erasedDisplayFrames=2;e.alive=false;e.awake=false;
    e.previousGraphicsVisible=false;releaseEnemySlot(e,g);
}
function defeatCannonBullet(g,e,stomp=true) {
    e.y-=2;e.rawState=stomp?32:34;e.state="flipped";e.nesYSpeed=0;e.nesYMoveForce=0;e.xSpeed=0;
    if(!stomp) {e.nesYSpeed=-3;e.xSpeed=e.x>=g.player.x?16:-16;}
    awardStomp(g,e,2);emitSound(g,stomp?"stomp":"kick");
    if(stomp) {g.player.nesYSpeed=-3;g.player.vy=-3.0*NES_FRAME_RATE;g.player.grounded=false;}
}
function collideCannonFireball(g,e,f) {
    if(!e.alive || !e.awake || (e.rawState&32) || (g.nesFrameCounter&1)!=0 ||
       !("fireCollision" in e) || !e.fireCollision.visible) return false;
    local camera=projectedEnemyCameraX(g);
    if(!lakituBoxOverlap(e.fireCollision.box,[floor(f.x)-camera,floor(f.y),9,9])) return false;
    defeatCannonBullet(g,e,false);explodeFireball(f);return true;
}
function collideCannonPlayer(g,e,camera) {
    local p=g.player;
    if((e.rawState&32) || (g.nesFrameCounter&1)!=0 || g.state!="playing" || p.dead ||
       !lakituCollisionVisible(e,camera) || p.y-(p.big?0:16)>=224) return;
    local tall=p.big && !p.crouching;
    local hit=overlaps(floor(p.x)+(tall?2:3),floor(p.y)+(tall?8:4),tall?13:11,tall?25:13,
        e.x+3,e.y+14,11,7);
    if(!hit) {e.playerContact=false;return;}
    if(p.starTimer>0) {defeatCannonBullet(g,e,false);return;}
    if(e.playerContact) return;e.playerContact=true;
    if(p.nesYSpeed>0 || ((p.y-(p.big?0:16)+12).tointeger()&255)<(e.y.tointeger()&255) || ("stompTimer" in p && p.stompTimer>0))
        defeatCannonBullet(g,e);
    else hurtPlayer(g,e);
}
function stepCannonBullet(g,e,camera) {
    // OffscreenBoundsCheck precedes motion; signed 16-bit wrap is intentional.
    if(lakituOffscreen(e,camera)) {retireCannonBullet(g,e);return;}
    if(!cannonFrozen(g)) {
        if(e.rawState==0) {
            local rel=e.x-camera;
            if(rel<=-16 || rel>=256) {retireCannonBullet(g,e);return;}
            local diff=(e.x.tointeger()-g.player.x.tointeger())&65535;
            e.facing=diff>=32768?1:2;e.xSpeed=e.facing==1?24:-24;
            // PlayerEnemyDiff's high-byte SBC leaves carry set on the right.
            if(((diff+40+(diff<32768?1:0))&255)<80) {retireCannonBullet(g,e);return;}
            e.rawState=1;e.frameTimer=10;emitSound(g,"blast");
        }
        if(e.rawState&32) lakituGravity(e,0x3d);
        lakituMoveX(e);
    }
    cacheLakituCollision(g,e,camera); // $33 uses the same $09 box as Spiny.
    collideCannonPlayer(g,e,camera);
    // Unlike ordinary walkers, BulletBillHandler moves and collides BEFORE gfx.
    e.previousX=e.x;e.previousY=e.y;e.previousHeight=24.0;
    e.previousFacing=e.facing==1?1:-1;e.previousGraphicsVisible=e.y<256;
    e.previousBehind=e.frameTimer>0;e.queuedState=e.state;
    e.vx=e.xSpeed/16.0*NES_FRAME_RATE;e.vy=e.nesYSpeed*NES_FRAME_RATE;
    if(usesGroundObjectRuntime(g) && e.slot>=0) {
        groundObjectState(g).slotXFractions[e.slot]=e.xForce/256.0;rememberWorld21EnemyMotion(g,e);
    }
    if(e.y>=256) retireCannonBullet(g,e);
}
function tickCannonFrameTimers(g) {
    if(!isCannonArea(g) || cannonFrozen(g)) return;
    foreach(e in g.goombas) if(isCannonBullet(e) && e.alive && e.frameTimer>0) e.frameTimer-=1;
}
function processCannons(g,camera=null) {
    if(!isCannonArea(g)) return;
    if(camera==null) camera=projectedEnemyCameraX(g);
    rememberCannonSlots(g);local s=g.cannons;
    for(local slot=2;slot>=0;slot-=1) {
        local e=cannonSlotActor(g,slot);
        if(!cannonSlotOccupied(g,slot)) {
            local n=s.random[slot+1]&(s.hard?7:15);
            if(n<6 && s.pages[n]!=0) {
                if(s.timers[n]!=0) s.timers[n]-=1;
                else if(!cannonFrozen(g)) {
                    s.timers[n]=14;makeCannonBullet(g,n,slot);continue;
                }
            }
        }
        if(e!=null && isCannonBullet(e)) stepCannonBullet(g,e,camera);
    }
}
function loadCannonAssets() {
    if("cannons" in assets) return;
    local a={};
    for(local dir=1;dir<=2;dir+=1) {
        local path="assets/cannons/bullet-"+dir,t=loadTexture(path+".png"),cells=[];
        for(local n=0;n<6;n+=1) cells.append(loadTexture(path+"-cell-"+n+".png"));
        oamTextureCells[t] <- {columns=2,rows=3,cells=cells};a[dir] <- t;
    }
    assets.cannons <- a;
}
function drawCannonBullet(g,e) {
    if(!e.displayGraphicsVisible || (!e.alive && e.erasedDisplayFrames<=0)) return;
    loadCannonAssets();oamBase=world21OamOffset(g,e.slot>=0?e.slot:e.erasedSlot);
    screenOamTexture(assets.cannons[e.displayFacing>0?1:2],e.displayX-visualCameraX(g),e.displayY,16,24);
}
