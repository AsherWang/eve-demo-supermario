// Headless regression for authentic NES 2 PLAYER GAME (Mario & Luigi Alternating Mode):
// 1. Title Select toggling 1P <-> 2P cursor & starting 2P game
// 2. Mario clearing 1-1 -> 1-2 keeps Mario active without switching
// 3. Mario death past halfway checkpoint -> Luigi 1-1 (sprites/HUD/Fire/Star) -> Luigi death -> Mario 1-2 checkpoint
// 4. Multi-stage runtime coverage: ground (1-1, 2-1), underground (1-2), water (2-2), treetop/bridge (1-3, 2-3), castle (1-4, 8-4)
// 5. Single-player GAME OVER handoff -> surviving twin solo death -> both GAME OVER -> Title return with highScore
// 6. Luigi 1-4 & 8-4 rescue text ("THANK YOU LUIGI!") and 2P Second Quest compatibility
// 7. Luigi sprite & OAM cell asset completeness check
eve_init <- function() {};eve_update <- function(dt) {};eve_render <- function() {};eve_quit <- function() {};
dofile("main.nut");

loadTexture = function(path) {
    oamTexturePaths[path] <- path;
    foreach(entry in OAM_TEXTURE_CELLS) if(entry[0] == path) {
        local cells = [];
        foreach(cellPath in entry[3]) cells.append(cellPath);
        oamTextureCells[path] <- {columns=entry[1], rows=entry[2], cells=cells};
        break;
    }
    return path;
};

// Spy capture for draw verification without requiring a GPU window.
if (!("gfx" in getroottable())) gfx <- { clear = function() {} };
local drawnTextures = [];
local drawnGlyphCalls = [];
screenRect = function(x, y, width, height, r, g, b, a = 1.0) {};
screenTexture = function(texture, x, y, width, height) {
    drawnTextures.append({tex=texture, x=x, y=y, w=width, h=height});
};
screenTextureTint = function(texture, x, y, width, height, r, g, b, a = 1.0) {
    drawnTextures.append({tex=texture, x=x, y=y, w=width, h=height});
};
local origDrawHudGlyphs = drawHudGlyphs;
drawHudGlyphs = function(glyphs, x, y) {
    drawnGlyphCalls.append({glyphs=glyphs, x=x, y=y});
    origDrawHudGlyphs(glyphs, x, y);
};

loadAssets();
loadWorld13Assets();
loadWorld14Assets();
loadWorld21Assets();
loadWorld22Assets();
loadWorld23Assets();
loadWorld24Assets();
loadWorld42Assets();
loadWorld43Assets();
loadWorld84Assets();
loadTitleAssets();
PARITY_MOVIE_ENABLED = false;

function resetDrawSpies() {
    drawnTextures.clear();
    drawnGlyphCalls.clear();
}

function stepUntil(g, maxFrames, predicate) {
    for(local i=0; i<maxFrames; i+=1) {
        if(predicate(g)) return i;
        simulateFixed(g, FIXED_DT);
        g.input.jumpQueued = false;
        g.input.fireQueued = false;
        g.input.resetQueued = false;
        g.input.startQueued = false;
        g.input.selectQueued = false;
    }
    return predicate(g) ? maxFrames : -1;
}

function hasGlyphCall(expected, x, y) {
    foreach(call in drawnGlyphCalls) {
        if(call.x != x || call.y != y || call.glyphs.len() != expected.len()) continue;
        local matched = true;
        for(local i=0; i<expected.len(); i+=1) {
            if(call.glyphs[i] != expected[i]) { matched = false; break; }
        }
        if(matched) return true;
    }
    return false;
}

function hasTextureCall(expectedTex, x, y) {
    foreach(call in drawnTextures) {
        if(call.tex == expectedTex && call.x == x && call.y == y) return true;
    }
    return false;
}

