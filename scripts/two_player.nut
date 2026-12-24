// Authentic NES 2-Player Alternating Mode (Mario & Luigi).
// Every 2-player branch is strictly gated on isTwoPlayerGame(g) so 1-player
// gameplay and all 32/32 ROM parity captures remain 100% untouched.

function isTwoPlayerGame(g) {
    return "playerCount" in g && g.playerCount == 2 &&
           !parityIsEnabled() && !("demoMode" in g && g.demoMode);
}

function isLuigiActive(g) {
    return isTwoPlayerGame(g) && "currentPlayer" in g && g.currentPlayer == 1;
}

function createTwoPlayerSlot(world = 1, level = 1, primaryHardMode = false) {
    return {
        world = world,
        level = level,
        checkpointPage = 0,
        lives = 3,
        score = 0,
        coins = 0,
        primaryHardMode = primaryHardMode,
        gameOver = false,
        respawnDirect = false
    };
}

function initTwoPlayerSlots(g, startWorld = 1) {
    local hard = isPrimaryHardMode(g);
    g.currentPlayer = 0;
    g.twoPlayerSlots = [
        createTwoPlayerSlot(startWorld, 1, hard),
        createTwoPlayerSlot(startWorld, 1, hard)
    ];
}

function ensureTwoPlayerSlots(g) {
    if (!isTwoPlayerGame(g)) return;
    if (!("currentPlayer" in g) || (g.currentPlayer != 0 && g.currentPlayer != 1))
        g.currentPlayer <- 0;
    if (!("twoPlayerSlots" in g) || g.twoPlayerSlots == null) {
        local hard = isPrimaryHardMode(g);
        g.twoPlayerSlots <- [
            createTwoPlayerSlot(1, 1, hard),
            createTwoPlayerSlot(1, 1, hard)
        ];
        local active = g.twoPlayerSlots[g.currentPlayer];
        active.world = g.world;
        active.level = g.level;
        active.checkpointPage = ("checkpointPage" in g) ? g.checkpointPage : 0;
        active.lives = g.lives;
        active.score = g.score;
        active.coins = g.coins;
        active.primaryHardMode = hard;
        active.gameOver = (g.lives <= 0);
    }
}

function twoPlayerBestScore(g) {
    local best = ("highScore" in g) ? g.highScore : 0;
    if ("score" in g && g.score > best) best = g.score;
    if ("twoPlayerSlots" in g && g.twoPlayerSlots != null) {
        foreach (slot in g.twoPlayerSlots) {
            if (slot.score > best) best = slot.score;
        }
    }
    return best;
}

function syncTwoPlayerActiveStage(g, world, level) {
    if (!isTwoPlayerGame(g)) return;
    if (!("twoPlayerSlots" in g) || g.twoPlayerSlots == null) return;
    local slot = g.twoPlayerSlots[g.currentPlayer];
    slot.world = world;
    slot.level = level;
    slot.checkpointPage = 0;
    slot.respawnDirect = false;
    slot.score = g.score;
    slot.coins = g.coins;
    slot.lives = g.lives;
    slot.primaryHardMode = isPrimaryHardMode(g);
    slot.gameOver = (g.lives <= 0);
}

function computeTwoPlayerCheckpointPage(g) {
    if (isWorld22(g)) return g.cameraX >= 1280.0 ? 5 : 0;
    if (usesGroundObjectRuntime(g)) {
        local st = groundObjectState(g);
        if (st != null && "descriptor" in st && "checkpoint" in st.descriptor) {
            local cp = st.descriptor.checkpoint;
            return g.cameraX >= cp.cameraThreshold ? cp.page : 0;
        }
        return 0;
    }
    if (isWorld23(g) || isWorld73(g)) return g.cameraX >= 1792.0 ? 7 : 0;
    if (isWorld33(g) || isWorld43(g)) return g.cameraX >= 1024.0 ? 4 : 0;
    if (g.level == 4) return 0;
    if (g.world == 1 && g.level == 1)
        return (g.area == "main" && g.cameraX >= 5.0 * 256.0) ? 5 : 0;
    if (g.world == 1 && g.level == 2)
        return (g.stage != "bonus" && g.stage != "intro" && g.cameraX >= 6.0 * 256.0) ? 6 : 0;
    if (g.world == 1 && g.level == 3)
        return g.cameraX >= 1024.0 ? 4 : 0;
    local definition = getLevelData(g.world, g.level);
    local page = ("checkpointPage" in definition) ? definition.checkpointPage : 0;
    return (g.area == "main" && page > 0 && g.cameraX >= page * 256.0) ? page : 0;
}

