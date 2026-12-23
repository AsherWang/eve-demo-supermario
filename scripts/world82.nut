// World 8-2 daytime-ground course (area pointer 0x32) and underground bonus (0x42 page 8).
dofile("scripts/generated/world82_data.nut");
dofile("scripts/generated/world82_map.nut");
dofile("scripts/generated/world82_branch_maps.nut");

function isWorld82(g) { return g.world == 8 && g.level == 2 && !isWorld42(g); }

function world82LevelDescriptor() {
    return {
        world = 8,
        level = 2,
        stage = "world82",
        areaPointer = 0x32,
        metatiles = ROM_WORLD_8_2_METATILES,
        blocks = ROM_WORLD_8_2_BLOCKS,
        enemies = ROM_WORLD_8_2_ENEMIES,
        entry = { x = 40, y = 176 },
        goal = { flagColumn = 216, castleColumn = 220 },
        time = 400,
        groundObjectRuntime = true,
        checkpoint = { cameraThreshold = 0, page = 0 },
        branchesPlayable = true,
        undergroundMetatiles = ROM_WORLD_8_2_UNDERGROUND_METATILES,
        undergroundBlocks = ROM_WORLD_8_2_UNDERGROUND_BLOCKS,
        undergroundEntrancePage = 8,
        bonusPipeColumn = 156,
        bonusPipeRow = 9,
        bonusReturnPage = 10
    };
}

function loadWorld82Assets() {
    loadWorld21Assets();
    loadWorld43Assets();
    loadLakituAssets();
    loadBuzzyBeetleAssets();
    loadCannonAssets();
    if ("world82" in assets) return;
    local metatiles = {};
    foreach (column in ROM_WORLD_8_2_METATILES) {
        foreach (meta in column) {
            if (meta != 0 && !(meta in metatiles))
                metatiles[meta] <- loadTexture("assets/world82/metatile-" + meta + ".png");
        }
    }
    local score1000 = loadTexture("assets/world43/score-1000.png");
    oamTextureCells[score1000] <- {
        columns = 2,
        rows = 1,
        cells = [
            loadTexture("assets/world52/score-1000-cell-0.png"),
            loadTexture("assets/world52/score-1000-cell-1.png")
        ]
    };
    assets.world82 <- {
        metatiles = metatiles,
        score1000 = score1000,
        undergroundBrickBlock = loadTexture("assets/world42/block-underground-brick.png")
    };
}

function world82SharedRandom(g) {
    if (!("world82Random" in g)) {
        if ("nesRandom" in g)
            g.world82Random <- g.nesRandom;
        else
            g.world82Random <- [200, 173, 60, 102, 30, 210, 239];
    }
    g.nesRandom <- g.world82Random;
    return g.world82Random;
}