local MARIO_GLYPHS = [0x16, 0x0A, 0x1B, 0x12, 0x18];
local LUIGI_GLYPHS = [0x15, 0x1E, 0x12, 0x10, 0x12];

// 1. Title Select toggling 1P <-> 2P cursor & starting 2P game
{
    local g = createGame();
    beginTitleBoot(g);
    requireSelfTest(g.playerCount == 1 && g.currentPlayer == 0 && g.twoPlayerSlots == null && !isTwoPlayerGame(g),
        "title boot must default to 1-player mode");

    // 1P title render draws baked assets.titleOverlay
    resetDrawSpies();
    drawTitleFlow(g);
    requireSelfTest(hasTextureCall(assets.titleOverlay, 0, 0),
        "1P title screen must draw assets.titleOverlay");
    requireSelfTest(!hasTextureCall(assets.titleCursor, 72, 160),
        "1P title screen must not draw 2P cursor");

    // Press Select -> switches to 2P, sets 16-frame debounce, resets demoTimer = 24
    g.title.demoTimer = 5;
    g.input.selectQueued = true;
    simulateFixed(g, FIXED_DT);
    g.input.selectQueued = false;
    requireSelfTest(g.playerCount == 2 && isTwoPlayerGame(g) && !isLuigiActive(g) &&
        g.title.selectDebounce == 16 && g.title.demoTimer == 24,
        "Select on titleScreen must switch to 2P, set 16-frame debounce, and reset demoTimer");

    // 2P title render draws titleOverlayBase + cursor at (72, 160)
    resetDrawSpies();
    drawTitleFlow(g);
    requireSelfTest(hasTextureCall(assets.titleOverlayBase, 0, 0) &&
        hasTextureCall(assets.titleCursor, 72, 160),
        "2P title screen must draw titleOverlayBase and cursor at (72, 160)");

    // Select during 15 debounce frames must be ignored
    for(local i=0; i<15; i+=1) {
        g.input.selectQueued = true;
        simulateFixed(g, FIXED_DT);
        g.input.selectQueued = false;
        requireSelfTest(g.playerCount == 2, "Select debounce must ignore presses for 15 frames");
    }

    // 16th frame clears debounce and allows toggling back to 1P, then back to 2P
    g.input.selectQueued = true;
    simulateFixed(g, FIXED_DT);
    g.input.selectQueued = false;
    requireSelfTest(g.playerCount == 1, "Select after 16 frames must toggle back to 1P");
    for(local i=0; i<16; i+=1) simulateFixed(g, FIXED_DT);
    g.input.selectQueued = true;
    simulateFixed(g, FIXED_DT);
    g.input.selectQueued = false;
    requireSelfTest(g.playerCount == 2, "Select must toggle back to 2P");

    // Start 2P game -> initializes both slots cleanly and launches Mario at 1-1
    g.input.startQueued = true;
    simulateFixed(g, FIXED_DT);
    g.input.startQueued = false;
    requireSelfTest(g.state == "newGameLoad" && g.playerCount == 2 && g.currentPlayer == 0 &&
        g.twoPlayerSlots != null && g.twoPlayerSlots.len() == 2 &&
        g.twoPlayerSlots[0].world == 1 && g.twoPlayerSlots[0].level == 1 && g.twoPlayerSlots[0].lives == 3 &&
        g.twoPlayerSlots[1].world == 1 && g.twoPlayerSlots[1].level == 1 && g.twoPlayerSlots[1].lives == 3,
        "Start on 2P titleScreen must initialize independent Mario and Luigi slots");

    local started = stepUntil(g, 220, function(s) { return s.state == "playing"; });
    requireSelfTest(started >= 0 && g.world == 1 && g.level == 1 && g.playerCount == 2 &&
        g.currentPlayer == 0 && !isLuigiActive(g) && g.lives == 3,
        "2P new game must launch playable 1-1 with Mario active");

    // Verify 1P parity gate: when parity is enabled, isTwoPlayerGame must be false even if playerCount == 2
    local savedMasks = PARITY_FRAME_MASKS;
    PARITY_MOVIE_ENABLED = true;
    PARITY_FRAME_MASKS = [0];
    requireSelfTest(parityIsEnabled() && !isTwoPlayerGame(g) && !isLuigiActive(g),
        "isTwoPlayerGame must be false whenever parityIsEnabled() is true");
    PARITY_MOVIE_ENABLED = false;
    PARITY_FRAME_MASKS = savedMasks;

    print("TWO_PLAYER_PASS title-select-and-start\n");
}

