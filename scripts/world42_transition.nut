// Source task state machine: area entry, pipe loading, vine exit and warp handoff.
// Counters are the ROM's task timers; no controller movie/frame conditions.
function initializeWorld42Transition(g,target,phase) {
    local random="world42Transition" in g?g.world42Transition.random:[165,0,0,0,0,0,0];
    local t={phase=phase,target=target,behindPipe=phase=="side" || phase=="down",areaTimer=0,
        screenTask=12,columns=0,operTask=3,engineTask=7,screenDisabled=false,
        playerYHigh=1,hudTimeReady=phase!="intro",random=random,sourceUnderground=g.area=="underground"};
    if(phase=="side") {t.areaTimer=g.cameraX>=256?0x34:0xa0;t.engineTask=2;}
    if(phase=="down") {t.areaTimer=0x30;t.engineTask=3;}
    if("world42Transition" in g) g.world42Transition=t;else g.world42Transition <- t;
}

function beginWorld42Pipe(g,target,mode) {
    initializeWorld42Transition(g,target,mode);
    g.world12Target=target;g.world12PipeMode=mode;g.state="world12Pipe";
    emitSound(g,"pipe");
}

function tryWorld42Pipe(g) {
    local p=g.player,sw=world42SourceWorld(g);
    if(g.input.down && p.grounded) foreach(pipe in g.enterablePipes) {
        if(floor((p.x+3)/16)!=pipe.x || floor((p.x+12)/16)!=pipe.x+1 ||
            abs(p.y+p.height-pipe.row*16)>=1) continue;
        if(g.stage=="underground" && pipe.x==(sw==1?103:84)) {beginWorld42Pipe(g,"bonus","down");return true;}
        local destination=0;
        if(sw==1 && g.stage=="underground" && g.world42.warpActive)
            destination=pipe.x==178?4:(pipe.x==182?3:(pipe.x==186?2:0));
        if(sw==4 && g.stage=="underground" && pipe.x==214 && g.world42.warpActive) destination=5;
        if(sw==4 && g.stage=="vineWarp" && g.world42.warpActive)
            destination=pipe.x==50?8:(pipe.x==54?7:(pipe.x==58?6:0));
        if(destination) {
            g.warpWorld=destination;beginWorld42Pipe(g,"warp","down");
            if(sw==1) g.world12WarpPending <- true; else g.world42WarpPending <- true;
            g.world=destination;g.level=1;
            parityRecordEvent(g,"music","silence");return true;
        }
    }
    local canonicalY=p.big && !p.crouching?p.y:p.y-16.0;
    local mouthContact=false;
    foreach(offset in (p.big && !p.crouching?[8,24]:[24]))
        if(floor((canonicalY+offset)/16)==g.world12SidePipeBottomRow) mouthContact=true;
    // PlayerBGCollision selects the pipe only on a side probe of metatile
    // $1f. Landing on its shaft or passing beyond it is not an entrance.
    if((g.stage=="underground" || g.stage=="bonus") && g.sidePipeX>=0 &&
        p.grounded && p.facing>0 &&
        floor((p.x+13)/16)==g.sidePipeX && mouthContact) {
        beginWorld42Pipe(g,g.stage=="bonus"?"return":"exit","side");return true;
    }
    return false;
}

function world42EntranceControl(g,pipe) {
    local p=g.player,t=g.world42Transition,direction=1;
    // GetPlayerAnimSpeed samples the preceding speed before EnterSidePipe
    // forces $08. A running entry first reloads 2, then the slow walk uses 7.
    local animationSpeed=abs(p.nesXSpeed);
    p.playerAnimTimerSet=animationSpeed>=0x1c?2:(animationSpeed>=0x0e?4:7);
    if(pipe) {p.nesXSpeed=(p.x.tointeger()&15)?8:0;direction=p.nesXSpeed?1:0;}
    if(direction) {
        local force=p.movingDir==1 && p.runningTimer>0?0xe4:0x98;
        if(p.facing!=(p.movingDir==1?1:-1)) force*=2;p.movingDir=1;p.facing=1;
        applyNesXAcceleration(p,1,force);if(p.nesXSpeed>12) p.nesXSpeed=12;
    }
    p.nesXSpeedAbsolute=abs(p.nesXSpeed);p.nesXScroll=nesHorizontalDelta(p);
    p.x+=p.nesXScroll;p.vx=p.nesXSpeed*3.75;
    if(t.phase=="intro" && p.x>=g.sidePipeX*16-13 && (p.x.tointeger()&15)!=0) {
        if(!t.behindPipe) {emitSound(g,"pipe");t.behindPipe=true;}
        t.areaTimer=g.cameraX>=256?0x34:0xa0;
    }
    if(pipe) t.areaTimer-=1;
}

