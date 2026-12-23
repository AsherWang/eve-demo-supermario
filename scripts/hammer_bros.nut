// NTSC SMB ID $05. Explicit opt-in; no fixture or ROM dependency at runtime.
function isHammerBrosArea(g) {
    return (isWorld31(g) || isWorld52(g) || isWorld71(g) || isWorld83(g)) && g.area=="main" && "hammerBros" in g && g.hammerBros.enabled;
}

function initializeHammerBros(g, enemyStream) {
    // Remove only actors owned by an earlier initialization of this module.
    for(local i=g.goombas.len()-1;i>=0;i-=1)
        if(g.goombas[i].kind=="hammerBro") g.goombas.remove(i);
    g.hammerBros <- {enabled=(isWorld31(g) || isWorld52(g) || isWorld71(g) || isWorld83(g)), enemies=[],
        hammers=array(9,null), random=[0xa5,0,0,0,0,0,0],
        slotJumpTimers=array(5,0), miscMoveForce=array(9,0), miscDummy=array(9,0),
        externalRandom=false, hard=isPrimaryHardMode(g), miscAvailable=null, oamOffset=null,
        integrated=false, preparedHammers=[], displayHammers=[]};
    if(!g.hammerBros.enabled) return;
    local page=0;
    for(local i=0;i<enemyStream.len() && enemyStream[i]!=255;) {
        local a=enemyStream[i],b=enemyStream[i+1],row=a&15;
        if(b&128) page+=1;
        if(row==15 && !(b&128)) {page=b&63;i+=2;continue;}
        if(row==14) {i+=3;continue;}
        if(row<14 && (b&63)==5 && (!(b&64) || isWorld71(g) || isWorld83(g) || isPrimaryHardMode(g))) {
            local e=makeEnemy(page*16+(a>>4),row,"hammerBro");
            // x/y are the original sprite-object origin, not the hitbox.
            e.y=(row*16+8).tofloat();e.height=24.0;e.width=16.0;
            e.previousY=e.y;e.preparedY=e.y;e.displayY=e.y;
            e.hbState <- 0;e.jumpTimer <- 0;e.throwTimer <- 0;
            e.frameTimer <- 0;e.facing <- -1;e.xForce <- 0;
            e.xSpeed <- 0;e.intervalTimer=0x80;
            g.hammerBros.enemies.append(e);g.goombas.append(e);
        }
        i+=2;
    }
}

function hammerBrosAdvanceRandom(bytes) {
    local carry=((bytes[0]^bytes[1])&2)!=0?1:0;
    for(local i=0;i<7;i+=1) {
        local next=bytes[i]&1;bytes[i]=(bytes[i]>>1)|(carry<<7);carry=next;
    }
}

function hammerBrosGravity(e,force,maximum) {
    local sum=e.nesYDummy+e.nesYMoveForce;
    e.nesYDummy=sum&255;e.y+=e.nesYSpeed+(sum>>8);
    sum=e.nesYMoveForce+force;e.nesYMoveForce=sum&255;e.nesYSpeed+=sum>>8;
    if(e.nesYSpeed>=maximum && e.nesYMoveForce>=128) {
        e.nesYSpeed=maximum;e.nesYMoveForce=0;
    }
}

function spawnHammerBroHammer(g,e) {
    local s=g.hammerBros,r=s.random[1],slot=r&7;
    if(slot==0) slot=r&8;
    if(s.hammers[slot]!=null) return false;
    // Misc slots 0..2 alias enemy OAM slot 4; 3..8 alias reserved slots 5/6.
    local alias=4+(slot/3).tointeger();
    foreach(other in g.goombas)
        if(other.alive && other.awake && other.slot==alias) return false;
    if(s.miscAvailable!=null && !s.miscAvailable(slot,alias)) return false;
    s.hammers[slot]={owner=e,state=0x90,x=e.x+2,y=e.y-10,
        xSpeed=0,nesYSpeed=0,
        nesYMoveForce=(isWorld71(g) || isWorld83(g))?s.miscMoveForce[slot]:0,
        nesYDummy=(isWorld71(g) || isWorld83(g))?s.miscDummy[slot]:0,contact=false,
        prevBox=null};
    e.hbState=e.hbState|8;return true;
}

