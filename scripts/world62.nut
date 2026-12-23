// World 6-2 main course (night ground) and ROM-derived bonus topology.
dofile("scripts/generated/world62_data.nut");
dofile("scripts/generated/world62_map.nut");
dofile("scripts/generated/world62_branch_maps.nut");

function isWorld62(g) { return g.world == 6 && g.level == 2; }

function world62LevelDescriptor() {
    return {
        world = 6,
        level = 2,
        stage = "world62",
        metatiles = ROM_WORLD_6_2_METATILES,
        blocks = ROM_WORLD_6_2_BLOCKS,
        enemies = ROM_WORLD_6_2_ENEMIES,
        entry = { x = 40, y = 176 },
        goal = { flagColumn = 216, castleColumn = 220 },
        time = 400,
        groundObjectRuntime = true,
        areaPointer = 0x23,
        checkpoint = { cameraThreshold = 1536, page = 6 },
        skyMetatiles = ROM_WORLD_6_2_SKY_METATILES,
        skyBlocks = ROM_WORLD_6_2_SKY_BLOCKS,
        skyReturnPage = 10,
        skyScrollLockColumn = 100,
        bonusPipes = [
            { name = "ug1", column = 19, row = 9, target = "underground", entryPage = 8, returnPage = 2, metatiles = ROM_WORLD_6_2_UG1_METATILES, blocks = ROM_WORLD_6_2_UG1_BLOCKS },
            { name = "water", column = 56, row = 8, target = "water", entryPage = 0, returnPage = 7 },
            { name = "ug2", column = 153, row = 10, target = "underground", entryPage = 6, returnPage = 11, metatiles = ROM_WORLD_6_2_UG2_METATILES, blocks = ROM_WORLD_6_2_UG2_BLOCKS }
        ]
    };
}

function loadWorld62Assets() {
    loadWorld21Assets();
    loadWorld13Assets();
    loadBuzzyBeetleAssets();
    if ("world62" in assets) return;
    local metatiles = {};
    foreach (map in [ROM_WORLD_6_2_METATILES, ROM_WORLD_6_2_SKY_METATILES]) {
        foreach (column in map) {
            foreach (meta in column) {
                if (meta != 0 && !(meta in metatiles))
                    metatiles[meta] <- loadTexture("assets/world62/metatile-" + meta + ".png");
            }
        }
    }
    assets.world62 <- {
        metatiles = metatiles,
        world63HudCoinInit = loadTexture("assets/world62/world63-hud-coin-init.png"),
        platform32 = loadTexture("assets/world62/platform-32.png"),
        platform8 = loadTexture("assets/world62/platform-8.png"),
        cloud32 = loadTexture("assets/world62/cloud-32.png"),
        cloud8 = loadTexture("assets/world62/cloud-8.png")
    };
}

