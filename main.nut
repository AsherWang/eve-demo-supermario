persist game = null
persist assets = null
persist nativeAudio = null
persist nativeAudioCaptureTime = 0.0
persist musicState = null
persist hurryMusicTime = 0.0
persist levelTwoKeyDown = false
persist levelThreeKeyDown = false
persist levelFourKeyDown = false
persist levelFiveKeyDown = false

dofile("scripts/core.nut");
dofile("scripts/two_player.nut");
dofile("scripts/generated/rom_data.nut");
dofile("scripts/generated/hurry_audio.nut");
dofile("scripts/generated/world12_data.nut");
dofile("scripts/generated/world12_map.nut");
dofile("scripts/generated/world12_bonus_map.nut");
dofile("scripts/generated/parity_movie.nut");
dofile("scripts/player.nut");
dofile("scripts/level_state.nut");
dofile("scripts/level.nut");
dofile("scripts/audio.nut");
dofile("scripts/input_display.nut");
dofile("scripts/simulation.nut");
dofile("scripts/world12.nut");
dofile("scripts/generated/world13_data.nut");
dofile("scripts/generated/world13_map.nut");
dofile("scripts/world13.nut");
dofile("scripts/world14.nut");
dofile("scripts/world21.nut");
dofile("scripts/world21_sky.nut");
dofile("scripts/world22.nut");
dofile("scripts/world22_enemies.nut");
dofile("scripts/world23.nut");
dofile("scripts/world24.nut");
dofile("scripts/world31.nut");
dofile("scripts/hammer_bros.nut");
dofile("scripts/world32.nut");
dofile("scripts/world33.nut");
dofile("scripts/world34.nut");
dofile("scripts/lakitu.nut");
dofile("scripts/cannons.nut");
dofile("scripts/world41.nut");
dofile("scripts/world42.nut");
dofile("scripts/world42_transition.nut");
dofile("scripts/world43.nut");
dofile("scripts/world44.nut");
dofile("scripts/world54.nut");
dofile("scripts/world64.nut");
dofile("scripts/world74.nut");
dofile("scripts/world84.nut");
dofile("scripts/world44_entry51.nut");
dofile("scripts/warp_entries.nut");
dofile("scripts/world52.nut");
dofile("scripts/world62.nut");
dofile("scripts/title.nut");
dofile("scripts/world53.nut");
dofile("scripts/world61.nut");
dofile("scripts/world63.nut");
dofile("scripts/world71.nut");
dofile("scripts/world72.nut");
dofile("scripts/world73.nut");
dofile("scripts/world81.nut");
dofile("scripts/world82.nut");
dofile("scripts/world83.nut");
dofile("scripts/world84_enemies.nut");
dofile("scripts/world84_water.nut");
dofile("scripts/level_data.nut");
dofile("scripts/levels.nut");
dofile("scripts/render.nut");
dofile("scripts/parity.nut");
dofile("scripts/generated/koopa_bounce_trace.nut");
dofile("scripts/bounce_regression.nut");
dofile("scripts/powerup_regression.nut");
dofile("scripts/shell_regression.nut");

