// World 4-4. Terrain comes from the ROM's L_CastleArea2 parser output; the
// verified ROM and Mesen remain offline extraction tools only.
if(!("ROM_WORLD_4_4_AREA" in getroottable())) dofile("scripts/generated/world44_data.nut");
if(!("ROM_WORLD_4_4_METATILES" in getroottable())) dofile("scripts/generated/world44_map.nut");
if(!("WORLD44_OAM_CELLS" in getroottable())) dofile("scripts/generated/world44_oam.nut");
world44Assets <- null;
world44AudioAssets <- {
    theme = "assets/audio/castle_theme.wav",
    fast = "assets/audio/castle_fast.wav",
    clear = "assets/audio/castle_clear.wav",
    bowserFire = "assets/audio/bowser_fire.wav",
    bowserFall = "assets/audio/bowser_fall.wav"
};

// SMBDIS FirebarPosLookupTbl, FirebarTblOffsets and FirebarMirrorData.
// The ROM rotates a 16.8 spin state and indexes this quarter-circle table;
// it does not use a floating-point sine.
WORLD44_FIREBAR_POS <- [
    0,1,3,4,5,6,7,7,8,
    0,3,6,9,11,13,14,15,16,
    0,4,9,13,16,19,22,23,24,
    0,6,12,18,22,26,29,31,32,
    0,7,15,22,28,33,37,39,40,
    0,9,18,27,33,39,44,47,48,
    0,11,21,31,39,46,51,55,56,
    0,12,24,36,45,53,59,62,64,
    0,14,27,40,50,59,66,70,72,
    0,15,31,45,56,66,74,78,80,
    0,17,34,49,62,73,81,86,88
];
WORLD44_FIREBAR_OFFSETS <- [0,9,18,27,36,45,54,63,72,81,90,99];
WORLD44_FIREBAR_MIRROR <- [1,3,2,0];
WORLD44_FIREBAR_SPEED <- [0x28,0x38,0x28,0x38,0x28];
WORLD44_FIREBAR_DIRECTION <- [0,0,0x10,0x10,0];
WORLD44_FLAME_TIMERS <- [0xbf,0x40,0xbf,0xbf,0xbf,0x40,0x40,0xbf];
WORLD44_FLAME_Y <- [0x90,0x80,0x70,0x90];

function loadWorld44Assets() {
    // Keep this level's cell registry local; the shared OAM extractor need not
    // know about World44 to apply NES edge clipping and scanline priority.
    foreach(entry in WORLD44_OAM_CELLS) {
        local found=false;
        foreach(existing in OAM_TEXTURE_CELLS) if(existing[0]==entry[0]) {found=true;break;}
        if(!found) OAM_TEXTURE_CELLS.append(entry);
    }
    local metatiles = {};
    foreach(column in ROM_WORLD_4_4_METATILES)
        foreach(meta in column)
            if(meta != 0 && !(meta in metatiles))
                metatiles[meta] <- loadTexture("assets/world44/metatile-" + meta + ".png");
    local questions={};
    foreach(code in [0xC0,0xC1,0xC5]) {
        local phases=[];
        for(local phase=0;phase<6;phase+=1)
            phases.append(loadTexture("assets/world44/metatile-"+code+"-phase-"+phase+".png"));
        questions[code] <- phases;
    }
    local coins=[];
    for(local phase=0;phase<6;phase+=1) coins.append(loadTexture("assets/world44/metatile-194-phase-"+phase+".png"));
    local bowserHalves={};
    foreach(part in ["front","rear"]) foreach(direction in ["left","right"]) {
        local poses=[];for(local pose=0;pose<4;pose+=1) poses.append(loadTexture("assets/world44/bowser-"+part+"-"+direction+"-"+pose+".png"));
        bowserHalves[part+direction] <- poses;
        local castlePoses=[];for(local pose=0;pose<4;pose+=1) castlePoses.append(loadTexture("assets/world44/bowser-"+part+"-"+direction+"-"+pose+"-castle.png"));
        bowserHalves[part+direction+"castle"] <- castlePoses;
    }
    world44Assets = {bowserHalves=bowserHalves,
        plants=[loadTexture("assets/world44/plant-0.png"),loadTexture("assets/world44/plant-1.png")],
        spriteZero=loadTexture("assets/world44/sprite-zero.png"),coins=coins,
        questions=questions,
        podobooDown=loadTexture("assets/world44/podoboo-down.png"),
        firebarFlipped=[loadTexture("assets/world44/firebar-0-flipped.png"),loadTexture("assets/world44/firebar-1-flipped.png")],
        hudCoins = [loadTexture("assets/world44/hud-coin-0.png"),
            loadTexture("assets/world44/hud-coin-1.png"),
            loadTexture("assets/world44/hud-coin-2.png"),
            loadTexture("assets/world44/hud-coin-3.png"),
            loadTexture("assets/world44/hud-coin-4.png"),
            loadTexture("assets/world44/hud-coin-5.png")],
        metatiles = metatiles,
        bowserLeft = [loadTexture("assets/world44/bowser-left-0.png"),
            loadTexture("assets/world44/bowser-left-1.png"),
            loadTexture("assets/world44/bowser-left-2.png"),
            loadTexture("assets/world44/bowser-left-3.png")],
        bowserRight = [loadTexture("assets/world44/bowser-right-0.png"),
            loadTexture("assets/world44/bowser-right-1.png"),
            loadTexture("assets/world44/bowser-right-2.png"),
            loadTexture("assets/world44/bowser-right-3.png")],
        platform = loadTexture("assets/world44/platform.png"),
        podoboo = loadTexture("assets/world44/podoboo.png"),
        retainer = loadTexture("assets/world44/toad.png"),
        firebar = [loadTexture("assets/world44/firebar-0.png"),
                   loadTexture("assets/world44/firebar-1.png")],
        bowserFlame = loadTexture("assets/world44/bowser-flame.png"),
        bowserFlameFlipped=loadTexture("assets/world44/bowser-flame-flipped.png"),
        audio = world44AudioAssets,
        manifest = "assets/world44/manifest.json"
    };
    if("assets" in getroottable() && assets != null) assets.world44 <- world44Assets;
    return world44Assets;
}

function world44TileForMeta(meta) {
    if(meta==0x10 || meta==0x12) return TILE_PIPE_TOP_LEFT;
    if(meta==0x11 || meta==0x13) return TILE_PIPE_TOP_RIGHT;
    if(meta==0x14) return TILE_PIPE_SHAFT_LEFT;
    if(meta==0x15) return TILE_PIPE_SHAFT_RIGHT;
    if(meta == 0x62 || meta == 0x61) return TILE_SOLID;
    if(meta == 0x52) return TILE_BRICK;
    if(meta == 0x5f) return TILE_HIDDEN_COIN;
    if(meta == 0xc0) return TILE_QUESTION;
    if(meta == 0xc1) return TILE_POWERUP_BLOCK;
    if(meta == 0xc4) return TILE_USED;
    if(meta == 0x89) return TILE_SOLID;
    // Lava, chain, axe and the castle's decorative metatiles are non-solid.
    return TILE_EMPTY;
}

function world44BuildCollision(g) {
    g.tiles = array(TILE_STRIDE * LEVEL_HEIGHT, TILE_EMPTY);
    g.levelCoins=[];
    for(local x = 0; x < ROM_WORLD_4_4_METATILES.len(); x += 1)
        for(local row = 0; row < 13; row += 1) {
            local meta = g.world44.metatiles[x][row];
            setTile(g, x, row + 2, world44TileForMeta(meta));
            if(meta==0xC2) g.levelCoins.append({x=x*16.0,y=(row+2)*16.0,
                width=16.0,height=16.0,active=true});
        }
}

