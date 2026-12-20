// Normal pipe and vine transitions for World 6-2 (ug1, water, sky, ug2).
function isWorld62Water(g) { return isWorld62(g) && g.area == "water"; }

// Extend water-area predicate to cover World 6-2's identical 0xae06 water room.
function isWorld52Water(g) { return (isWorld52(g) || isWorld62(g)) && g.area == "water"; }

function tryWorld62BonusPipe(g) {
    local p = g.player;
    local descriptor = groundObjectState(g).descriptor;
    if (g.area == "main" && g.input.down && p.grounded) {
        foreach (pipe in descriptor.bonusPipes) {
            local column = pipe.column, row = pipe.row - 2;
            local entranceRim = row >= 0 && column >= 0 && column + 1 < descriptor.metatiles.len() &&
                row < descriptor.metatiles[column].len() && row < descriptor.metatiles[column + 1].len() &&
                descriptor.metatiles[column][row] == 0x10 && descriptor.metatiles[column + 1][row] == 0x11;
            if (entranceRim && floor((p.x + 3) / 16) == column && floor((p.x + 12) / 16) == column + 1 &&
                abs(p.y + p.height - pipe.row * 16) < 1) {
                g.transitionTimer = 0;
                g.areaTransitionFrames = 0;
                g.areaReloadTarget = pipe.target;
                g.world62ActiveBranch <- pipe;
                g.state = "pipeDown";
                emitSound(g, "pipe");
                return true;
            }
        }
        return false;
    }
    if (g.area == "underground" && p.grounded && g.input.right &&
        p.facing > 0 && floor(p.x) + 13 >= g.sidePipeX * 16) {
        g.transitionTimer = 0;
        g.areaTransitionFrames = 0;
        g.areaReloadTarget = "main";
        g.state = "pipeSide";
        emitSound(g, "pipe");
        return true;
    }
    if (g.area == "water" && p.grounded && g.input.right &&
        p.facing > 0 && floor(p.x) + 13 >= g.sidePipeX * 16 && p.x < g.sidePipeX * 16 + 16 &&
        p.y >= 112 && abs(p.y + p.height - 144) < 1) {
        g.transitionTimer = 0;
        g.areaTransitionFrames = 0;
        g.areaReloadTarget = "main";
        g.state = "pipeSide";
        emitSound(g, "pipe");
        return true;
    }
    return false;
}

function loadWorld62Underground(g, branch) {
    saveMainArea(g);
    g.world62.savedActors <- { plants = g.plants, checkpoint = g.checkpointPage };
    g.world62Main <- g.world62;
    clearAreaObjects(g);
    g.plants = [];
    g.platforms = [];
    local descriptor = g.world62.descriptor;
    local firstColumn = branch.entryPage * 16;
    g.area = "underground";
    g.areaWidth = firstColumn + 16;
    g.sidePipeX = firstColumn + 13;
    g.world12SidePipeBottomRow <- 12;
    g.world62 = {
        descriptor = descriptor,
        baseTiles = [],
        vines = [],
        springs = [],
        slotXFractions = [0.0, 0.0, 0.0, 0.0, 0.0],
        activeBranch = branch
    };
    local roles = {};
    foreach (pair in [
        [0x52, TILE_BRICK], [0x54, TILE_GROUND], [0x14, TILE_PIPE_SHAFT_LEFT],
        [0x1c, TILE_SIDE_PIPE_TOP_END], [0x1d, TILE_SIDE_PIPE_TOP_SHAFT],
        [0x1e, TILE_SIDE_PIPE_TOP_JOINT], [0x1f, TILE_SIDE_PIPE_BOTTOM_END],
        [0x20, TILE_SIDE_PIPE_BOTTOM_SHAFT], [0x21, TILE_SIDE_PIPE_BOTTOM_JOINT]
    ]) roles[pair[0]] <- pair[1];
    local metas = branch.metatiles;
    local blocks = branch.blocks;
    for (local x = 0; x < 16; x += 1) {
        for (local r = 0; r < 13; r += 1) {
            local meta = metas[x][r];
            if (meta == 0xc2) {
                g.levelCoins.append({
                    x = (x + firstColumn) * 16.0,
                    y = (r + 2) * 16.0,
                    width = 16.0,
                    height = 16.0,
                    active = true
                });
            } else {
                setTile(g, x + firstColumn, r + 2, meta in roles ? roles[meta] : (blocks[x][r] != 0 ? TILE_SOLID : TILE_EMPTY));
            }
        }
    }
    g.world62.baseTiles = clone g.tiles;
    g.cameraX = firstColumn * 16.0;
    g.displayCameraX = g.cameraX;
}