eve_init = function() {
    // Ground-area backdrop is palette index $22.  Match the Mesen 2C02
    // reference palette exactly so frame comparisons measure scene output.
    gfx.setBackgroundColor(146.0 / 255.0, 144.0 / 255.0, 1.0, 1.0);
    loadAssets();
    loadWorld13Assets();
    loadWorld14Assets();
    loadWorld21Assets();
    loadWorld23Assets();
    loadWorld24Assets();
    loadTitleAssets();
    loadAudio();
    if (parityIsEnabled()) lockParityDisplayViewport();
    else syncDisplayViewport();
    if (!("startupSelfTests" in config) || config.startupSelfTests || parityIsEnabled()) {
        runAreaStateSelfTest();
        runSimulationSelfTest();
        runWorld12SelfTest();
        runWorld13SelfTest();
        runWorld14SelfTest();
        runWorld1StageFlowSelfTest();
        runWorld21SelfTest();
        runKoopaBounceSelfTest();
        runPowerUpGapSelfTest();
        runShellDefeatSelfTest();
    }
    game = createGame();
    if ("startLevel" in config && config.startLevel == 2)
        startWorld12(game, ("startArea" in config) ? config.startArea : "intro");
    if ("startLevel" in config && config.startLevel == 3) startWorld1Stage(game,3);
    if ("startLevel" in config && config.startLevel == 4) startWorld1Stage(game,4);
    if("startWorld" in config && config.startWorld>=2) startLevel(game,config.startWorld,config.startLevel);
    if (parityIsEnabled() && (!("PARITY_START_WORLD" in getroottable()) || PARITY_START_WORLD==1) && "PARITY_START_LEVEL" in getroottable() && PARITY_START_LEVEL == 2) {
        if ("PARITY_NORMAL_ENTRANCE" in getroottable() && PARITY_NORMAL_ENTRANCE)
            initializeWorld12StrictParity(game);
        else
            initializeWorld12Parity(game);
    }
    if (parityIsEnabled() && (!("PARITY_START_WORLD" in getroottable()) || PARITY_START_WORLD==1) && "PARITY_START_LEVEL" in getroottable() && PARITY_START_LEVEL == 3) {
        startWorld1Stage(game,3);
        initializeWorld13Parity(game);
    }
    if (parityIsEnabled() && (!("PARITY_START_WORLD" in getroottable()) || PARITY_START_WORLD==1) && "PARITY_START_LEVEL" in getroottable() && PARITY_START_LEVEL == 4)
        startWorld1Stage(game,4);
    if(parityIsEnabled() && "PARITY_START_WORLD" in getroottable() && PARITY_START_WORLD==2) {
        local stage="PARITY_START_LEVEL" in getroottable()?PARITY_START_LEVEL:1;
        startLevel(game,2,stage);
        if(stage==1) {
            initializeWorld21Parity(game);
            if("PARITY_CHECKPOINT_PAGE" in getroottable() && PARITY_CHECKPOINT_PAGE>0)
                initializeWorld21Checkpoint(game,PARITY_CHECKPOINT_PAGE,(game.nesFrameCounter+255)&255);
        }
        if(stage==2 && "PARITY_NORMAL_ENTRANCE" in getroottable() && PARITY_NORMAL_ENTRANCE &&
            !("PARITY_NORMAL_ENTRY" in getroottable() && PARITY_NORMAL_ENTRY)) initializeWorld22Parity(game);
        if(stage==3 && !("PARITY_NORMAL_ENTRY" in getroottable() && PARITY_NORMAL_ENTRY))
            initializeWorld23Parity(game);
    }
    if(parityIsEnabled() && "PARITY_START_WORLD" in getroottable() && PARITY_START_WORLD==3) {
        startLevel(game,3,PARITY_START_LEVEL);
        if(PARITY_START_LEVEL==2) initializeWorld32Parity(game);
        if(PARITY_START_LEVEL==1) {
            initializeWorld31Parity(game);
            if("PARITY_CHECKPOINT_PAGE" in getroottable() && PARITY_CHECKPOINT_PAGE>0)
                initializeWorld21Checkpoint(game,PARITY_CHECKPOINT_PAGE,(game.nesFrameCounter+255)&255);
        }
    }
    if(parityIsEnabled() && "PARITY_START_WORLD" in getroottable() && PARITY_START_WORLD==5) startLevel(game,5,PARITY_START_LEVEL);
    if(parityIsEnabled() && "PARITY_START_WORLD" in getroottable() && PARITY_START_WORLD==4) {
        startLevel(game,4,PARITY_START_LEVEL);
        if(PARITY_START_LEVEL==2) initializeWorld42Parity(game);
        if(PARITY_START_LEVEL==1) {
            initializeWorld41Parity(game);
            if("PARITY_CHECKPOINT_PAGE" in getroottable() && PARITY_CHECKPOINT_PAGE>0)
                initializeWorld21Checkpoint(game,PARITY_CHECKPOINT_PAGE,(game.nesFrameCounter+255)&255);
        }
    }
    if(parityIsEnabled() && "PARITY_START_WORLD" in getroottable() && PARITY_START_WORLD==5 && PARITY_START_LEVEL==1) {
        startLevel(game,5,1);initializeWorld51Parity(game);
    }
    if(parityIsEnabled() && "PARITY_START_WORLD" in getroottable() && PARITY_START_WORLD==5 && PARITY_START_LEVEL==2) {
        startLevel(game,5,2);initializeWorld52Parity(game);
    }
    if(parityIsEnabled() && "PARITY_START_WORLD" in getroottable() && PARITY_START_WORLD==5 && PARITY_START_LEVEL==4)
        startLevel(game,5,4);
    if(parityIsEnabled() && "PARITY_START_WORLD" in getroottable() && PARITY_START_WORLD==6) {
        startLevel(game,6,PARITY_START_LEVEL);
        if(PARITY_START_LEVEL==1) initializeWorld61Parity(game);
        if(PARITY_START_LEVEL==2) initializeWorld62Parity(game);
    }
    if(parityIsEnabled() && "PARITY_START_WORLD" in getroottable() && PARITY_START_WORLD==7 && PARITY_START_LEVEL==1) {
        startLevel(game,7,1);initializeWorld71Parity(game);
    }
    if(parityIsEnabled() && "PARITY_START_WORLD" in getroottable() && PARITY_START_WORLD==7 && PARITY_START_LEVEL==2) {
        startLevel(game,7,2);
        if("PARITY_NORMAL_ENTRANCE" in getroottable() && PARITY_NORMAL_ENTRANCE &&
            !("PARITY_NORMAL_ENTRY" in getroottable() && PARITY_NORMAL_ENTRY)) initializeWorld72Parity(game);
    }
    if(parityIsEnabled() && "PARITY_START_WORLD" in getroottable() && PARITY_START_WORLD==7 && PARITY_START_LEVEL==3) {
        startLevel(game,7,3);
        if(!("PARITY_NORMAL_ENTRY" in getroottable() && PARITY_NORMAL_ENTRY))
            initializeWorld73Parity(game);
    }
    if(parityIsEnabled() && "PARITY_START_WORLD" in getroottable() && PARITY_START_WORLD==7 && PARITY_START_LEVEL==4)
        startLevel(game,7,4);
    if(parityIsEnabled() && "PARITY_START_WORLD" in getroottable() && PARITY_START_WORLD==8 && PARITY_START_LEVEL==1) {
        startLevel(game,8,1);initializeWorld81Parity(game);
    }
    if(parityIsEnabled() && "PARITY_START_WORLD" in getroottable() && PARITY_START_WORLD==8 && PARITY_START_LEVEL==2) {
        startLevel(game,8,2);initializeWorld82Parity(game);
    }
    if(parityIsEnabled() && "PARITY_START_WORLD" in getroottable() && PARITY_START_WORLD==8 && PARITY_START_LEVEL==3) {
        startLevel(game,8,3);initializeWorld83Parity(game);
    }
    if(parityIsEnabled() && "PARITY_START_WORLD" in getroottable() && PARITY_START_WORLD==8 && PARITY_START_LEVEL==4)
        startLevel(game,8,4);
    if(config.previewScenario=="world23-route") startLevel(game,2,3);
    if(config.previewScenario=="world24-route") startLevel(game,2,4);
    if(config.previewScenario=="world22-route") startLevel(game,2,2);
    if(config.previewScenario=="world22-water") {loadWorld22Assets();startWorld22Water(game);}
    parityInitialize(game);
    if(config.previewScenario=="world21-underground") {
        startLevel(game,2,1);loadWorld21Underground(game);
        resetPlayerForArea(game,24,32);game.state="preview";
    }
    if (config.previewScenario == "world12-pipes" || config.previewScenario == "world12-lifts") {
        setupWorld12ActorPreview(game,config.previewScenario);
    } else if (config.previewScenario == "underground") {
        buildUndergroundBonus(game);
        game.player.x = 40.0;
        game.player.y = 192.0;
        game.player.grounded = true;
    } else if (config.previewScenario == "flag") {
        game.cameraX = game.flagX - 112.0;
        game.player.x = game.flagX - game.player.width + 3.0;
        game.player.y = 192.0;
        game.flagY = 170.0;
        game.state = "preview";
    } else if (config.previewScenario == "castle") {
        game.cameraX = game.castleX - 120.0;
        game.castleFlagVisible = true;
        game.castleFlagY = 113.0;
        game.state = "preview";
        game.fireworks.append({ x = game.castleX + 16.0, y = 48.0, frames = 999 });
    } else if (config.previewScenario == "star") {
        game.player.x = 112.0;
        game.player.y = 176.0;
        game.player.big = true;
        game.player.height = 32.0;
        game.player.grounded = true;
        game.player.starTimer = STAR_INVINCIBLE_TIME;
        game.state = "preview";
    } else if (config.previewScenario == "flower") {
        game.player.x = 112.0;
        game.player.y = 176.0;
        game.player.big = true;
        game.player.fire = true;
        game.player.height = 32.0;
        game.player.grounded = true;
        game.player.transformFrames = 63;
        game.player.transformKind = "fire";
        game.state = "preview";
    } else if (config.previewScenario == "items") {
        foreach (enemy in game.goombas) enemy.alive = false;
        game.cameraX = 20.0 * TILE_SIZE - 112.0;
        game.player.big = true;
        game.player.height = 32.0;
        setTile(game, 20, 9, TILE_POWERUP_BLOCK);
        hitBlock(game, 20, 9);
        for (local i = 0; i < 68; i += 1)
            movePowerUp(game, game.powerups[0], FIXED_DT);
        game.state = "preview";
    } else if (config.previewScenario == "shell") {
        local previewKoopa = null;
        foreach (enemy in game.goombas) {
            if (enemy.kind == "koopa" && previewKoopa == null) {
                previewKoopa = enemy;
            } else {
                enemy.alive = false;
            }
        }
        enterKoopaShell(previewKoopa);
        previewKoopa.awake = true;
        previewKoopa.slot = 0;
        previewKoopa.queuedState = "shell";
        previewKoopa.preparedState = "shell";
        previewKoopa.displayState = "shell";
        game.cameraX = previewKoopa.x - 112.0;
        game.player.x = previewKoopa.x - 32.0;
        game.player.y = 192.0;
        game.state = "preview";
    }
    if (config.capturePreview && config.previewCameraX > 0.0) {
        game.cameraX = config.previewCameraX;
        game.displayCameraX = game.cameraX;
        game.player.x = config.previewCameraX + 32.0;
    }
    if (game.world==1 && game.level == 1 && game.area == "main") validateLevel(game);
    local bypassTitle = parityIsEnabled()
        || ("audioCaptureSeconds" in config && config.audioCaptureSeconds > 0)
        || (("previewScenario" in config) && config.previewScenario != "main")
        || ("startWorld" in config)
        || (("startLevel" in config) && config.startLevel != 1)
        || ("bootToTitle" in config && !config.bootToTitle);
    if (!bypassTitle && ("bootToTitle" in config && config.bootToTitle)) {
        beginTitleBoot(game);
    }
    print("World 1-1 remake ready: arrows/A-D move, X/Shift run or throw, Z/Space jump, Enter start/pause, R reset.\n");
};