function updateWorld42Transition(g) {
    if(!("world42Transition" in g)) return false;
    local t=g.world42Transition,p=g.player;
    t.risePass <- t.phase=="rise";
    if(t.phase=="done") {t.behindPipe=false;return false;}
    if(t.phase=="blockedDestination") return true;
    if(g.colorPhasePending && g.vramBufferAddrCtrl!=6) {
        g.displayColorPhase=g.pendingColorPhase;g.colorPhasePending=false;
    }
    g.vramBufferAddrCtrl=0;
    if(g.input.resetQueued) {if(world42SourceWorld(g)==1) startWorld12Strict(g); else startWorld42(g);return true;}
    local initialize=t.phase=="initialize";
    if(!initialize) {
        g.intervalTimerControl-=1;if(g.intervalTimerControl<0) g.intervalTimerControl=20;
        world22AdvanceRandom(t.random);
    }
    p.previousX=p.x;p.previousY=p.y;
    if(p.runningTimer>0) p.runningTimer-=1;
    if(p.sideCollisionFrames>0) p.sideCollisionFrames-=1;
    p.scrollSideCollisionTimer=p.sideCollisionFrames>0;
    local actorPass=["intro","side","down","setup","rise","drop","vine"].find(t.phase)!=null;
    if(t.phase=="intro" || t.phase=="side" || t.phase=="down") {
        if(t.phase=="down") {p.y+=1;t.areaTimer-=1;}
        else world42EntranceControl(g,t.behindPipe || t.phase=="side");
        if(t.phase=="side" || t.phase=="down") world42UpdatePipeActors(g,t.areaTimer>0);
        if((t.phase=="side" || t.phase=="down") && g.stage=="underground") {
            local saved=g.state;g.state="playing";
            g.world42.scrollLockedForFrame=g.world42.scrollLocked;
            updateCamera(g);updateVramAreaParserScheduler(g);g.state=saved;
        }
        if(t.areaTimer==0 && (t.behindPipe || t.phase=="down")) {
            if(t.phase=="intro") parityRecordEvent(g,"music","silence");
            t.phase="header";t.operTask=0;t.screenDisabled=true;g.state="world42Load";
        }
    } else if(t.phase=="header") {
        t.phase="initialize";t.screenTask=0;g.cameraX=0;g.displayCameraX=0;
        g.vramScrollThirtyTwo=0;g.vramAreaParserTask=0;g.colorRotateOffset=0;
        g.colorPhasePending=false;g.pendingColorPhase=0;
        p.nesXForce=0;p.nesXMoveForce=0;p.nesYDummy=0;t.behindPipe=false;
        if(t.target=="vineWarp") p.nesYMoveForce=0;
    } else if(t.phase=="initialize") {
        if(t.target=="warp") {
            // Real destination loader required. No completion marker can stand
            // in for the destination's own loading and controllable entrance.
            if(!world42DestinationAvailable(g.warpWorld,1)) {
                t.phase="blockedDestination";g.state="world42DestinationUnavailable";return true;
            }
            // InitializeArea follows the same life-screen and entrance tasks as
            // other normal world transitions, retaining the old timer until setup.
            g.loadingWorldTransition <- true;g.loadingWaited <- true;
            g.world42WarpLoading <- {interval=g.intervalTimerControl,screenTimer=0,sourceUnderground=t.sourceUnderground};
            g.loadingRenderWorld <- world42SourceWorld(g);g.loadingRenderLevel <- 2;
            g.loadingPlayerBig <- p.big;g.loadingPlayerFire <- p.fire;
            g.loadingRemainingTime <- g.time;
            g.world42WarpPending <- false;g.world12WarpPending <- false;g.state="nextStageLoad";g.stageLoadFrames=1;
            updateNextStageLoad(g);return true;
        }
        local remaining=g.time;
        buildWorld42Area(g,t.target=="return"?"underground":t.target);
        if(t.target=="return") {g.cameraX=(world42SourceWorld(g)==1?7:8)*256.0;g.displayCameraX=g.cameraX;world42PrimeLoadedActors(g);}
        g.soundEvents.clear();parityRecordEvent(g,"music","silence");
        p=g.player;g.time=remaining;g.displayTime=remaining;g.gameTimerControl=0;
        p.x=0;p.y=p.big?0:16;p.facing=0;p.grounded=true;p.movingDir=0;
        p.nesXSpeed=0;p.nesYSpeed=0;p.nesYMoveForce=0;p.nesYDummy=0;t.playerYHigh=0;
        p.vineClimbing <- false;p.vineAuto <- false;p.playerAnimTimerSet=0;
        g.nesFrameCounter=0;g.colorRotateOffset=0;g.displayColorPhase=0;
        t.hudTimeReady=false;t.operTask=1;t.engineTask=0;t.phase="screen";
        t.screenTask=0;t.columns=11;g.state="world42Load";
    } else if(t.phase=="screen") {
        if(t.screenTask==0) g.vramBufferAddrCtrl=3;
        else if(t.screenTask==8) g.vramBufferAddrCtrl=6;
        else if(t.screenTask==9) g.vramBufferAddrCtrl=g.area=="underground"?3:2;
        else if(t.screenTask==11 && t.target=="vineWarp") g.vramBufferAddrCtrl=11;
        switch(t.screenTask) {
        case 4:t.screenTask=6;break;
        case 6:t.screenTask=8;break;
        case 8:t.columns-=1;if(t.columns<0) t.screenTask=9;break;
        case 12:t.operTask=2;t.phase="secondary";break;
        default:t.screenTask+=1;break;
        }
    } else if(t.phase=="secondary") {
        t.operTask=3;t.screenDisabled=false;t.phase="setup";
        parityRecordEvent(g,"music",g.area=="underground"?"underground":"overworld");
        g.soundEvents.append("resume_music");
    } else if(t.phase=="setup") {
        // SecondaryGameSetup initializes $30; InitializeGame performs the
        // first SpriteShuffler pass before the entrance motion begins.
        g.world42.oamPhase <- 1;g.world42.preparedOamPhase <- 1;g.world42.displayOamPhase <- 0;
        local rising=t.target=="return" || t.target=="exit";
        if(t.target=="underground" && g.time==0) {g.time=401;g.displayTime=401;}
        resetPlayerForArea(g,g.cameraX+(rising?56:(t.target=="vineWarp"?64:(t.target=="bonus"?24:40))),rising?240:32);
        t.playerYHigh=1;p=g.player;p.grounded=true;p.movingDir=0;p.preparedVisible <- false;p.playerAnimTimerSet=0;
        p.fallForce=40;t.engineTask=7;t.phase=rising?"rise":"drop";g.state="world42Entrance";
        if(isWorld12Strict(g)) updateGoombas(g,FIXED_DT);
        if(t.target=="vineWarp") {
            g.world42.vines=[{x=64.0,y=240.0,height=0.0,maximum=96}];
            p.x=56;p.y=p.big?240:256;p.vineClimbing <- true;
            t.phase="vine";t.behindPipe=true;g.areaEntranceFrames=0;
            p.vineX <- 64.0;p.vineAuto <- false;emitWorld21VineSound(g);
        }
    } else if(t.phase=="rise") {
        world42UpdatePipeActors(g);
        p.y-=1;
        if(p.y-(p.big?0:16)<145) {t.phase="done";t.engineTask=8;g.state="playing";updateTimer(g);}
    } else if(t.phase=="drop") {
        world42UpdatePipeActors(g);
        local y=p.y-(p.big?0:16);
        if(y>=48) {t.phase="done";t.engineTask=8;g.state="playing";g.gameTimerControl=24;g.time-=1;}
        else if(p.grounded) {p.playerAnimTimerSet=7;p.grounded=false;p.entranceFalling=true;}
        else {p.y+=nesVerticalDelta(p,false);p.vy=p.nesYSpeed*NES_FRAME_RATE;}
    } else if(t.phase=="vine") {
        local vine=g.world42.vines[0],ready=vine.height>=96;
        updateWorld21Actors(g);
        if(ready) updateWorld21SkyEntrance(g);
        if(g.state=="playing") {t.phase="done";t.engineTask=8;updateTimer(g);}
    }
    // ChgAreaMode returns before RotatePalette on the area-switch pass.
    if(actorPass && t.phase!="header" && ((g.nesFrameCounter+1)&7)==0) {
        g.pendingColorPhase=g.colorRotateOffset;g.colorPhasePending=true;
        g.colorRotateOffset=(g.colorRotateOffset+1)%6;
    }
    if(!initialize) g.nesFrameCounter=(g.nesFrameCounter+1)&255;
    if(p.playerAnimTimer>0) p.playerAnimTimer-=1;
    updatePlayerAnimationState(g,false);preparePlayerPresentation(g);
    // Auto-entry does not latch player A/B. Held buttons become a fresh
    // control press on the first normal gameplay frame after the pipe.
    if(t.phase=="done") {g.input.jumpDown=false;g.input.runDown=false;}
    return true;
}