function beginTwoPlayerSwitchLoad(g, targetIdx) {
    ensureTwoPlayerSlots(g);
    local target = g.twoPlayerSlots[targetIdx];
    g.currentPlayer = targetIdx;
    g.world = target.world;
    g.level = target.level;
    g.lives = target.lives;
    g.score = target.score;
    g.queuedScore = target.score;
    g.displayScore = target.score;
    g.coins = target.coins;
    g.queuedCoins = target.coins;
    g.displayCoins = target.coins;
    g.checkpointPage = target.checkpointPage;
    g.primaryHardMode = target.primaryHardMode;
    g.player.dead = false;
    // Clear stale stage flags so drawIntermediateLives displays target.world-target.level cleanly.
    g.world12Strict <- false;
    g.world12WarpPending <- false;
    g.world42WarpPending <- false;
    g.world42SourceWorld <- target.world;
    g.state = "twoPlayerSwitchLoad";
    g.stateTimer = 0.0;
    g.twoPlayerSwitch <- { frames = 0, targetPlayer = targetIdx };
    g.input.startQueued = false;
    g.input.resetQueued = false;
    g.soundEvents.clear();
    g.soundEvents.append("silence_music");
}

function loadTwoPlayerSlotStage(g, targetIdx) {
    ensureTwoPlayerSlots(g);
    local slot = g.twoPlayerSlots[targetIdx];
    local world = slot.world;
    local level = slot.level;
    local page = slot.checkpointPage;
    local direct = "respawnDirect" in slot && slot.respawnDirect;

    g.currentPlayer = targetIdx;
    g.score = slot.score;
    g.coins = slot.coins;
    g.lives = slot.lives;
    g.primaryHardMode = slot.primaryHardMode;

    // Load fresh clean stage with small player (newLife=true preserves slots untouched).
    startLevel(g, world, level, true);

    g.currentPlayer = targetIdx;
    g.score = slot.score; g.queuedScore = slot.score; g.displayScore = slot.score;
    g.coins = slot.coins; g.queuedCoins = slot.coins; g.displayCoins = slot.coins;
    g.lives = slot.lives;
    g.primaryHardMode = slot.primaryHardMode;

    if ((world == 1 || world == 4) && level == 2) {
        if (page > 0 || direct) {
            buildWorld42Area(g, "underground");
            g.world42.descriptor.time <- 400;
            initializeWorld42Transition(g, "underground", "done");
            g.world42Transition.engineTask = 8;
            g.time = 400; g.displayTime = 400; g.gameTimerControl = 23; g.hurryActive = false;
            g.state = "playing"; g.stateTimer = 0.0;
            if (page > 0) {
                initializeWorld21Checkpoint(g, page);
            } else {
                g.checkpointPage = 0;
                resetPlayerForArea(g, 40, 32);
                g.player.grounded = false; g.player.entranceFalling = true;
            }
            g.soundEvents.clear(); g.soundEvents.append("resume_music");
        }
    } else if ((world == 2 || world == 7) && level == 2) {
        if (page > 0 || direct) {
            g.world = world;
            startWorld22Water(g, page);
        }
    } else if (page > 0) {
        if (world == 1 && level == 1) {
            g.checkpointPage = page;
            g.cameraX = page * 256.0; g.displayCameraX = g.cameraX;
            resetPlayerForArea(g, page * 256 + 40, 176);
            g.player.grounded = true;
            foreach (enemy in g.goombas) {
                local triggerX = enemy.groupIndex >= 0 ? enemy.groupCommandX : enemy.x;
                if (triggerX < g.cameraX + LOGICAL_WIDTH - 1) enemy.alive = false;
            }
        } else if (isWorld23(g)) {
            startWorld23(g, page);
        } else if (isWorld73(g)) {
            startWorld73(g, page);
        } else if (isWorld33(g)) {
            startWorld33(g, page);
        } else if (isWorld43(g)) {
            startWorld43(g, page);
        } else if (isWorld32(g)) {
            initializeWorld32Checkpoint(g, page);
        } else if (usesGroundObjectRuntime(g)) {
            initializeWorld21Checkpoint(g, page);
        } else {
            g.checkpointPage = page;
            g.cameraX = page * 256.0; g.displayCameraX = g.cameraX;
            resetPlayerForArea(g, page * 256 + 40, 176);
            g.player.grounded = true; g.player.entranceFalling = false;
            foreach (enemy in g.goombas)
                if (enemy.x < g.cameraX + LOGICAL_WIDTH - 1) enemy.alive = false;
        }
    }

    g.input.jumpDown = false;
    g.input.runDown = false;
    g.input.startQueued = false;
    g.input.resetQueued = false;
    preparePlayerPresentation(g);
    preparePlayerPresentation(g);
}