function defeatHammerBro(g,e,cause="fireball",scoreControl=6,deferBlockVisual=true) {
    if(!e.alive || (e.hbState&32)) return false;
    local prevHbState=e.hbState;
    e.hbState=32;e.state="flipped";e.grounded=false;
    e.nesYMoveForce=0;e.nesYSpeed=0;e.xSpeed=0;
    if(cause=="stomp") parityRecordEvent(g,"gameplay","enemy_stomp",",\"enemy\":\"hammerBro\",\"enemy_state\":\"walking\"");
    if(cause!="stomp") e.y-=2;
    local savedCam=g.cameraX;
    if(isWorld52(g) || isWorld71(g) || isWorld83(g)) g.cameraX=hammerBrosProjectedCamera(g);
    awardStomp(g,e,scoreControl);
    g.cameraX=savedCam;
    emitSound(g,cause=="stomp"?"stomp":"kick");
    if(cause=="stomp") e.y-=2;
    if(cause!="stomp") {
        e.nesYSpeed=cause=="block"?-4:-3;
        e.xSpeed=e.x>=g.player.x?16:-16;
        if(cause=="block" && deferBlockVisual && (isWorld52(g) || isWorld71(g) || isWorld83(g))) {e.pendingFacing <- e.xSpeed<0?-1:1;e.blockDefeatDelay <- {y=e.y+2,hbState=prevHbState};}
        else e.facing=e.xSpeed<0?-1:1;
    }
    e.vx=e.xSpeed/16.0*NES_FRAME_RATE;e.vy=e.nesYSpeed*NES_FRAME_RATE;
    if(cause=="stomp") {
        g.player.nesYSpeed=-3;g.player.vy=-3.0*NES_FRAME_RATE;
        g.player.grounded=false;
    }
    return true;
}

function hammerBrosPlayerOverlap(g,x,y,w,h) {
    local p=g.player;
    return overlaps(x,y,w,h,p.x,p.y,p.width,p.height);
}

function collideHammerBro(g,e) {
    if((e.hbState&32) || !e.alive || g.state!="playing" || g.player.dead) return;
    // Fireballs are moved by the shared integrator; ordinary fireball enemy
    // collision must skip hammerBro and delegate here after movement.
    foreach(f in g.fireballs) {
        if(f.active && !f.exploding && overlaps(e.x+4,e.y+4,8,24,f.x,f.y,8,8)) {
            defeatHammerBro(g,e,"fireball");explodeFireball(f);return;
        }
    }
    if((g.nesFrameCounter&1)!=0) return;
    local contact=(isWorld52(g) || isWorld71(g) || isWorld83(g))?world52HammerBroContact(g,e):hammerBrosPlayerOverlap(g,e.x+4,e.y+4,8,24);
    if(!contact) {e.playerContact=false;return;}
    if(g.player.starTimer>0) {defeatHammerBro(g,e,"star");return;}
    if(e.playerContact) return;
    e.playerContact=true;
    if(g.player.nesYSpeed>0) defeatHammerBro(g,e,"stomp");
    else hurtPlayer(g,e);
}

function hammerBroCanThrow(x,cameraX) {
    // GetEnemyOffscreenBits: (horizontalBits >> 4) & $0c must be zero.
    // ScreenRight_X_Pos is camera+255. The left edge itself is masked;
    // the rightmost eight pixels are masked, not the full 16-pixel actor.
    local relative=x.tointeger()-cameraX.tointeger();
    return relative>0 && relative<=247;
}

function hammerBrosProjectedCamera(g) {
    local camera=g.cameraX,p=g.player;
    // This module runs inside updateGoombas, before updateCamera commits scroll.
    if(g.hammerBros.integrated && p.nesXScroll>0 && !p.scrollSideCollisionTimer) {
        local position=p.previousX-camera;
        if(position>=80) {
            local scroll=p.nesXScroll;
            if(position<112 && scroll>=2) scroll-=1;
            camera+=scroll;
        }
    }
    return camera;
}

