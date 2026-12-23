// World 7-3: bridge course (area $27) with SecondaryHardMode enabled:
// Flying Cheep-Cheep frenzy ($14), swimming Cheep ($0a), Green Koopa ($00),
// Red Koopa ($03), bouncing Green Paratroopa ($0e), and horizontal flying
// Green Paratroopa ($10).
dofile("scripts/generated/world73_data.nut");
dofile("scripts/generated/world73_map.nut");
dofile("scripts/generated/world73_oam.nut");

function isWorld73(g) {return g.world==7 && g.level==3;}

function initializeWorld73Parity(g) {
    // Offline first-control fixture only. Never call during a gameplay route.
    // Verified continuous-boot origin: frame 67, RAM FrameCounter=$1a.
    g.nesFrameCounter=0x1a;g.intervalTimerControl=1;g.gameTimerControl=23;
    g.player.movingDir=0;
    g.world73.random=[200,173,60,102,30,210,239];
}

function world73LevelDescriptor() {
    return {world=7,level=3,stage="world73",areaPointer=0x27,
        metatiles=ROM_WORLD_7_3_METATILES,blocks=ROM_WORLD_7_3_BLOCKS,
        enemies=ROM_WORLD_7_3_ENEMIES,entry={x=40,y=176},
        goal={flagColumn=225,castleColumn=229,starFlagColumn=232},checkpoint={page=7,cameraThreshold=1792},
        time=300,music="overworld",branches=[]};
}

function loadWorld73Assets() {
    if(assets==null) loadAssets();
    loadWorld43Assets();
    if("world73" in assets) return;
    foreach(entry in WORLD73_OAM_CELLS) {
        local found=false;
        foreach(existing in OAM_TEXTURE_CELLS) if(existing[0]==entry[0]) {found=true;break;}
        if(!found) OAM_TEXTURE_CELLS.append(entry);
    }
    local tiles={},coins=[],questions=[];
    foreach(column in ROM_WORLD_7_3_METATILES) foreach(meta in column)
        if(meta!=0 && !(meta in tiles)) tiles[meta] <- loadTexture("assets/world73/metatile-"+meta+".png");
    if(!(0xc4 in tiles)) tiles[0xc4] <- loadTexture("assets/world73/metatile-"+0xc4+".png");
    for(local i=0;i<6;i+=1) {
        coins.append(loadTexture("assets/world73/coin-"+i+".png"));
        questions.append(loadTexture("assets/world73/question-"+i+".png"));
    }
    local left=[],right=[],green=[],deadLeft=[],deadRight=[],deadGreen=[];
    local greenKoopaLeft=[],greenKoopaRight=[],redKoopaLeft=[],redKoopaRight=[];
    local greenParaLeft=[],greenParaRight=[];
    local greenShell=[],greenShellDead=[],redShell=[],redShellDead=[];
    for(local i=0;i<2;i+=1) {
        left.append(loadTexture("assets/world73/fish-"+i+"-left.png"));
        right.append(loadTexture("assets/world73/fish-"+i+"-right.png"));
        green.append(loadTexture("assets/world73/green-fish-"+i+".png"));
        deadLeft.append(loadTexture("assets/world73/fish-"+i+"-left-dead.png"));
        deadRight.append(loadTexture("assets/world73/fish-"+i+"-right-dead.png"));
        deadGreen.append(loadTexture("assets/world73/green-fish-"+i+"-dead.png"));
        greenKoopaLeft.append(loadTexture("assets/world73/green-koopa-"+i+"-left.png"));
        greenKoopaRight.append(loadTexture("assets/world73/green-koopa-"+i+"-right.png"));
        redKoopaLeft.append(loadTexture("assets/world73/red-koopa-"+i+"-left.png"));
        redKoopaRight.append(loadTexture("assets/world73/red-koopa-"+i+"-right.png"));
        greenParaLeft.append(loadTexture("assets/world73/green-paratroopa-"+i+"-left.png"));
        greenParaRight.append(loadTexture("assets/world73/green-paratroopa-"+i+"-right.png"));
        greenShell.append(loadTexture("assets/world73/green-shell-"+i+".png"));
        greenShellDead.append(loadTexture("assets/world73/green-shell-dead-"+i+".png"));
        redShell.append(loadTexture("assets/world73/red-shell-"+i+".png"));
        redShellDead.append(loadTexture("assets/world73/red-shell-dead-"+i+".png"));
    }
    assets.world73 <- {
        metatiles=tiles,coins=coins,questions=questions,
        left=left,right=right,green=green,
        deadLeft=deadLeft,deadRight=deadRight,deadGreen=deadGreen,
        greenKoopaLeft=greenKoopaLeft,greenKoopaRight=greenKoopaRight,
        redKoopaLeft=redKoopaLeft,redKoopaRight=redKoopaRight,
        greenParaLeft=greenParaLeft,greenParaRight=greenParaRight,
        greenShell=greenShell,greenShellDead=greenShellDead,
        redShell=redShell,redShellDead=redShellDead
    };
}