function startWorld82(g) {
    loadWorld82Assets();
    if ("world82Main" in g) delete g.world82Main;
    local descriptor = world82LevelDescriptor();
    g.world = descriptor.world;
    g.level = descriptor.level;
    g.stage = descriptor.stage;
    g.area = "main";
    g.areaWidth = descriptor.metatiles.len();
    g.romBackgroundCollision = true;
    clearAreaObjects(g);
    g.plants = [];
    g.platforms = [];
    g.enterablePipes = [];
    g.sidePipeX = -1;
    g.cameraX = 0.0;
    g.displayCameraX = 0.0;
    local state = {
        descriptor = descriptor,
        baseTiles = [],
        vines = [],
        springs = [],
        slotXFractions = [0.0, 0.0, 0.0, 0.0, 0.0]
    };
    if ("world82" in g) g.world82 = state; else g.world82 <- state;
    local mapping = {};
    foreach (pair in [
        [0x24, TILE_EMPTY], [0x25, TILE_EMPTY],
        [0x51, TILE_BRICK], [0x52, TILE_BRICK], [0x54, TILE_GROUND],
        [0x55, TILE_BRICK_POWERUP], [0x56, TILE_BRICK_VINE], [0x57, TILE_BRICK_STAR],
        [0x58, TILE_BRICK_COIN], [0x59, TILE_BRICK_ONEUP], [0x5f, TILE_HIDDEN_COIN],
        [0x60, TILE_HIDDEN_ONEUP], [0xc0, TILE_QUESTION], [0xc1, TILE_POWERUP_BLOCK],
        [0xc4, TILE_USED], [0x10, TILE_PIPE_TOP_LEFT], [0x11, TILE_PIPE_TOP_RIGHT],
        [0x12, TILE_PIPE_TOP_LEFT], [0x13, TILE_PIPE_TOP_RIGHT],
        [0x14, TILE_PIPE_SHAFT_LEFT], [0x15, TILE_PIPE_SHAFT_RIGHT]
    ]) mapping[pair[0]] <- pair[1];
    for (local x = 0; x < g.areaWidth; x += 1) {
        for (local row = 0; row < 13; row += 1) {
            local meta = ROM_WORLD_8_2_METATILES[x][row];
            local block = ROM_WORLD_8_2_BLOCKS[x][row];
            local tile = meta in mapping ? mapping[meta] : (block != 0 ? TILE_SOLID : TILE_EMPTY);
            if (meta == 0xc2 || meta == 0xc3) {
                tile = TILE_EMPTY;
                g.levelCoins.append({ x = x * 16.0, y = (row + 2) * 16.0, width = 16.0, height = 16.0, active = true });
            }
            setTile(g, x, row + 2, tile);
            if (meta == 0x10 || meta == 0x12) {
                g.plants.append({
                    x = x * 16.0 + 8.0, y = (row + 2) * 16.0, baseY = (row + 2) * 16.0,
                    direction = 1, moving = false, timer = 0, active = false, awake = false,
                    retired = false, slot = -1, enemyCollisionMask = 0
                });
            }
            if (meta == 0x67) {
                state.springs.append({
                    x = x * 16.0, y = (row + 2) * 16.0, control = 0, timer = 0, force = -7,
                    awake = false, active = false, retired = false, slot = -1, enemyCollisionMask = 0
                });
            }
        }
    }
    state.baseTiles = clone g.tiles;
    initializeWorld82EnemySchedule(g);
    initializeCannons(g, world82SharedRandom(g), descriptor.metatiles);
    g.cannons.hard = true; // SecondaryHardMode is active in World 8-2.
    g.flagX = descriptor.goal.flagColumn * 16.0;
    g.castleX = descriptor.goal.castleColumn * 16.0;
    g.flagY = 48.0;
    g.preparedFlagY = 48.0;
    g.displayFlagY = 48.0;
    g.castleFlagVisible = false;
    g.preparedCastleFlagY = 144.0;
    g.displayCastleFlagY = 144.0;
    resetPlayerForArea(g, descriptor.entry.x, descriptor.entry.y);
    g.player.grounded = true;
    g.player.entranceFalling = false;
    g.player.movingDir = 0;
    g.player.parityOriginFriction = true;
    g.state = "playing";
    g.stateTimer = 0.0;
    g.checkpointPage = 0;
    g.time = descriptor.time;
    g.displayTime = descriptor.time;
    g.gameTimerControl = 23;
    g.hurryActive = false;
    g.soundEvents.append("resume_music");
}