function world44ParseCastleObjects(g) {
    local data = ROM_WORLD_4_4_ENEMY;
    local page = 0, cursor = 0, pageSelected = false;
    local firebars = [], bowser = null, retainer = null, podoboos = [];
    while(cursor + 1 < data.len() && data[cursor] != 0xFF) {
        local a = data[cursor], b = data[cursor + 1], row = a & 15;
        if((b & 0x80) != 0 && !pageSelected) {
            page += 1;
            pageSelected = true;
        }
        if(row == 15 && !pageSelected) {
            page = b & 0x3F;
            pageSelected = true;
            cursor += 2;
            continue;
        }
        local unit = page * 16 + (a >> 4);
        local id = b & 0x3F;
        if((b&0x40)!=0 && !isPrimaryHardMode(g)) {cursor+=2;pageSelected=false;continue;}
        if(id >= 0x1B && id <= 0x1F) {
            local longBar = id == 0x1F;
            firebars.append({
                unit = unit, row = row, id = id,
                x = unit * 16.0 + 4.0, y = row * 16.0 + 4.0,
                length = longBar ? 12 : 6,
                spinLow = 0, spinHigh = 0, drawSpinHigh=0,
                awake = false, retired = false, slot = -1,
                spinSpeed = WORLD44_FIREBAR_SPEED[id - 0x1B],
                spinDirection = WORLD44_FIREBAR_DIRECTION[id - 0x1B]
            });
        } else if(id == 0x2D) {
            bowser = {
                x = unit * 16.0, y = row * 16.0, width = 32.0, height = 32.0,
                originX = unit * 16.0, direction = -1, hp = 5, defeated = false,
                awake=false,slot=-1,rearSlot=-1,fireDefeated=false,
                drawX=unit*16.0,drawY=row*16.0,drawMovingDir=0xDF,drawControls=0,
                falling = false, hidden = false, drawHidden=false, vy = 0.0, ySpeed = 0.0,
                fireTimer = 0xDF, feetTimer = 32, feetFrame = 0,
                // InitBowser also stores the fire timer byte in MovingDir.
                // Graphics uses bit 0; patrol logic compares the full byte.
                bodyControls = 0, movementSpeed = 2, movingDir = 0xDF,
                maxRange = 0x21, flameTimerCtrl = 0, flameYOffset = 0,
                jumpTimer=32, verticalY=row*16, verticalSpeed=0, verticalForce=0, verticalDummy=0
            };
        } else if(id == 0x35) {
            retainer = {x = unit * 16.0, y = 184.0, width = 16.0, height = 24.0};
        } else if(id == 0x0C) {
            // E_CastleArea2 has one normal-mode Podoboo; retain every stream entry.
            podoboos.append({x = unit * 16.0, y = 258.0, awake=false, retired=false,slot=-1,
                timer=1, previousY=258.0, previousSpeed=0,drawY=258.0,drawSpeed=0, verticalY=258, verticalSpeed=0,verticalForce=0,verticalDummy=0,
                width=16.0,height=16.0});
        } else if(id == 0x2B || id == 0x2C || id == 0x28) {
            g.platforms.append({id=id, spawnX=unit*16.0, x=unit*16.0+(id==0x28?0.0:12.0), y=row*16.0,
                previousX=unit*16.0, previousY=row*16.0,drawY=row*16.0,
                width=id==0x28?32.0:24.0, awake=false, retired=false,slot=-1,
                fraction=0.0, secondaryCounter=0, primaryCounter=0,
                speed=id==0x2B?-240.0/256.0:240.0/256.0});
        } else if(id == 0x15) {
            g.world44.flameSourceX = unit * 16.0;

        }
        cursor += 2;
        pageSelected = false;
    }
    g.world44.firebars = firebars;
    g.world44.bowser = bowser;
    g.world44.retainer = retainer;
    g.world44.podoboos = podoboos;
}

function startWorld44(g) {
    if(world44Assets==null) loadWorld44Assets();
    g.world=4;
    g.level = 4;
    g.stage = "world44";
    g.area = "castle";
    g.romBackgroundCollision = true;
    g.areaWidth = ROM_WORLD_4_4_METATILES.len();
    clearAreaObjects(g);
    g.plants = []; g.platforms = []; g.enterablePipes = []; g.sidePipeX = -1;
    g.flagX = 100000.0; g.castleX = 100000.0; g.castleFlagVisible = false;
    g.endLevelScrollLocked = false; g.fireworks = []; g.floatingScores = [];
    local resetWorld = {
        metatiles = [],bowserPaletteReady=false,
        baseMetatiles = ROM_WORLD_4_4_METATILES,
        firebars = [], bowser = null, retainer = null, podoboos = [],
        flameSourceX=-1.0, ambientFlameTimer=0, random=[65,97,227,32,230,167,106], interval=0,
        oamPhase=0,drawGameplay=true,drawAllHidden=false,firebarSlots = array(5,null), firebarSlotHigh = array(5,0), slotVerticalDummy=array(5,0),
        projectiles = [], flames = [], bridgeRight = 172,
        axeX = 173.0 * 16.0, stateFrames = 0, clearStarted = false,
        rescued = false, completeFrames = 0, axeSparkle = 0,
        bridgeOffset = 0, axeGone = false, chainGone = false,
        drawBridgeRight=172,drawAxeGone=false,drawChainGone=false,
        primaryMsgCounter = 0, secondaryMsgCounter = 0, worldEndFrames = 0,
        victoryTask=0, destinationPage=0, scrollFraction=0, worldEndTimer=0,
        scrollLocked=false, parserColumn=24, clearedFootCells={}, scrollLockColumns=[],
        footEraseAges={}, drawClearedFootCells={},
        loopCommand=false, currentColumn=24, areaDataOffset=0, loopDecisions=[],
        loopLeftGuard={}, loopBufferedColumns={}, loopCount=0, loopDrawActors=null
    };
    if("world44" in g) g.world44 = resetWorld; else g.world44 <- resetWorld;
    foreach(column in ROM_WORLD_4_4_METATILES) g.world44.metatiles.append(clone column);
    local areaPage=0;
    for(local i=2;i+1<ROM_WORLD_4_4_AREA.len();i+=2) {
        local a=ROM_WORLD_4_4_AREA[i],b=ROM_WORLD_4_4_AREA[i+1];
        if((b&128)!=0) areaPage+=1;
        if((a&15)==13 && (b&64)==0) areaPage=b&31;
        if((a&15)==13 && ((b&127)==70 || (b&127)==71))
            g.world44.scrollLockColumns.append(areaPage*16+(a>>4));
    }
    world44InitializePlants(g);
    world44BuildCollision(g);
    world44ParseCastleObjects(g);
    foreach(pod in g.world44.podoboos) if(pod.x<=303.0) {
        for(local slot=0;slot<5;slot+=1) if(g.world44.firebarSlots[slot]==null) {
            pod.slot=slot;pod.awake=true;g.world44.firebarSlots[slot]=pod;
            // Two pre-control Podoboo gravity passes retain the dummy/force bytes.
            world44ImposeGravity(pod,28,3);world44ImposeGravity(pod,28,3);
            pod.y=pod.verticalY.tofloat();break;
        }
    }
    // InitializeArea entry control $02 places small Mario's body at Y $60
    // (canonical OAM Y $50) on the raised castle entrance.
    resetPlayerForArea(g, 40, 80);
    g.player.grounded = true;
    g.player.entranceFalling = false;
    g.player.fallForce = 0x28;
    g.cameraX = 0.0; g.displayCameraX = 0.0; g.previousScrollAmount = 0.0;
    g.checkpointPage = 0;
    g.time = 400; g.displayTime = 400; g.gameTimerControl = 23; g.hurryActive = false;
    g.state = "playing"; g.stateTimer = 0.0;
    g.soundEvents.append("resume_music");
    return g;
}

function world44BridgePresent(g) {
    if(!("world44" in g)) return false;
    return g.world44.bridgeRight >= 160;
}

function world44TileTexture(g, tx, ty, tile) {
    if(world44Assets == null) loadWorld44Assets();
    if(!("world44" in g) || tx < 0 || tx >= g.areaWidth || ty < 2 || ty >= LEVEL_HEIGHT)
        return null;
    local row = ty - 2, meta = g.world44.metatiles[tx][row];
    if((tx*13+row) in g.world44.drawClearedFootCells) return null;
    if(meta == 0 || meta==0xC2) return null;
    if(g.bump.active && g.bump.frame>=16 && g.bump.tx==tx && g.bump.ty==ty) return null;
    if(meta==0x52 && tile==TILE_EMPTY) return null;
    if(g.world44.drawAxeGone && meta == 0xC5) return null;
    if(g.world44.drawChainGone && meta == 0x0C) return null;
    if(meta == 0x89 && tx > g.world44.drawBridgeRight) {
        return null;
    }
    if((meta == 0xC1 || meta==0xC0) && tile == TILE_USED) return world44Assets.metatiles[0xC4];
    if(meta in world44Assets.questions) return world44Assets.questions[meta][g.displayColorPhase];
    return meta in world44Assets.metatiles ? world44Assets.metatiles[meta] : null;
}