function stepHammerBro(g,e,cameraX=null) {
    if(cameraX==null) cameraX=g.cameraX;
    local s=g.hammerBros,frame=g.nesFrameCounter;
    e.previousX=e.x;e.previousY=("blockDefeatDelay" in e)?e.blockDefeatDelay.y:e.y;e.previousHeight=24.0;
    e.previousFacing=e.facing;e.previousGraphicsVisible=e.awake && e.alive;
    if("pendingFacing" in e) {e.facing=e.pendingFacing;delete e.pendingFacing;}
    local gfxHbState=("blockDefeatDelay" in e)?e.blockDefeatDelay.hbState:e.hbState;
    e.previousGfxFrame=((gfxHbState&8)!=0?2:0)+
        ((gfxHbState==0 || (gfxHbState&8)!=0) && (frame&8)==0?1:0);
    e.queuedState=("blockDefeatDelay" in e)?"walking":e.state;
    if("blockDefeatDelay" in e) delete e.blockDefeatDelay;
    if(e.frameTimer>0) e.frameTimer-=1;
    if(!(e.hbState&32)) {
        // HammerBroBGColl: ignore platforms until EnemyFrameTimer expires.
        local footCol=floor((e.x+8)/16).tointeger(),footRow=floor((e.y+24)/16).tointeger();
        local supported=isSolidAt(g,footCol,footRow);
        if((isWorld71(g) || isWorld83(g)) && supported && e.frameTimer==0 && g.bump.active && g.bump.frame>=1 && g.bump.frame<=14 &&
           footCol==g.bump.tx && footRow==g.bump.ty) {
            defeatHammerBro(g,e,"block",6,false);
        } else if(supported && e.frameTimer==0) {
            e.hbState=e.hbState&0x88;e.y=((e.y.tointeger()&~15)|8).tofloat();
            e.nesYSpeed=0;e.nesYMoveForce=0;e.grounded=true;
            local side=e.facing>0?e.x+16:e.x;
            if(isSolidAt(g,floor(side/16).tointeger(),floor((e.y+12)/16).tointeger())) {
                e.nesYSpeed=-6;e.hbState=e.hbState|1;
                e.frameTimer=32;e.jumpTimer=s.random[e.slot+1]|0xc0;
                if(s.integrated && e.slot>=0) s.slotJumpTimers[e.slot]=e.jumpTimer;
            }
        } else {e.hbState=e.hbState|1;e.grounded=false;}
        collideHammerBro(g,e);
    }
    if(!(e.hbState&32)) {
        if(s.integrated && e.slot>=0) e.jumpTimer=s.slotJumpTimers[e.slot];
        if(e.jumpTimer==0) {
            if((e.hbState&7)!=1) {
                local mask=0,speed=-6;
                if(e.y<128) {
                    speed=-3;
                    if(e.y<112) mask=1;
                    else if((s.random[e.slot+1]&1)==0) speed=-6;
                }
                e.nesYSpeed=speed;e.hbState=e.hbState|1;
                e.frameTimer=s.hard && (mask&s.random[e.slot+2])!=0?0x37:0x20;
                e.jumpTimer=s.random[e.slot+1]|0xc0;
                if(s.integrated && e.slot>=0) s.slotJumpTimers[e.slot]=e.jumpTimer;
            }
        } else {
            e.jumpTimer-=1;
            if(s.integrated && e.slot>=0) s.slotJumpTimers[e.slot]=e.jumpTimer;
            // Enemy processing follows this frame's scroll in the ROM.
            if(hammerBroCanThrow(e.x,cameraX)) {
                if(e.throwTimer==0) {
                    e.throwTimer=s.hard?0x1c:0x30;
                    if(!spawnHammerBroHammer(g,e)) e.throwTimer-=1;
                } else e.throwTimer-=1;
            }
        }
        e.xSpeed=(frame&64)!=0?-4:4;
        e.facing=e.x>=g.player.x?-1:1;
        if(e.facing<0 && e.intervalTimer==0) e.xSpeed=-8;
    }
    if((e.hbState&7)!=0 || (e.hbState&32)) hammerBrosGravity(e,0x3d,3);
    local sum=e.xForce+e.xSpeed*16;
    local dx=floor(sum/256.0).tointeger();e.xForce=sum-dx*256;e.x+=dx;
    e.vx=e.xSpeed/16.0*NES_FRAME_RATE;e.vy=e.nesYSpeed*NES_FRAME_RATE;
    if(!s.integrated) {
        e.displayX=e.x;e.displayY=e.y;e.displayFacing=e.facing;
        e.displayGfxFrame=e.previousGfxFrame;
    } else if(e.slot>=0) {
        groundObjectState(g).slotXFractions[e.slot]=e.xForce/256.0;
        rememberWorld21EnemyMotion(g,e);
    }
    // Hammer Bro and Piranha share the carry-sensitive left bound.
    if(e.x<world21PlantLeftBound(cameraX) || e.y>=256) {
        e.erasedSlot=e.slot;e.erasedDisplayFrames=2;
        e.alive=false;e.awake=false;releaseEnemySlot(e,s.integrated?g:null);
    }
}