function world82TileTexture(g, tx, ty, tile) {
    if (ty < 2 || ty >= 15 || tx < 0 || tx >= g.areaWidth) return null;
    if (g.area == "underground") {
        local x = tx - g.world82.descriptor.undergroundEntrancePage * 16;
        if (x < 0 || x >= ROM_WORLD_8_2_UNDERGROUND_METATILES.len()) return null;
        local meta = ROM_WORLD_8_2_UNDERGROUND_METATILES[x][ty - 2];
        if (meta == 0 || meta == 0xc2) return null;
        return meta in assets.world12.metatiles ? assets.world12.metatiles[meta] : tileTexture(g, tile);
    }
    local meta = ROM_WORLD_8_2_METATILES[tx][ty - 2];
    if (meta == 0 || meta == 0x24 || meta == 0x25 || meta == 0x5f || meta == 0x60 || meta == 0xc2 || meta == 0xc3)
        return tile == TILE_USED ? assets.tiles.used : null;
    if (tile != g.world82.baseTiles[tileIndex(tx, ty)]) return tileTexture(g, tile);
    if (meta == 0xc0 || meta == 0xc1) return assets.tiles.questions[g.displayColorPhase];
    return meta in assets.world82.metatiles ? assets.world82.metatiles[meta] : null;
}

// Offline fixture origin observed in the World 8-2 ROM entrance RAM trace.
// Only called by the parity adapter, never during campaign loading.
function initializeWorld82Parity(g) {
    initializeWorld21Parity(g);
    g.world82Random <- [200, 173, 60, 102, 30, 210, 239];
    g.nesRandom <- g.world82Random;
    g.lakitu.random = g.world82Random;
    g.cannons.random = g.world82Random;
    // Original cold entry admits the col-18 Green Paratroopa during the three pre-control passes.
    for (local pass = 0; pass < 3; pass += 1) {
        g.nesFrameCounter = 0x18 + pass;
        updateGoombas(g, FIXED_DT);
    }
    foreach (e in g.goombas) if (e.awake) {
        e.preparedX = e.previousX;
        e.preparedY = e.previousY;
        e.preparedGfxFrame = e.previousGfxFrame;
        e.displayGfxFrame = e.previousGfxFrame;
        e.preparedGraphicsVisible = e.previousGraphicsVisible;
        e.displayGraphicsVisible = e.previousGraphicsVisible;
        e.preparedParatroopa = e.previousParatroopa;
        e.displayParatroopa = e.previousParatroopa;
    }
    g.nesFrameCounter = 0x1a;
}

function initializeWorld82EnemySchedule(g) {
    local random = world82SharedRandom(g);
    g.goombas = [];
    initializeLakitu(g, random);
    g.lakitu.hard = true; // SecondaryHardMode is active in World 8-2.
    g.lakitu.enemyPass = world82EnemyPass;
    g.world82.enemyOffset <- 0;
    g.world82.enemyPage <- 0;
    g.world82.enemyPageSelected <- false;
    g.world82.releasedSlots <- [false, false, false, false, false];
    local page = 0, commands = [], data = ROM_WORLD_8_2_AREA;
    for (local i = 2; i + 1 < data.len() && data[i] != 253; i += 2) {
        local a = data[i], b = data[i + 1], v = b & 127;
        if (b & 128) page += 1;
        if ((a & 15) == 13 && !(v & 64)) { page = v & 31; continue; }
        if ((a & 15) == 13 && v == 0x4a) commands.append(page * 16 + (a >> 4));
    }
    g.world82.stopFrenzyColumns <- commands;
    g.world82.stopFrenzyCursor <- 0;
    g.world82.stopFrenzyQueued <- false;
}

function deactivateWorld82Enemies(g) {
    if ("lakitu" in g) g.lakitu.enabled = false;
    if ("cannons" in g) g.cannons.enabled = false;
}

function world82AdvanceEnemyStream(s, count) {
    s.enemyOffset += count;
    s.enemyPageSelected = false;
}