// 2. Mario clearing 1-1 -> 1-2 keeps Mario active without switching
{
    local g = createGame();
    beginTitleBoot(g);
    g.playerCount = 2;
    startTitleNewGame(g, 1);
    local started = stepUntil(g, 220, function(s) { return s.state == "playing"; });
    requireSelfTest(started >= 0, "1-1 must start");

    g.score = 3400;
    g.coins = 7;
    g.player.big = true;
    g.player.height = 32.0;
    g.state = "levelComplete";
    local loaded12 = stepUntil(g, 220, function(s) {
        return s.world == 1 && s.level == 2 && (s.state == "world12Intro" || s.state == "playing");
    });
    requireSelfTest(loaded12 >= 0 && g.currentPlayer == 0 && !isLuigiActive(g) &&
        g.playerCount == 2 && g.twoPlayerSlots[0].world == 1 && g.twoPlayerSlots[0].level == 2 &&
        g.twoPlayerSlots[0].checkpointPage == 0 && g.twoPlayerSlots[1].world == 1 &&
        g.twoPlayerSlots[1].level == 1 && g.score == 3400 && g.coins == 7 && g.player.big,
        "Mario clearing 1-1 -> 1-2 must keep Mario active and update only slot 0");
    print("TWO_PLAYER_PASS course-clear-keeps-player\n");
}

