// World 8-1 day-ground marathon course (area pointer 0x30) and underground bonus (0x42 page 2).
dofile("scripts/generated/world81_data.nut");
dofile("scripts/generated/world81_map.nut");
dofile("scripts/generated/world81_branch_maps.nut");

function isWorld81(g) { return g.world == 8 && g.level == 1 && !isWorld42(g); }

function world81LevelDescriptor() {
    return {
        world = 8,
        level = 1,
        stage = "world81",
        areaPointer = 0x30,
        metatiles = ROM_WORLD_8_1_METATILES,
        blocks = ROM_WORLD_8_1_BLOCKS,
        enemies = ROM_WORLD_8_1_ENEMIES,
        entry = { x = 40, y = 176 },
        goal = { flagColumn = 376, castleColumn = 380 },
        time = 300,
        groundObjectRuntime = true,
        checkpoint = { cameraThreshold = 100000, page = 0 },
        branchesPlayable = true,
        undergroundMetatiles = ROM_WORLD_8_1_UNDERGROUND_METATILES,
        undergroundBlocks = ROM_WORLD_8_1_UNDERGROUND_BLOCKS,
        undergroundEntrancePage = 2,
        bonusPipeColumn = 104,
        bonusPipeRow = 9,
        bonusReturnPage = 7
    };
}

function loadWorld81Assets() {
    loadWorld21Assets();
    loadWorld42Assets();
    loadWorld43Assets();
    loadBuzzyBeetleAssets();
    if ("world81" in assets) return;
    local metatiles = {};
    foreach (column in ROM_WORLD_8_1_METATILES) {
        foreach (meta in column) {
            if (meta != 0 && !(meta in metatiles))
                metatiles[meta] <- loadTexture("assets/world81/metatile-" + meta + ".png");
        }
    }
    assets.world81 <- { metatiles = metatiles };
}