function drawWorld44Background(g) {
    // CastlePaletteData makes ROM metatiles $86/$87 the animated lava surface
    // and body. The shared black backdrop is supplied by the parent renderer.
    // Victory scrolling may end one pixel beyond page 9 (camera 2305).
    // The four-page rewind changes page bytes, not the nametable contents.
    // Negative columns model the wrapped $ff page at the first maze restart.
    foreach(column,tiles in g.world44.loopLeftGuard) foreach(row,meta in tiles)
        if(meta!=0 && meta in world44Assets.metatiles)
            worldTexture(g,world44Assets.metatiles[meta],column*16.0,(row+2)*16.0,16,16);
    // The NES parser has already rendered the following terrain columns.
    // Draw that guard without extending playable geometry/camera bounds.
    if(world44Assets==null) loadWorld44Assets();
    foreach(index,column in ROM_WORLD_4_4_RIGHT_GUARD) foreach(row,meta in column)
        if(meta!=0 && meta in world44Assets.metatiles)
            worldTexture(g,world44Assets.metatiles[meta],(g.areaWidth+index)*16.0,(row+2)*16.0,16,16);
    return null;
}

function world44OverlapPlayer(g, x, y, width, height) {
    local p = g.player;
    return !p.dead && overlaps(p.x + 3.0, p.y + 3.0, 10.0, p.height - 4.0,
                               x, y, width, height);
}

function world44FirebarPoint(bar, index) {
    // ProcFirebar draws the fixed origin first, then five radius-table
    // entries for a short bar. The origin is not lookup-table radius eight.
    if(index==0) return {x=bar.x,y=bar.y};
    local horizontalNibble = bar.spinHigh & 0x0F;
    if(horizontalNibble >= 9)
        horizontalNibble = 16 - horizontalNibble;
    local verticalNibble = (bar.spinHigh + 8) & 0x0F;
    if(verticalNibble >= 9)
        verticalNibble = 16 - verticalNibble;
    local offset = WORLD44_FIREBAR_OFFSETS[index-1];
    local horizontal = WORLD44_FIREBAR_POS[offset + horizontalNibble];
    local vertical = WORLD44_FIREBAR_POS[offset + verticalNibble];
    local mirror = WORLD44_FIREBAR_MIRROR[(bar.spinHigh >> 3) & 0x03];
    if((mirror & 0x01) == 0) horizontal = -horizontal;
    if((mirror & 0x02) == 0) vertical = -vertical;
    return {
        x = bar.x + horizontal,
        y = bar.y + vertical
    };
}

function world44ToggleBit(value, mask) {
    return (value & mask) != 0 ? value - mask : value + mask;
}

function world44TickFirebar(bar) {
    local low = bar.spinLow;
    local high = bar.spinHigh;
    if(bar.spinDirection == 0) {
        low += bar.spinSpeed;
        if(low > 0xFF) {
            low = low & 0xFF;
            high += 1;
        }
    } else {
        low -= bar.spinSpeed;
        if(low < 0) {
            low = low & 0xFF;
            high -= 1;
        }
    }
    high = high & 0x1F;
    if(bar.id == 0x1F && high == 0x08) high += 1;
    if(bar.id == 0x1F && high == 0x18) high += 1;
    bar.spinLow = low;
    bar.spinHigh = high;
}

function world44NextFlameTimer(b) {
    local timer = WORLD44_FLAME_TIMERS[b.flameTimerCtrl & 0x07];
    b.flameTimerCtrl = (b.flameTimerCtrl + 1) & 0x07;
    return timer;
}

function world44SpawnBowserFlame(g, ambient=false) {
    local w=g.world44,b=w.bowser;
    if(b==null || b.defeated) return false;
    local slot=-1;
    for(local i=0;i<5;i+=1) if(w.firebarSlots[i]==null) {slot=i;break;}
    if(slot<0) return false;
    local lane=w.random[slot]&3,target=WORLD44_FLAME_Y[lane].tofloat();
    // Flame_PRandomOfs aliases Enemy_YMF_Dummy in the shared slot RAM.
    w.slotVerticalDummy[slot]=lane;
    local shot={x=ambient?g.cameraX+287.0:b.x-14.0,y=ambient?target:b.y+8.0,
        width=24.0,height=8.0,vx=isPrimaryHardMode(g)?-1.375:-1.25,vy=0.0,targetY=target,active=true,slot=slot,fresh=true};
    shot.drawX <- shot.x;shot.drawY <- shot.y;
    w.projectiles.append(shot);w.firebarSlots[slot]=shot;
    emitSound(g,"bowser_fire");return true;
}

function world44HurtBowser(g) {
    local b = g.world44.bowser;
    if(b == null || b.defeated) return;
    b.hp -= 1;
    if(b.hp <= 0) {
        b.defeated = true; b.fireDefeated=true; b.falling = true; b.vy = -2.0;
        emitSound(g, "bowser_fall");
        parityRecordEvent(g, "gameplay", "bowser_defeated");
    }
}

