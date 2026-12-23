// World 5-2 water branch; independent mutable state and original map streams.
dofile("scripts/generated/world52_water_map.nut");
function world52WaterWhirlpoolData() {
    local holes=[],page=0;
    for(local i=2;i+1<ROM_WORLD_5_2_WATER_AREA.len();i+=2) {
        local first=ROM_WORLD_5_2_WATER_AREA[i],second=ROM_WORLD_5_2_WATER_AREA[i+1];
        if(first==0xfd) break;
        if(second&128) page+=1;
        local row=first&15,value=second&127;
        if(row==13 && !(value&64)) {page=value&31;continue;}
        if(row==12 && value<16)
            holes.append({left=(page*16+(first>>4)-1)*16,length=(value+2)*16});
    }
    return holes;
}

function world52WaterVerticalDelta(p,gravity,maximum) {
    local position=p.nesYDummy+p.nesYMoveForce;
    p.nesYDummy=position&255;
    local dy=p.nesYSpeed+(position>>8);
    local velocity=p.nesYMoveForce+gravity;
    p.nesYMoveForce=velocity&255;p.nesYSpeed+=velocity>>8;
    if(p.nesYSpeed>=maximum && p.nesYMoveForce>=128) {
        p.nesYSpeed=maximum;p.nesYMoveForce=0;
    }
    return dy;
}

function updateWorld52WaterWhirlpools(g) {
    local p=g.player;p.swimWhirlpool <- false;
    if(p.dead || g.state!="playing") return;
    for(local i=g.world52Water.whirlpools.len()-1;i>=0;i-=1) {
        local hole=g.world52Water.whirlpools[i];
        if(p.x<hole.left || p.x>hole.left+hole.length) continue;
        // WhirlpoolProcessing runs after player graphics/background collision.
        // Its second gravity integration uses $10 and a downward limit of 1.
        // Pipe-area scheduling already advances to the ROM game-pass counter.
        // Apply the horizontal pull on its odd passes only.
        if(g.nesFrameCounter&1) {
            if(p.x>hole.left+hole.length/2) p.x-=1;
            else if(p.collisionBits&1) p.x+=1;
        }
        p.swimWhirlpool=true;
        p.y+=world52WaterVerticalDelta(p,16,1);
        return;
    }
}

function world52WaterTileTexture(g,tx,ty) {
    if(ty<2) return null;
    local meta=ROM_WORLD_5_2_WATER_METATILES[tx][ty-2];
    if(meta==0xc3) {
        foreach(coin in g.levelCoins)
            if(coin.x==tx*16 && coin.y==ty*16 && !coin.active &&
                !("visualErasePending" in coin && coin.visualErasePending)) return assets.world22.metatiles[0x87];
        return assets.world22.coins[g.displayColorPhase];
    }
    return assets.world22.metatiles[meta];
}

function beginWorld52WaterSwim(g) {
    local p=g.player;
    if(!p.grounded && p.swimTimer==0 && p.nesYSpeed<0) return;
    p.swimTimer=32;p.nesYDummy=0;
    p.nesYMoveForce=p.swimWhirlpool?0:128;
    p.nesYSpeed=p.swimWhirlpool?-1:-2;
    p.swimGravity=p.swimWhirlpool?4:13;
    p.fallForce=p.swimWhirlpool?9:10;
    p.jumpOriginY=p.y;p.grounded=false;
    if(p.y-(p.big?0:16)<20) p.nesYSpeed=0;
    emitSound(g,"stomp");
}