function world73FrenzyCommands() {
    local commands=[],data=ROM_WORLD_7_3_AREA,page=0;
    for(local i=2;i+1<data.len() && data[i]!=253;i+=2) {
        local a=data[i],b=data[i+1],v=b&127;
        if(b&128) page+=1;
        if((a&15)==13 && !(v&64)) {page=v&31;continue;}
        if((a&15)==13 && (v==0x48 || v==0x4a))
            commands.append({column=page*16+(a>>4),enabled=v==0x48});
    }
    return commands;
}

function startWorld73(g,page=0) {
    loadWorld73Assets();
    local d=world73LevelDescriptor();
    if(TILE_STRIDE<d.metatiles.len()) throw "World 7-3 requires TILE_STRIDE >= "+d.metatiles.len();
    local big=g.player.big,fire=g.player.fire;
    clearAreaObjects(g);g.platforms=[];g.plants=[];g.enterablePipes=[];g.sidePipeX=-1;
    g.world=7;g.level=3;g.stage="world73";g.area="main";g.areaWidth=d.metatiles.len();
    g.romBackgroundCollision=true;g.cameraX=page*256.0;g.displayCameraX=g.cameraX;
    local state={descriptor=d,baseTiles=[],enemies=array(5,null),random=[165,0,0,0,0,0,0],
        fractions=array(5,0),yDummies=array(5,0),ySpeeds=array(5,0),yForces=array(5,0),
        timer=0,frenzy=false,commands=world73FrenzyCommands(),commandCursor=0,
        oamPhase=0,preparedOamPhase=0,displayOamPhase=0,
        spawned=0,defeated=0,enemyCursor=0,enemyPage=0,enemyPageSelected=false,slot5YDummy=0};
    if("world73" in g) g.world73=state;else g.world73 <- state;
    for(local x=0;x<g.areaWidth;x+=1) for(local row=0;row<13;row+=1) {
        local meta=d.metatiles[x][row],block=d.blocks[x][row];
        local tile=block==0?TILE_EMPTY:TILE_SOLID;
        if(meta==0x24 || meta==0x25 || meta==0xc2 || meta==0xc3) tile=TILE_EMPTY;
        if(meta==0x54) tile=TILE_GROUND;
        if(meta==0xc0) tile=TILE_QUESTION;
        if(meta==0xc1) tile=TILE_POWERUP_BLOCK;
        setTile(g,x,row+2,tile);
        if(meta==0xc2 || meta==0xc3)
            g.levelCoins.append({x=x*16.0,y=(row+2)*16.0,width=16.0,height=16.0,active=true});
    }
    state.baseTiles=clone g.tiles;
    g.flagX=d.goal.flagColumn*16.0;g.castleX=d.goal.castleColumn*16.0;
    g.flagY=48.0;g.preparedFlagY=48.0;g.displayFlagY=48.0;g.flagScoreAge=-1;
    g.castleFlagVisible=false;g.preparedCastleFlagY=144.0;g.displayCastleFlagY=144.0;
    g.fireworks=[];g.endLevelScrollLocked=false;
    resetPlayerForArea(g,page*256+40,176);g.player.big=big;g.player.fire=fire;
    g.player.height=big?32.0:16.0;g.player.grounded=true;g.player.entranceFalling=false;
    g.player.fallForce=0x28;
    g.state="playing";g.stateTimer=0.0;g.checkpointPage=page;
    g.time=300;g.displayTime=300;g.gameTimerControl=23;g.hurryActive=false;
    g.soundEvents.append("resume_music");
    while(state.commandCursor<state.commands.len() && state.commands[state.commandCursor].column<page*16+24) {
        state.frenzy=state.commands[state.commandCursor].enabled;state.commandCursor+=1;
    }
}

function drawWorld73Background(g) {screenRect(0,0,256,240,146.0/255,144.0/255,1.0);}

function world73FlagStep(g) {
    local sum=g.world73.slot5YDummy+0xff;
    g.world73.slot5YDummy=sum&255;
    return 1.0+(sum>=256?1.0:0.0);
}

function world73TileTexture(g,tx,ty,tile) {
    if(ty<2 || ty>=15 || tx<0 || tx>=g.areaWidth) return null;
    local meta=ROM_WORLD_7_3_METATILES[tx][ty-2];
    if(meta==0 || meta==0x24 || meta==0x25 || meta==0xc2 || meta==0xc3) return null;
    if(tile!=g.world73.baseTiles[tileIndex(tx,ty)]) {
        if(tile==TILE_USED) return assets.world73.metatiles[0xc4];
        return tileTexture(g,tile);
    }
    if(meta==0xc0 || meta==0xc1) return assets.world73.questions[g.displayColorPhase%6];
    return meta in assets.world73.metatiles?assets.world73.metatiles[meta]:null;
}