function initializeWorld42Parity(g) {
    startWorld42(g);g.intervalTimerControl=3;
    updateWorld42Transition(g);
    g.world42Transition.random=[145,90,120,204,61,165,222];
}

function updateWorld42Climbing(g,sharedClimbing) {
    local area=g.area;
    // Shared vine-contact logic tests 'main' for the producing course.
    if(g.stage=="underground") g.area="main";
    // PutPlayerOnVine forces left-facing alignment near the screen edge.
    if("vineClimbing" in g.player && g.player.vineClimbing &&
       g.player.x-g.cameraX<16) {
        g.player.facing=-1;g.player.x=g.player.vineX+7;
    }
    local result=sharedClimbing(g);g.area=area;
    if(g.state=="areaReload" && g.areaReloadTarget=="sky") {
        initializeWorld42Transition(g,"vineWarp","header");
        g.world42Transition.operTask=0;g.world42Transition.engineTask=1;g.state="world42Load";
    }
    return result;
}

function world42UpdateWarpActivation(g) {
    g.world42.warpDisplay=g.world42.warpActive;
    foreach(plant in g.plants)
        if("warpRetiredFrames" in plant && plant.warpRetiredFrames>0) {
            plant.warpRetiredFrames-=1;
            if(plant.warpRetiredFrames==1) {
                plant.displayY <- "previousY" in plant?plant.previousY:plant.y;
                if("preparedGfxFrame" in plant) plant.displayGfxFrame <- plant.preparedGfxFrame;
            }
        }
}