function updateWorld52WaterSwimming(g,dt) {
    local p=g.player;
    p.wasGrounded <- p.grounded;
    if(p.swimTimer>0) p.swimTimer-=1;
    if(g.input.jumpQueued) beginWorld52WaterSwim(g);
    local direction=(g.input.right?1:0)-(g.input.left?1:0);
    // GetPlayerAnimSpeed runs in the water movement handler, including in air.
    // GetPlayerAnimSpeed compares raw direction bits: no horizontal input (0)
    // equals an unset MovingDir (0), even when B alone is held. The shared
    // signed-direction adapter currently maps unset to left; avoid that false
    // skid/reset while stationary. No friction is applied in this source path.
    if(direction==0 && p.movingDir==0 && p.nesXSpeed==0) {
        p.playerAnimTimerSet=7;p.runningSpeed=0;
    } else updateNesHorizontalPhysics(g,p,direction);
    if(direction!=0) p.facing=direction;
    local dx=nesHorizontalDelta(p);
    p.nesXScroll=dx;p.vx=dx/dt;
    local movement=p.nesXSpeed>0?1:(p.nesXSpeed<0?2:0);
    movePlayerX(g,p,dt);
    if(p.vx==0 && dx!=0) {p.nesXSpeed=0;p.nesXForce=0;p.nesXMoveForce=0;}
    if(movement!=0) p.movingDir=movement;
    p.vx=p.nesXSpeed*3.75;
    if(p.grounded) {
        // PlayerMovement selects ground handling before the background foot
        // probe. Walking off a ledge starts swimming on the following pass.
        p.vy=0;
        if(playerHasFootSupport(g,p)) {p.nesYSpeed=0;p.nesYMoveForce=0;}
        else p.grounded=false;
    }
    else {
        p.grounded=false;
        if(p.nesYSpeed>=0 || (!(g.input.jumpDown && p.swimPreviousA) &&
            ((p.jumpOriginY-p.y).tointeger()&255)>=1)) p.swimGravity=p.fallForce;
        if(p.y-(p.big?0:16)<20) p.swimGravity=24;
        local dy=world52WaterVerticalDelta(p,p.swimGravity,4);
        p.vy=dy/dt;movePlayerY(g,p,dt,p.nesYSpeed>=0);
        if(p.vy==0 && (dy!=0 || p.headCollision)) {
            p.nesYSpeed=p.headCollision?p.headCollisionSpeed:0;
            if(!p.headCollision) p.nesYMoveForce=0;
        } else p.vy=p.nesYSpeed*NES_FRAME_RATE;
    }
    p.swimPreviousA=g.input.jumpDown;
    if(p.x<=g.cameraX) {p.x=g.cameraX;if(p.nesXSpeed<0) {p.nesXSpeed=0;p.vx=0;}}
    if(p.y>LOGICAL_HEIGHT+32) killPlayer(g);
    handlePlayerBackgroundSides(g,p);
    if(g.input.fireQueued && p.fire && !p.dead && p.y-(p.big?0:16)<208)
        spawnFireball(g);
}

function updateWorld52WaterBubbles(g, tickTimer=true) {
    local state=g.world52Water,p=g.player;
    state.displayOamPhase=state.oamPhase;state.oamPhase=(state.oamPhase+1)%3;
    if(tickTimer && state.bubbleTimer>0) state.bubbleTimer-=1;
    for(local slot=2;slot>=0;slot-=1) {
        local b=state.bubbles[slot],bit=state.random[slot+1]&1;
        b.drawX=b.x;b.drawY=b.y;
        if(b.y==248) {
            if(state.bubbleTimer>0) continue;
            // LSR facing direction leaves carry set on the right: ADC adds 9.
            b.x=p.x+(p.facing>0?9:0);b.y=(p.y-(p.big?0:16)+8).tointeger();
            state.bubbleTimer=bit?32:64;
        }
        local sum=b.force-(bit?80:255);b.force=sum&255;
        if(sum<0) b.y=(b.y-1)&255;
        if(b.y<32) b.y=248;
    }
}

function drawWorld52WaterBubbles(g) {
    if(g.player.y-(g.player.big?0:16)>=256) return;
    for(local slot=2;slot>=0;slot-=1) {
        local b=g.world52Water.bubbles[slot];
        oamBase=slot==0?0x24:world52WaterOamOffset(g,slot==1?0xf8:0xfc);
        if(b.drawY!=248) screenOamTexture(assets.world22.bubble,b.drawX-visualCameraX(g),b.drawY+1,8,8);
    }
}