function drawWorld73MovingBlock(g) {
    if(!g.bump.active || g.bump.frame<=1 || g.bump.frame>=16) return;
    local offsets=[-1,-3,-5,-6,-6,-7,-7,-7,-6,-5,-4,-3,-1,1,0];
    local index=g.bump.frame-2;if(index>=offsets.len()) index=offsets.len()-1;
    worldTexture(g,assets.world73.metatiles[0xc4],g.bump.tx*16.0,g.bump.ty*16.0+offsets[index],16,16);
}

function world73AdvanceRandom(bytes) {
    local carry=((bytes[0]^bytes[1])&2)!=0?1:0;
    for(local i=0;i<7;i+=1) {local next=bytes[i]&1;bytes[i]=(bytes[i]>>1)|(carry<<7);carry=next;}
}

function world73EnemyKind(id) {
    if(id==0x00) return "green_koopa";
    if(id==0x03) return "red_koopa";
    if(id==0x0e) return "green_paratroopa";
    if(id==0x10) return "fly_paratroopa";
    if(id==0x0a) return "cheep";
    return "flying_cheep";
}

function world73MakeEnemy(s,slot,id,x,y,speed,direction,nesYSpeed,nesYMoveForce,stateRaw) {
    return {kind=world73EnemyKind(id),id=id,slot=slot,x=x,y=y,previousX=x,previousY=y,
        displayX=x,displayY=y,preparedX=x,preparedY=y,
        displayFrame=0,preparedFrame=0,displayDead=false,preparedDead=false,
        displayId=id,preparedId=id,displayDir=direction,preparedDir=direction,
        displayState=stateRaw,preparedState=stateRaw,displayInterval=0,preparedInterval=0,
        speed=speed,direction=direction,nesYSpeed=nesYSpeed,nesYMoveForce=nesYMoveForce,
        nesYDummy=s.yDummies[slot],stateRaw=stateRaw,intervalTimer=0,
        collisionMask=0,playerCollided=false,shellChain=0,
        dead=false,alive=true,age=0};
}

function spawnWorld73Fish(g,slot) {
    local s=g.world73,p=g.player,r=s.random;
    s.timer=[16,96,32,72][r[slot+1]&3];
    // SecondaryHardMode ($06cc=1) raises the flying Cheep-Cheep cap from 3 to 4 slots ($c4bc).
    if(slot>=4) return;
    local seed=r[slot]&3;
    local group=p.nesXSpeed==0?0:((p.nesXSpeed&255)<0x19?4:8);
    local index=group+seed;
    local randomIndex=(r[slot+1]&3)!=0?(r[slot+2]&15):index;
    local speed=[14,5,6,14,28,32,16,12,30,34,24,20][index],direction=1;
    local offsetIndex=p.nesXSpeed==0?randomIndex:index;
    if(p.nesXSpeed==0 && (offsetIndex&2)) {speed=-speed;direction=2;}
    local offset=[128,48,64,128,48,80,80,112,32,64,128,160,112,64,144,104][offsetIndex];
    local x=floor(p.x).tointeger()+((offsetIndex&2)?offset:-offset);
    s.enemies[slot]=world73MakeEnemy(s,slot,20,x,248,speed,direction,-5,0,0);
    s.ySpeeds[slot]=-5;s.yForces[slot]=0;
    s.spawned+=1;
}

function consumeWorld73EnemyCommand(g,slot,camera) {
    local s=g.world73,d=ROM_WORLD_7_3_ENEMIES;
    while(s.enemyCursor<d.len() && d[s.enemyCursor]!=255) {
        local a=d[s.enemyCursor],b=d[s.enemyCursor+1];
        if((b&128) && !s.enemyPageSelected) {s.enemyPage+=1;s.enemyPageSelected=true;}
        if((a&15)==15 && !s.enemyPageSelected) {
            s.enemyPage=b&63;s.enemyPageSelected=true;s.enemyCursor+=2;continue;
        }
        local x=s.enemyPage*256+(a&240);
        if(x>=camera+255 && x>=(floor((camera+303)/16).tointeger()*16)+1) return false;
        s.enemyCursor+=2;s.enemyPageSelected=false;
        if(x<camera+255) return true;
        local id=b&63;
        local y=(a&15)*16+8;
        local walkMag=isPrimaryHardMode(g)?12:8;
        if(id==0x00) {
            s.enemies[slot]=world73MakeEnemy(s,slot,0x00,x,y,-walkMag,2,0,0,0);
            s.ySpeeds[slot]=0;s.yForces[slot]=0;
        } else if(id==0x03) {
            s.enemies[slot]=world73MakeEnemy(s,slot,0x03,x,y,-walkMag,2,0,0,1);
            s.ySpeeds[slot]=0;s.yForces[slot]=0;
        } else if(id==0x0e) {
            // InitJumpingKoopa does NOT call InitVStf: Y_Speed, Y_MoveForce, YMF_Dummy are preserved.
            s.enemies[slot]=world73MakeEnemy(s,slot,0x0e,x,y,-walkMag,2,s.ySpeeds[slot],s.yForces[slot],0);
        } else if(id==0x10) {
            s.enemies[slot]=world73MakeEnemy(s,slot,0x10,x,y,0,2,0,0,0);
            s.ySpeeds[slot]=0;s.yForces[slot]=0;
        } else if(id==0x0a) {
            s.enemies[slot]=world73MakeEnemy(s,slot,0x0a,x,y,s.random[slot]&16,2,0,y,0);
            s.ySpeeds[slot]=0;s.yForces[slot]=y;
        } else {
            throw "Unsupported World 7-3 enemy ID "+id;
        }
        return true;
    }
    return false;
}