eve_update = function(dt) {
    if (parityIsEnabled()) {
        parityAdvanceOneFrame(game);
        flushSoundEvents(game);
        updateMusic(dt);
        return;
    }

    local frameDt = dt;
    if (frameDt < 0.0) frameDt = 0.0;
    if (frameDt > 0.25) frameDt = 0.25;

    updateDisplayHotkeys();
    syncDisplayViewport();
    sampleInput(game);
    local levelTwoKey=keyboard.isDown("F2");
    if(levelTwoKey && !levelTwoKeyDown) startWorld12Strict(game);
    levelTwoKeyDown=levelTwoKey;
    local levelThreeKey=keyboard.isDown("F3");
    if(levelThreeKey && !levelThreeKeyDown) startWorld1Stage(game,3);
    levelThreeKeyDown=levelThreeKey;
    local levelFourKey=keyboard.isDown("F4");
    if(levelFourKey && !levelFourKeyDown) startWorld1Stage(game,4);
    levelFourKeyDown=levelFourKey;
    local levelFiveKey=keyboard.isDown("F5");
    if(levelFiveKey && !levelFiveKeyDown) startLevel(game,2,1);
    levelFiveKeyDown=levelFiveKey;
    game.accumulator += frameDt;

    local steps = 0;
    while (game.accumulator >= FIXED_DT && steps < MAX_STEPS_PER_FRAME) {
        simulateFixed(game, FIXED_DT);
        game.accumulator -= FIXED_DT;
        game.input.jumpQueued = false;
        game.input.fireQueued = false;
        game.input.resetQueued = false;
        game.input.startQueued = false;
        game.input.selectQueued = false;
        steps += 1;
    }

    flushSoundEvents(game);
    updateMusic(frameDt);

    if (steps == MAX_STEPS_PER_FRAME && game.accumulator >= FIXED_DT)
        game.accumulator = 0.0;
};

eve_render = function() {
    // saveFramePng reads the last presented buffer. Consume that buffer
    // before preparing the next one, including the initial OAM/VRAM page.
    if (parityIsEnabled()) parityCaptureRenderedFrame(game);
    renderGame(game);
    if (config.capturePreview && !game.previewCaptured && game.simTime > 0.5) {
        local previewName = "world-" + game.world + "-" + game.level + "-" + config.previewScenario + "-preview.png";
        if (gfx.saveFramePng(previewName)) game.previewCaptured = true;
    }
};

eve_reload <- function() { eve_init(); };

eve_quit = function() {
    if (nativeAudio != null) nativeAudio.close();
};