// 3. Mario death past halfway checkpoint -> Luigi 1-1 (HUD/sprites/Fire/Star) -> Luigi death -> Mario 1-2 checkpoint
{
    local g = createGame();
    beginTitleBoot(g);
    g.playerCount = 2;
    startTitleNewGame(g, 1);
    stepUntil(g, 220, function(s) { return s.state == "playing"; });

    // Advance Mario into 1-2 underground past halfway page 6 (cameraX >= 1536)
    startLevel(g, 1, 2);
    buildWorld42Area(g, "underground");
    g.world42.descriptor.time <- 400;
    initializeWorld42Transition(g, "underground", "done");
    g.world42Transition.engineTask = 8;
    g.state = "playing";
    g.cameraX = 1600.0;
    g.displayCameraX = 1600.0;
    g.score = 5600;
    g.coins = 14;
    g.lives = 3;

    // Mario dies -> saves Mario (1-2, page 6, lives=2, score=5600, coins=14) and switches to Luigi
    finishPlayerDeath(g);
    simulateFixed(g, FIXED_DT);
    requireSelfTest(g.state == "twoPlayerSwitchLoad" && g.currentPlayer == 1 && isLuigiActive(g) &&
        g.world == 1 && g.level == 1 && g.lives == 3 && g.score == 0 && g.coins == 0 &&
        g.twoPlayerSlots[0].world == 1 && g.twoPlayerSlots[0].level == 2 &&
        g.twoPlayerSlots[0].checkpointPage == 6 && g.twoPlayerSlots[0].lives == 2 &&
        g.twoPlayerSlots[0].score == 5600 && g.twoPlayerSlots[0].coins == 14,
        "Mario death past halfway in 1-2 must save slot 0 checkpoint/progress and start Luigi switch load");

    // Verify intermediate lives screen renders LUIGI HUD and assets.luigi.standRight
    for(local i=0; i<20; i+=1) simulateFixed(g, FIXED_DT);
    resetDrawSpies();
    renderGameScene(g);
    requireSelfTest(hasGlyphCall(LUIGI_GLYPHS, 24.0, 16.0) &&
        hasTextureCall(assets.luigi.standRight, 96.0, 89.0),
        "twoPlayerSwitchLoad intermediate screen must draw LUIGI HUD and Luigi standRight sprite");

    // Finish switch load -> Luigi playing 1-1 page 0
    local luigiReady = stepUntil(g, 200, function(s) { return s.state == "playing"; });
    requireSelfTest(luigiReady >= 0 && g.currentPlayer == 1 && isLuigiActive(g) &&
        g.world == 1 && g.level == 1 && g.checkpointPage == 0 && g.cameraX == 0.0 &&
        g.lives == 3 && g.score == 0 && g.coins == 0 && !g.player.big && !g.player.fire,
        "Luigi must spawn small at 1-1 page 0 with 3 lives and 0 score");

    // Verify Luigi HUD and Luigi sprites (small, big, fire, star)
    resetDrawSpies();
    drawHud(g);
    requireSelfTest(hasGlyphCall(LUIGI_GLYPHS, 24.0, 16.0), "in-game HUD must show LUIGI");
    g.player.displayAnimationFrame = -1;
    g.player.displayFacing = 1;
    requireSelfTest(marioTexture(g) == assets.luigi.standRight, "small Luigi must use assets.luigi");
    g.player.big = true; g.player.height = 32.0;
    requireSelfTest(marioTexture(g) == assets.luigiBig.standRight, "big Luigi must use assets.luigiBig");
    g.player.fire = true;
    requireSelfTest(marioTexture(g) == assets.marioFire.standRight, "Fire Luigi must use assets.marioFire");
    g.player.fire = false; g.player.starTimer = STAR_INVINCIBLE_TIME;
    g.simTime = 2.0 * FIXED_DT; // palettePhase == 1
    requireSelfTest(marioTexture(g) == assets.marioPalettes[1].big.standRight,
        "Star Luigi must use assets.marioPalettes[1..3]");
    g.player.starTimer = 0.0;

    // Luigi earns score/coins and dies before halfway -> switches back to Mario at 1-2 page 6
    g.score = 1200;
    g.coins = 5;
    g.cameraX = 100.0;
    finishPlayerDeath(g);
    simulateFixed(g, FIXED_DT);
    requireSelfTest(g.state == "twoPlayerSwitchLoad" && g.currentPlayer == 0 && !isLuigiActive(g) &&
        g.twoPlayerSlots[1].lives == 2 && g.twoPlayerSlots[1].score == 1200 &&
        g.twoPlayerSlots[1].coins == 5 && g.twoPlayerSlots[1].checkpointPage == 0,
        "Luigi death must save Luigi slot and switch back to Mario");

    local marioBack = stepUntil(g, 200, function(s) { return s.state == "playing"; });
    requireSelfTest(marioBack >= 0 && g.currentPlayer == 0 && !isLuigiActive(g) &&
        g.world == 1 && g.level == 2 && g.area == "underground" && g.checkpointPage == 6 &&
        g.cameraX == 1536.0 && g.player.x == 1576.0 &&
        g.score == 5600 && g.coins == 14 && g.lives == 2 && !g.player.big &&
        marioTexture(g) == assets.mario.standRight,
        "Mario must resume at 1-2 page 6 with saved score/coins/lives and Mario sprites");
    print("TWO_PLAYER_PASS checkpoint-alternation-and-sprites\n");
}