function world73ImposeGravity(e,gravity,maximum) {
    local sum=e.nesYDummy+e.nesYMoveForce;
    e.y+=e.nesYSpeed+(sum>>8);e.nesYDummy=sum&255;
    local velocity=e.nesYMoveForce+gravity;
    e.nesYMoveForce=velocity&255;e.nesYSpeed+=velocity>>8;
    if(e.nesYSpeed>=maximum && e.nesYMoveForce>=128) {e.nesYSpeed=maximum;e.nesYMoveForce=0;}
}

function stepWorld73Fish(e,gravity=13,maximum=5) {
    world73ImposeGravity(e,gravity,maximum);
    if(!e.dead) {
        local reference=ROM_WORLD_7_3_FISH_Y_REFERENCE[e.nesYMoveForce>>4];
        local delta=(e.y-reference)&255;if(delta>=128) delta=256-delta;
        if(delta<8) e.nesYMoveForce=(e.nesYMoveForce+16)&255;
    }
}

function world73MoveHoriz(s,slot,e,signedSpeed) {
    local sum=s.fractions[slot]+(signedSpeed<<4);
    e.x+=sum>>8;s.fractions[slot]=sum&255;
}

function world73BoundBox(e) {
    if(e.id==0x0a || e.id==0x14) return {x=e.x+3,y=e.y+14,w=11,h=7};
    // BBoxCtrl $03 (Koopas & Paratroopas): x+2..x+14 (13px), y+8..y+32 (25px)
    // Wait: in shell state (stateRaw&7)>=2, Enemy_Y_Position is shell origin (y+14..y+20 or y+8..y+32? BBoxCtrl stays $03!)
    return {x=e.x+2,y=e.y+8,w=13,h=25};
}

function world73DefeatFlipped(g,e,scoreIdx=2,stomp=false) {
    awardStomp(g,e,scoreIdx);
    local score=g.floatingScores[g.floatingScores.len()-1];
    score.y=e.y-1.0;score.displayY=score.y;
    e.dead=true;e.stateRaw=(e.stateRaw&0x1f)|0x20;
    e.y-=2;e.nesYSpeed=-3;
    if(!stomp) e.nesYMoveForce=0;
    g.world73.defeated+=1;
    emitSound(g,stomp?"stomp":"kick");
    parityRecordEvent(g,"gameplay",stomp?"enemy_stomp":"enemy_kick",",\"enemy\":\""+e.kind+"\"");
    if(stomp) {
        e.speed=0;e.nesYSpeed=0;e.nesYMoveForce=0;
        g.player.nesYSpeed=-3;g.player.vy=-3*NES_FRAME_RATE;g.player.grounded=false;
    }
}

function world73HandleStomp(g,e) {
    local p=g.player;
    if(e.id==0x14) {
        world73DefeatFlipped(g,e,2,true);
        return;
    }
    if(e.id==0x0e || e.id==0x10) {
        // ChkForDemoteKoopa ($d9b3): demote to Green Koopa ($00), state=0, face away from Mario ($da05), 400 pts, bounce -4.
        e.id=0x00;e.kind="green_koopa";e.stateRaw=0;
        e.nesYSpeed=0;e.nesYMoveForce=0;
        local walkMag=isPrimaryHardMode(g)?12:8;
        e.direction=(e.x>=p.x)?1:2;
        e.speed=(e.direction==1)?walkMag:-walkMag;
        awardStomp(g,e,3);
        local score=g.floatingScores[g.floatingScores.len()-1];
        score.y=e.y-1.0;score.displayY=score.y;
        emitSound(g,"stomp");
        parityRecordEvent(g,"gameplay","enemy_stomp",",\"enemy\":\"paratroopa\"");
        p.nesYSpeed=-4;p.vy=-4*NES_FRAME_RATE;p.grounded=false;
        return;
    }
    // Ordinary Green/Red Koopa ($00/$03): enter shell ($04), intervalTimer=0x10, bounce -4.
    e.stateRaw=4;e.intervalTimer=0x10;e.speed=0;e.shellChain=0;
    g.stompChain+=1;
    awardStomp(g,e,g.stompChain);
    local score=g.floatingScores[g.floatingScores.len()-1];
    score.y=e.y-1.0;score.displayY=score.y;
    emitSound(g,"stomp");
    parityRecordEvent(g,"gameplay","enemy_stomp",",\"enemy\":\""+e.kind+"\"");
    p.nesYSpeed=-4;p.vy=-4*NES_FRAME_RATE;p.grounded=false;
}