function updateWorld44Actors(g) {
    if(!("world44" in g) || g.state != "playing" || g.player.dead) return;
    local w = g.world44, p = g.player;
    local frame = g.nesFrameCounter;
    w.loopDrawActors=null;
    world44PrepareActorGraphics(g);
    world44ProcessLoopCommand(g);
    // Same seven-byte LFSR as the ROM. Exact bootstrap/slot phase remains a parity gate.
    local feedback=((w.random[0]&2)^(w.random[1]&2))!=0?128:0;
    for(local i=0;i<7;i+=1) {
        local next=(w.random[i]&1)*128;
        w.random[i]=(w.random[i]>>1)|feedback;feedback=next;
    }
    w.interval-=1;
    local intervalTick=w.interval<0;
    if(intervalTick) w.interval=20;
    if(world44CheckAxeContact(g)) return;
    world44CheckAxeSides(g);
    local actorCamera=g.cameraX;
    if(p.nesXScroll>0 && !p.scrollSideCollisionTimer) {
        local position=p.previousX-g.cameraX;
        if(position>=80.0) {
            local scroll=p.nesXScroll;
            if(position<112.0 && scroll>=2) scroll-=1;
            actorCamera+=scroll;
        }
    }
    local parserBoundary=floor((actorCamera+303.0)/16.0)*16.0;
    world44UpdatePlants(g);

    foreach(bar in w.firebars) {
        if(bar.retired) continue;
        if(bar.awake && bar.x<actorCamera-73.0) {
            w.firebarSlots[bar.slot]=null;bar.retired=true;continue;
        }
        if(!bar.awake) {
            if((g.vramAreaParserTask&7)==7) continue;
            if(bar.x-4.0>parserBoundary) continue;
            local slot=-1;
            for(local index=0;index<5;index+=1)
                if(w.firebarSlots[index]==null) {slot=index;break;}
            if(slot<0) continue;
            bar.slot=slot;bar.awake=true;
            // InitShortFirebar clears the low spin byte only. Reused enemy
            // slots retain their previous high byte, including offscreen phase.
            bar.spinHigh=w.firebarSlotHigh[slot];bar.drawSpinHigh=bar.spinHigh;
            w.firebarSlots[slot]=bar;
            continue;
        }
        if(bar.x<=actorCamera || bar.x>actorCamera+255.0) continue;
        world44TickFirebar(bar);
        w.firebarSlotHigh[bar.slot]=bar.spinHigh;
        for(local index = 0; index < bar.length; index += 1) {
            local point = world44FirebarPoint(bar, index);
            local canonicalY=p.big&&!p.crouching?p.y:p.y-16.0;
            local sampleX=p.x+4.0;
            local relativeX=point.x-actorCamera;
            local hit=false;
            if(canonicalY>=0 && canonicalY<256 && relativeX>=0 && relativeX<240 &&
               abs(sampleX-point.x)<8.0) {
                foreach(offset in (p.big&&!p.crouching?[0.0,12.0,24.0]:[24.0]))
                    if(abs(canonicalY+offset-point.y)<8.0) hit=true;
            }
            if(hit && p.starTimer<=0.0) {
                hurtPlayer(g, {kind="firebar", x=point.x});
                if(p.dead) return;
            }
        }
    }

    // The global frenzy timer continues even while the rewound stream's
    // flame generator is outside the current parser boundary.
    if(w.ambientFlameTimer>0) w.ambientFlameTimer-=1;
    if(w.flameSourceX>=0.0 && w.flameSourceX<=parserBoundary && !w.bowser.awake) {
        if(w.ambientFlameTimer<=0 && (g.vramAreaParserTask&7)!=7 && world44SpawnBowserFlame(g,true)) {
            w.ambientFlameTimer=world44NextFlameTimer(w.bowser)+32;
            w.projectiles[w.projectiles.len()-1].x=actorCamera+287.0;
        }
    }
    local b = w.bowser;
    if(b != null) {
        if(b.defeated && !b.hidden) {
            b.y+=b.vy; b.vy+=0.125;
            if(b.y>=240.0) {b.hidden=true;b.falling=false;}
        }
        local justSpawned=false;
        if(!b.awake && b.originX<=parserBoundary && (g.vramAreaParserTask&7)!=7) {
            local free=[];
            for(local i=0;i<5;i+=1) if(w.firebarSlots[i]==null) free.append(i);
            if(free.len()>=2) {
                b.slot=free[0];b.rearSlot=free[1];b.awake=true;justSpawned=true;
                b.verticalDummy=w.slotVerticalDummy[b.slot];
                w.firebarSlots[b.slot]=b;w.firebarSlots[b.rearSlot]=b;
            }
        }
        if(!b.defeated && b.awake && !justSpawned) {
            if(b.jumpTimer>0) b.jumpTimer-=1;
            // BowserControl skips feet and horizontal movement while the
            // mouth bit is set. MovingDir controls facing; the signed speed
            // byte controls travel independently, including left-facing
            // travel to the right of the original position.
            if((b.bodyControls & 0x80)==0) {
            b.feetTimer -= 1;
            if(b.feetTimer <= 0) {
                b.feetTimer = 32;
                b.feetFrame = 1 - b.feetFrame;
                b.bodyControls = world44ToggleBit(b.bodyControls, 0x01);
            }
            if((frame & 0x0F) == 0) b.movingDir = 2;
            if(b.jumpTimer > 0) {
                if(p.x > b.x) {
                    b.movingDir = 1;
                    b.movementSpeed = 2;
                    b.jumpTimer = 32;
                    b.fireTimer = 32;
                }

            }
            if((frame & 0x03) == 0) {
                if(b.x==b.originX) b.maxRange=[33,65,17,49][w.random[b.slot]&3];
                local delta = b.x - b.originX;
                b.x += b.movementSpeed;
                delta = b.x - b.originX;
                if(delta < 0) delta = -delta;
                if(b.movingDir!=1 && delta >= b.maxRange)
                    b.movementSpeed = b.x > b.originX ? -1 : 1;
            }
            }
            if(b.jumpTimer>0) {
                if(b.jumpTimer==1) {
                    b.verticalY=b.y.tointeger()-1;
                    b.verticalSpeed=254;b.verticalForce=0;
                    b.y=b.verticalY.tofloat();
                }
            } else {
                world44ImposeGravity(b,15,2);b.y=b.verticalY.tofloat();
                if(b.y>=128.0) {
                    b.jumpTimer=[33,65,17,49][w.random[b.slot]&3];}
            }
            b.fireTimer -= 1;
            if(b.fireTimer <= 0) {
                b.fireTimer = 32;
                b.bodyControls = world44ToggleBit(b.bodyControls, 0x80);
                if((b.bodyControls & 0x80) == 0) {
                    b.fireTimer = world44NextFlameTimer(b);
                    world44SpawnBowserFlame(g);
                }
            }
            if(world44BowserHitsPlayer(g,b)) {
                hurtPlayer(g, {kind="bowser", x=b.x});
                if(p.dead) return;
            }
        }
        foreach(ball in g.fireballs) {
            if(!ball.active || ball.exploding) continue;
            if(overlaps(ball.x, ball.y, ball.width, ball.height,
                        b.x + 2.0, b.y + 2.0, 28.0, 30.0)) {
                explodeFireball(ball);
                world44HurtBowser(g);
            }
        }
    }

    for(local index = w.projectiles.len() - 1; index >= 0; index -= 1) {
        local shot = w.projectiles[index];
        if(shot.fresh) {shot.fresh=false;continue;}
        shot.x += shot.vx;
        if(shot.y < shot.targetY) shot.y += 1.0;
        else if(shot.y > shot.targetY) shot.y -= 1.0;
        if(world44FlameHitsPlayer(g,shot)) {
            shot.active = false;
            hurtPlayer(g, {kind="bowser_flame", x=shot.x});
            if(p.dead) return;
        }
        // OffscreenBoundsCheck compares the origin with ScreenLeft - $48.
        if(floor(shot.x) < actorCamera - 72.0) shot.active = false;
        if(!shot.active) {w.firebarSlots[shot.slot]=null;w.projectiles.remove(index);}
    }

    foreach(index,pod in w.podoboos) {
        if(pod.retired || pod.x>parserBoundary) continue;
        if(pod.x<actorCamera-73.0) {
            // OffscreenBoundsCheck follows this object's movement pass. Keep
            // its final fraction in the enemy slot for the next occupant.
            world44ImposeGravity(pod,28,3);pod.y=pod.verticalY.tofloat();
            pod.retired=true;
            if(pod.slot>=0) {w.firebarSlots[pod.slot]=null;
                w.firebarSlotHigh[pod.slot]=pod.verticalSpeed;
                w.slotVerticalDummy[pod.slot]=pod.verticalDummy;}
            continue;
        }
        if(!pod.awake) {
            if((g.vramAreaParserTask&7)==7) continue;
            for(local slot=0;slot<5;slot+=1) if(w.firebarSlots[slot]==null) {
                pod.slot=slot;pod.awake=true;w.firebarSlots[slot]=pod;
                // InitPodoboo clears speed/force but retains Enemy_YMF_Dummy.
                // Reused slots in 3-4 affect later Podoboos and Bowser's fall.
                pod.verticalDummy=w.slotVerticalDummy[slot];break;
            }
            continue;
        }
        pod.previousY=pod.y;pod.previousSpeed=pod.verticalSpeed;
        if(intervalTick && pod.timer>0) pod.timer-=1;
        if(pod.timer==0) {
            local random=w.random[(pod.slot+1)%7];
            pod.verticalY=258;pod.verticalSpeed=249;pod.verticalForce=random|128;
            pod.timer=(random&15)|6;
        }
        world44ImposeGravity(pod,28,3);pod.y=pod.verticalY.tofloat();
        if(pod.y<240.0 && world44OverlapPlayer(g,pod.x,pod.y,pod.width,pod.height)) {
            hurtPlayer(g,{kind="podoboo",x=pod.x});if(p.dead) return;
        }
    }
    updateWorld44Platforms(g);

    // ROM metatiles $86/$87 are lava. Falling through their body is fatal.
    local column = floor((p.x + p.width * 0.5) / TILE_SIZE).tointeger();
    local row = floor((p.y + p.height - 1.0) / TILE_SIZE).tointeger() - 2;
    if(column >= 0 && column < g.areaWidth && row >= 0 && row < 13) {
        local meta = w.metatiles[column][row];
        if((meta == 0x86 || meta == 0x87) && p.y + p.height >= (row + 2) * 16.0) {
            killPlayer(g, ",\"cause\":\"lava\"");
        }
    }
}

function world44RemoveBridgeSection(g) {
    local w = g.world44;
    if(w.bridgeOffset >= 15) return false;
    local offset = w.bridgeOffset;
    if(offset == 0) {
        w.axeGone = true;
    } else if(offset == 1) {
        w.chainGone = true;
    } else {
        // SMBDIS BridgeCollapseData: bridge columns $98..$80, one ROM
        // metatile (16 pixels) every four frames.
        local column = 172 - (offset - 2);
        for(local row = 0; row < 13; row += 1)
            if(w.metatiles[column][row] == 0x89)
                setTile(g, column, row + 2, TILE_EMPTY);
        w.bridgeRight = column - 1;
    }
    emitSound(g, "blast");
    emitSound(g, "break");
    w.bridgeOffset += 1;
    return true;
}