function updateHammerBroProjectiles(g) {
    local s=g.hammerBros,cameraX=hammerBrosProjectedCamera(g);
    local frozen=isWorld83(g) && (g.player.dead || g.player.transformFrames>0);
    if(s.integrated) {s.displayHammers=s.preparedHammers;s.preparedHammers=[];}
    for(local i=0;i<9;i+=1) {
        local h=s.hammers[i];if(h==null) continue;
        local phase=h.state&127,oldX=h.x,oldY=h.y;
        if(!frozen) {
            if(phase>=2) {
                if(phase==2) {
                    h.nesYSpeed=-2;h.xSpeed=h.owner.facing;
                    h.owner.hbState=h.owner.hbState&~8;
                }
                h.state-=1;h.x=h.owner.x+2;h.y=h.owner.y-10;
            } else {
                hammerBrosGravity(h,0x10,4);h.x+=h.xSpeed;
                s.miscMoveForce[i]=h.nesYMoveForce;s.miscDummy[i]=h.nesYDummy;
                if(g.state=="playing" && !g.player.dead && (g.nesFrameCounter&1)!=0 && h.x>=g.cameraX && h.x+8<=g.cameraX+256 && h.y>=0) {
                    local contact=false;
                    if(isWorld83(g) && "prevBox" in h && h.prevBox!=null) {
                        local p=g.player,small=!p.big || p.crouching,canonical=p.y-(small?16:0);
                        local px=floor(p.x).tointeger()-cameraX.tointeger();
                        local left=px+(small?3:2),right=px+(small?13:14);
                        local top=floor(canonical).tointeger()+(small?20:8),bottom=floor(canonical).tointeger()+32;
                        contact=h.prevBox.relX<=right && h.prevBox.relX+8>=left && h.prevBox.y<=bottom && h.prevBox.y+8>=top;
                    } else {
                        contact=(isWorld52(g) || isWorld71(g) || isWorld83(g))?world52HammerContact(g,oldX,oldY):hammerBrosPlayerOverlap(g,h.x,h.y,8,8);
                    }
                    if(contact && !h.contact) {
                        h.xSpeed=-h.xSpeed;
                        if(g.player.starTimer<=0) hurtPlayer(g);
                    }
                    h.contact=contact;
                }
            }
            if(isWorld83(g)) h.prevBox={relX=floor(h.x).tointeger()-cameraX.tointeger(),y=floor(h.y).tointeger()};
        }
        // DrawHammer nullifies Misc_State when Misc_OffscreenBits & $fc is
        // nonzero, hiding BOTH cells even if one still overlaps the viewport.
        if(!hammerBroCanThrow(h.x,cameraX) || h.y>=224) s.hammers[i]=null;
        else if(s.integrated && h.y>=-8) s.preparedHammers.append({slot=i,x=h.x,y=h.y,
            frame=(!frozen && (h.state&127)==1)?((g.nesFrameCounter>>2)&3):0});
    }
}