function startWorld62(g) {
    loadWorld62Assets();
    if ("world62Main" in g) delete g.world62Main;
    local descriptor = world62LevelDescriptor();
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
    if ("world62" in g) g.world62 = state; else g.world62 <- state;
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
            local meta = ROM_WORLD_6_2_METATILES[x][row];
            local block = ROM_WORLD_6_2_BLOCKS[x][row];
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
    decodeWorld11Enemies(g, descriptor.enemies);
    initializeWorld62EnemySchedule(g);
    foreach (plant in g.plants) {
        if (plant.x < g.cameraX) plant.retired = true;
        else if (plant.x < g.cameraX + 24 * 16 && allocateEnemySlot(g, plant)) {
            plant.awake = true;
            plant.active = true;
        }
    }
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

function world62TileTexture(g, tx, ty, tile) {
    if (ty < 2 || ty >= 15 || tx < 0 || tx >= g.areaWidth) return null;
    if (g.area == "sky") {
        local meta = ROM_WORLD_6_2_SKY_METATILES[tx][ty - 2];
        if (meta == 0 || meta == 0xc2) return null;
        return meta in assets.world62.metatiles ? assets.world62.metatiles[meta] : null;
    }
    if (g.area == "underground") {
        local branch = g.world62.activeBranch;
        local localX = tx - branch.entryPage * 16;
        if (localX < 0 || localX >= 16) return null;
        local meta = branch.metatiles[localX][ty - 2];
        if (meta == 0 || meta == 0xc2) return null;
        return meta in assets.world12.metatiles ? assets.world12.metatiles[meta] : tileTexture(g, tile);
    }
    if ("returnFromWater" in g.world62 && g.world62.returnFromWater && tx == 112 && ty >= 6 && ty <= 9) return null;
    local meta = ROM_WORLD_6_2_METATILES[tx][ty - 2];
    if (meta == 0 || meta == 0x24 || meta == 0x25 || meta == 0x5f || meta == 0x60 || meta == 0xc2)
        return tile == TILE_USED ? assets.tiles.used : null;
    if (tile != g.world62.baseTiles[tileIndex(tx, ty)]) return tileTexture(g, tile);
    if (meta == 0xc0 || meta == 0xc1) return assets.tiles.questions[g.displayColorPhase];
    return meta in assets.world62.metatiles ? assets.world62.metatiles[meta] : null;
}

// Offline fixture origin observed in the World 6-2 ROM entrance RAM trace.
// Only called by the parity adapter, never during campaign loading.
function initializeWorld62Parity(g) {
    g.world62Random <- [200, 173, 60, 102, 30, 210, 239];
    g.nesFrameCounter = 0x1a;
    g.intervalTimerControl = 1;
    g.gameTimerControl = 23;
    g.colorRotateOffset = 1;
    g.displayColorPhase = 0;
    g.pendingColorPhase = 0;
    g.colorPhasePending = false;
    g.player.movingDir = 0;
}

function initializeWorld62EnemySchedule(g) {
    if (!("world62Random" in g)) g.world62Random <- [200, 173, 60, 102, 30, 210, 239];
    local normal = clone g.goombas;
    local commands = [], ordered = [], ni = 0, page = 0, data = g.world62.descriptor.enemies;
    for (local i = 0; i < data.len() && data[i] != 255;) {
        local a = data[i], b = data[i + 1], row = a & 15;
        if (b & 128) page += 1;
        if (row == 15 && !(b & 128)) { page = b & 63; i += 2; continue; }
        if (row == 14) { i += 3; continue; }
        local id = b & 63, entries = [];
        if (!(b & 64) || isPrimaryHardMode(g)) {
            if (id == 0 || id == 6 || id == 14) entries.append(normal[ni++]);
            else if (id == 2 || id == 3) {
                local e = makeEnemy(page * 16 + (a >> 4), row + 1, "koopa");
                if (id == 2) e.buzzyBeetle <- true;
                if (id == 3) e.red <- true;
                applySecondQuestEnemy(g, e);
                entries.append(e);
            } else if (id >= 0x37 && id < 0x3f) {
                local count = ((id - 0x37) & 1) ? 3 : 2;
                for (local n = 0; n < count; n += 1) entries.append(normal[ni++]);
            }
        }
        if (entries.len() > 0) {
            foreach (e in entries) { e.streamOffset <- i; ordered.append(e); }
            commands.append({ offset = i, x = (page * 16 + (a >> 4)) * 16, entries = entries, group = id >= 0x37 });
        }
        i += 2;
    }
    g.goombas = ordered;
    g.world62.enemyCommands <- commands;
    g.world62.enemyCursor <- 0;
}

function world62SlotOccupied(g, slot) {
    foreach (e in g.goombas) if (e.alive && e.awake && e.slot == slot) return true;
    foreach (p in g.plants) if (p.active && p.awake && p.slot == slot) return true;
    foreach (s in g.world62.springs) if (s.active && s.slot == slot) return true;
    return false;
}

function world62ActivateEnemy(g, e, slot) {
    if (!allocateEnemySlot(g, e, slot)) return false;
    e.awake = true;
    return true;
}

function world62EnemyPass(g, camera) {
    local state = g.world62, right = camera + 255, boundary = floor((right + 48) / 16) * 16;
    for (local slot = 0; slot < 5; slot += 1) {
        local actor = null;
        foreach (e in g.goombas) if (e.alive && e.awake && e.slot == slot) { actor = e; break; }
        if (actor != null) { yield actor; continue; }
        if (world62SlotOccupied(g, slot) || (g.vramAreaParserTask & 7) == 7 || g.player.dead) continue;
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
                    for (local n = 0; n < 5; n += 1) if (!world62SlotOccupied(g, n)) { target = n; break; }
                    if (target < 0) { e.alive = false; continue; }
                    e.x = right + member * 24;
                    member += 1;
                    e.groupCommand.started = true;
                    local released = state.releasedSlots[target];
                    state.releasedSlots[target] = false;
                    world62ActivateEnemy(g, e, target);
                    state.releasedSlots[target] = released;
                }
            } else world62ActivateEnemy(g, remaining[0], slot);
            state.enemyCursor += 1;
            break;
        }
    }
}

dofile("scripts/world62_transition.nut");