// 4. Multi-stage runtime coverage: ground (1-1, 2-1), underground (1-2), water (2-2), treetop/bridge (1-3, 2-3), castle (1-4, 8-4)
{
    local cases = [
        {world=1, level=1, camX=1400.0, expectedCp=5, name="1-1-ground"},
        {world=2, level=1, camX=1600.0, expectedCp=6, name="2-1-ground-object"},
        {world=1, level=2, camX=1600.0, expectedCp=6, name="1-2-underground", enterUnderground=true},
        {world=2, level=2, camX=1400.0, expectedCp=5, name="2-2-water", enterWater=true},
        {world=1, level=3, camX=1100.0, expectedCp=4, name="1-3-treetop"},
        {world=2, level=3, camX=1900.0, expectedCp=7, name="2-3-bridge"},
        {world=1, level=4, camX=800.0,  expectedCp=0, name="1-4-castle"},
        {world=8, level=4, camX=800.0,  expectedCp=0, name="8-4-castle"}
    ];
    foreach(c in cases) {
        local g = createGame();
        g.playerCount = 2;
        initTwoPlayerSlots(g, 1);
        startLevel(g, c.world, c.level);
        if("enterUnderground" in c && c.enterUnderground) {
            buildWorld42Area(g, "underground");
            g.world42.descriptor.time <- 400;
            initializeWorld42Transition(g, "underground", "done");
            g.world42Transition.engineTask = 8;
            g.state = "playing";
        }
        if("enterWater" in c && c.enterWater) {
            startWorld22Water(g, 0);
        }
        g.cameraX = c.camX;
        g.displayCameraX = c.camX;
        g.score = 2000 + c.world * 100 + c.level * 10;
        g.lives = 3;

        // Mario dies in stage c -> switches to Luigi in 1-1
        finishPlayerDeath(g);
        simulateFixed(g, FIXED_DT);
        requireSelfTest(g.state == "twoPlayerSwitchLoad" && g.currentPlayer == 1 &&
            g.twoPlayerSlots[0].world == c.world && g.twoPlayerSlots[0].level == c.level &&
            g.twoPlayerSlots[0].checkpointPage == c.expectedCp && g.twoPlayerSlots[0].lives == 2,
            c.name + ": Mario death must save checkpoint " + c.expectedCp + " and switch to Luigi");

        local luigiPlay = stepUntil(g, 200, function(s) { return s.state == "playing"; });
        requireSelfTest(luigiPlay >= 0 && g.currentPlayer == 1, c.name + ": Luigi must enter playing");

        // Luigi dies -> switches back to Mario in stage c at expectedCp
        finishPlayerDeath(g);
        simulateFixed(g, FIXED_DT);
        local marioPlay = stepUntil(g, 200, function(s) { return s.state == "playing"; });
        requireSelfTest(marioPlay >= 0 && g.currentPlayer == 0 &&
            g.world == c.world && g.level == c.level && g.checkpointPage == c.expectedCp &&
            g.cameraX == c.expectedCp * 256.0 && g.lives == 2 &&
            g.score == 2000 + c.world * 100 + c.level * 10,
            c.name + ": Mario must respawn at page " + c.expectedCp + " (got world=" +
            g.world + "-" + g.level + " cp=" + g.checkpointPage + " cam=" + g.cameraX + ")");
    }

    // Verify Luigi water swim & growth textures directly
    local gw = createGame();
    gw.playerCount = 2;
    initTwoPlayerSlots(gw, 1);
    gw.currentPlayer = 1;
    startLevel(gw, 2, 2);
    startWorld22Water(gw, 0);
    gw.player.displayAnimationFrame = -10;
    gw.player.displayFacing = 1;
    local wTex = marioTexture(gw);
    requireSelfTest(wTex == assets.luigiWater.swim.small[0][0] ||
        wTex == assets.luigiWater.swimKick.small[0][0],
        "Luigi in water area must use assets.luigiWater textures");

    local gg = createGame();
    gg.playerCount = 2;
    initTwoPlayerSlots(gg, 1);
    gg.currentPlayer = 1;
    startLevel(gg, 4, 3);
    gg.player.displayAnimationFrame = -31;
    gg.player.displayFacing = 1;
    requireSelfTest(marioTexture(gg) == assets.luigiGrowth[1][0],
        "Luigi growth animation must use assets.luigiGrowth textures");

    print("TWO_PLAYER_PASS multi-stage-runtimes\n");
}