function world42ParseAreaColumn(g,task) {
    if(task!=7 && task!=3) return;
    if(task==7) g.world42.warpParserColumn <- floor(g.cameraX/32).tointeger()*2+22;
    if(!("warpParserColumn" in g.world42)) return;
    local column=g.world42.warpParserColumn+(task==3?1:0);
    local sw=world42SourceWorld(g);
    local lockCol=sw==1?178:196;
    local target=sw==1?(g.stage=="underground"?198:-1):(g.stage=="underground"?230:(g.stage=="vineWarp"?70:-1));
    if(g.stage=="underground" && column==lockCol) g.world42.scrollLocked=!g.world42.scrollLocked;
    if(column==target) {
        g.world42.scrollLocked=!g.world42.scrollLocked;
        g.world42.warpActive=true;
        foreach(plant in g.plants) {
            // Both the prepared page and the DMA page retain the last pose.
            plant.warpRetiredFrames <- plant.active?2:0;plant.active=false;plant.retired=true;
        }
    }
}

// Shared consumers can inspect either underground/water entrance task without
// aliasing one world's mutable state under another world's key.
function pipeAreaTaskState(g) {
    if(isWorld12(g) && g.state!="nextStageLoad" && "world12Transition" in g) return g.world12Transition;
    if(isWorld42(g) && g.state!="nextStageLoad" && "world42Transition" in g) return g.world42Transition;
    if(isWorld22(g) && g.state!="nextStageLoad" && "world22Transition" in g) return g.world22Transition;
    return null;
}
function hasPipeAreaTasks(g) {return pipeAreaTaskState(g)!=null;}

// InitializeGame for the inter-level intro differs from the direct parity
// origin: the life screen has already advanced NMI and time stays zero until
// the underground InitializeGameTimer pass.
function finishWorld42NextStageLoad(g,frameCounter) {
    g.state="world12Intro";g.stageLoadFrames=167;
    g.nesFrameCounter=(frameCounter+255)&255;
    g.time=0;g.displayTime=0;
    g.world42Transition.hudTimeReady=false;
    g.player.displayVisible <- false;g.player.preparedVisible <- true;
}