function world82ParseEnemySlot(g, slot, camera) {
    local s = g.world82, data = s.descriptor.enemies, right = camera.tointeger() + 255;
    local boundary = (right + 48) & ~15;
    while (s.enemyOffset < data.len()) {
        local a = data[s.enemyOffset];
        if (a == 255) { lakituFrenzySlot(g, slot, camera); return; }
        local b = data[s.enemyOffset + 1], row = a & 15;
        if ((b & 128) && !s.enemyPageSelected) { s.enemyPage += 1; s.enemyPageSelected = true; }
        if (row == 15 && !s.enemyPageSelected) {
            s.enemyPage = b & 63; s.enemyOffset += 2; s.enemyPageSelected = true; continue;
        }
        local x = s.enemyPage * 256 + (a & 240);
        if (x > boundary) { lakituFrenzySlot(g, slot, camera); return; }
        if (row == 14) {
            local third = data[s.enemyOffset + 2];
            if ((third >> 5) == g.world - 1) {
                s.streamAreaPointer <- b; s.streamEntrancePage <- third & 31;
            }
            world82AdvanceEnemyStream(s, 3); return;
        }
        if (x < right || ((b & 64) && !g.lakitu.hard)) { world82AdvanceEnemyStream(s, 2); return; }
        local id = b & 63;
        if (id == 17) {
            local e = activateLakitu(g, x, row * 16 + 8, slot);
            if (e != null) { e.streamOffset <- s.enemyOffset; world82AdvanceEnemyStream(s, 2); }
        } else if (id == 24) {
            endLakituFrenzy(g);
            world82AdvanceEnemyStream(s, 2);
        } else if (id == 18) {
            g.lakitu.frenzy = 18;
            local e = lakituFrenzySlot(g, slot, camera);
            if (e != null && e.slot == slot) world82AdvanceEnemyStream(s, 2);
        } else if (id == 0 || id == 2 || id == 6 || id == 14) {
            local col = x / 16;
            local e = makeEnemy(col, row + 1, id == 6 ? "goomba" : "koopa");
            if (id == 14) e.greenJump <- true;
            if (id == 2) e.buzzyBeetle <- true;
            applySecondQuestEnemy(g, e);
            e.streamOffset <- s.enemyOffset;
            if (allocateEnemySlot(g, e, slot)) {
                e.awake = true;
                g.goombas.append(e);
                world82AdvanceEnemyStream(s, 2);
            }
        } else throw "unsupported World 8-2 enemy stream ID " + id;
        return;
    }
}

function world82EnemyPass(g, camera) {
    local s = g.world82;
    if (g.vramAreaParserTask == 6) {
        local column = floor(g.cameraX / 32).tointeger() * 2 + 22;
        while (s.stopFrenzyCursor < s.stopFrenzyColumns.len() &&
               s.stopFrenzyColumns[s.stopFrenzyCursor] <= column) {
            s.stopFrenzyQueued = true;
            s.stopFrenzyCursor += 1;
        }
    }
    for (local slot = 0; slot < 5; slot += 1) {
        local actor = lakituSlotActor(g, slot);
        if (actor != null) { yield actor; continue; }
        if (lakituSlotOccupied(g, slot) || (g.vramAreaParserTask & 7) == 7 ||
            g.player.dead || g.player.transformFrames > 0) continue;
        if (s.stopFrenzyQueued) {
            endLakituFrenzy(g); s.stopFrenzyQueued = false; continue;
        }
        world82ParseEnemySlot(g, slot, camera);
    }
}

function drawWorld82MovingBlock(g) {
    if (!g.bump.active || g.bump.frame <= 1 || g.bump.tile == TILE_BRICK_VINE) return;
    local tile = getTile(g, g.bump.tx, g.bump.ty);
    local texture = (g.area == "underground" && (tile == TILE_BRICK || tile == TILE_BRICK_COIN ||
                     tile == TILE_BRICK_POWERUP || tile == TILE_BRICK_ONEUP || tile == TILE_BRICK_STAR))
        ? assets.world82.undergroundBrickBlock
        : world82TileTexture(g, g.bump.tx, g.bump.ty, tile);
    if (texture != null)
        worldTexture(g, texture, g.bump.tx * 16.0, g.bump.ty * 16.0 + world21BlockBumpOffset(g), 16.0, 16.0);
}