function parseWorld52WaterAreaColumn(g,task) {
    if(!isWorld52Water(g) || (task!=7 && task!=3)) return;
    local column=floor(g.cameraX/32).tointeger()*2+(task==7?22:23);
    if(column in g.world52Water.scrollColumns) return;
    g.world52Water.scrollColumns[column] <- true;
    local page=0,data=ROM_WORLD_5_2_WATER_AREA;
    for(local i=2;i+1<data.len();i+=2) {
        local a=data[i],b=data[i+1],row=a&15,value=b&127;
        if(a==253) break;if(b&128) page+=1;
        if(row==13 && !(value&64)) {page=value&31;continue;}
        if(row==13 && (value==0x46 || value==0x47) && page*16+(a>>4)==column)
            g.world52Water.scrollLocked=!g.world52Water.scrollLocked;
    }
}

function world52WaterOamOffset(g,baseOffset) {
    local offsets=[0,0x58,0xa0];local value=baseOffset+offsets[g.world52Water.displayOamPhase];
    return value>=256?(value+0x28)&255:value;
}

// Water enemy state is separate from terrain and the land-walker integrator.
function world52WaterBlooperSpawns() {
    local result=[],page=0,data=ROM_WORLD_5_2_WATER_ENEMIES;
    for(local i=0;i<data.len() && data[i]!=255;) {
        local a=data[i],b=data[i+1],row=a&15;
        if(b&128) page+=1;
        if(row==15 && !(b&128)) {page=b&63;i+=2;continue;}
        if(row==14) {i+=3;continue;}
        if((b&63)==7 || (b&63)==0x27)
            result.append({x=(page*16+(a>>4))*16,y=row*16+8,hard=(b&64)!=0,id=b&63});
        i+=2;
    }
    return result;
}

function world52WaterFrenzyData() {
    local result={},page=0,data=ROM_WORLD_5_2_WATER_AREA;
    for(local i=2;i+1<data.len();i+=2) {
        local a=data[i],b=data[i+1],row=a&15,value=b&127;
        if(a==253) break;if(b&128) page+=1;
        if(row==13 && !(value&64)) {page=value&31;continue;}
        if(row==13 && (value==0x49 || value==0x4a))
            result[page*16+(a>>4)] <- value==0x49;
    }
    return result;
}

function world52WaterAdvanceRandom(bytes) {
    local carry=((bytes[0]^bytes[1])&2)!=0?1:0;
    for(local i=0;i<7;i+=1) {
        local next=bytes[i]&1;bytes[i]=(bytes[i]>>1)|(carry<<7);carry=next;
    }
}

function stepWorld52WaterBlooper(e,frame,randomByte,playerX,playerY,playerDirection,hardMode=false) {
    if((randomByte&(hardMode?3:63))==0) {
        if(e.slot&1) e.direction=playerDirection;
        else e.direction=e.x>=playerX?2:1;
    }
    if(e.phase&2) {
        // The preceding LSR sets carry to zero for phase 2, retained by ADC.
        if(e.timer==0 && ((e.y+16)&255)>=playerY) e.phase=0;
        else if(!(frame&1)) e.y=(e.y+1)&255;
    } else if((frame&7)==0) {
        e.force=(e.force+((e.phase&1)?-1:1))&255;e.speed=e.force;
        if(!(e.phase&1) && e.force==2) e.phase+=1;
        else if((e.phase&1) && e.force==0) {e.phase+=1;e.timer=2;}
    }
    local y=(e.y-e.force)&255;
    if(y>=32) e.y=y;
    e.x+=e.direction==1?e.speed:-e.speed;
}