// 5. Single-player GAME OVER handoff -> surviving twin solo death -> both GAME OVER -> Title return with highScore
{
    // Part A: Mario Game Over in world21 (ground-object runtime) -> auto-timer handoff to Luigi -> Luigi solo respawn -> Luigi Game Over in 1-1 (non-world21) via Enter -> Title return
    local g = createGame();
    beginTitleBoot(g);
    g.playerCount = 2;
    startTitleNewGame(g, 1);
    stepUntil(g, 220, function(s) { return s.state == "playing"; });

    // Put Mario in 2-1 with 1 life and score 18500
    startLevel(g, 2, 1);
    g.score = 18500;
    g.lives = 1;
    g.twoPlayerSlots[1].lives = 2;
    g.twoPlayerSlots[1].score = 24700;

    finishPlayerDeath(g);
    simulateFixed(g, FIXED_DT);
    requireSelfTest(g.state == "gameOver" && g.currentPlayer == 0 && !isLuigiActive(g) &&
        g.lives == 0 && g.twoPlayerSlots[0].gameOver &&
        g.soundEvents.find("game_over") != null,
        "Mario losing last life in 2-1 must enter Mario GAME OVER state with game_over music");

    // Render Mario GAME OVER screen and verify MARIO HUD is drawn
    resetDrawSpies();
    renderGameScene(g);
    requireSelfTest(hasGlyphCall(MARIO_GLYPHS, 24.0, 16.0),
        "Mario GAME OVER screen must display MARIO HUD");

    // Wait out automatic GAME OVER timer (384 frames) -> must switch to surviving Luigi!
    local switchedToLuigi = stepUntil(g, 400, function(s) {
        return s.state == "twoPlayerSwitchLoad" && s.currentPlayer == 1;
    });
    requireSelfTest(switchedToLuigi >= 380 && g.currentPlayer == 1 && isLuigiActive(g) &&
        g.lives == 2 && g.score == 24700,
        "After Mario GAME OVER timer expires, control must switch to surviving Luigi");

    local luigiPlaying = stepUntil(g, 200, function(s) { return s.state == "playing"; });
    requireSelfTest(luigiPlaying >= 0 && g.currentPlayer == 1 && g.lives == 2,
        "Luigi must resume playing after Mario GAME OVER");

    // Luigi loses 1st remaining life (2 -> 1) while Mario is already gameOver -> Luigi stays active!
    g.score = 26300;
    finishPlayerDeath(g);
    simulateFixed(g, FIXED_DT);
    requireSelfTest(g.state == "twoPlayerSwitchLoad" && g.currentPlayer == 1 && isLuigiActive(g) &&
        g.lives == 1 && g.twoPlayerSlots[0].gameOver,
        "When Mario is already Game Over, Luigi losing a life must keep Luigi active");
    local luigiAgain = stepUntil(g, 200, function(s) { return s.state == "playing"; });
    requireSelfTest(luigiAgain >= 0 && g.currentPlayer == 1 && g.lives == 1,
        "Luigi must respawn solo with 1 life remaining");

    // Luigi loses final life in 1-1 (non-world21 stage) -> Luigi GAME OVER
    g.score = 29100;
    finishPlayerDeath(g);
    simulateFixed(g, FIXED_DT);
    requireSelfTest(g.state == "gameOver" && g.currentPlayer == 1 && isLuigiActive(g) &&
        g.lives == 0 && g.twoPlayerSlots[1].gameOver,
        "Luigi losing last life must enter Luigi GAME OVER");

    resetDrawSpies();
    renderGameScene(g);
    requireSelfTest(hasGlyphCall(LUIGI_GLYPHS, 24.0, 16.0),
        "Luigi GAME OVER screen must display LUIGI HUD");

    // Press Enter on Luigi GAME OVER -> both players Game Over -> Title return with highScore = max(18500, 29100) = 29100
    g.input.startQueued = true;
    simulateFixed(g, FIXED_DT);
    g.input.startQueued = false;
    requireSelfTest(g.state == "titleLoad" && g.highScore == 29100,
        "Both players Game Over must return to titleLoad with highScore = max(Mario, Luigi)");
    local backAtTitle = stepUntil(g, 50, function(s) { return s.state == "titleScreen"; });
    requireSelfTest(backAtTitle >= 0 && g.highScore == 29100 && g.currentPlayer == 0,
        "Title screen after 2P Game Over must preserve highScore and reset active player to Mario");

    print("TWO_PLAYER_PASS game-over-handoff-and-title-return\n");
}