function world73BGCollision(g,e) {
    if(e.dead || (e.stateRaw&0x20)!=0) return;
    if(e.id==0x14 || e.id==0x0a || e.id==0x10) return;
    if(e.y<0 || e.y>=240) return;
    if(e.id==0x0e) {
        // EnemyJump ($e163): bounce check then side probe at y+20.
        local origin=e.y&255;
        if(((origin+0x3e)&255)>=0x44 && ((e.nesYSpeed+2)&255)>=3 &&
           isSolidAt(g,floor((e.x+8)/16).tointeger(),floor((e.y+24)/16).tointeger())) {
            e.y=(e.y&~15)|8;
            e.nesYSpeed=-3;e.nesYMoveForce=0;
        }
        if(e.y>=32) {
            local probeX=(e.direction==1)?e.x+16:e.x;
            if(isSolidAt(g,floor(probeX/16).tointeger(),floor((e.y+20)/16).tointeger())) {
                e.direction=3-e.direction;e.speed=-e.speed;
            }
        }
        return;
    }
    // Ordinary Green/Red Koopa ($00/$03): foot probe at (x+8, y+24).
    local col=floor((e.x+8)/16).tointeger();
    local row=floor((e.y+24)/16).tointeger();
    local lowState=e.stateRaw&7;
    if(isSolidAt(g,col,row)) {
        if(lowState==1 || (e.stateRaw&0x40)!=0) {
            local nib=e.y&0x0f;
            if(nib>=8 && nib<=12) {
                e.y=(e.y&~15)|8;
                e.nesYSpeed=0;e.nesYMoveForce=0;
                if(lowState==1) {
                    local walkMag=isPrimaryHardMode(g)?12:8;
                    e.direction=(e.x>=g.player.x)?2:1;
                    e.speed=(e.direction==1)?walkMag:-walkMag;
                }
            }
            if(lowState==1) e.stateRaw=0;
            else e.stateRaw=e.stateRaw&~0x40;
            return;
        }
    } else if(lowState==0 && e.id==0x03) {
        // ChkForRedKoopa: turn around at ledge instead of falling.
        e.direction=3-e.direction;e.speed=-e.speed;
        return;
    } else if(lowState==0) {
        e.stateRaw=1;
    } else if((e.stateRaw&0x80)!=0) {
        e.stateRaw=e.stateRaw|0x40;
    }
    // Side wall probe for walking / moving shell.
    if((e.stateRaw&0x80)!=0 || lowState==0) {
        local probeX=(e.direction==1)?e.x+16:e.x;
        if(isSolidAt(g,floor(probeX/16).tointeger(),floor((e.y+20)/16).tointeger())) {
            e.direction=3-e.direction;e.speed=-e.speed;
            if((e.stateRaw&0x80)!=0) emitSound(g,"bump");
        }
    }
}

function world73EnemyTurnAround(e) {
    if(e.id==0x00 || e.id==0x03 || e.id==0x0e) {
        e.direction=3-e.direction;
        e.speed=-e.speed;
    }
}

function world73EnemyCollisions(g,e,slot) {
    if((g.nesFrameCounter&1)==0) return;
    if(e.dead || (e.stateRaw&0x20)!=0) return;
    if(e.x<g.cameraX || e.x>=g.cameraX+256) return;
    local s=g.world73;
    local ba=world73BoundBox(e);
    for(local other=slot-1;other>=0;other-=1) {
        local o=s.enemies[other];
        if(o==null || o.dead || (o.stateRaw&0x20)!=0) continue;
        if(o.x<g.cameraX || o.x>=g.cameraX+256) continue;
        local bb=world73BoundBox(o);
        local hit=overlaps(ba.x,ba.y,ba.w,ba.h,bb.x,bb.y,bb.w,bb.h);
        local bit=1<<other;
        if(!hit) {
            e.collisionMask=e.collisionMask&~bit;
            continue;
        }
        local movingShellA=(e.stateRaw&0x80)!=0;
        local movingShellB=(o.stateRaw&0x80)!=0;
        if(!movingShellA && !movingShellB) {
            if((e.collisionMask&bit)!=0) continue;
            e.collisionMask=e.collisionMask|bit;
            world73EnemyTurnAround(o);
            world73EnemyTurnAround(e);
        } else if(movingShellA && !movingShellB) {
            world73DefeatFlipped(g,o,4+e.shellChain,false);
            o.speed=(e.direction==1)?8:-8;
            e.shellChain+=1;
        } else if(movingShellB && !movingShellA) {
            world73DefeatFlipped(g,e,4+o.shellChain,false);
            e.speed=(o.direction==1)?8:-8;
            o.shellChain+=1;
        } else {
            world73DefeatFlipped(g,o,4,false);
            world73DefeatFlipped(g,e,4,false);
        }
    }
}