function initializeWorld52WaterEnemies(g) {
    g.world52Water.spawns <- world52WaterBlooperSpawns();g.world52Water.spawnCursor <- 0;
    g.world52Water.enemies <- array(5,null);
    g.world52Water.random <- g.world52Random;
    g.world52Water.frenzyQueue <- null;g.world52Water.frenzy <- false;g.world52Water.frenzyTimer <- 0;g.world52Water.heightMask <- 0;
    g.world52Water.frenzyColumn <- -1;g.world52Water.frenzyCommands <- world52WaterFrenzyData();
    // Backloading parses the checkpoint screen without revisiting earlier
    // area columns. Restore the last fish-generator command already consumed
    // by that initial screen, while retaining the normal entrance timing.
    if(g.cameraX>0) {
        local columns=[];
        foreach(column,enabled in g.world52Water.frenzyCommands) columns.append(column);
        columns.sort();
        foreach(column in columns) if(column<g.cameraX/16+24) {
            g.world52Water.frenzy=g.world52Water.frenzyCommands[column];
            g.world52Water.frenzyColumn=column;
        }
    }
    // Checkpoint parsing skips source commands left of the loaded screen.
    while(g.world52Water.spawnCursor<g.world52Water.spawns.len() &&
        g.world52Water.spawns[g.world52Water.spawnCursor].x<g.cameraX+255)
        g.world52Water.spawnCursor+=1;
}