// 6. Luigi 1-4 & 8-4 rescue text ("THANK YOU LUIGI!") and 2P Second Quest compatibility
{
    local captured14 = [];
    local origW14Draw = world14DrawText;
    world14DrawText = function(g, text, x, y) {
        captured14.append(text);
        origW14Draw(g, text, x, y);
    };
    local g14 = createGame();
    g14.playerCount = 2;
    initTwoPlayerSlots(g14, 1);
    g14.currentPlayer = 1;
    startLevel(g14, 1, 4);
    g14.state = "world14Rescue";
    g14.world14.rescued = true;
    g14.world14.stateFrames = 5;
    g14.world14.primaryMsgCounter = 2;
    drawWorld14Actors(g14, false);
    requireSelfTest(captured14.find("THANK YOU LUIGI!") != null,
        "1-4 rescue text must draw THANK YOU LUIGI! when Luigi is active");

    captured14.clear();
    g14.currentPlayer = 0;
    drawWorld14Actors(g14, false);
    requireSelfTest(captured14.find("THANK YOU MARIO!") != null,
        "1-4 rescue text must draw THANK YOU MARIO! when Mario is active");
    world14DrawText = origW14Draw;

    local captured84 = [];
    local origW84Draw = world84DrawText;
    world84DrawText = function(g, text, x, y) {
        captured84.append(text);
        origW84Draw(g, text, x, y);
    };
    local g84 = createGame();
    g84.playerCount = 2;
    initTwoPlayerSlots(g84, 8);
    g84.currentPlayer = 1;
    startLevel(g84, 8, 4);
    g84.state = "world84Rescue";
    g84.world84.rescued = true;
    g84.world84.primaryMsgCounter = 2;
    g84.world84.stateFrames = 5;
    drawWorld84Actors(g84, false);
    requireSelfTest(captured84.find("THANK YOU LUIGI!") != null,
        "8-4 rescue text must draw THANK YOU LUIGI! when Luigi is active");

    captured84.clear();
    g84.currentPlayer = 0;
    drawWorld84Actors(g84, false);
    requireSelfTest(captured84.find("THANK YOU MARIO!") != null,
        "8-4 rescue text must draw THANK YOU MARIO! when Mario is active");
    world84DrawText = origW84Draw;

    // 2P Second Quest compatibility: unlock hardWorldFlag -> B-select World 3 -> Select 2P -> Start -> alternate
    local gsq = createGame();
    beginTitleBoot(gsq);
    gsq.hardWorldFlag = true;
    gsq.selectedWorld = 3;
    gsq.input.selectQueued = true;
    simulateFixed(gsq, FIXED_DT);
    gsq.input.selectQueued = false;
    requireSelfTest(gsq.playerCount == 2, "2P select must work in Second Quest");
    gsq.input.startQueued = true;
    simulateFixed(gsq, FIXED_DT);
    gsq.input.startQueued = false;
    local sqStarted = stepUntil(gsq, 220, function(s) { return s.state == "playing"; });
    requireSelfTest(sqStarted >= 0 && gsq.world == 3 && gsq.level == 1 &&
        gsq.primaryHardMode && gsq.currentPlayer == 0 &&
        gsq.twoPlayerSlots[0].world == 3 && gsq.twoPlayerSlots[0].primaryHardMode &&
        gsq.twoPlayerSlots[1].world == 3 && gsq.twoPlayerSlots[1].primaryHardMode,
        "2P Second Quest must start both slots in selected world with primaryHardMode == true");

    // Mario dies in 3-1 -> Luigi enters 3-1 with primaryHardMode == true
    finishPlayerDeath(gsq);
    simulateFixed(gsq, FIXED_DT);
    local sqLuigi = stepUntil(gsq, 200, function(s) { return s.state == "playing"; });
    requireSelfTest(sqLuigi >= 0 && gsq.currentPlayer == 1 && isLuigiActive(gsq) &&
        gsq.world == 3 && gsq.level == 1 && gsq.primaryHardMode,
        "Luigi must inherit Second Quest primaryHardMode and starting world");
    print("TWO_PLAYER_PASS castle-rescue-and-second-quest\n");
}