function updateWorld44Transition(g) {
    if(!("world44" in g)) return false;
    if(g.input.resetQueued && ["world44Axe","world44VictoryWalk","world44Rescue",
            "world44EndWorld","worldComplete"].find(g.state)!=null) {
        resetRound(g);
        return true;
    }
    local w = g.world44, p = g.player;
    local ending=["world44Axe","world44VictoryWalk","world44Rescue","world44EndWorld","worldComplete"].find(g.state)!=null;
    if(ending) {
        world44PrepareActorGraphics(g);
        g.displayCameraX=g.cameraX;
        // Shared gameplay's NMI bookkeeping is below the castle early return.
        // Consume the previous pass's selected VRAM packet before this task.
        if(g.colorPhasePending && g.vramBufferAddrCtrl!=6) {
            g.displayColorPhase=g.pendingColorPhase;g.colorPhasePending=false;
        }
        g.vramBufferAddrCtrl=0;
        w.interval-=1;
        if(w.interval<0) {
            w.interval=20;
            if(w.worldEndTimer>0) w.worldEndTimer-=1;
        }
    }
    if(g.state == "world44Axe") {
        w.stateFrames+=1;
        local b=w.bowser;
        if(w.victoryTask==1) {
            // SetupVictoryMode is its own pass after BridgeCollapse.
            w.destinationPage=floor((g.cameraX+255.0)/256.0).tointeger()+1;
            emitSound(g,"castle_clear");w.clearStarted=true;
            w.victoryTask=2;g.state="world44VictoryWalk";w.stateFrames=0;
            return true;
        }
        if(b==null || b.hidden || b.fireDefeated || (b.defeated && !b.falling) || (b.defeated && b.y>=224.0)) {
            if(b!=null) {b.hidden=true;b.falling=false;}
            w.victoryTask=1;
            g.soundEvents.append("silence_music");parityRecordEvent(g,"music","silence");
            w.firebarSlots=array(5,null);w.projectiles=[];
            foreach(bar in w.firebars) bar.retired=true;
            foreach(pod in w.podoboos) {pod.retired=true;pod.awake=false;}
            return true;
        }
        if(b.defeated) {
            world44ImposeGravity(b,15,2);b.y=b.verticalY.tofloat();
            return true;
        }
        b.feetTimer-=1;
        if(b.feetTimer==0) {
            b.feetTimer=4;b.bodyControls=world44ToggleBit(b.bodyControls,1);
            world44RemoveBridgeSection(g);
            if(w.bridgeOffset==15) {
                b.defeated=true;b.falling=true;
                b.verticalY=b.y.tointeger();b.verticalSpeed=0;b.verticalForce=0;
                emitSound(g,"bowser_fall");parityRecordEvent(g,"sound","bowser_fall");
            }
        }
        return true;
    }
    if(g.state == "world44VictoryWalk") {
        w.stateFrames+=1;
        local walking=floor(p.x/256.0).tointeger()!=w.destinationPage || (p.x.tointeger()&255)<96;
        local savedInput=g.input;
        g.input=clone savedInput;
        g.input.left=false;g.input.right=walking;g.input.run=false;g.input.runDown=false;
        g.input.jumpDown=false;g.input.jumpQueued=false;g.input.fireQueued=false;
        updatePlayer(g,FIXED_DT);g.input=savedInput;
        world44CheckAxeContact(g);
        local scrolling=floor(g.cameraX/256.0).tointeger()!=w.destinationPage;
        g.displayCameraX=g.cameraX;g.previousScrollAmount=0;
        if(scrolling) {
            w.scrollFraction+=128;
            local amount=1+(w.scrollFraction>>8);w.scrollFraction=w.scrollFraction&255;
            g.cameraX+=amount;g.previousScrollAmount=amount;
            updateVramAreaParserScheduler(g);
        }
        if(g.state=="world44VictoryWalk" && !walking && !scrolling) {
            w.rescued=true;w.victoryTask=3;g.state="world44Rescue";w.stateFrames=0;
            parityRecordEvent(g,"gameplay","mushroom_retainer_saved");
        }
        return true;
    }
    if(g.state == "world44Rescue") {
        w.stateFrames += 1;
        p.nesXSpeed = 0; p.vx = 0.0; p.grounded = true;
        // NES PrintVictoryMessages does not award timer points. Castle clear
        // retains the timer/score; AwardGameTimerPoints belongs to flagpole
        // completion (and other revision profiles), not this ROM's ending.
        // PrintVictoryMessages accumulates four in SecondaryMsgCounter each
        // frame. Its carry advances PrimaryMsgCounter once per 64 frames. For
        // World 1-7, primary value four sets WorldEndTimer and advances to
        // PlayerEndWorld.
        if(w.secondaryMsgCounter==0) {
            if(w.primaryMsgCounter==0) g.vramBufferAddrCtrl=12;
            else if(w.primaryMsgCounter==2) g.vramBufferAddrCtrl=14;
        }
        // Primary=4 is dispatched on the following pass, with secondary zero.
        if(w.secondaryMsgCounter==0 && w.primaryMsgCounter>=4) {
            w.worldEndTimer=6;w.victoryTask=4;g.state="world44EndWorld";w.stateFrames=0;
        } else {
            w.secondaryMsgCounter+=4;
            if(w.secondaryMsgCounter>255) {
                w.secondaryMsgCounter=w.secondaryMsgCounter&255;w.primaryMsgCounter+=1;
            }
        }
        return true;
    }
    if(g.state == "world44EndWorld") {
        w.stateFrames += 1;
        p.nesXSpeed = 0; p.vx = 0.0; p.grounded = true;
        if(w.worldEndTimer == 0) {
            parityRecordEvent(g, "gameplay", "world44_complete");
            beginWorld51Load(g);
        }
        return true;
    }
    if(g.state == "worldComplete") {
        w.completeFrames += 1;
        p.nesXSpeed = 0; p.vx = 0.0; p.grounded = true;
        return true;
    }
    return false;
}

function world44DrawText(g, text, x, y) {
    local glyphs=[];
    foreach(character in text) {
        local glyph=0x24;
        if(character>=65 && character<=90) glyph=character-65+0x0A;
        else if(character>=48 && character<=57) glyph=character-48;
        else if(character==33) glyph=0x2B;
        else if(character==45) glyph=0x28;
        glyphs.append(glyph);
    }
    local roomPage=floor(g.world44.retainer.x/256.0)*256.0;
    drawHudGlyphs(glyphs,roomPage+x-visualCameraX(g),y);
}