function updateWorld73Actors(g) {
    if(!isWorld73(g)) return;
    local s=g.world73,p=g.player;
    world73AdvanceRandom(s.random);
    s.displayOamPhase=s.preparedOamPhase;
    s.oamPhase=(s.oamPhase+1)%3;s.preparedOamPhase=s.oamPhase;
    if(p.dead) return;
    local frozen=p.transformFrames>0;
    local camera=g.cameraX;
    if(!frozen && p.nesXScroll>0 && !p.scrollSideCollisionTimer && p.preparedRelX>=80) {
        local scroll=p.nesXScroll;if(p.preparedRelX<112 && scroll>=2) scroll-=1;
        camera+=scroll;
    }
    local parsedColumn=floor(g.cameraX/32).tointeger()*2+22;
    if(!frozen && g.vramAreaParserTask==6)
        while(s.commandCursor<s.commands.len() && s.commands[s.commandCursor].column<=parsedColumn) {
            s.frenzy=s.commands[s.commandCursor].enabled;s.commandCursor+=1;
        }
    local fc=g.nesFrameCounter; // FrameCounter during this pass
    for(local slot=0;slot<5;slot+=1) {
        local e=s.enemies[slot];
        if(e==null) {
            if((g.vramAreaParserTask&7)==7) continue;
            if(consumeWorld73EnemyCommand(g,slot,camera)) continue;
            if(s.frenzy && s.timer==0) spawnWorld73Fish(g,slot);
            continue;
        }
        if(!frozen && e.y>255 && (e.id!=0x0a || e.dead)) {
            if(!e.dead && e.id==0x14) s.fractions[slot]=(s.fractions[slot]+(e.speed<<4))&255;
            e.alive=false;s.enemies[slot]=null;continue;
        }
        // Snapshot OAM display fields BEFORE this frame's collisions & movement (matching EnemyGfxHandler at $c8eb).
        e.displayX=e.preparedX;e.displayY=e.preparedY;e.displayFrame=e.preparedFrame;e.displayDead=e.preparedDead;
        e.displayId=e.preparedId;e.displayDir=e.preparedDir;e.displayState=e.preparedState;e.displayInterval=e.preparedInterval;
        e.previousX=e.x;e.previousY=e.y;e.preparedX=e.x;e.preparedY=e.y;
        e.preparedDead=e.dead;e.preparedId=e.id;e.preparedDir=e.direction;e.preparedState=e.stateRaw;e.preparedInterval=e.intervalTimer;
        local animFrozen=frozen || e.dead || (e.stateRaw&0xa0)!=0 || ((e.stateRaw&7)==4 && e.intervalTimer>=5);
        e.preparedFrame=animFrozen || (g.nesFrameCounter&8)!=0?0:1;
        if(frozen) continue;

        // 1. EnemyToBGCollisionDet ($c8f1)
        world73BGCollision(g,e);

        // 2. EnemiesCollision ($c8f4)
        world73EnemyCollisions(g,e,slot);

        // 3. Fireball + PlayerEnemyCollision ($c8f7)
        if(!e.dead) {
            local bb=world73BoundBox(e);
            foreach(fireball in g.fireballs)
                if(fireball.active && !fireball.exploding && overlaps(fireball.x,fireball.y,8,8,bb.x,bb.y,bb.w,bb.h)) {
                    explodeFireball(fireball);
                    world73DefeatFlipped(g,e,2,false);
                    e.speed=(fireball.vx>=0)?8:-8;
                    parityRecordEvent(g,"gameplay","fireball_enemy_hit",",\"enemy\":\""+e.kind+"\"");break;
                }
            local py=p.y-(p.big?0:16);
            if(!e.dead && !(g.nesFrameCounter&1)) {
                local hit=e.x>=g.cameraX && e.x<g.cameraX+256 &&
                    overlaps(p.x+(p.big?2:3),py+(p.big?8:20),p.big?13:11,p.big?25:13,bb.x,bb.y,bb.w,bb.h);
                if(!hit) {
                    e.playerCollided=false;
                } else if(!e.playerCollided) {
                    e.playerCollided=true;
                    if(p.starTimer>0) {
                        world73DefeatFlipped(g,e,2,false);
                        e.speed=(p.facing>=0)?8:-8;
                    } else if((e.stateRaw&0x80)==0 && (e.stateRaw&7)>=2) {
                        // Kick stationary shell!
                        e.stateRaw=e.stateRaw|0x80;
                        e.direction=(p.x<=e.x)?1:2;
                        e.speed=(e.direction==1)?0x30:-0x30;
                        e.shellChain=0;
                        awardStomp(g,e,3);
                        local score=g.floatingScores[g.floatingScores.len()-1];score.y=e.y-1.0;score.displayY=score.y;
                        emitSound(g,"kick");
                        parityRecordEvent(g,"gameplay","shell_kick",",\"enemy\":\""+e.kind+"\"");
                    } else if(p.nesYSpeed>0 || (e.id>=7 && py+12<e.y)) {
                        world73HandleStomp(g,e);
                    } else {
                        hurtPlayer(g,e);
                        if(p.dead || p.transformFrames>0) return;
                    }
                }
            }
        }

        // 4. EnemyMovementSubs ($c8ff)
        if(e.dead) {
            if(e.id==0x14 || e.id==0x0a) {
                world73MoveHoriz(s,slot,e,e.speed);
                stepWorld73Fish(e,28,3);
            } else {
                world73ImposeGravity(e,0x3d,3);
                world73MoveHoriz(s,slot,e,e.speed);
            }
        } else if(e.id==0x0a) {
            local sum=s.fractions[slot]-64;s.fractions[slot]=sum&255;if(sum<0) e.x-=1;
            if(slot>=2) {
                sum=e.nesYDummy+(e.speed>=16?32:-32);e.nesYDummy=sum&255;
                if(sum<0) e.y-=1;else if(sum>=256) e.y+=1;
                local delta=e.y-e.nesYMoveForce;if(abs(delta)>=15) e.speed=delta<0?16:0;
            }
        } else if(e.id==0x14) {
            world73MoveHoriz(s,slot,e,e.speed);
            stepWorld73Fish(e,13,5);
        } else if(e.id==0x10) {
            // MoveFlyGreenPTroopa ($cb25) — exact ROM cycle behavior!
            if((fc&3)==0) {
                if((e.nesYSpeed&1)==0) {
                    if(e.speed==0x13) e.nesYSpeed=(e.nesYSpeed+1)&255;
                    else e.speed+=1;
                } else {
                    if(e.speed==0) e.nesYSpeed=(e.nesYSpeed+1)&255;
                    else e.speed-=1;
                }
            }
            e.direction=(e.nesYSpeed&2)?1:2;
            world73MoveHoriz(s,slot,e,(e.nesYSpeed&2)?e.speed:-e.speed);
            if((fc&3)==0) e.y+=(fc&0x40)?1:-1;
        } else if(e.id==0x0e) {
            // MoveJumpingEnemy ($caf9)
            world73ImposeGravity(e,0x1c,3);
            world73MoveHoriz(s,slot,e,e.speed);
        } else {
            // MoveNormalEnemy ($ca77): Green/Red Koopa ($00/$03)
            local lowState=e.stateRaw&7;
            if((e.stateRaw&0x80)!=0) {
                if((e.stateRaw&0x40)!=0) world73ImposeGravity(e,0x3d,3);
                world73MoveHoriz(s,slot,e,e.speed);
            } else if(lowState==0) {
                world73MoveHoriz(s,slot,e,e.speed);
            } else if(lowState==1) {
                world73ImposeGravity(e,0x3d,3);
                world73MoveHoriz(s,slot,e,e.speed);
            } else if(lowState>=3) {
                if(e.intervalTimer==0) {
                    local walkMag=isPrimaryHardMode(g)?12:8;
                    e.stateRaw=0;
                    e.direction=(fc&1)+1;
                    e.speed=(e.direction==1)?walkMag:-walkMag;
                }
            }
        }
        e.age+=1;
        s.yDummies[slot]=e.nesYDummy;
        s.ySpeeds[slot]=e.nesYSpeed;
        s.yForces[slot]=e.nesYMoveForce;
        if(e.id!=0x14 && (e.x<camera-73 || e.x>=camera+328)) {e.alive=false;s.enemies[slot]=null;}
    }
    if(s.enemyCursor<ROM_WORLD_7_3_ENEMIES.len() && ROM_WORLD_7_3_ENEMIES[s.enemyCursor]==255 &&
        s.frenzy && s.timer==0 && (g.vramAreaParserTask&7)!=7) {
        local occupied=false;foreach(item in g.powerups) if(item.active) occupied=true;
        if(!occupied) spawnWorld73Fish(g,5);
    }
}