function updateWorld52WaterEnemies(g, advanceRandom=false) {
    local state=g.world52Water,p=g.player;
    if(advanceRandom) world52WaterAdvanceRandom(state.random);
    if(p.dead || p.transformFrames>0) return;
    updateWorld52WaterBubbles(g);
    updateWorld52WaterFireballHits(g);
    local camera=g.cameraX;
    if(!state.scrollLocked && p.nesXScroll>0 && !p.scrollSideCollisionTimer && p.preparedRelX>=80) {
        local scroll=p.nesXScroll;if(p.preparedRelX<112 && scroll>=2) scroll-=1;
        camera+=scroll;
    }
    local frame=g.nesFrameCounter&255;
    if(state.frenzyTimer>0) state.frenzyTimer-=1;
    // Task 6 parses the first column in each 32-pixel parser batch, 22
    // columns ahead of the camera. The next actor pass consumes its queue.
    if(g.vramAreaParserTask==6) {
        local column=floor(g.cameraX/32).tointeger()*2+22;
        if(column!=state.frenzyColumn && column in state.frenzyCommands) {
            state.frenzyColumn=column;
            local present=false;foreach(actor in state.enemies) if(actor!=null && actor.kind=="frenzy") present=true;
            if(!present || !state.frenzyCommands[column]) state.frenzyQueue=state.frenzyCommands[column];
        }
    }
    for(local slot=0;slot<5;slot+=1) {
        local e=state.enemies[slot];
        if(e==null) {
            if((g.vramAreaParserTask&7)==7) continue;
            if(state.frenzyQueue!=null) {
                state.frenzy=state.frenzyQueue;state.frenzyQueue=null;
                // ChkEnemyFrenzy sets Enemy_Flag before initialization. A water
                // generator in slots 3/4 cannot become a fish, but retains its slot.
                if(state.frenzy && slot>=3) {
                    state.enemies[slot]={kind="frenzy",slot=slot,x=floor((camera+303)/16)*16.0,y=0,phase=0,timer=0,dead=false};continue;
                }
                if(!state.frenzy) continue;
            }
            local spawn=state.spawnCursor<state.spawns.len()?state.spawns[state.spawnCursor]:null;
            local fish=spawn==null || spawn.x>camera+303;
            if(fish) {
                if(!state.frenzy || state.frenzyTimer>0 || slot>=3) continue;
                if(state.heightMask==255) state.heightMask=0;
                local height=state.random[slot]&7;
                while(state.heightMask&(1<<height)) height=(height+1)&7;
                state.heightMask=state.heightMask|(1<<height);
                spawn={x=camera+287,y=[64,48,144,80,32,96,160,112][height]+8};
                state.frenzyTimer=32;
            } else if(spawn.x<camera+255 || (spawn.hard && !isPrimaryHardMode(g))) {state.spawnCursor+=1;continue;}
            if(!fish && spawn.id==0x27) {
                state.enemies[slot]={kind="platform",slot=slot,x=spawn.x+12.0,y=spawn.y-8.0,
                    previousY=spawn.y-8.0,previousX=spawn.x+12.0,direction=1,verticalDummy=0,
                    previousVisible=false,drawVisible=true,dead=false};
                state.spawnCursor+=1;continue;
            }
            e={kind=fish?"cheep":"blooper",slot=slot,x=spawn.x.tofloat(),y=spawn.y,
                speed=0,force=0,phase=0,timer=0,direction=2,
                previousX=spawn.x.tofloat(),previousY=spawn.y,
                displayX=spawn.x.tofloat(),displayY=spawn.y,displayFrame=1,
                preparedX=spawn.x.tofloat(),preparedY=spawn.y,preparedFrame=1,
                dead=false,nesYSpeed=0,nesYMoveForce=0,nesYDummy=0};
            e.id <- fish?(state.random[slot]>=170?10:11):7;
            e.xForce <- 0;e.fishDummy <- 0;
            e.fishDirection <- state.random[slot]&16;e.originY <- spawn.y;
            state.enemies[slot]=e;if(!fish) state.spawnCursor+=1;
            continue; // InitEnemyObject does not run movement on the allocation pass.
        }
        if(e.kind=="frenzy") continue;
        if(e.kind=="platform") {
            stepWorld52WaterPlatform(g,e);
            if(e.x<=camera-73 || e.x>=camera+328) state.enemies[slot]=null;
            continue;
        }
        if(e.timer>0 && g.intervalTimerControl==20) e.timer-=1;
        e.displayX=e.preparedX;e.displayY=e.preparedY;e.displayFrame=e.preparedFrame;
        e.previousX=e.x;e.previousY=e.y;
        e.preparedX=e.x;e.preparedY=e.y;e.preparedFrame=e.kind=="blooper"?(e.timer==1?0:1):((frame&8)!=0?0:1);
        if(e.dead) {
            e.y+=world52WaterVerticalDelta(e,0x0f,2);
            if(e.y>255) {state.enemies[slot]=null;continue;}
        } else {
            // SmallEnemyBoundingBox $09: [3,14,13,20]. Water contact hurts;
            // descending onto a squid must never execute the land stomp path.
            local py=p.y-(p.big?0:16);
            if(g.state=="playing" && !(frame&1) && e.x>=camera && e.x<camera+256 &&
                overlaps(p.x+(p.big?2:3),py+(p.big?8:20),p.big?13:11,p.big?25:13,
                    e.previousX+3,e.previousY+14,11,7)) {
                if(p.starTimer>0) defeatWorld52WaterEnemy(g,e);
                else {hurtPlayer(g,e);if(p.dead || p.transformFrames>0) return;}
            }
            if(e.dead) e.y+=world52WaterVerticalDelta(e,0x0f,2);
            else if(e.kind=="blooper") stepWorld52WaterBlooper(e,frame,state.random[slot+1],p.x,
                (p.y-(p.big?0:16)).tointeger()&255,p.movingDir,isWorld62(g) || isPrimaryHardMode(g));
            else stepWorld52WaterCheep(e,isPrimaryHardMode(g));
        }
        if(e.x<camera-73 || e.x>=camera+328) state.enemies[slot]=null;
    }
}

function drawWorld52WaterEnemies(g) {
    drawWorld52WaterBubbles(g);
    for(local slot=4;slot>=0;slot-=1) {
        local e=g.world52Water.enemies[slot];if(e==null || e.kind=="frenzy") continue;
        oamBase=world52WaterOamOffset(g,0x30+slot*24);
        if(e.kind=="platform") {
            if(e.previousVisible) {
                local baseX=e.x-visualCameraX(g);
                if(isWorld62(g)) {
                    for(local i=0;i<4;i+=1) {
                        local sx=baseX+i*8;
                        if(sx>0 && sx<256) screenOamTexture(assets.world62.platform8,sx,e.previousY+1,8,8,sx);
                    }
                } else if(isPrimaryHardMode(g)) {
                    screenOamTexture(narrowPlatformTexture(),baseX,e.previousY+1,32,8,baseX);
                } else {
                    screenOamTexture(assets.world13.platform,baseX,e.previousY+1,48,8,baseX);
                }
            }
            continue;
        }
        local frame=e.displayFrame;
        local texture=e.kind=="blooper"?assets.world22.bloopers[frame]:
            assets.world22.fish[e.id==11?1:0][frame];
        if(e.dead) texture=e.kind=="blooper"?assets.world22.deadBloopers[frame]:
            assets.world22.deadFish[e.id==11?1:0][frame];
        screenOamTexture(texture,e.displayX-visualCameraX(g),
            e.displayY+(e.kind=="blooper" && frame==1?3:0)+1,16,24);
    }
}