// 7. Luigi sprite & OAM cell asset completeness check
{
    requireSelfTest(LUIGI_OAM_CELLS.len() == 66,
        "LUIGI_OAM_CELLS must contain all 66 Luigi sprite canvases (got " + LUIGI_OAM_CELLS.len() + ")");
    local luigiTextures = [
        assets.luigi.standRight, assets.luigi.standLeft,
        assets.luigi.jumpRight, assets.luigi.jumpLeft,
        assets.luigi.skidRight, assets.luigi.skidLeft,
        assets.luigi.deadRight, assets.luigi.deadLeft,
        assets.luigiBig.standRight, assets.luigiBig.standLeft,
        assets.luigiBig.jumpRight, assets.luigiBig.jumpLeft,
        assets.luigiBig.skidRight, assets.luigiBig.skidLeft,
        assets.luigiBig.crouchRight, assets.luigiBig.crouchLeft
    ];
    foreach(t in assets.luigi.walkRight) luigiTextures.append(t);
    foreach(t in assets.luigi.walkLeft) luigiTextures.append(t);
    foreach(t in assets.luigi.climbRight) luigiTextures.append(t);
    foreach(t in assets.luigi.climbLeft) luigiTextures.append(t);
    foreach(t in assets.luigiBig.walkRight) luigiTextures.append(t);
    foreach(t in assets.luigiBig.walkLeft) luigiTextures.append(t);
    foreach(t in assets.luigiBig.climbRight) luigiTextures.append(t);
    foreach(t in assets.luigiBig.climbLeft) luigiTextures.append(t);
    foreach(pair in assets.luigiGrowth) { luigiTextures.append(pair[0]); luigiTextures.append(pair[1]); }
    foreach(size in ["small", "big"]) {
        foreach(pair in assets.luigiWater.swim[size]) { luigiTextures.append(pair[0]); luigiTextures.append(pair[1]); }
        foreach(pair in assets.luigiWater.swimKick[size]) { luigiTextures.append(pair[0]); luigiTextures.append(pair[1]); }
    }
    requireSelfTest(luigiTextures.len() == 66,
        "expected 66 loaded Luigi textures (got " + luigiTextures.len() + ")");
    foreach(tex in luigiTextures) {
        requireSelfTest(tex in oamTextureCells,
            "missing OAM cells for Luigi texture: " + tex);
        local entry = oamTextureCells[tex];
        requireSelfTest(entry.columns == 2 && entry.rows == 4 && entry.cells.len() == 8,
            "Luigi OAM entry must be 2x4 (8 cells): " + tex);
    }
    print("TWO_PLAYER_PASS luigi-oam-completeness\n");
}

print("TWO_PLAYER_REGRESSION_OK\n");
eve_init = function() {};eve_update = function(dt) {};eve_render = function() {};eve_quit = function() {};