function world73TickIntervalTimers(g) {
    if(!isWorld73(g) || !("world73" in g)) return;
    foreach(e in g.world73.enemies)
        if(e!=null && e.intervalTimer>0) e.intervalTimer-=1;
}

function world73OamOffset(g,slot) {
    local amounts=[0,0x58,0xa0];
    local offset=0x30+slot*24+amounts[g.world73.displayOamPhase];
    return offset>=256?(offset+0x28)&255:offset;
}

function world73EnemyTexture(e) {
    local a=assets.world73;
    if(e.displayId==0x0a) return (e.displayDead?a.deadGreen:a.green)[e.displayFrame];
    if(e.displayId==0x14) {
        local bank=e.displayDir==1?(e.displayDead?a.deadRight:a.right):(e.displayDead?a.deadLeft:a.left);
        return bank[e.displayFrame];
    }
    local isRed=e.displayId==0x03;
    if(e.displayDead || (e.displayState&0x20)!=0)
        return (isRed?a.redShellDead:a.greenShellDead)[0];
    if((e.displayState&7)>=2) {
        local revFrame=(e.displayState&0x80)==0 && e.displayInterval<5 && e.displayFrame==1?1:0;
        return (isRed?a.redShell:a.greenShell)[revFrame];
    }
    if(e.displayId==0x0e || e.displayId==0x10)
        return (e.displayDir==1?a.greenParaRight:a.greenParaLeft)[e.displayFrame];
    if(isRed) return (e.displayDir==1?a.redKoopaRight:a.redKoopaLeft)[e.displayFrame];
    return (e.displayDir==1?a.greenKoopaRight:a.greenKoopaLeft)[e.displayFrame];
}