function defeatWorld52WaterEnemy(g,e) {
    if(e.dead) return;
    // SetStun uses -1 in water (land's -3 is not correct for swimming enemies).
    e.dead=true;e.y-=2;e.nesYSpeed=-1;e.nesYMoveForce=0;e.nesYDummy=0;
    awardScoreControl(g,2);emitSound(g,"kick");
}

// Shared updateFireballs has already advanced and checked terrain. Water actors
// live outside g.goombas; resolve their contact before their movement pass.
function updateWorld52WaterFireballHits(g) {
    if((g.nesFrameCounter+1)&1) return;
    foreach(fireball in g.fireballs) {
        if(!fireball.active || fireball.exploding) continue;
        for(local slot=4;slot>=0;slot-=1) {
            local e=g.world52Water.enemies[slot];
            if(e==null || e.kind=="platform" || e.kind=="frenzy" || e.dead || e.x<g.cameraX || e.x>=g.cameraX+256) continue;
            if(!overlaps(fireball.x,fireball.y,fireball.width,fireball.height,
                e.x+3,e.y+14,11,7)) continue;
            defeatWorld52WaterEnemy(g,e);explodeFireball(fireball);
            parityRecordEvent(g,"gameplay","fireball_enemy_hit",",\"enemy\":\""+e.kind+"\"");
            break;
        }
    }
}

function stepWorld52WaterCheep(e, hardMode=false) {
    local step=e.id==10?(hardMode?96:64):(hardMode?192:128);
    local sum=e.xForce-step;
    e.xForce=sum&255;if(sum<0) e.x-=1;
    if(e.slot<2) return;
    local downward=e.fishDirection>=16;
    sum=e.fishDummy+(downward?32:-32);e.fishDummy=sum&255;
    if(sum<0) e.y-=1;else if(sum>=256) e.y+=1;
    local delta=e.y-e.originY;
    if(abs(delta)>=15) e.fishDirection=delta<0?16:0;
}

function stepWorld52WaterPlatform(g,q) {
    local p=g.player;
    q.previousY=q.y;q.previousVisible=q.drawVisible;q.drawVisible=q.y<240;
    local small=!p.big || p.crouching,canonical=p.y-(small?16:0);
    local left=floor(p.x)+(small?3:2),right=floor(p.x)+(small?13:14);
    local top=floor(p.y)+(small?4:8),bottom=floor(p.y)+p.height,py=floor(q.y),px=floor(q.x);
    local riding=false;
    local pw=isPrimaryHardMode(g)?32:48;
    if(g.state=="playing" && !p.dead && canonical>-32 && canonical<208 && right>=px && left<=px+pw && bottom>=py && top<=py+13) {
        if(py+13-top<4 && p.nesYSpeed<0) {p.nesYSpeed=1;p.vy=60;}
        if(bottom-py<6 && p.nesYSpeed>=0) riding=true;
        else if(right-px<8) impedePlayerMove(g,p,1);
        else if(px+pw-left-1>=0 && px+pw-left-1<9) impedePlayerMove(g,p,2);
    }
    local force=q.verticalDummy+240;q.verticalDummy=force&255;
    q.y=((py.tointeger()+(force>>8))&255).tofloat();
    if(riding) {p.y=q.y-p.height;p.grounded=true;p.entranceFalling=false;p.nesYSpeed=0;p.nesYMoveForce=0;p.vy=0;}
}