function loadWorld62Water(g) {
    loadWorld22Assets();
    loadWorld13Assets();
    saveWorld21MainForSky(g);
    local descriptor = g.world62.descriptor;
    clearAreaObjects(g);
    g.plants = [];
    g.platforms = [];
    g.enterablePipes = [];
    g.area = "water";
    g.areaWidth = ROM_WORLD_6_2_WATER_METATILES.len();
    g.cameraX = 0;
    g.displayCameraX = 0;
    g.sidePipeX = 62;
    g.world12SidePipeBottomRow <- 8;
    g.world62 = {
        descriptor = descriptor,
        baseTiles = [],
        vines = [],
        springs = [],
        slotXFractions = [0.0, 0.0, 0.0, 0.0, 0.0],
        activeBranch = g.world62ActiveBranch
    };
    g.world52Random <- g.world62Random;
    g.world52Water <- { whirlpools = world52WaterWhirlpoolData(), scrollLocked = false, scrollColumns = {} };
    initializeWorld52WaterEnemies(g);
    g.world52Water.bubbles <- [];
    g.world52Water.bubbleTimer <- 0;
    g.world52Water.oamPhase <- 0;
    g.world52Water.displayOamPhase <- 0;
    for (local i = 0; i < 3; i += 1)
        g.world52Water.bubbles.append({ x = 0.0, y = 0, force = 0, drawX = 0.0, drawY = 248 });
    g.flagX = 100000.0;
    g.castleX = 100000.0;
    for (local x = 0; x < g.areaWidth; x += 1) {
        for (local r = 0; r < 13; r += 1) {
            local meta = ROM_WORLD_6_2_WATER_METATILES[x][r];
            local coin = meta == 0xc3;
            if (!(meta in assets.world22.metatiles))
                assets.world22.metatiles[meta] <- loadTexture("assets/world22/metatile-" + meta + ".png");
            setTile(g, x, r + 2, (!coin && ROM_WORLD_6_2_WATER_BLOCKS[x][r] != 0) ? TILE_SOLID : TILE_EMPTY);
            if (coin) {
                g.levelCoins.append({
                    x = x * 16.0, y = (r + 2) * 16.0, width = 16.0, height = 16.0, active = true
                });
            }
        }
    }
    g.world62.baseTiles = clone g.tiles;
}

function loadWorld62Sky(g) {
    loadWorld21Sky(g);
}

function restoreWorld62Main(g, page) {
    local main = g.world62Main, actors = main.savedActors;
    loadSavedMainArea(g);
    g.areaWidth = main.descriptor.metatiles.len();
    g.flagX = main.descriptor.goal.flagColumn * 16.0;
    g.castleX = main.descriptor.goal.castleColumn * 16.0;
    g.world62 = main;
    g.plants = actors.plants;
    g.checkpointPage = actors.checkpoint;
    delete main.savedActors;
    delete g.world62Main;
    g.world62.vines = [];
    g.cameraX = page * 256.0;
    g.displayCameraX = g.cameraX;
    g.goombas = [];
    g.powerups = [];
    decodeWorld11Enemies(g, g.world62.descriptor.enemies);
    initializeWorld62EnemySchedule(g);
    foreach (plant in g.plants) {
        plant.y = plant.baseY;
        plant.direction = 1;
        plant.moving = false;
        plant.timer = 0;
        plant.active = false;
        plant.awake = false;
        plant.retired = false;
        plant.slot = -1;
        if ("previousY" in plant) delete plant.previousY;
        if ("displayY" in plant) delete plant.displayY;
        if ("preparedGfxFrame" in plant) delete plant.preparedGfxFrame;
        if ("displayGfxFrame" in plant) delete plant.displayGfxFrame;
    }
    g.world62.slotXFractions = [0.0, 0.0, 0.0, 0.0, 0.0];
    g.world62.slotYRegisters <- array(5, null);
    g.world62.slot5YDummy <- 0;
    local checkpoint = g.checkpointPage;
    initializeWorld21Checkpoint(g, page, 0);
    foreach (plant in g.plants) {
        plant.y = plant.baseY;
        plant.direction = 1;
        plant.moving = false;
        plant.timer = 0;
        if ("previousY" in plant) plant.previousY = plant.baseY;
        if ("displayY" in plant) plant.displayY = plant.baseY;
    }
    g.checkpointPage = checkpoint;
}