function drawWorld73Actors(g) {
    // Draw higher OAM offsets first? Wait: world23 draws slots 0..4 with oamBase set per slot;
    // OAM masking handles 8-sprite-per-scanline priority cleanly.
    foreach(e in g.world73.enemies) if(e!=null) {
        local texture=world73EnemyTexture(e);
        oamBase=world73OamOffset(g,e.slot);
        local yOff=(!e.displayDead && (e.displayState&7)>=2)?2:0; // Shell Y+2 from $e9b8
        screenOamTexture(texture,e.displayX-visualCameraX(g),e.displayY+1+yOff,16,24);
    }
}

function world73ActorRegistersJson(g) {
    local text="[";
    foreach(slot,e in g.world73.enemies) {
        if(slot) text+=",";
        if(e==null) {text+="null";continue;}
        text+="["+e.x+","+e.y+","+e.speed+","+g.world73.fractions[slot]+","+
            e.nesYSpeed+","+e.nesYMoveForce+","+e.nesYDummy+","+e.direction+","+e.stateRaw+","+e.id+"]";
    }
    return text+"]";
}

function updateWorld73DeathReload(g) {
    world73AdvanceRandom(g.world73.random);
    g.deathReloadFrames+=1;
    local frame=g.deathReloadFrames;
    if(frame==1) {
        g.checkpointPage=g.cameraX>=1792?7:0;g.lives-=1;
        parityRecordEvent(g,"music","silence");
        if(g.lives<=0) {g.lives=0;g.state="gameOver";g.player.dead=false;emitSound(g,"game_over");return;}
    } else if(frame==2) {
        g.cameraX=0;g.displayCameraX=0;
        g.player.nesXForce=0;g.player.nesXMoveForce=0;
        g.player.nesYMoveForce=0;g.player.nesYDummy=0;
        g.colorRotateOffset=0;g.displayColorPhase=0;
        g.pendingColorPhase=0;g.colorPhasePending=false;
        g.vramScrollThirtyTwo=0;g.vramAreaParserTask=0;g.vramBufferAddrCtrl=0;
    } else if(frame==3) {
        local page=g.checkpointPage,time=g.time,control=g.gameTimerControl,random=g.world73.random;
        g.player=createPlayer();startWorld73(g,page);g.world73.random=random;
        g.player.playerAnimTimerSet=0;
        g.time=time;g.displayTime=time;g.gameTimerControl=control;
        g.soundEvents.clear();g.soundEvents.append("silence_music");
        parityRecordEvent(g,"music","silence");g.state="deathReload";
        g.player.x=0;g.player.previousX=0;g.player.y=16;g.player.previousY=16;
        g.player.movingDir=0;g.nesFrameCounter=0;
    }
    if(frame==9) g.world73.lifeScreenEnd <- frame+g.intervalTimerControl+1+6*21;
    if(frame==4) g.vramBufferAddrCtrl=3;
    if(!("lifeScreenEnd" in g.world73)) return;
    local end=g.world73.lifeScreenEnd;
    if(frame>end && frame<=end+12) g.vramBufferAddrCtrl=6;
    if(frame==end+13) g.vramBufferAddrCtrl=2;
    if(frame==end+17) {
        parityRecordEvent(g,"music","overworld");g.soundEvents.append("resume_music");
    } else if(frame==end+18) {
        g.player=createPlayer();
        resetPlayerForArea(g,g.checkpointPage*256+40,176);
        g.player.playerAnimTimerSet=0;g.player.movingDir=0;
        g.time=301;g.hurryActive=false;g.gameTimerControl=0;g.state="deathEntrance";
    } else if(frame==end+19) {
        g.state="playing";g.stateTimer=0;
        g.respawnPrimeDirection=0;g.respawnPrimeRun=false;
        g.player.parityOriginFriction=true;
        g.input.jumpDown=false;g.input.runDown=false;
    }
}