function drawWorld44Actors(g, behind) {
    if(world44Assets == null) loadWorld44Assets();
    if(!("world44" in g) || world44Assets == null) return;
    local w = g.world44;
    if(w.loopDrawActors!=null) w=w.loopDrawActors;
    local frame = (g.nesFrameCounter + w.stateFrames) & 0xFF;
    if(w.drawAllHidden) return;
    if(behind) {
        foreach(plant in g.plants) if(plant.active) {
            oamBase=world44OamOffset(g,plant.slot);
            local pose="displayGfxFrame" in plant?plant.displayGfxFrame:0;
            screenOamTexture(world44Assets.plants[pose],plant.x-visualCameraX(g),plant.displayY+1,16,24);
        }
        return;
    }
    // Retainer OAM attribute $02 has no background-priority bit. Drawing
    // behind metatiles clips the last sprite scanline into the floor.
    if(w.retainer != null && !("hideRetainer" in w && w.hideRetainer))
        worldTexture(g, world44Assets.retainer, w.retainer.x, w.retainer.y + 1.0, 16.0, 24.0);
    local fireFrame=(g.nesFrameCounter+254)&255;
    local fireTexture = (fireFrame&8)!=0?world44Assets.firebarFlipped[(fireFrame>>2)&1]:world44Assets.firebar[(fireFrame>>2)&1];
    if(w.drawGameplay) foreach(bar in w.firebars) {
        if(!bar.awake || bar.retired || bar.x<=visualCameraX(g) || bar.x>visualCameraX(g)+255.0) continue;
        local drawBar=clone bar;drawBar.spinHigh=bar.drawSpinHigh;
        for(local index = 0; index < bar.length; index += 1) {
            local point = world44FirebarPoint(drawBar, index);
            oamBase=world44OamOffset(g,bar.slot)+index*4;
            // Firebar coordinates permit x=0; unlike GetXOffscreenBits,
            // the source rejects wrapped segments by their distance from the pivot.
            local screenX=point.x-visualCameraX(g);
            if(screenX>=0 && screenX<256)
                screenOamTexture(fireTexture,screenX,point.y+1.0,8.0,8.0,1);
        }
    }
    if(w.drawGameplay) foreach(platform in g.platforms) {
        if(!platform.awake || platform.retired) continue;
        local ys=platform.id==0x28?[platform.previousY]:
            [platform.drawY,(platform.drawY+128.0)%256.0];
        foreach(row,y in ys) if(y>=32.0) for(local x=0.0;x<platform.width;x+=8.0) {
            oamBase=world44OamOffset(g,platform.slot)+row*12+(x/8).tointeger()*4;
            screenOamTexture(world44Assets.platform,platform.previousX+x-visualCameraX(g),y+1.0,8.0,8.0);
        }
    }
    local b = w.bowser;
    if(b != null && !b.drawHidden) {
        local right=(b.drawMovingDir&1)!=0;
        local pose=((b.drawControls & 0x80)!=0?2:0)+(b.drawControls & 1);
        // b.x is the front object. The rear is +16 when facing left,
        // -16 when facing right, and always eight pixels below the front.
        // DrawSpriteObject tests direction bit 1 for tile flipping, while
        // Bowser's rear placement tests bit 0. Initial $df sets both bits.
        local facing=((b.drawMovingDir&2)!=0?"left":"right")+(w.bowserPaletteReady?"":"castle");
        oamBase=world44OamOffset(g,b.slot);
        screenOamTexture(world44Assets.bowserHalves["front"+facing][pose],b.drawX-visualCameraX(g),b.drawY+1,16,24);
        oamBase=world44OamOffset(g,b.rearSlot);
        screenOamTexture(world44Assets.bowserHalves["rear"+facing][pose],b.drawX+(right?-16:16)-visualCameraX(g),b.drawY+9,16,24);
    }
    if(w.drawGameplay) foreach(shot in w.projectiles) {
        oamBase=world44OamOffset(g,shot.slot);
        screenOamTexture((fireFrame&2)!=0?world44Assets.bowserFlameFlipped:world44Assets.bowserFlame,floor(shot.drawX)-visualCameraX(g),floor(shot.drawY)+1.0,24.0,8.0);
    }
    if(w.drawGameplay) foreach(pod in w.podoboos) if(pod.awake && !pod.retired && pod.drawY<240.0) {
        world44CollectPodobooBlankRow(g,pod);
        oamBase=world44OamOffset(g,pod.slot)+8;
        screenOamTexture(pod.drawSpeed<128?world44Assets.podobooDown:world44Assets.podoboo,
            pod.x-visualCameraX(g),pod.drawY+9.0,16.0,16.0);
    }
    if(g.state == "world44Rescue" || g.state == "world44EndWorld" ||
       g.state == "worldComplete") {
        // Nametable addresses $2548, $25c5 and $2605 in the original ROM.
        // The first message remains visible when the second message arrives.
        if(g.state!="world44Rescue" || w.stateFrames>=2) world44DrawText(g,isLuigiActive(g)?"THANK YOU LUIGI!":"THANK YOU MARIO!",64.0,80.0);
        if(w.primaryMsgCounter>2 || (w.primaryMsgCounter==2 && w.secondaryMsgCounter>=8)) {
            world44DrawText(g,"BUT OUR PRINCESS IS IN",40.0,112.0);
            world44DrawText(g,"ANOTHER CASTLE!",40.0,128.0);
        }
    }
}


function isWorld44(g) {return g.world==4 && g.level==4;}

function updateWorld44DeathReload(g) {
    g.deathReloadFrames+=1;
    if(g.deathReloadFrames==1) {
        // World3 castle has no halfway checkpoint.
        g.checkpointPage=0;g.lives-=1;
        if(g.lives<=0) {g.lives=0;g.state="gameOver";g.player.dead=false;
            emitSound(g,"game_over");return;}
    }
    if(g.deathReloadFrames>=166) startLevel(g,4,4,true);
}

function updateWorld44Platforms(g) {
    foreach(platform in g.platforms) {
        if(platform.retired) continue;
        if(platform.x<g.cameraX-73.0) {
            platform.retired=true;
            if(platform.slot>=0) {
                g.world44.firebarSlots[platform.slot]=null;
                g.world44.firebarSlotHigh[platform.slot]=platform.id==0x2B?255:0;
            }
            continue;
        }
        if(!platform.awake) {
            if((g.vramAreaParserTask&7)==7) continue;
            local projected=g.cameraX+(g.player.nesXScroll>0?g.player.nesXScroll:0);
            if(platform.spawnX>floor((projected+303.0)/16.0)*16.0) continue;
            for(local slot=0;slot<5;slot+=1) if(g.world44.firebarSlots[slot]==null) {
                platform.slot=slot;g.world44.firebarSlots[slot]=platform;break;
            }
            if(platform.slot<0) continue;
            platform.awake=true;continue;
        }
        local oldX=platform.x,oldY=platform.y;
        platform.previousX=oldX;platform.previousY=oldY;
        if(platform.id==0x28) {
            if((g.nesFrameCounter&3)==0) {
                if((platform.primaryCounter&1)==0) {
                    if(platform.secondaryCounter==14) platform.primaryCounter+=1;
                    else platform.secondaryCounter+=1;
                } else {
                    if(platform.secondaryCounter==0) platform.primaryCounter+=1;
                    else platform.secondaryCounter-=1;
                }
            }
            local speed=platform.secondaryCounter;
            if((platform.primaryCounter&2)==0) speed=-speed;
            platform.fraction+=speed/16.0;
            local dx=floor(platform.fraction);
            platform.fraction-=dx;platform.x+=dx;
            world44PlatformCollision(g,platform,oldX,oldY,platform.x,platform.y);
        } else {
            platform.fraction+=platform.speed;
            local dy=floor(platform.fraction);platform.fraction-=dy;
            platform.y=(oldY+dy+256.0)%256.0;
            // Small lift objects draw two 24px platforms separated by 128px.
            // Do not carry a rider across the vertical wrapping seam.
            foreach(offset in [0.0,128.0]) {
                local before=(oldY+offset)%256.0,after=(platform.y+offset)%256.0;
                if(abs(after-before)<2.0)
                    world44PlatformCollision(g,platform,oldX,before,platform.x,after);
            }
        }
    }
}

function world44PlatformCollision(g,platform,oldX,oldY,newX,newY) {
    local p=g.player;
    local canonicalY=p.big&&!p.crouching?p.y:p.y-16.0;
    if(canonicalY<0.0 || canonicalY>=208.0 || p.dead || oldY<32.0) return;
    local left=p.x+(p.big&&!p.crouching?2.0:3.0),right=p.x+(p.big&&!p.crouching?14.0:13.0);
    local top=canonicalY+(p.big&&!p.crouching?8.0:20.0),bottom=canonicalY+32.0;
    local height=platform.id==0x28?13.0:6.0;
    if(right<oldX || left>oldX+platform.width || bottom<oldY || top>oldY+height) return;
    local headDifference=oldY+height-top;
    if(headDifference>=0 && headDifference<4.0 && p.nesYSpeed<0) p.nesYSpeed=1;
    local feetDifference=bottom-oldY;
    if(feetDifference>=0.0 && feetDifference<6.0 && p.nesYSpeed>=0) {
        p.x+=newX-oldX;p.pendingPlatformXScroll+=(newX-oldX).tointeger();
        p.y=newY-p.height;p.grounded=true;p.entranceFalling=false;
        p.vy=0.0;p.nesYSpeed=0;p.nesYMoveForce=0;
        return;
    }
    if(right-oldX>=0.0 && right-oldX<8.0) impedePlayerMove(g,p,1);
    else if(oldX+platform.width-left-1.0>=0.0 && oldX+platform.width-left-1.0<9.0) impedePlayerMove(g,p,2);
}

function world44FlameHitsPlayer(g,shot) {
    local p=g.player;
    if(p.dead) return false;
    local big=p.big&&!p.crouching,canonicalY=big?p.y:p.y-16.0;
    local left=p.x+(big?2.0:3.0),right=p.x+(big?14.0:13.0);
    local top=canonicalY+(big?8.0:20.0),bottom=canonicalY+32.0;
    // ROM bounding box control $08 is the flame's central four pixels.
    return right>=shot.x+6.0 && left<=shot.x+10.0 &&
        bottom>=shot.y+4.0 && top<=shot.y+8.0;
}