function updateHammerBros(g) {
    if(!isHammerBrosArea(g) || g.state!="playing" || g.player.dead || g.player.transformFrames>0) return;
    local s=g.hammerBros;
    if(!s.externalRandom) hammerBrosAdvanceRandom(s.random);
    foreach(e in s.enemies) {
        if(!e.alive) continue;
        if(!e.awake) {
            if(e.x<g.cameraX-56) {e.alive=false;continue;}
            if(e.x>g.cameraX+256) continue;
            if(!allocateEnemySlot(g,e)) continue;
            e.awake=true;e.intervalTimer=s.hard?0x50:0x80;
        }
        stepHammerBro(g,e);
    }
    updateHammerBroProjectiles(g);
}

function loadHammerBrosTexture(name,rows) {
    local path="assets/hammer-bros/"+name,texture=loadTexture(path+".png"),cells=[];
    for(local cell=0;cell<rows*2;cell+=1)
        cells.append(loadTexture(path+"-cell-"+cell+".png"));
    oamTextureCells[texture] <- {columns=2,rows=rows,cells=cells};return texture;
}

function loadHammerBrosAssets() {
    if("hammerBros" in assets) return;
    local a={bros=[],hammers=[]};
    for(local direction=0;direction<2;direction+=1) {
        local frames=[];
        for(local frame=0;frame<4;frame+=1) frames.append(loadHammerBrosTexture(
            "bro-"+direction+"-"+frame,3));
        a.bros.append(frames);
    }
    a.dead <- [];
    for(local direction=0;direction<2;direction+=1) a.dead.append(loadHammerBrosTexture(
        "bro-dead-"+direction,3));
    for(local frame=0;frame<4;frame+=1) {
        local cells=[];
        for(local cell=0;cell<2;cell+=1) {
            local tex=loadTexture("assets/hammer-bros/hammer-"+frame+"-sprite-"+cell+".png");
            oamTextureCells[tex] <- {columns=1,rows=1,cells=[tex]};cells.append(tex);
        }
        a.hammers.append(cells);
    }
    assets.hammerBros <- a;
}

function drawHammerBro(g,e) {
    if(!isHammerBrosArea(g)) return;
    if(g.hammerBros.integrated) {
        if(!e.displayGraphicsVisible || (!e.alive && e.erasedDisplayFrames<=0)) return;
    } else if(!e.alive || !e.awake) return;
        local slot=e.slot>=0?e.slot:e.erasedSlot;
        oamBase=g.hammerBros.oamOffset!=null?g.hammerBros.oamOffset(0x30+slot*24):0x30+slot*24;
        local direction=e.displayFacing<0?0:1;
        local dead=g.hammerBros.integrated?e.displayState=="flipped":(e.hbState&32)!=0;
        local texture=dead?assets.hammerBros.dead[direction]:
            assets.hammerBros.bros[direction][e.displayGfxFrame];
        screenOamTexture(texture,e.displayX-visualCameraX(g),e.displayY+1,16,24);
}

function drawHammerBroProjectiles(g) {
    if(!isHammerBrosArea(g)) return;
    local s=g.hammerBros,objects=s.integrated?s.displayHammers:s.hammers;
    foreach(index,h in objects) if(h!=null) {
        local slot=s.integrated?h.slot:index;
        local frame=s.integrated?h.frame:((h.state&127)==1?(g.nesFrameCounter>>2)&3:0);
        local offset=0x90+slot*8;
        offset=g.hammerBros.oamOffset!=null?g.hammerBros.oamOffset(offset):offset;
        // DrawHammer adds the second table offset to the FIRST cell coordinate.
        local xs=[[4,4],[0,8],[4,4],[0,8]],ys=[[0,8],[4,4],[0,8],[4,4]];
        for(local cell=0;cell<2;cell+=1) {
            oamBase=(offset+cell*4)&255;
            screenOamTexture(assets.hammerBros.hammers[frame][cell],
                h.x-visualCameraX(g)+xs[frame][cell],h.y+ys[frame][cell]+1,8,8);
        }
    }
}

function drawHammerBros(g,behind) {
    if(behind || !isHammerBrosArea(g)) return;
    foreach(e in g.hammerBros.enemies) drawHammerBro(g,e);
    drawHammerBroProjectiles(g);
}