function updateWorld62BonusReload(g) {
    g.areaReloadFrames += 1;
    local frame = g.areaReloadFrames;
    if (frame == 1) {
        resetWorld21SpriteShuffle(g);
        g.cameraX = 0;
        g.displayCameraX = 0;
        g.player.nesXForce = 0;
        g.player.nesXMoveForce = 0;
        g.player.nesXScroll = 0;
        g.player.nesYMoveForce = 0;
        g.player.nesYDummy = 0;
        g.colorRotateOffset = 0;
        g.displayColorPhase = 0;
        g.pendingColorPhase = 0;
        g.colorPhasePending = false;
        g.vramScrollThirtyTwo = 0;
        g.vramAreaParserTask = 0;
        g.vramBufferAddrCtrl = 0;
    } else if (frame == 2) {
        if (g.areaReloadTarget == "water") {
            loadWorld62Water(g);
        } else if (g.areaReloadTarget == "underground") {
            loadWorld62Underground(g, g.world62ActiveBranch);
        } else if (g.areaReloadTarget == "sky") {
            loadWorld62Sky(g);
        } else {
            local fromSky = g.area == "sky";
            local fromWater = g.area == "water";
            local page = fromSky ? g.world62.descriptor.skyReturnPage : g.world62ActiveBranch.returnPage;
            restoreWorld62Main(g, page);
            g.world62.returnPage <- page;
            g.world62.returnFromSky <- fromSky;
            g.world62.returnFromWater <- fromWater;
        }
        g.world62.hudTimeHidden <- true;
        resetWorld21SpriteShuffle(g);
        resetPlayerForArea(g, 0, 0);
        g.nesFrameCounter = 0;
        parityRecordEvent(g, "music", "silence");
        g.soundEvents.append("silence_music");
    } else if (frame == 25) {
        local track = g.area == "water" ? "water" : (g.area == "sky" ? "cloud" : (g.area == "underground" ? "underground" : "overworld"));
        parityRecordEvent(g, "music", track);
        g.soundEvents.append("resume_music");
    } else if (frame == 26) {
        local returnPage = "returnPage" in g.world62 ? g.world62.returnPage : 2;
        if (g.area == "water") {
            resetPlayerForArea(g, g.cameraX + 24, 0);
            initializeWorld52Swimmer(g);
            local bubble = g.world52Water.bubbles[0];
            bubble.x = g.player.x + 9;
            bubble.y = 248;
            bubble.force = (256 - ROM_WORLD_2_2_BUBBLE_ENTRANCE[0]) & 255;
            g.world52Water.bubbleTimer = ROM_WORLD_2_2_BUBBLE_ENTRANCE[1];
            updateWorld52WaterBubbles(g, false);
            g.player.parityOriginFriction = true;
            g.player.fallForce = 0x28;
            g.areaEntranceFrames = 0;
            g.state = "areaEntrance";
        } else if (g.area == "underground") {
            resetPlayerForArea(g, g.cameraX + 24, 32);
            g.player.entranceFalling = true;
            g.player.fallForce = 0x28;
            g.player.parityOriginFriction = true;
            g.areaEntranceFrames = 0;
            g.state = "areaEntrance";
        } else if (g.area == "sky") {
            resetPlayerForArea(g, 56, 240);
            g.player.parityOriginFriction = true;
            g.player.fallForce = 0x28;
            g.areaEntranceFrames = 0;
            g.player.vineClimbing <- true;
            g.player.vineAuto <- false;
            g.player.vineX <- 64.0;
            g.player.grounded = false;
            g.state = "skyEntrance";
            emitWorld21VineSound(g);
        } else if (world21ReturningFromSky(g)) {
            resetPlayerForArea(g, returnPage * 256 + 40, 0);
            g.player.entranceFalling = true;
            g.player.fallForce = 0x28;
            g.player.parityOriginFriction = true;
            g.areaEntranceFrames = 0;
            g.state = "areaEntrance";
        } else {
            resetPlayerForArea(g, returnPage * 256 + 56, 240);
            g.player.playerAnimTimerSet = 0;
            g.player.parityOriginFriction = true;
            g.player.fallForce = 0x28;
            g.areaEntranceFrames = 0;
            g.state = "areaExitEntrance";
        }
    }
    if (frame == 3) g.vramBufferAddrCtrl = 3;
    else if (frame == 21 && g.areaReloadTarget == "water") g.vramBufferAddrCtrl = 1;
    else if (frame == 21 && g.areaReloadTarget == "underground") g.vramBufferAddrCtrl = 3;
    else if (frame == 21) g.vramBufferAddrCtrl = 2;
    else if (frame >= 9 && frame <= 20) g.vramBufferAddrCtrl = 6;
    else if (frame == 22 && g.area == "sky") g.vramBufferAddrCtrl = 10;
}