function world44BowserHitsPlayer(g,b) {
    if((g.nesFrameCounter&1)!=0) return false;
    local p=g.player,big=p.big&&!p.crouching,canonicalY=big?p.y:p.y-16.0;
    local left=p.x+(big?2.0:3.0),right=p.x+(big?14.0:13.0);
    local top=canonicalY+(big?8.0:20.0),bottom=canonicalY+32.0;
    foreach(rear in [false,true]) {
        local x=b.x+(rear?((b.movingDir&1)!=0?-16.0:16.0):0.0);
        local y=b.y+(rear?8.0:0.0);
        if(right>=x && left<=x+16.0 && bottom>=y+2.0 && top<=y+21.0) return true;
    }
    return false;
}

// Serializer contract: live runtime phase only, never route-frame lookup.
function world44RomMode(g) {
    if(g.state=="playing") return {oper_mode=1,oper_mode_task=3,game_engine_subroutine=g.player.dead?11:8};
    if(["world44Axe","world44VictoryWalk","world44Rescue","world44EndWorld","worldComplete"].find(g.state)!=null)
        return {oper_mode=2,oper_mode_task=g.world44.victoryTask,game_engine_subroutine=8};
    return null; // Shared serializer retains its existing death/load branches.
}

function world44ImposeGravity(actor,amount,maxSpeed) {
    local sum=actor.verticalDummy+actor.verticalForce;
    actor.verticalDummy=sum&255;
    actor.verticalY+=world13SignedByte(actor.verticalSpeed)+(sum>>8);
    sum=actor.verticalForce+amount;
    actor.verticalForce=sum&255;actor.verticalSpeed=(actor.verticalSpeed+(sum>>8))&255;
    // CMP maximum / BMI; then CMP $80 / BCC before clamping.
    if(((actor.verticalSpeed-maxSpeed)&128)==0 && actor.verticalForce>=128) {
        actor.verticalSpeed=maxSpeed;actor.verticalForce=0;
    }
}

// The axe is actionable from the feet but solid to the side probes.
function world44CheckAxeSides(g) {
    local p=g.player,w=g.world44;
    local canonicalY=p.big&&!p.crouching?p.y:p.y-16.0;
    foreach(side in [0,1]) foreach(offset in (p.big&&!p.crouching?[8.0,24.0]:[24.0])) {
        if(canonicalY<(offset==8.0?32.0:8.0) || canonicalY>=(offset==8.0?228.0:208.0)) continue;
        local x=floor((p.x+(side==0?2.0:13.0))/16.0).tointeger();
        local row=floor((canonicalY+offset)/16.0).tointeger()-2;
        if(x<0 || x>=w.metatiles.len() || row<0 || row>=13) continue;
        if(w.metatiles[x][row]==0xc5 && !(x*13+row in w.clearedFootCells)) {
            impedePlayerMove(g,p,side==0?2:1);return;
        }
    }
}

function world44CheckAxeContact(g) {
    local w=g.world44,p=g.player;
    local row=floor((p.y+p.height)/16.0).tointeger()-2;
    if(p.nesYSpeed<0 || row<0 || row>=13) return false;
    local left=floor((p.x+3.0)/16.0).tointeger(),right=floor((p.x+12.0)/16.0).tointeger();
    if(left<0 || right>=g.areaWidth) return false;
    local leftKey=left*13+row,rightKey=right*13+row;
    local a=leftKey in w.clearedFootCells?0:w.metatiles[left][row];
    local b=rightKey in w.clearedFootCells?0:w.metatiles[right][row];
    if((a!=0?a:b)!=0xC5) return false;
    // PlayerBGCollision saves the left metatile but the right probe owns $06/$07.
    // EraseCoinMetatile therefore clears the right cell, even on a left-foot axe.
    w.clearedFootCells[rightKey] <- true;
    if(!(rightKey in w.footEraseAges)) w.footEraseAges[rightKey] <- 0;
    g.vramBufferAddrCtrl=6;
    local firstContact=g.state=="playing";
    g.state="world44Axe";w.victoryTask=0;w.stateFrames=0;
    p.nesXSpeed=24;p.vx=p.nesXSpeed/16.0*NES_FRAME_RATE;
    if(firstContact) {
        foreach(platform in g.platforms) {platform.previousX=platform.x;platform.previousY=platform.y;}
        parityRecordEvent(g,"gameplay","axe_touched");
    }
    return true;
}

function parseWorld44AreaColumn(g,task) {
    // IncrementColumnPos follows the second 8px render pass (tasks 4/0).
    if(task==4 || task==0) g.world44.currentColumn+=1;
    if(task==7) g.world44.parserColumn=floor(g.cameraX/32.0).tointeger()*2+22;
    if(task!=7 && task!=3) return;
    local column=g.world44.parserColumn+(task==3?1:0);
    foreach(plant in g.plants) if(!plant.awake && !plant.retired && (plant.x-8)/16==column) {
        plant.retired=true;
        for(local slot=0;slot<5;slot+=1) if(g.world44.firebarSlots[slot]==null) {
            plant.slot=slot;plant.awake=true;plant.active=true;plant.retired=false;
            g.world44.firebarSlots[slot]=plant;break;
        }
    }
    if(column==76 || column==140) g.world44.loopCommand=true;
    if(column in g.world44.loopBufferedColumns) {
        delete g.world44.loopBufferedColumns[column];
        g.world44.metatiles[column]=clone ROM_WORLD_4_4_METATILES[column];
        foreach(row,meta in g.world44.metatiles[column]) setTile(g,column,row+2,world44TileForMeta(meta));
    }
    // DrawAxe selects the Bowser sprite-palette packet as its column parses.
    if(column==g.world44.axeX/16.0) g.vramBufferAddrCtrl=8;
    if(g.world44.scrollLockColumns.find(column)!=null)
        g.world44.scrollLocked=!g.world44.scrollLocked;
}

function world44ConsumeTimerPresentation(g, secondarySelected, discardPrimary) {
    local w=g.world44;
    if(discardPrimary) w.bowserPaletteReady=true;
    if(!("timerPacketValue" in w)) {
        w.timerPacketValue <- null;w.timerLastValue <- g.displayTime;
    }
    if(g.time!=w.timerLastValue) {
        w.timerLastValue=g.time;w.timerPacketValue=g.time;
    }
    // NMI's fixed axe-palette packet clears buffer 1 without displaying its
    // queued timer digits. Only a later RunGameTimer write can replace them.
    if(discardPrimary) w.timerPacketValue=null;
    else if(!secondarySelected && w.timerPacketValue!=null) {
        g.displayTime=w.timerPacketValue;w.timerPacketValue=null;
    }
}

function world44PrepareActorGraphics(g) {
    local w=g.world44,b=w.bowser;
    // EraseCoinMetatile changes collision immediately, but the queued primary
    // VRAM packet is consumed on the next presentation pass; capture sees that
    // prepared nametable on the following frame (two frames after contact).
    // The right probe may erase the axe itself before bridge collapse begins.
    foreach(key,age in w.footEraseAges) {
        w.footEraseAges[key]=age+1;
        w.drawClearedFootCells[key] <- true;
    }
    w.oamPhase=(w.oamPhase+1)%3;w.drawGameplay=g.state=="playing";
    w.drawAllHidden=g.state=="world44Axe" && w.stateFrames==0 && !w.clearStarted;
    w.drawBridgeRight=w.bridgeRight;w.drawAxeGone=w.axeGone;w.drawChainGone=w.chainGone;
    // The PPU consumes the preceding OAM page. Normal enemies prepare graphics
    // before movement; firebars/flames/Bowser prepare after movement.
    foreach(bar in w.firebars) bar.drawSpinHigh=bar.spinHigh;
    if(b!=null) {b.drawX=b.x;b.drawY=b.y;b.drawMovingDir=b.movingDir;b.drawControls=b.bodyControls;b.drawHidden=b.hidden;}
    foreach(pod in w.podoboos) {pod.drawY=pod.previousY;pod.drawSpeed=pod.previousSpeed;}
    foreach(shot in w.projectiles) {shot.drawX=shot.x;shot.drawY=shot.y;}
    foreach(platform in g.platforms) platform.drawY=platform.previousY;
}

function world44OamOffset(g,slot) {
    local offsets=[0,0x58,0xa0];local value=0x30+slot*24+offsets[(g.world44.oamPhase+2)%3];
    return value>=256?(value+0x28)&255:value;
}