// The enemy dispatcher and OAM queue continue during side/down pipe motion.
function world42UpdatePipeActors(g,moveActors=true) {
    if(moveActors) {updateGoombas(g,FIXED_DT);updateWorld21Actors(g);}
    else foreach(plant in g.plants) if(plant.active) {
        // The final pipe pass transfers prepared OAM without another move.
        plant.displayY <- "previousY" in plant?plant.previousY:plant.y;
        if("preparedGfxFrame" in plant) plant.displayGfxFrame <- plant.preparedGfxFrame;
    }
    foreach (enemy in g.goombas) {
        enemy.displayState = enemy.preparedState;
        enemy.preparedState = enemy.queuedState;
        enemy.queuedState = enemy.state;
        enemy.displayY = enemy.preparedY;
        enemy.preparedY = enemy.previousY;
        enemy.displayHeight = enemy.preparedHeight;
        enemy.preparedHeight = enemy.previousHeight;
        enemy.displayX = enemy.preparedX;
        enemy.preparedX = enemy.previousX;
        enemy.displayFacing=enemy.preparedFacing;
        enemy.preparedFacing=enemy.previousFacing;
        enemy.displayGfxFrame=enemy.preparedGfxFrame;
        enemy.preparedGfxFrame=enemy.previousGfxFrame;
        enemy.displayGraphicsVisible=enemy.preparedGraphicsVisible;
        enemy.preparedGraphicsVisible=enemy.previousGraphicsVisible;
        enemy.displayParatroopa=enemy.preparedParatroopa;
        enemy.preparedParatroopa=enemy.previousParatroopa;
        enemy.displayShellFrame = enemy.preparedShellFrame;
        enemy.preparedShellFrame = enemy.queuedShellFrame;
    }
    local s=g.world42,phase="oamPhase" in s?s.oamPhase:0;
    s.displayOamPhase <- "preparedOamPhase" in s?s.preparedOamPhase:0;
    s.oamPhase <- (phase+1)%3;s.preparedOamPhase <- s.oamPhase;
}

// Warp loading retains the source nametable until screen disable, then runs
// the normal intermediate-life and destination-palette display tasks.
function updateWorld42WarpLoading(g) {
    if(!("world42WarpLoading" in g)) return false;
    local t=g.world42WarpLoading;
    t.firstLifeScreen <- false;
    t.interval-=1;
    if(t.interval<0) {
        t.interval=20;
        if(t.screenTimer>0) t.screenTimer-=1;
    }
    g.intervalTimerControl=t.interval;
    // DisplayIntermediate waits for seven live interval-divider ticks.
    // Keep the shared loader's display phase while the actual timer runs.
    if(g.stageLoadFrames==8) {
        g.vramBufferAddrCtrl=0;
        g.nesFrameCounter=(g.nesFrameCounter+1)&255;
        if(t.screenTimer==0) g.stageLoadFrames=147;
        return true;
    }
    updateNextStageLoad(g);
    // InitializeGame/PlayerEntrance run ColorRotation with the same global
    // counter as normal control, even when entry lands on its eighth tick.
    if(g.stageLoadFrames>=165 && ((g.nesFrameCounter+255)&7)==0) {
        g.pendingColorPhase=g.colorRotateOffset;g.colorPhasePending=true;
        g.colorRotateOffset=(g.colorRotateOffset+1)%6;
    }
    g.intervalTimerControl=t.interval;
    if(g.stageLoadFrames==8) t.screenTimer=7;
    t.firstLifeScreen <- g.stageLoadFrames==8 && t.screenTimer==7 && !("lifeScreenStarted" in t);
    if(t.firstLifeScreen) t.lifeScreenStarted <- true;
    if(g.state!="nextStageLoad") delete g.world42WarpLoading;
    return true;
}

function drawWorld42WarpLoad(g) {
    if(g.state!="nextStageLoad" || !("loadingRenderWorld" in g) ||
       (g.loadingRenderWorld!=4 && g.loadingRenderWorld!=1) || g.loadingRenderLevel!=2 ||
       !("loadingWorldTransition" in g) || !g.loadingWorldTransition ||
       g.stageLoadFrames>=165) return false;
    local frame=g.stageLoadFrames;
    if(frame<=3) {
        local sky="world42WarpLoading" in g && !g.world42WarpLoading.sourceUnderground;
        screenRect(0,0,256,240,sky?146.0/255:0,sky?144.0/255:0,sky?1.0:0);
    }
    else if(frame>=162) {
        if(isWarpDestinationEntry(g)) drawWarpDestinationBackground(g);
        else if(isWorld61(g) || isWorld31(g)) screenRect(0,0,256,240,0,0,0);
        else screenRect(0,0,256,240,146.0/255,144.0/255,1.0);
    } else if(frame>=8 && frame<149 && !("world42WarpLoading" in g && g.world42WarpLoading.firstLifeScreen)) drawIntermediateLives(g);
    else screenRect(0,0,256,240,0,0,0);
    return true;
}