function startWorld81(g) {
    loadWorld81Assets();
    if ("world81Main" in g) delete g.world81Main;
    local descriptor = world81LevelDescriptor();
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
    if ("world81" in g) g.world81 = state; else g.world81 <- state;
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
            local meta = ROM_WORLD_8_1_METATILES[x][row];
            local block = ROM_WORLD_8_1_BLOCKS[x][row];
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
    initializeWorld81EnemySchedule(g);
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

function world81TileTexture(g, tx, ty, tile) {
    if (ty < 2 || ty >= 15 || tx < 0 || tx >= g.areaWidth) return null;
    if (g.area == "underground") {
        local x = tx - g.world81.descriptor.undergroundEntrancePage * 16;
        if (x < 0 || x >= ROM_WORLD_8_1_UNDERGROUND_METATILES.len()) return null;
        local meta = ROM_WORLD_8_1_UNDERGROUND_METATILES[x][ty - 2];
        if (meta == 0 || meta == 0xc2) return null;
        if (tile != g.world81.baseTiles[tileIndex(tx, ty)]) return tileTexture(g, tile);
        return meta in assets.world12.metatiles ? assets.world12.metatiles[meta] : tileTexture(g, tile);
    }
    local meta = ROM_WORLD_8_1_METATILES[tx][ty - 2];
    if (meta == 0 || meta == 0x24 || meta == 0x25 || meta == 0x5f || meta == 0x60 || meta == 0xc2 || meta == 0xc3)
        return tile == TILE_USED ? assets.tiles.used : null;
    if (tile != g.world81.baseTiles[tileIndex(tx, ty)]) return tileTexture(g, tile);
    if (meta == 0xc0 || meta == 0xc1) return assets.tiles.questions[g.displayColorPhase];
    return meta in assets.world81.metatiles ? assets.world81.metatiles[meta] : null;
}

// Offline fixture origin observed in the World 8-1 ROM entrance RAM trace.
// Only called by the parity adapter, never during campaign loading.
function initializeWorld81Parity(g) {
    initializeWorld21Parity(g);
    // InitializeGame, PlayerEntrance, then the first control observation each
    // run the ordinary enemy-slot dispatcher. Admit the ROM's x=288 beetle and
    // let its real two movement passes happen before presenting the entrance.
    local counter = g.nesFrameCounter;
    for (local pass = 0; pass < 3; pass += 1) {
        g.nesFrameCounter = (counter + 254 + pass) & 255;
        updateGoombas(g, FIXED_DT);
    }
    g.nesFrameCounter = counter;
}

function initializeWorld81EnemySchedule(g) {
    g.goombas = [];
    local commands = [], ordered = [], page = 0, data = g.world81.descriptor.enemies;
    for (local i = 0; i < data.len() && data[i] != 255;) {
        local a = data[i], b = data[i + 1], row = a & 15;
        if (b & 128) page += 1;
        if (row == 15 && !(b & 128)) { page = b & 63; i += 2; continue; }
        if (row == 14) { i += 3; continue; }
        local id = b & 63, col = page * 16 + (a >> 4), entries = [];
        // SecondaryHardMode ($06cc) is active in World 8-1: retain bit-6 entries.
        if (id == 0 || id == 2 || id == 6 || id == 14) {
            local e = makeEnemy(col, row + 1, id == 6 ? "goomba" : "koopa");
            if (id == 14) e.greenJump <- true;
            if (id == 2) e.buzzyBeetle <- true;
            applySecondQuestEnemy(g, e);
            entries.append(e);
        } else if (id >= 0x37 && id < 0x3f) {
            local first = g.goombas.len();
            appendEnemyGroup(g, col, id);
            for (local n = first; n < g.goombas.len(); n += 1) entries.append(g.goombas[n]);
        }
        if (entries.len() > 0) {
            foreach (e in entries) { e.streamOffset <- i; ordered.append(e); }
            commands.append({ offset = i, x = col * 16, entries = entries, group = id >= 0x37 });
        }
        i += 2;
    }
    g.goombas = ordered;
    g.world81.enemyCommands <- commands;
    g.world81.enemyCursor <- 0;
    g.world81.releasedSlots <- [false, false, false, false, false];
}

function world81SlotOccupied(g, slot) {
    foreach (e in g.goombas) if (e.alive && e.awake && e.slot == slot) return true;
    foreach (p in g.plants) if (p.active && p.awake && p.slot == slot) return true;
    foreach (s in g.world81.springs) if (s.active && s.slot == slot) return true;
    return false;
}

function world81ActivateEnemy(g, e, slot) {
    if (!allocateEnemySlot(g, e, slot)) return false;
    e.awake = true;
    return true;
}

function world81EnemyPass(g, camera) {
    local state = g.world81, right = camera + 255, boundary = floor((right + 48) / 16) * 16;
    for (local slot = 0; slot < 5; slot += 1) {
        local actor = null;
        foreach (e in g.goombas) if (e.alive && e.awake && e.slot == slot) { actor = e; break; }
        if (actor != null) { yield actor; continue; }
        if (world81SlotOccupied(g, slot) || (g.vramAreaParserTask & 7) == 7 || g.player.dead || g.player.transformFrames > 0) continue;
        while (state.enemyCursor < state.enemyCommands.len()) {
            local command = state.enemyCommands[state.enemyCursor];
            local remaining = [];
            foreach (e in command.entries)
                if (e.alive && !e.awake && g.goombas.find(e) != null) remaining.append(e);
            if (remaining.len() == 0) { state.enemyCursor += 1; continue; }
            if (command.x < right) {
                foreach (e in remaining) e.alive = false;
                state.enemyCursor += 1;
                break;
            }
            if (command.x > boundary) break;
            if (command.group) {
                local member = 0;
                foreach (e in remaining) {
                    local target = -1;
                    for (local n = 0; n < 5; n += 1) if (!world81SlotOccupied(g, n)) { target = n; break; }
                    if (target < 0) { e.alive = false; continue; }
                    e.x = right + member * 24;
                    member += 1;
                    e.groupCommand.started = true;
                    local released = state.releasedSlots[target];
                    state.releasedSlots[target] = false;
                    world81ActivateEnemy(g, e, target);
                    state.releasedSlots[target] = released;
                }
            } else {
                world81ActivateEnemy(g, remaining[0], slot);
            }
            state.enemyCursor += 1;
            break;
        }
    }
}

function drawWorld81MovingBlock(g) {
    if (!g.bump.active || g.bump.frame <= 1 || g.bump.tile == TILE_BRICK_VINE) return;
    local tile = getTile(g, g.bump.tx, g.bump.ty);
    local texture = g.area == "underground" ? world42BlockSpriteTexture(g, tile) : world81TileTexture(g, g.bump.tx, g.bump.ty, tile);
    if (texture != null)
        worldTexture(g, texture, g.bump.tx * 16.0, g.bump.ty * 16.0 + world21BlockBumpOffset(g), 16.0, 16.0);
}