// Next-world dependency only. Full 5-1 gameplay is owned by a later task.
function world44NextLevelDescriptor() {
    return {world=5,level=1,stage="world51",areaPointer=0x2a,internalArea=0,
        entry={x=40,y=176},time=300,wholeLevelAccepted=false};
}
function beginWorld51Load(g) {
    local scene=clone g;scene.player=clone g.player;scene.world44=clone g.world44;
    g.loadingScene <- scene;g.loadingWorldTransition <- true;g.loadingWaited <- false;
    g.loadingRenderWorld <- g.world;g.loadingRenderLevel <- g.level;
    g.loadingRenderCameraX <- g.cameraX;g.loadingPlayerBig <- g.player.big;
    g.loadingPlayerFire <- g.player.fire;g.loadingRemainingTime <- g.time;
    g.world=5;g.level=1;g.state="nextStageLoad";g.stageLoadFrames=0;
}

// Original ProcessLoopCommand/ExecGameLoopback: state-driven, never movie-driven.
function world44ProcessLoopCommand(g) {
    local w=g.world44;
    if(!w.loopCommand || (w.currentColumn&15)!=0 || (g.vramAreaParserTask&7)==7) return false;
    local free=false;foreach(slot in w.firebarSlots) if(slot==null) free=true;
    if(!free) return false;
    local page=w.currentColumn>>4;
    if(page!=5 && page!=9) return false;
    local p=g.player, canonicalY=(p.big&&!p.crouching?p.y:p.y-16).tointeger()&255;
    local correct=canonicalY==(page==5?0x40:0xb0) && p.grounded;
    w.loopDecisions.append({page=page,y=canonicalY,grounded=p.grounded,correct=correct});
    w.loopCommand=false;
    if(correct) return true;
    // Keep the prior DMA page for one presentation after the logical rewind.
    local oldDraw=clone w;
    foreach(key in ["firebars","projectiles","podoboos"]) {
        oldDraw[key]=[];
        foreach(actor in w[key]) {
            local draw=clone actor;draw.x-=1024.0;
            if("drawX" in draw) draw.drawX-=1024.0;
            oldDraw[key].append(draw);
        }
    }
    oldDraw.bowser=clone w.bowser;oldDraw.bowser.drawX-=1024.0;
    oldDraw.retainer=clone w.retainer;oldDraw.retainer.x-=1024.0;
    w.loopDrawActors=oldDraw;
    // Preserve the two existing block-buffer pages as page coordinates rewind.
    // Parser tasks subsequently replace columns from the ROM restart offset.
    local retained={};
    for(local column=w.currentColumn-32;column<w.currentColumn;column+=1)
        if(column>=0 && column<w.metatiles.len()) retained[column-64] <- clone w.metatiles[column];
    w.loopLeftGuard={};w.loopBufferedColumns={};w.loopCount+=1;
    foreach(column,tiles in retained) {
        if(column<0) w.loopLeftGuard[column] <- tiles;
        else {
            w.metatiles[column]=tiles;w.loopBufferedColumns[column] <- true;
            foreach(row,meta in tiles) setTile(g,column,row+2,world44TileForMeta(meta));
        }
    }
    // Preserve low-byte positions, motion, timer, lives, slot fractions and spin.
    p.x-=1024.0;p.previousX-=1024.0;
    g.cameraX-=1024.0;g.displayCameraX-=1024.0;
    w.currentColumn-=64;w.parserColumn-=64;
    w.areaDataOffset=page==5?0x12:0x36;
    w.firebarSlots=array(5,null);w.projectiles=[];w.flames=[];
    local flameTimerCtrl=w.bowser.flameTimerCtrl;
    g.platforms=[];world44ParseCastleObjects(g);world44InitializePlants(g);
    w.bowser.flameTimerCtrl=flameTimerCtrl;
    // A restarted enemy stream skips entries left of the visible right boundary.
    foreach(bar in w.firebars) if(bar.x-4<g.cameraX+255.0) bar.retired=true;
    foreach(pod in w.podoboos) if(pod.x<g.cameraX+255.0) pod.retired=true;
    return true;
}

function world44InitializePlants(g) {
    g.plants=[];
    foreach(x,column in ROM_WORLD_4_4_METATILES) foreach(row,meta in column)
        if(meta==0x10 || meta==0x12) g.plants.append({x=x*16.0+8,y=(row+2)*16.0,
            baseY=(row+2)*16.0,displayY=(row+2)*16.0,direction=1,moving=false,timer=0,
            active=false,awake=false,retired=false,slot=-1});
}
function world44UpdatePlants(g) {
    local p=g.player;
    local leftBound=world21PlantLeftBound(g.cameraX);
    foreach(plant in g.plants) if(plant.awake && (!plant.active || floor(plant.x)<leftBound)) {
        if(plant.slot>=0) g.world44.firebarSlots[plant.slot]=null;
        plant.active=false;plant.slot=-1;plant.retired=true;
    }
    foreach(plant in g.plants) {
        if(!plant.active || (!true &&
            (plant.x>g.cameraX+304 || plant.x<g.cameraX-32))) continue;

        plant.displayY <- "previousY" in plant?plant.previousY:plant.y;
        plant.previousY <- plant.y;
        if(true && p.dead) continue;
        local wasWaiting=plant.timer>0;
        if(wasWaiting) plant.timer-=1;
        if(!wasWaiting || (true && plant.timer==0)) {
            if(!plant.moving) {
                // PlayerEnemyDiff keeps the distance in its low byte; the
                // page subtraction only chooses its sign before negation.
                local distance=abs(floor(p.x).tointeger()-plant.x.tointeger());
                if(true) distance=distance & 255;
                if(plant.direction>0 && distance<33) continue;
                plant.direction=-plant.direction;plant.moving=true;
            }
            // MovePiranhaPlant compares only the destination of this leg,
            // and only after its odd-frame movement. Testing both endpoints
            // on a skipped frame reverses a new rise at its starting point.
            if((g.nesFrameCounter&1)!=0) {
                local target=plant.direction<0?plant.baseY-24:plant.baseY;
                plant.y=clampValue(plant.y+plant.direction,plant.baseY-24,plant.baseY);
                if(plant.y==target) {
                    plant.moving=false;plant.timer=64;
                }
            }
        }
        foreach(ball in g.fireballs) {
            if(ball.active && !ball.exploding && overlaps(ball.x,ball.y,ball.width,ball.height,
                plant.x+3,plant.y+1,10,22)) {
                plant.active=false;g.score+=200;explodeFireball(ball);emitSound(g,"kick");
            }
        }
        local touchingPlant=overlaps(p.x+3,p.y+4,10,p.height-4,plant.x+3,plant.y+1,10,22);
        if(true) {
            // Piranhas use bounding-box control 9: inclusive [$03,$0e,$0d,$14].
            // PlayerEnemyCollision only runs on even FrameCounter passes.
            local tall=p.big && !p.crouching;
            touchingPlant=g.state=="playing" && (g.nesFrameCounter&1)==0 && overlaps(
                floor(p.x)+(tall?2:3),floor(p.y)+(tall?8:4),tall?13:11,tall?25:13,
                floor(plant.x)+3,floor(plant.y)+14,11,7);
        }
        if(plant.active && plant.y<plant.baseY && !p.dead && touchingPlant) {
            if(p.starTimer>0) {plant.active=false;g.score+=200;}
            else hurtPlayer(g);
        }
    }
    foreach(plant in g.plants) if(plant.active) {
        plant.displayGfxFrame <- "preparedGfxFrame" in plant?plant.preparedGfxFrame:((((g.nesFrameCounter+255)&8)==0)?1:0);
        plant.preparedGfxFrame <- ((g.nesFrameCounter&8)==0)?1:0;
        g.world44.firebarSlotHigh[plant.slot]=plant.moving?1:0;
        g.world44.slotVerticalDummy[plant.slot]=(plant.baseY.tointeger()-24)&255;
    }
}


function world44CollectPodobooBlankRow(g,pod) {
    // EnemyGraphicsTable's first Podoboo row is $fc,$fc. These transparent
    // sprites still consume two of the PPU's eight slots on each scanline.
    if(!oamCollecting || pod.drawY<0 || pod.drawY>=239) return;
    foreach(column in [0,1]) {
        local x=floor(pod.x-visualCameraX(g)).tointeger()+column*8;
        if(x>0 && x<256) oamEntries[(world44OamOffset(g,pod.slot)+column*4)&255] <- {y=pod.drawY+1};
    }
}
