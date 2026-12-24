// World 1-4. Terrain comes from the ROM's L_CastleArea1 parser output; the
// verified ROM and Mesen remain offline extraction tools only.
if(!("ROM_WORLD_1_4_AREA" in getroottable())) dofile("scripts/generated/world14_data.nut");
if(!("ROM_WORLD_1_4_METATILES" in getroottable())) dofile("scripts/generated/world14_map.nut");
if(!("WORLD54_OAM_CELLS" in getroottable())) dofile("scripts/generated/world54_oam.nut");
world14Assets <- null;
world14AudioAssets <- {
    theme = "assets/audio/castle_theme.wav",
    fast = "assets/audio/castle_fast.wav",
    clear = "assets/audio/castle_clear.wav",
    bowserFire = "assets/audio/bowser_fire.wav",
    bowserFall = "assets/audio/bowser_fall.wav"
};

// SMBDIS FirebarPosLookupTbl, FirebarTblOffsets and FirebarMirrorData.
// The ROM rotates a 16.8 spin state and indexes this quarter-circle table;
// it does not use a floating-point sine.
WORLD14_FIREBAR_POS <- [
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
WORLD14_FIREBAR_OFFSETS <- [0,9,18,27,36,45,54,63,72,81,90,99];
WORLD14_FIREBAR_MIRROR <- [1,3,2,0];
WORLD14_FIREBAR_SPEED <- [0x28,0x38,0x28,0x38,0x28];
WORLD14_FIREBAR_DIRECTION <- [0,0,0x10,0x10,0];
WORLD14_FLAME_TIMERS <- [0xbf,0x40,0xbf,0xbf,0xbf,0x40,0x40,0xbf];
WORLD14_FLAME_Y <- [0x90,0x80,0x70,0x90];
WORLD14_RIGHT_GUARD <- array(16, [98,0,0,0,0,0,0,0,0,0,0,98,98]);

function isWorld14(g) { return g.world == 1 && g.level == 4; }

function loadWorld14Assets() {
    // Keep this level's cell registry local; the shared OAM extractor need not
    // know about World14 to apply NES edge clipping and scanline priority.
    if("OAM_TEXTURE_CELLS" in getroottable()) {
        foreach(entry in WORLD54_OAM_CELLS) {
            local found=false;
            foreach(existing in OAM_TEXTURE_CELLS) if(existing[0]==entry[0]) {found=true;break;}
            if(!found) OAM_TEXTURE_CELLS.append(entry);
        }
    }
    local metatiles = {};
    foreach(column in ROM_WORLD_1_4_METATILES)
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
    world14Assets = {
        bowserHalves=bowserHalves,
        spriteZero=loadTexture("assets/world44/sprite-zero.png"),
        coins=coins,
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
        bowserFlameFlipped = loadTexture("assets/world44/bowser-flame-flipped.png"),
        hiddenCoinUsed = loadTexture("assets/world14/metatile-95-used.png"),
        audio = world14AudioAssets,
        manifest = "assets/world14/manifest.json"
    };
    local bumpedBlock = loadTexture("assets/world64/bumped-block.png");
    local bumpedCells = [];
    for(local cell = 0; cell < 4; cell += 1)
        bumpedCells.append(loadTexture("assets/world64/bumped-block-cell-" + cell + ".png"));
    if("oamTextureCells" in getroottable())
        oamTextureCells[bumpedBlock] <- {columns = 2, rows = 2, cells = bumpedCells};
    world14Assets.bumpedBlock <- bumpedBlock;
    local szMasks = [];
    for(local phase = 0; phase < 6; phase += 1)
        szMasks.append(loadTexture("assets/world64/sprite-zero-mask-" + phase + ".png"));
    world14Assets.spriteZeroMasks <- szMasks;
    if("assets" in getroottable() && assets != null) {
        assets.world14 <- world14Assets;
        if(!("world43" in assets) && "loadWorld43Assets" in getroottable()) loadWorld43Assets();
    }
    return world14Assets;
}

function world14TileForMeta(meta) {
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

function world14BuildCollision(g) {
    g.tiles = array(TILE_STRIDE * LEVEL_HEIGHT, TILE_EMPTY);
    g.levelCoins = [];
    for(local x = 0; x < ROM_WORLD_1_4_METATILES.len(); x += 1)
        for(local row = 0; row < 13; row += 1) {
            local meta = g.world14.metatiles[x][row];
            setTile(g, x, row + 2, world14TileForMeta(meta));
            if(meta == 0xC2) g.levelCoins.append({x=x*16.0,y=(row+2)*16.0,
                width=16.0,height=16.0,active=true});
        }
}

function world14ParseCastleObjects(g) {
    local data = ROM_WORLD_1_4_ENEMY;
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
        // World 1-4 runs in normal mode (SecondaryHardMode == 0): skip difficulty-tagged objects.
        if((b & 0x40) != 0 && !isPrimaryHardMode(g)) { cursor += 2; pageSelected = false; continue; }
        if(id >= 0x1B && id <= 0x1F) {
            local longBar = id == 0x1F;
            firebars.append({
                unit = unit, row = row, id = id,
                x = unit * 16.0 + 4.0, y = row * 16.0 + 4.0,
                length = longBar ? 12 : 6,
                spinLow = 0, spinHigh = 0, drawSpinHigh = 0,
                awake = false, retired = false, slot = -1, duplicateSlot = -1,
                spinSpeed = WORLD14_FIREBAR_SPEED[id - 0x1B],
                spinDirection = WORLD14_FIREBAR_DIRECTION[id - 0x1B]
            });
        } else if(id == 0x2D) {
            bowser = {
                x = unit * 16.0, y = row * 16.0, width = 32.0, height = 32.0,
                originX = unit * 16.0, direction = -1, hp = 5, defeated = false,
                awake = false, slot = -1, rearSlot = -1, fireDefeated = false,
                drawX = unit * 16.0, drawY = row * 16.0, drawMovingDir = 0xDF, drawControls = 0,
                falling = false, hidden = false, drawHidden = false, vy = 0.0, ySpeed = 0.0,
                fireTimer = 0xDF, feetTimer = 32, feetFrame = 0,
                // InitBowser also stores the fire timer byte in MovingDir.
                // Graphics uses bit 0; patrol logic compares the full byte.
                bodyControls = 0, movementSpeed = 2, movingDir = 0xDF,
                maxRange = 0x21, flameTimerCtrl = 0, flameYOffset = 0,
                jumpTimer = 32, verticalY = row * 16, verticalSpeed = 0, verticalForce = 0, verticalDummy = 0
            };
        } else if(id == 0x35) {
            retainer = {x = unit * 16.0, y = 184.0, width = 16.0, height = 24.0};
        } else if(id == 0x0C) {
            podoboos.append({x = unit * 16.0, y = 258.0, awake = false, retired = false, slot = -1,
                timer = 1, previousY = 258.0, previousSpeed = 0, drawY = 258.0, drawSpeed = 0,
                verticalY = 258, verticalSpeed = 0, verticalForce = 0, verticalDummy = 0,
                width = 16.0, height = 16.0});
        } else if(id == 0x2B || id == 0x2C || id == 0x28) {
            g.platforms.append({id = id, spawnX = unit * 16.0, x = unit * 16.0 + (id == 0x28 ? 0.0 : 12.0), y = row * 16.0,
                previousX = unit * 16.0, previousY = row * 16.0, drawY = row * 16.0,
                width = id == 0x28 ? 32.0 : 24.0, awake = false, retired = false, slot = -1,
                fraction = 0.0, secondaryCounter = 0, primaryCounter = 0,
                speed = id == 0x2B ? -240.0 / 256.0 : 240.0 / 256.0});
        } else if(id == 0x15) {
            g.world14.flameSourceX = unit * 16.0;
        }
        cursor += 2;
        pageSelected = false;
    }
    g.world14.firebars = firebars;
    g.world14.bowser = bowser;
    g.world14.retainer = retainer;
    g.world14.podoboos = podoboos;
}

function startWorld14(g) {
    if(world14Assets == null) loadWorld14Assets();
    g.world = 1;
    g.level = 4;
    g.stage = "world14";
    g.area = "castle";
    g.romBackgroundCollision = true;
    g.areaWidth = ROM_WORLD_1_4_METATILES.len();
    clearAreaObjects(g);
    g.plants = []; g.platforms = []; g.enterablePipes = []; g.sidePipeX = -1;
    g.flagX = 100000.0; g.castleX = 100000.0; g.castleFlagVisible = false;
    g.endLevelScrollLocked = false; g.fireworks = []; g.floatingScores = [];
    local resetWorld = {
        metatiles = [], bowserPaletteReady = false,
        baseMetatiles = ROM_WORLD_1_4_METATILES,
        firebars = [], bowser = null, retainer = null, podoboos = [],
        flameSourceX = -1.0, ambientFlameTimer = 0, random = [65,97,227,32,230,167,106], interval = 0,
        oamPhase = 0, drawGameplay = true, drawAllHidden = false, wasTransforming = false,
        firebarSlots = array(5, null), firebarSlotHigh = array(5, 0), slotVerticalDummy = array(5, 0), slotXForce = array(5, 0),
        projectiles = [], flames = [], bridgeRight = 140,
        axeX = 141.0 * 16.0, stateFrames = 0, clearStarted = false,
        rescued = false, completeFrames = 0, axeSparkle = 0,
        bridgeOffset = 0, axeGone = false, chainGone = false,
        drawBridgeRight = 140, drawAxeGone = false, drawChainGone = false,
        primaryMsgCounter = 0, secondaryMsgCounter = 0, worldEndFrames = 0,
        victoryTask = 0, destinationPage = 0, scrollFraction = 0, worldEndTimer = 0,
        scrollLocked = false, parserColumn = 24, clearedFootCells = {}, scrollLockColumns = [],
        footEraseAges = {}, drawClearedFootCells = {},
        currentColumn = 24
    };
    if("world14" in g) g.world14 = resetWorld; else g.world14 <- resetWorld;
    foreach(column in ROM_WORLD_1_4_METATILES) g.world14.metatiles.append(clone column);
    local areaPage = 0;
    for(local i = 2; i + 1 < ROM_WORLD_1_4_AREA.len(); i += 2) {
        local a = ROM_WORLD_1_4_AREA[i], b = ROM_WORLD_1_4_AREA[i + 1];
        if((b & 128) != 0) areaPage += 1;
        if((a & 15) == 13 && (b & 64) == 0) areaPage = b & 31;
        if((a & 15) == 13 && ((b & 127) == 70 || (b & 127) == 71))
            g.world14.scrollLockColumns.append(areaPage * 16 + (a >> 4));
    }
    world14BuildCollision(g);
    world14ParseCastleObjects(g);
    foreach(pod in g.world14.podoboos) if(pod.x <= 303.0) {
        for(local slot = 0; slot < 5; slot += 1) if(g.world14.firebarSlots[slot] == null) {
            pod.slot = slot; pod.awake = true; g.world14.firebarSlots[slot] = pod;
            world14ImposeGravity(pod, 28, 3); world14ImposeGravity(pod, 28, 3);
            pod.y = pod.verticalY.tofloat(); break;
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
    g.time = 300; g.displayTime = 300; g.gameTimerControl = 23; g.hurryActive = false;
    g.state = "playing"; g.stateTimer = 0.0;
    g.soundEvents.append("resume_music");
    return g;
}

function world14BridgePresent(g) {
    if(!("world14" in g)) return false;
    return g.world14.bridgeRight >= 128;
}

function world14TileTexture(g, tx, ty, tile) {
    if(world14Assets == null) loadWorld14Assets();
    if(!("world14" in g) || tx < 0 || tx >= g.areaWidth || ty < 2 || ty >= LEVEL_HEIGHT)
        return null;
    local row = ty - 2, meta = g.world14.metatiles[tx][row];
    if((tx * 13 + row) in g.world14.drawClearedFootCells) return null;
    if(meta == 0 || meta == 0xC2) return null;
    if(meta == 0x52 && tile == TILE_EMPTY) return null;
    if(g.world14.drawAxeGone && meta == 0xC5) return null;
    if(g.world14.drawChainGone && meta == 0x0C) return null;
    if(meta == 0x89 && tx > g.world14.drawBridgeRight) return null;
    if(meta == 0x5F && tile == TILE_USED) return world14Assets.hiddenCoinUsed;
    if((meta == 0xC1 || meta == 0xC0) && tile == TILE_USED) return world14Assets.metatiles[0xC4];
    if(meta in world14Assets.questions) return world14Assets.questions[meta][g.displayColorPhase];
    return meta in world14Assets.metatiles ? world14Assets.metatiles[meta] : null;
}

function drawWorld14Background(g) {
    // CastlePaletteData makes ROM metatiles $86/$87 the animated lava surface
    // and body. The shared black backdrop is supplied by the parent renderer.
    if(world14Assets == null) loadWorld14Assets();
    foreach(index, column in WORLD14_RIGHT_GUARD) foreach(row, meta in column)
        if(meta != 0 && meta in world14Assets.metatiles)
            worldTexture(g, world14Assets.metatiles[meta], (g.areaWidth + index) * 16.0, (row + 2) * 16.0, 16, 16);
    return null;
}

function world14OverlapPlayer(g, x, y, width, height) {
    local p = g.player;
    return !p.dead && overlaps(p.x + 3.0, p.y + 3.0, 10.0, p.height - 4.0,
                               x, y, width, height);
}

function world14FirebarPoint(bar, index) {
    if(index == 0) return {x = bar.x, y = bar.y};
    local horizontalNibble = bar.spinHigh & 0x0F;
    if(horizontalNibble >= 9)
        horizontalNibble = 16 - horizontalNibble;
    local verticalNibble = (bar.spinHigh + 8) & 0x0F;
    if(verticalNibble >= 9)
        verticalNibble = 16 - verticalNibble;
    local offset = WORLD14_FIREBAR_OFFSETS[index - 1];
    local horizontal = WORLD14_FIREBAR_POS[offset + horizontalNibble];
    local vertical = WORLD14_FIREBAR_POS[offset + verticalNibble];
    local mirror = WORLD14_FIREBAR_MIRROR[(bar.spinHigh >> 3) & 0x03];
    if((mirror & 0x01) == 0) horizontal = -horizontal;
    if((mirror & 0x02) == 0) vertical = -vertical;
    return {
        x = bar.x + horizontal,
        y = bar.y + vertical
    };
}

function world14ToggleBit(value, mask) {
    return (value & mask) != 0 ? value - mask : value + mask;
}

function world14TickFirebar(bar) {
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

function world14NextFlameTimer(b) {
    local timer = WORLD14_FLAME_TIMERS[b.flameTimerCtrl & 0x07];
    b.flameTimerCtrl = (b.flameTimerCtrl + 1) & 0x07;
    return timer;
}

function world14SpawnBowserFlame(g, ambient = false) {
    local w = g.world14, b = w.bowser;
    if(b == null || b.defeated) return false;
    local slot = -1;
    for(local i = 0; i < 5; i += 1) if(w.firebarSlots[i] == null) { slot = i; break; }
    if(slot < 0) return false;
    local lane = w.random[slot] & 3, target = WORLD14_FLAME_Y[lane].tofloat();
    w.slotVerticalDummy[slot] = lane; w.slotXForce[slot] = 0;
    local shot = {x = ambient ? g.cameraX + 287.0 : b.x - 14.0, y = ambient ? target : b.y + 8.0,
        width = 24.0, height = 8.0, vx = isPrimaryHardMode(g) ? -1.375 : -1.25, vy = 0.0, targetY = target, active = true, slot = slot, fresh = true};
    shot.drawX <- shot.x; shot.drawY <- shot.y;
    w.projectiles.append(shot); w.firebarSlots[slot] = shot;
    emitSound(g, "bowser_fire"); return true;
}

function world14HurtBowser(g) {
    local b = g.world14.bowser;
    if(b == null || b.defeated) return;
    b.hp -= 1;
    if(b.hp <= 0) {
        b.defeated = true; b.fireDefeated = true; b.falling = true; b.vy = -2.0;
        emitSound(g, "bowser_fall");
        parityRecordEvent(g, "gameplay", "bowser_defeated");
    }
}

function updateWorld14Actors(g) {
    if(!("world14" in g) || g.state != "playing" || g.player.dead) return;
    local w = g.world14, p = g.player;
    local frame = g.nesFrameCounter;
    world14PrepareActorGraphics(g);
    // Same seven-byte LFSR as the ROM. Advances every NMI, including during TimerControl != 0 (PlayerChangeSize).
    local feedback = ((w.random[0] & 2) ^ (w.random[1] & 2)) != 0 ? 128 : 0;
    for(local i = 0; i < 7; i += 1) {
        local next = (w.random[i] & 1) * 128;
        w.random[i] = (w.random[i] >> 1) | feedback; feedback = next;
    }
    local wasTransforming = w.wasTransforming;
    w.wasTransforming = p.transformFrames > 0;
    if(p.transformFrames > 0) {
        foreach(pod in w.podoboos) { pod.previousY = pod.y; pod.previousSpeed = pod.verticalSpeed; }
        return;
    }
    local intervalTick = false;
    if(!wasTransforming) {
        w.interval -= 1;
        intervalTick = w.interval < 0;
        if(intervalTick) w.interval = 20;
    }
    if(world14CheckAxeContact(g)) return;
    world14CheckAxeSides(g);
    local actorCamera = g.cameraX;
    if(p.nesXScroll > 0 && !p.scrollSideCollisionTimer) {
        local position = p.previousX - g.cameraX;
        if(position >= 80.0) {
            local scroll = p.nesXScroll;
            if(position < 112.0 && scroll >= 2) scroll -= 1;
            actorCamera += scroll;
        }
    }
    local parserBoundary = floor((actorCamera + 303.0) / 16.0) * 16.0;

    foreach(bar in w.firebars) {
        if(bar.retired) continue;
        if(bar.awake && bar.x < actorCamera - 72.0) {
            w.firebarSlots[bar.slot] = null;
            if(bar.duplicateSlot >= 0) w.firebarSlots[bar.duplicateSlot] = null;
            bar.retired = true; continue;
        }
        if(!bar.awake) {
            if((g.vramAreaParserTask & 7) == 7) continue;
            if(bar.x - 4.0 > parserBoundary) continue;
            local slot = -1;
            for(local index = 0; index < 5; index += 1)
                if(w.firebarSlots[index] == null) { slot = index; break; }
            if(slot < 0) continue;
            bar.slot = slot; bar.awake = true;
            // InitShortFirebar clears the low spin byte only. Reused enemy
            // slots retain their previous high byte, including offscreen phase.
            bar.spinHigh = w.firebarSlotHigh[slot]; bar.drawSpinHigh = bar.spinHigh;
            w.firebarSlots[slot] = bar;
            if(bar.id == 0x1f) for(local other = 0; other < 5; other += 1) if(w.firebarSlots[other] == null) {
                bar.duplicateSlot = other; w.firebarSlots[other] = bar; break;
            }
            continue;
        }
        if(bar.x <= actorCamera || bar.x > actorCamera + 255.0) continue;
        world14TickFirebar(bar);
        w.firebarSlotHigh[bar.slot] = bar.spinHigh;
        for(local index = 0; index < bar.length; index += 1) {
            local point = world14FirebarPoint(bar, index);
            local canonicalY = p.big && !p.crouching ? p.y : p.y - 16.0;
            local sampleX = p.x + 4.0;
            local relativeX = point.x - actorCamera;
            local hit = false;
            if(canonicalY >= 0 && canonicalY < 256 && relativeX >= 0 && relativeX < 240 &&
               abs(sampleX - point.x) < 8.0) {
                foreach(offset in (p.big && !p.crouching ? [0.0, 12.0, 24.0] : [24.0]))
                    if(abs(canonicalY + offset - point.y) < 8.0) hit = true;
            }
            if(hit && p.starTimer <= 0.0) {
                hurtPlayer(g, {kind = "firebar", x = point.x});
                if(p.dead) return;
            }
        }
    }

    if(w.ambientFlameTimer > 0) w.ambientFlameTimer -= 1;
    if(w.flameSourceX >= 0.0 && w.flameSourceX <= parserBoundary && !w.bowser.awake) {
        if(w.ambientFlameTimer <= 0 && (g.vramAreaParserTask & 7) != 7 && world14SpawnBowserFlame(g, true)) {
            w.ambientFlameTimer = world14NextFlameTimer(w.bowser) + 16;
            w.projectiles[w.projectiles.len() - 1].x = actorCamera + 287.0;
        }
    }
    local b = w.bowser;
    if(b != null) {
        if(b.defeated && !b.hidden) {
            b.y += b.vy; b.vy += 0.125;
            if(b.y >= 240.0) { b.hidden = true; b.falling = false; }
        }
        local justSpawned = false;
        if(!b.awake && b.originX <= parserBoundary && (g.vramAreaParserTask & 7) != 7) {
            local free = [];
            for(local i = 0; i < 5; i += 1) if(w.firebarSlots[i] == null) free.append(i);
            if(free.len() >= 2) {
                b.slot = free[0]; b.rearSlot = free[1]; b.awake = true; justSpawned = true;
                b.verticalDummy = w.slotVerticalDummy[b.slot];
                w.firebarSlots[b.slot] = b; w.firebarSlots[b.rearSlot] = b;
            }
        }
        if(!b.defeated && b.awake && !justSpawned) {
            if(b.jumpTimer > 0) b.jumpTimer -= 1;
            if((b.bodyControls & 0x80) == 0) {
                b.feetTimer -= 1;
                if(b.feetTimer <= 0) {
                    b.feetTimer = 32;
                    b.feetFrame = 1 - b.feetFrame;
                    b.bodyControls = world14ToggleBit(b.bodyControls, 0x01);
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
                    if(b.x == b.originX) b.maxRange = [33, 65, 17, 49][w.random[b.slot] & 3];
                    local delta = b.x - b.originX;
                    b.x += b.movementSpeed;
                    delta = b.x - b.originX;
                    if(delta < 0) delta = -delta;
                    if(b.movingDir != 1 && delta >= b.maxRange)
                        b.movementSpeed = b.x > b.originX ? -1 : 1;
                }
            }
            if(b.jumpTimer > 0) {
                if(b.jumpTimer == 1) {
                    b.verticalY = b.y.tointeger() - 1;
                    b.verticalSpeed = 254; b.verticalForce = 0;
                    b.y = b.verticalY.tofloat();
                }
            } else {
                world14ImposeGravity(b, 15, 2); b.y = b.verticalY.tofloat();
                if(b.y >= 128.0) {
                    b.jumpTimer = [33, 65, 17, 49][w.random[b.slot] & 3];
                }
            }
            // World 1-4 Bowser breathes fire (no hammers).
            b.fireTimer -= 1;
            if(b.fireTimer <= 0) {
                b.fireTimer = 32;
                b.bodyControls = world14ToggleBit(b.bodyControls, 0x80);
                if((b.bodyControls & 0x80) == 0) {
                    b.fireTimer = world14NextFlameTimer(b);
                    world14SpawnBowserFlame(g);
                }
            }
            if(world14BowserHitsPlayer(g, b)) {
                hurtPlayer(g, {kind = "bowser", x = b.x});
                if(p.dead) return;
            }
        }
        foreach(ball in g.fireballs) {
            if(!ball.active || ball.exploding) continue;
            if(overlaps(ball.x, ball.y, ball.width, ball.height,
                        b.x + 2.0, b.y + 2.0, 28.0, 30.0)) {
                explodeFireball(ball);
                world14HurtBowser(g);
            }
        }
    }

    for(local index = w.projectiles.len() - 1; index >= 0; index -= 1) {
        local shot = w.projectiles[index];
        if(shot.fresh) { shot.fresh = false; continue; }
        shot.x += shot.vx;
        w.slotXForce[shot.slot] = ((shot.x - floor(shot.x)) * 256).tointeger();
        if(shot.y < shot.targetY) shot.y += 1.0;
        else if(shot.y > shot.targetY) shot.y -= 1.0;
        if(world14FlameHitsPlayer(g, shot)) {
            shot.active = false;
            hurtPlayer(g, {kind = "bowser_flame", x = shot.x});
            if(p.dead) return;
        }
        if(floor(shot.x) < actorCamera - 72.0) shot.active = false;
        if(!shot.active) { w.firebarSlots[shot.slot] = null; w.projectiles.remove(index); }
    }

    foreach(index, pod in w.podoboos) {
        if(pod.retired || pod.x > parserBoundary) continue;
        if(pod.x < actorCamera - 73.0) {
            world14ImposeGravity(pod, 28, 3); pod.y = pod.verticalY.tofloat();
            pod.retired = true;
            if(pod.slot >= 0) {
                w.firebarSlots[pod.slot] = null;
                w.firebarSlotHigh[pod.slot] = pod.verticalSpeed;
                w.slotVerticalDummy[pod.slot] = pod.verticalDummy;
            }
            continue;
        }
        if(!pod.awake) {
            if((g.vramAreaParserTask & 7) == 7) continue;
            for(local slot = 0; slot < 5; slot += 1) if(w.firebarSlots[slot] == null) {
                pod.slot = slot; pod.awake = true; w.firebarSlots[slot] = pod;
                pod.verticalDummy = w.slotVerticalDummy[slot]; break;
            }
            continue;
        }
        pod.previousY = pod.y; pod.previousSpeed = pod.verticalSpeed;
        if(intervalTick && pod.timer > 0) pod.timer -= 1;
        if(pod.timer == 0) {
            local random = w.random[(pod.slot + 1) % 7];
            pod.verticalY = 258; pod.verticalSpeed = 249; pod.verticalForce = random | 128;
            pod.timer = (random & 15) | 6;
        }
        world14ImposeGravity(pod, 28, 3); pod.y = pod.verticalY.tofloat();
        if(pod.y < 240.0 && (g.nesFrameCounter & 1) == 0 && world14OverlapPlayer(g, pod.x + 2.0, pod.y + 8.0, 12.0, 16.0)) {
            hurtPlayer(g, {kind = "podoboo", x = pod.x}); if(p.dead) return;
        }
    }
    updateWorld14Platforms(g, actorCamera);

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

function world14RemoveBridgeSection(g) {
    local w = g.world14;
    if(w.bridgeOffset >= 15) return false;
    local offset = w.bridgeOffset;
    if(offset == 0) {
        w.axeGone = true;
    } else if(offset == 1) {
        w.chainGone = true;
    } else {
        // SMBDIS BridgeCollapseData: bridge columns $98..$80, one ROM
        // metatile (16 pixels) every four frames.
        local column = 140 - (offset - 2);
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

function updateWorld14Transition(g) {
    if(!("world14" in g)) return false;
    if(g.input.resetQueued && ["world14Axe","world14VictoryWalk","world14Rescue",
            "world14EndWorld","worldComplete"].find(g.state) != null) {
        resetRound(g);
        return true;
    }
    local w = g.world14, p = g.player;
    local ending = ["world14Axe","world14VictoryWalk","world14Rescue","world14EndWorld","worldComplete"].find(g.state) != null;
    if(ending) {
        world14PrepareActorGraphics(g);
        g.displayCameraX = g.cameraX;
        if(g.colorPhasePending && g.vramBufferAddrCtrl != 6) {
            g.displayColorPhase = g.pendingColorPhase; g.colorPhasePending = false;
        }
        g.vramBufferAddrCtrl = 0;
        w.interval -= 1;
        if(w.interval < 0) {
            w.interval = 20;
            if(w.worldEndTimer > 0) w.worldEndTimer -= 1;
        }
    }
    if(g.state == "world14Axe") {
        w.stateFrames += 1;
        local b = w.bowser;
        if(w.victoryTask == 1) {
            w.destinationPage = floor((g.cameraX + 255.0) / 256.0).tointeger() + 1;
            emitSound(g, "castle_clear"); w.clearStarted = true;
            w.victoryTask = 2; g.state = "world14VictoryWalk"; w.stateFrames = 0;
            return true;
        }
        if(b == null || b.hidden || b.fireDefeated || (b.defeated && !b.falling) || (b.defeated && b.y >= 224.0)) {
            if(b != null) { b.hidden = true; b.falling = false; }
            w.victoryTask = 1;
            g.soundEvents.append("silence_music"); parityRecordEvent(g, "music", "silence");
            w.firebarSlots = array(5, null); w.projectiles = [];
            foreach(bar in w.firebars) bar.retired = true;
            foreach(pod in w.podoboos) { pod.retired = true; pod.awake = false; }
            return true;
        }
        if(b.defeated) {
            world14ImposeGravity(b, 15, 2); b.y = b.verticalY.tofloat();
            return true;
        }
        b.feetTimer -= 1;
        if(b.feetTimer == 0) {
            b.feetTimer = 4; b.bodyControls = world14ToggleBit(b.bodyControls, 1);
            world14RemoveBridgeSection(g);
            if(w.bridgeOffset == 15) {
                b.defeated = true; b.falling = true;
                b.verticalY = b.y.tointeger(); b.verticalSpeed = 0; b.verticalForce = 0;
                emitSound(g, "bowser_fall"); parityRecordEvent(g, "sound", "bowser_fall");
            }
        }
        return true;
    }
    if(g.state == "world14VictoryWalk") {
        w.stateFrames += 1;
        local walking = floor(p.x / 256.0).tointeger() != w.destinationPage || (p.x.tointeger() & 255) < 96;
        local savedInput = g.input;
        g.input = clone savedInput;
        g.input.left = false; g.input.right = walking; g.input.run = false; g.input.runDown = false;
        g.input.jumpDown = false; g.input.jumpQueued = false; g.input.fireQueued = false;
        updatePlayer(g, FIXED_DT); g.input = savedInput;
        world14CheckAxeContact(g);
        local scrolling = floor(g.cameraX / 256.0).tointeger() != w.destinationPage;
        g.displayCameraX = g.cameraX; g.previousScrollAmount = 0;
        if(scrolling) {
            w.scrollFraction += 128;
            local amount = 1 + (w.scrollFraction >> 8); w.scrollFraction = w.scrollFraction & 255;
            g.cameraX += amount; g.previousScrollAmount = amount;
            updateVramAreaParserScheduler(g);
        }
        if(g.state == "world14VictoryWalk" && !walking && !scrolling) {
            w.rescued = true; w.victoryTask = 3; g.state = "world14Rescue"; w.stateFrames = 0;
            parityRecordEvent(g, "gameplay", "mushroom_retainer_saved");
        }
        return true;
    }
    if(g.state == "world14Rescue") {
        w.stateFrames += 1;
        p.nesXSpeed = 0; p.vx = 0.0; p.grounded = true;
        if(w.secondaryMsgCounter == 0) {
            if(w.primaryMsgCounter == 0) g.vramBufferAddrCtrl = 12;
            else if(w.primaryMsgCounter == 2) g.vramBufferAddrCtrl = 14;
        }
        if(w.secondaryMsgCounter == 0 && w.primaryMsgCounter >= 4) {
            w.worldEndTimer = 6; w.victoryTask = 4; g.state = "world14EndWorld"; w.stateFrames = 0;
        } else {
            w.secondaryMsgCounter += 4;
            if(w.secondaryMsgCounter > 255) {
                w.secondaryMsgCounter = w.secondaryMsgCounter & 255; w.primaryMsgCounter += 1;
            }
        }
        return true;
    }
    if(g.state == "world14EndWorld") {
        w.stateFrames += 1;
        p.nesXSpeed = 0; p.vx = 0.0; p.grounded = true;
        if(w.worldEndTimer == 0) {
            parityRecordEvent(g, "gameplay", "world14_complete");
            beginWorld14NextLoad(g);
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

function world14DrawText(g, text, x, y) {
    local glyphs = [];
    foreach(character in text) {
        local glyph = 0x24;
        if(character >= 65 && character <= 90) glyph = character - 65 + 0x0A;
        else if(character >= 48 && character <= 57) glyph = character - 48;
        else if(character == 33) glyph = 0x2B;
        else if(character == 45) glyph = 0x28;
        glyphs.append(glyph);
    }
    local roomPage = floor(g.world14.retainer.x / 256.0) * 256.0;
    drawHudGlyphs(glyphs, roomPage + x - visualCameraX(g), y);
}

function drawWorld14Actors(g, behind) {
    if(world14Assets == null) loadWorld14Assets();
    if(!("world14" in g) || world14Assets == null) return;
    local w = g.world14;
    if(w.drawAllHidden) return;
    if(behind) return;
    if(w.retainer != null && !("hideRetainer" in w && w.hideRetainer))
        worldTexture(g, world14Assets.retainer, w.retainer.x, w.retainer.y + 1.0, 16.0, 24.0);
    local fireFrame = (g.nesFrameCounter + 254) & 255;
    local fireTexture = (fireFrame & 8) != 0 ? world14Assets.firebarFlipped[(fireFrame >> 2) & 1] : world14Assets.firebar[(fireFrame >> 2) & 1];
    if(w.drawGameplay) foreach(bar in w.firebars) {
        if(!bar.awake || bar.retired || bar.x <= visualCameraX(g) || bar.x > visualCameraX(g) + 255.0) continue;
        local drawBar = clone bar; drawBar.spinHigh = bar.drawSpinHigh;
        for(local index = 0; index < bar.length; index += 1) {
            local point = world14FirebarPoint(drawBar, index);
            oamBase = index >= 6 && bar.duplicateSlot >= 0 ? world14OamOffset(g, bar.duplicateSlot) + (index - 6) * 4 : world14OamOffset(g, bar.slot) + index * 4;
            local screenX = point.x - visualCameraX(g);
            if(screenX >= 0 && screenX < 256)
                screenOamTexture(fireTexture, screenX, point.y + 1.0, 8.0, 8.0, 1);
        }
    }
    if(w.drawGameplay) foreach(platform in g.platforms) {
        if(!platform.awake || platform.retired) continue;
        local ys = platform.id == 0x28 ? [platform.previousY] :
            [platform.drawY, (platform.drawY + 128.0) % 256.0];
        foreach(row, y in ys) if(y >= 32.0) for(local x = 0.0; x < platform.width; x += 8.0) {
            oamBase = world14OamOffset(g, platform.slot) + row * 12 + (x / 8).tointeger() * 4;
            screenOamTexture(world14Assets.platform, platform.previousX + x - visualCameraX(g), y + 1.0, 8.0, 8.0);
        }
    }
    local b = w.bowser;
    if(b != null && !b.drawHidden) {
        local right = (b.drawMovingDir & 1) != 0;
        local pose = ((b.drawControls & 0x80) != 0 ? 2 : 0) + (b.drawControls & 1);
        local facing = ((b.drawMovingDir & 2) != 0 ? "left" : "right") + (w.bowserPaletteReady ? "" : "castle");
        oamBase = world14OamOffset(g, b.slot);
        screenOamTexture(world14Assets.bowserHalves["front" + facing][pose], b.drawX - visualCameraX(g), b.drawY + 1, 16, 24);
        oamBase = world14OamOffset(g, b.rearSlot);
        screenOamTexture(world14Assets.bowserHalves["rear" + facing][pose], b.drawX + (right ? -16 : 16) - visualCameraX(g), b.drawY + 9, 16, 24);
    }
    if(w.drawGameplay) foreach(shot in w.projectiles) {
        oamBase = world14OamOffset(g, shot.slot);
        screenOamTexture((fireFrame & 2) != 0 ? world14Assets.bowserFlameFlipped : world14Assets.bowserFlame, floor(shot.drawX) - visualCameraX(g), floor(shot.drawY) + 1.0, 24.0, 8.0);
    }
    if(w.drawGameplay) foreach(pod in w.podoboos) if(pod.awake && !pod.retired && pod.drawY < 240.0) {
        world14CollectPodobooBlankRow(g, pod);
        oamBase = world14OamOffset(g, pod.slot) + 8;
        screenOamTexture(pod.drawSpeed < 128 ? world14Assets.podobooDown : world14Assets.podoboo,
            pod.x - visualCameraX(g), pod.drawY + 9.0, 16.0, 16.0);
    }
    if(g.state == "world14Rescue" || g.state == "world14EndWorld" ||
       g.state == "worldComplete") {
        if(g.state != "world14Rescue" || w.stateFrames >= 2) world14DrawText(g, isLuigiActive(g) ? "THANK YOU LUIGI!" : "THANK YOU MARIO!", 64.0, 80.0);
        if(w.primaryMsgCounter > 2 || (w.primaryMsgCounter == 2 && w.secondaryMsgCounter >= 8)) {
            world14DrawText(g, "BUT OUR PRINCESS IS IN", 40.0, 112.0);
            world14DrawText(g, "ANOTHER CASTLE!", 40.0, 128.0);
        }
    }
}

function updateWorld14DeathReload(g) {
    g.deathReloadFrames += 1;
    if(g.deathReloadFrames == 1) {
        g.checkpointPage = 0; g.lives -= 1;
        if(g.lives <= 0) {
            g.lives = 0; g.state = "gameOver"; g.player.dead = false;
            emitSound(g, "game_over"); return;
        }
    }
    if(g.deathReloadFrames >= 166) startLevel(g, 1, 4, true);
}

function updateWorld14Platforms(g, actorCamera) {
    foreach(platform in g.platforms) {
        if(platform.retired) continue;
        if(platform.x < actorCamera - 72.0) {
            if(platform.id != 0x28 && platform.slot >= 0) {
                platform.fraction += platform.speed;
                local dy = floor(platform.fraction); platform.fraction -= dy;
                platform.y = (platform.y + dy + 256.0) % 256.0;
                g.world14.slotVerticalDummy[platform.slot] = (platform.fraction * 256).tointeger();
            }
            platform.retired = true;
            if(platform.slot >= 0) {
                g.world14.firebarSlots[platform.slot] = null;
                g.world14.firebarSlotHigh[platform.slot] = platform.id == 0x2B ? 255 : 0;
            }
            continue;
        }
        if(!platform.awake) {
            if((g.vramAreaParserTask & 7) == 7) continue;
            local projected = g.cameraX + (g.player.nesXScroll > 0 ? g.player.nesXScroll : 0);
            if(platform.spawnX > floor((projected + 303.0) / 16.0) * 16.0) continue;
            for(local slot = 0; slot < 5; slot += 1) if(g.world14.firebarSlots[slot] == null) {
                platform.slot = slot; g.world14.firebarSlots[slot] = platform;
                platform.fraction = (platform.id == 0x28 ? g.world14.slotXForce[slot] : g.world14.slotVerticalDummy[slot]) / 256.0;
                break;
            }
            if(platform.slot < 0) continue;
            platform.awake = true; continue;
        }
        local oldX = platform.x, oldY = platform.y;
        platform.previousX = oldX; platform.previousY = oldY;
        if(platform.id == 0x28) {
            if((g.nesFrameCounter & 3) == 0) {
                if((platform.primaryCounter & 1) == 0) {
                    if(platform.secondaryCounter == 14) platform.primaryCounter += 1;
                    else platform.secondaryCounter += 1;
                } else {
                    if(platform.secondaryCounter == 0) platform.primaryCounter += 1;
                    else platform.secondaryCounter -= 1;
                }
            }
            local speed = platform.secondaryCounter;
            if((platform.primaryCounter & 2) == 0) speed = -speed;
            platform.fraction += speed / 16.0;
            local dx = floor(platform.fraction);
            platform.fraction -= dx; platform.x += dx;
            g.world14.slotXForce[platform.slot] = (platform.fraction * 256).tointeger();
            world14PlatformCollision(g, platform, oldX, oldY, platform.x, platform.y);
        } else {
            platform.fraction += platform.speed;
            local dy = floor(platform.fraction); platform.fraction -= dy;
            platform.y = (oldY + dy + 256.0) % 256.0;
            g.world14.slotVerticalDummy[platform.slot] = (platform.fraction * 256).tointeger();
            foreach(offset in [0.0, 128.0]) {
                local before = (oldY + offset) % 256.0, after = (platform.y + offset) % 256.0;
                if(abs(after - before) < 2.0)
                    world14PlatformCollision(g, platform, oldX, before, platform.x, after);
            }
        }
    }
}

function world14PlatformCollision(g, platform, oldX, oldY, newX, newY) {
    local p = g.player;
    local canonicalY = p.big && !p.crouching ? p.y : p.y - 16.0;
    if(canonicalY < 0.0 || canonicalY >= 208.0 || p.dead || oldY < 32.0) return;
    local left = p.x + (p.big && !p.crouching ? 2.0 : 3.0), right = p.x + (p.big && !p.crouching ? 14.0 : 13.0);
    local top = canonicalY + (p.big && !p.crouching ? 8.0 : 20.0), bottom = canonicalY + 32.0;
    local height = platform.id == 0x28 ? 13.0 : 6.0;
    if(right < oldX || left > oldX + platform.width || bottom < oldY || top > oldY + height) return;
    local headDifference = oldY + height - top;
    if(headDifference >= 0 && headDifference < 4.0 && p.nesYSpeed < 0) p.nesYSpeed = 1;
    local feetDifference = bottom - oldY;
    if(feetDifference >= 0.0 && feetDifference < 6.0 && p.nesYSpeed >= 0) {
        p.x += newX - oldX; p.pendingPlatformXScroll += (newX - oldX).tointeger();
        p.y = newY - p.height; p.grounded = true; p.entranceFalling = false;
        p.vy = 0.0; p.nesYSpeed = 0; p.nesYMoveForce = 0;
        return;
    }
    if(right - oldX >= 0.0 && right - oldX < 8.0) impedePlayerMove(g, p, 1);
    else if(oldX + platform.width - left - 1.0 >= 0.0 && oldX + platform.width - left - 1.0 < 9.0) impedePlayerMove(g, p, 2);
}

function world14FlameHitsPlayer(g, shot) {
    local p = g.player;
    if(p.dead) return false;
    local big = p.big && !p.crouching, canonicalY = big ? p.y : p.y - 16.0;
    local left = p.x + (big ? 2.0 : 3.0), right = p.x + (big ? 14.0 : 13.0);
    local top = canonicalY + (big ? 8.0 : 20.0), bottom = canonicalY + 32.0;
    return right >= shot.x + 6.0 && left <= shot.x + 10.0 &&
        bottom >= shot.y + 4.0 && top <= shot.y + 8.0;
}

function world14BowserHitsPlayer(g, b) {
    if((g.nesFrameCounter & 1) != 0) return false;
    local p = g.player, big = p.big && !p.crouching, canonicalY = big ? p.y : p.y - 16.0;
    local left = p.x + (big ? 2.0 : 3.0), right = p.x + (big ? 14.0 : 13.0);
    local top = canonicalY + (big ? 8.0 : 20.0), bottom = canonicalY + 32.0;
    foreach(rear in [false, true]) {
        local x = b.x + (rear ? ((b.movingDir & 1) != 0 ? -16.0 : 16.0) : 0.0);
        local y = b.y + (rear ? 8.0 : 0.0);
        if(right >= x && left <= x + 16.0 && bottom >= y + 2.0 && top <= y + 21.0) return true;
    }
    return false;
}

function world14RomMode(g) {
    if(g.state == "playing") return {oper_mode = 1, oper_mode_task = 3, game_engine_subroutine = g.player.dead ? 11 : 8};
    if(["world14Axe","world14VictoryWalk","world14Rescue","world14EndWorld","worldComplete"].find(g.state) != null)
        return {oper_mode = 2, oper_mode_task = g.world14.victoryTask, game_engine_subroutine = 8};
    return null;
}

function world14ImposeGravity(actor, amount, maxSpeed) {
    local sum = actor.verticalDummy + actor.verticalForce;
    actor.verticalDummy = sum & 255;
    actor.verticalY += world13SignedByte(actor.verticalSpeed) + (sum >> 8);
    sum = actor.verticalForce + amount;
    actor.verticalForce = sum & 255; actor.verticalSpeed = (actor.verticalSpeed + (sum >> 8)) & 255;
    if(((actor.verticalSpeed - maxSpeed) & 128) == 0 && actor.verticalForce >= 128) {
        actor.verticalSpeed = maxSpeed; actor.verticalForce = 0;
    }
}

function world14CheckAxeSides(g) {
    local p = g.player, w = g.world14;
    local canonicalY = p.big && !p.crouching ? p.y : p.y - 16.0;
    foreach(side in [0, 1]) foreach(offset in (p.big && !p.crouching ? [8.0, 24.0] : [24.0])) {
        if(canonicalY < (offset == 8.0 ? 32.0 : 8.0) || canonicalY >= (offset == 8.0 ? 228.0 : 208.0)) continue;
        local x = floor((p.x + (side == 0 ? 2.0 : 13.0)) / 16.0).tointeger();
        local row = floor((canonicalY + offset) / 16.0).tointeger() - 2;
        if(x < 0 || x >= w.metatiles.len() || row < 0 || row >= 13) continue;
        if(w.metatiles[x][row] == 0xc5 && !(x * 13 + row in w.clearedFootCells)) {
            impedePlayerMove(g, p, side == 0 ? 2 : 1); return;
        }
    }
}

function world14CheckAxeContact(g) {
    local w = g.world14, p = g.player;
    local row = floor((p.y + p.height) / 16.0).tointeger() - 2;
    if(p.nesYSpeed < 0 || row < 0 || row >= 13) return false;
    local left = floor((p.x + 3.0) / 16.0).tointeger(), right = floor((p.x + 12.0) / 16.0).tointeger();
    if(left < 0 || right >= g.areaWidth) return false;
    local leftKey = left * 13 + row, rightKey = right * 13 + row;
    local a = leftKey in w.clearedFootCells ? 0 : w.metatiles[left][row];
    local b = rightKey in w.clearedFootCells ? 0 : w.metatiles[right][row];
    if((a != 0 ? a : b) != 0xC5) return false;
    w.clearedFootCells[rightKey] <- true;
    if(!(rightKey in w.footEraseAges)) w.footEraseAges[rightKey] <- 0;
    g.vramBufferAddrCtrl = 6;
    local firstContact = g.state == "playing";
    g.state = "world14Axe"; w.victoryTask = 0; w.stateFrames = 0;
    p.nesXSpeed = 24; p.vx = p.nesXSpeed / 16.0 * NES_FRAME_RATE;
    if(firstContact) {
        foreach(platform in g.platforms) { platform.previousX = platform.x; platform.previousY = platform.y; }
        parityRecordEvent(g, "gameplay", "axe_touched");
    }
    return true;
}

function parseWorld14AreaColumn(g, task) {
    if(task == 4 || task == 0) g.world14.currentColumn += 1;
    if(task == 7) g.world14.parserColumn = floor(g.cameraX / 32.0).tointeger() * 2 + 22;
    if(task != 7 && task != 3) return;
    local column = g.world14.parserColumn + (task == 3 ? 1 : 0);
    if(column == g.world14.axeX / 16.0) g.vramBufferAddrCtrl = 8;
    if(g.world14.scrollLockColumns.find(column) != null)
        g.world14.scrollLocked = !g.world14.scrollLocked;
}

function world14ConsumeTimerPresentation(g, secondarySelected, discardPrimary) {
    local w = g.world14;
    if(discardPrimary) w.bowserPaletteReady = true;
    if(!("timerPacketValue" in w)) {
        w.timerPacketValue <- null; w.timerLastValue <- g.displayTime;
    }
    if(g.time != w.timerLastValue) {
        w.timerLastValue = g.time; w.timerPacketValue = g.time;
    }
    if(discardPrimary) w.timerPacketValue = null;
    else if(!secondarySelected && w.timerPacketValue != null) {
        g.displayTime = w.timerPacketValue; w.timerPacketValue = null;
    }
}

function world14PrepareActorGraphics(g) {
    local w = g.world14, b = w.bowser;
    foreach(key, age in w.footEraseAges) {
        w.footEraseAges[key] = age + 1;
        w.drawClearedFootCells[key] <- true;
    }
    w.oamPhase = (w.oamPhase + 1) % 3; w.drawGameplay = g.state == "playing";
    w.drawAllHidden = g.state == "world14Axe" && w.stateFrames == 0 && !w.clearStarted;
    w.drawBridgeRight = w.bridgeRight; w.drawAxeGone = w.axeGone; w.drawChainGone = w.chainGone;
    foreach(bar in w.firebars) bar.drawSpinHigh = bar.spinHigh;
    if(b != null) { b.drawX = b.x; b.drawY = b.y; b.drawMovingDir = b.movingDir; b.drawControls = b.bodyControls; b.drawHidden = b.hidden; }
    foreach(pod in w.podoboos) { pod.drawY = pod.previousY; pod.drawSpeed = pod.previousSpeed; }
    foreach(shot in w.projectiles) { shot.drawX = shot.x; shot.drawY = shot.y; }
    foreach(platform in g.platforms) platform.drawY = platform.previousY;
}

function world14OamOffset(g, slot) {
    local offsets = [0, 0x58, 0xa0]; local value = 0x30 + slot * 24 + offsets[(g.world14.oamPhase + 2) % 3];
    return value >= 256 ? (value + 0x28) & 255 : value;
}

function beginWorld14NextLoad(g) {
    local scene = clone g; scene.player = clone g.player; scene.world14 = clone g.world14;
    g.loadingScene <- scene; g.loadingWorldTransition <- true; g.loadingWaited <- false;
    g.loadingRenderWorld <- g.world; g.loadingRenderLevel <- g.level;
    g.loadingRenderCameraX <- g.cameraX; g.loadingPlayerBig <- g.player.big;
    g.loadingPlayerFire <- g.player.fire; g.loadingRemainingTime <- g.time;
    g.world = 2; g.level = 1; g.state = "nextStageLoad"; g.stageLoadFrames = 0;
}

function world14CollectPodobooBlankRow(g, pod) {
    if(!oamCollecting || pod.drawY < 0 || pod.drawY >= 239) return;
    foreach(column in [0, 1]) {
        local x = floor(pod.x - visualCameraX(g)).tointeger() + column * 8;
        if(x > 0 && x < 256) oamEntries[(world14OamOffset(g, pod.slot) + column * 4) & 255] <- {y = pod.drawY + 1};
    }
}

function drawWorld14MovingBlock(g) {
    if(!g.bump.active || g.bump.frame <= 1 || g.bump.frame >= 16) return;
    local offsets = [-1,-3,-5,-6,-6,-7,-7,-7,-6,-5,-4,-3,-1,1,0];
    local index = g.bump.frame - 2;
    if(index >= offsets.len()) index = offsets.len() - 1;
    local blockOffsets = [0xd8, 0x58, 0xa0];
    oamBase = blockOffsets[(g.world14.oamPhase + 2) % 3];
    screenOamTexture(world14Assets.bumpedBlock, g.bump.tx * 16.0 - visualCameraX(g), g.bump.ty * 16.0 + offsets[index], 16.0, 16.0);
}

function runWorld14SelfTest() {
    local g = createGame();
    startWorld14(g);
    requireSelfTest(g.level == 4 && g.area == "castle" && g.areaWidth == 160,
        "1-4 must load the 160-column castle area");
    requireSelfTest(ROM_WORLD_1_4_AREA.len() == 97 && ROM_WORLD_1_4_ENEMY.len() == 39,
        "1-4 must use the verified L_CastleArea1 and E_CastleArea1 streams");
    requireSelfTest(g.world14.metatiles[128][8] == 0x89 &&
        g.world14.metatiles[140][8] == 0x89,
        "1-4 bridge must occupy ROM columns 128..140");
    requireSelfTest(g.world14.metatiles[141][6] == 0xC5 &&
        g.world14.metatiles[128][11] == 0x86 &&
        g.world14.metatiles[128][12] == 0x87,
        "1-4 axe and lava must use the captured ROM metatiles");
    requireSelfTest(g.world14.firebars.len() >= 6,
        "1-4 enemy stream must create the castle firebars");
    requireSelfTest(g.world14.bowser != null && g.world14.bowser.x == 135.0 * 16.0 &&
        g.world14.bowser.hp == 5,
        "1-4 Bowser must spawn from E_CastleArea1 with five hits");
    requireSelfTest(g.world14.retainer != null && g.world14.retainer.x == 153.0 * 16.0,
        "1-4 mushroom retainer object must come from the enemy stream");

    local hazard = createGame(); startWorld14(hazard);
    local first = hazard.world14.firebars[0];
    local point = world14FirebarPoint(first, 1);
    hazard.cameraX = first.x - 128.0;
    hazard.player.x = point.x - 4.0; hazard.player.previousX = hazard.player.x;
    hazard.player.y = point.y - 8.0;
    updateWorld14Actors(hazard);
    updateWorld14Actors(hazard);
    requireSelfTest(hazard.player.dead,
        "1-4 firebar collision must hurt the player");

    local lava = createGame(); startWorld14(lava);
    lava.player.x = 129.0 * 16.0; lava.player.y = 202.0;
    lava.player.grounded = false;
    updateWorld14Actors(lava);
    requireSelfTest(lava.player.dead,
        "1-4 lava metatiles must be fatal");

    local boss = createGame(); startWorld14(boss);
    foreach(bar in boss.world14.firebars) bar.retired = true;
    boss.cameraX = boss.world14.bowser.x - 128.0;
    boss.player.x = boss.world14.bowser.x - 64.0;
    boss.world14.bowser.awake = true;
    boss.world14.bowser.slot = 0;
    boss.world14.bowser.rearSlot = 1;
    boss.world14.firebarSlots[0] = boss.world14.bowser;
    boss.world14.firebarSlots[1] = boss.world14.bowser;
    boss.world14.bowser.jumpTimer = 0;
    boss.world14.bowser.fireTimer = 1;
    updateWorld14Actors(boss);
    requireSelfTest(boss.world14.projectiles.len() == 0 &&
        (boss.world14.bowser.bodyControls & 0x80) != 0,
        "Bowser must open his mouth before firing");
    boss.world14.bowser.fireTimer = 1;
    updateWorld14Actors(boss);
    requireSelfTest(boss.world14.projectiles.len() == 1 &&
        boss.world14.projectiles[0].vx < 0.0,
        "Bowser must fire a left-moving projectile when his mouth closes");
    boss.fireballs = [{x = boss.world14.bowser.x + 4.0, y = boss.world14.bowser.y + 8.0,
        width = 8.0, height = 8.0, vx = 0.0, vy = 0.0, active = true, exploding = false,
        explosionFrames = 0, nesYSpeed = 0, nesYMoveForce = 0, nesYDummy = 0, bouncing = false}];
    updateWorld14Actors(boss);
    requireSelfTest(boss.world14.bowser.hp == 4 && boss.fireballs[0].exploding,
        "Mario fireballs must damage Bowser and explode");

    local clear = createGame(); startWorld14(clear);
    clear.cameraX = 2048.0; clear.displayCameraX = 2048.0;
    clear.player.x = clear.world14.axeX - 8.0; clear.player.y = 146.0;
    clear.player.grounded = false;
    updateWorld14Actors(clear);
    requireSelfTest(clear.state == "playing",
        "passing beside the axe must not trigger a body-overlap clear");
    clear.player.y = 114.0;
    updateWorld14Actors(clear);
    requireSelfTest(clear.state == "world14Axe",
        "touching the ROM axe must enter automatic castle clear");
    for(local frame = 0; frame < 2500 && !(clear.world == 2 && clear.level == 1 && clear.state == "playing"); frame += 1)
        simulateFixed(clear, FIXED_DT);
    requireSelfTest(clear.world14.bridgeRight < 128 && clear.world14.rescued &&
        clear.world == 2 && clear.level == 1 && clear.time == 400 && clear.state == "playing" &&
        clear.world14.primaryMsgCounter == 4 && clear.world14.worldEndTimer == 0,
        "1-4 clear must collapse the bridge, save the mushroom retainer and enter World 2-1");
    requireSelfTest(clear.player.x < clear.areaWidth * 16.0,
        "1-4 clear must remain bounded to the castle map");
    for(local form = 0; form < 3; form += 1) {
        local ending = createGame(); startWorld14(ending);
        ending.cameraX = 2304.0; ending.displayCameraX = 2304.0;
        ending.world14.destinationPage = 9;
        ending.world14.victoryTask = 2;
        ending.player.big = form > 0; ending.player.fire = form == 2;
        resetPlayerForArea(ending, 2260, 96);
        ending.player.grounded = false; ending.player.nesYSpeed = 4;
        ending.player.nesXSpeed = 24;
        ending.state = "world14VictoryWalk";
        local sawAnimationChange = false, firstAnimation = -100, sawFloor = false;
        for(local frame = 0; frame < 1200 && !(ending.world == 2 && ending.level == 1 && ending.state == "playing"); frame += 1) {
            simulateFixed(ending, FIXED_DT);
            if(ending.world == 1 && ending.state == "world14Rescue" && ending.world14.stateFrames > 3)
                sawFloor = ending.player.y + ending.player.height == 208;
            if(ending.state == "world14VictoryWalk" && ending.player.grounded) {
                if(firstAnimation == -100) firstAnimation = ending.player.displayAnimationFrame;
                else if(firstAnimation != ending.player.displayAnimationFrame) sawAnimationChange = true;
            }
        }
        requireSelfTest(ending.world == 2 && ending.level == 1 && ending.state == "playing" && sawFloor &&
            ending.player.x == 40.0 &&
            ending.player.big == (form > 0) && ending.player.fire == (form == 2) &&
            ending.world14.retainer.y == 184.0 && sawAnimationChange,
            "castle ending must animate, land and refresh OAM for small, big and fire Mario");
    }
    print("World 1-4 simulation self-test passed.\n");
}