function updateTwoPlayerSwitchLoad(g) {
    if (!("twoPlayerSwitch" in g) || g.twoPlayerSwitch == null) {
        g.twoPlayerSwitch <- { frames = 0, targetPlayer = g.currentPlayer };
    }
    g.twoPlayerSwitch.frames += 1;
    g.nesFrameCounter = (g.nesFrameCounter + 1) & 0xFF;
    if (g.twoPlayerSwitch.frames >= 166) {
        local targetIdx = g.twoPlayerSwitch.targetPlayer;
        delete g.twoPlayerSwitch;
        loadTwoPlayerSlotStage(g, targetIdx);
    }
}

function handleTwoPlayerDeath(g) {
    if (!isTwoPlayerGame(g)) return false;
    ensureTwoPlayerSlots(g);

    local cp = computeTwoPlayerCheckpointPage(g);
    g.checkpointPage = cp;
    g.lives -= 1;
    if (g.lives < 0) g.lives = 0;

    local active = g.twoPlayerSlots[g.currentPlayer];
    active.world = g.world;
    active.level = g.level;
    active.checkpointPage = cp;
    active.respawnDirect = true;
    active.lives = g.lives;
    active.score = g.score;
    active.coins = g.coins;
    active.primaryHardMode = isPrimaryHardMode(g);
    active.gameOver = (g.lives <= 0);
    g.highScore = twoPlayerBestScore(g);

    if (g.lives <= 0) {
        g.lives = 0;
        g.player.dead = false;
        g.displayScore = g.score; g.queuedScore = g.score;
        g.displayCoins = g.coins; g.queuedCoins = g.coins;
        g.state = "gameOver";
        g.stateTimer = 0.0;
        g.twoPlayerGameOverFrames <- 0;
        if (usesGroundObjectRuntime(g)) {
            groundObjectState(g).gameOverFrames <- 0;
            groundObjectState(g).gameOverTimer <- 0x12;
        }
        g.input.startQueued = false;
        g.input.resetQueued = false;
        emitSound(g, "game_over");
        return true;
    }

    local otherIdx = 1 - g.currentPlayer;
    local other = g.twoPlayerSlots[otherIdx];
    if (!other.gameOver && other.lives >= 1) {
        beginTwoPlayerSwitchLoad(g, otherIdx);
    } else {
        beginTwoPlayerSwitchLoad(g, g.currentPlayer);
    }
    return true;
}

function updateTwoPlayerGameOver(g) {
    ensureTwoPlayerSlots(g);
    if (!("twoPlayerGameOverFrames" in g)) g.twoPlayerGameOverFrames <- 0;
    g.twoPlayerGameOverFrames += 1;
    if (usesGroundObjectRuntime(g)) {
        local st = groundObjectState(g);
        if (st != null) {
            if (!("gameOverFrames" in st)) st.gameOverFrames <- 0;
            st.gameOverFrames += 1;
        }
    }
    g.nesFrameCounter = (g.nesFrameCounter + 1) & 0xFF;

    if (g.twoPlayerGameOverFrames >= 384 || g.input.startQueued || g.input.resetQueued) {
        g.input.startQueued = false;
        g.input.resetQueued = false;
        local otherIdx = 1 - g.currentPlayer;
        local other = g.twoPlayerSlots[otherIdx];
        if (!other.gameOver && other.lives >= 1) {
            beginTwoPlayerSwitchLoad(g, otherIdx);
        } else {
            g.highScore = twoPlayerBestScore(g);
            beginTitleReturn(g);
        }
    }
}
