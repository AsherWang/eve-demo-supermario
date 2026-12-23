// Headless regression for the single-player NES cartridge outer loop:
// boot-to-title, attract-mode demo, in-game Start pause/debounce,
// A+Start world continue (Worlds 2..8), and post-8-4 B-button world select.
eve_init <- function() {};eve_update <- function(dt) {};eve_render <- function() {};eve_quit <- function() {};
dofile("main.nut");
loadTexture=function(path) {return path;};
loadAssets();loadWorld13Assets();loadWorld14Assets();loadTitleAssets();
PARITY_MOVIE_ENABLED=false;

function stepUntil(g, maxFrames, predicate) {
    for(local i=0; i<maxFrames; i+=1) {
        if(predicate(g)) return i;
        simulateFixed(g, FIXED_DT);
        g.input.jumpQueued = false;
        g.input.fireQueued = false;
        g.input.resetQueued = false;
        g.input.startQueued = false;
    }
    return predicate(g) ? maxFrames : -1;
}

// 1. Boot to Title Screen & Start New Game
{
    local g = createGame();
    beginTitleBoot(g);
    requireSelfTest(g.state == "titleScreen" && g.world == 1 && g.level == 1 &&
        g.lives == 3 && !g.demoMode && !g.paused && g.goombas.len() == 0 &&
        g.title.demoTimer == 24 && g.soundEvents.len() == 0,
        "beginTitleBoot must enter silent titleScreen cleanly");
    g.input.startQueued = true;
    simulateFixed(g, FIXED_DT);
    g.input.startQueued = false;
    requireSelfTest(g.state == "newGameLoad", "Start on titleScreen must enter newGameLoad");
    local sawResume = false;
    for(local i=0; i<220 && g.state != "playing"; i+=1) {
        simulateFixed(g, FIXED_DT);
        if(g.soundEvents.find("resume_music") != null) sawResume = true;
        g.soundEvents.clear();
    }
    requireSelfTest(g.state == "playing" && g.world == 1 && g.level == 1 &&
        g.lives == 3 && g.score == 0 && g.coins == 0 && sawResume,
        "Start from titleScreen must load playable 1-1 with music resumed");
    print("CARTRIDGE_PASS boot-to-title\n");
}

// 2. Title Screen Idle Attract-Mode Demo (504 frames -> silent 1-1 demo -> Start interrupt / death / table end)
{
    requireSelfTest(ROM_DEMO_ACTIONS.len() == 21 && ROM_DEMO_TIMINGS.len() == 22 &&
        ROM_DEMO_ACTIONS[0] == 0x01 && ROM_DEMO_TIMINGS[0] == 0x9b &&
        ROM_DEMO_TIMINGS[21] == 0x00,
        "ROM_DEMO_ACTIONS and ROM_DEMO_TIMINGS must match PRG $8340..$836a");

    local g = createGame();
    beginTitleBoot(g);
    g.highScore = 12300;
    g.continueWorld = 4;
    for(local i=0; i<503; i+=1) {
        simulateFixed(g, FIXED_DT);
        requireSelfTest(g.state == "titleScreen" && !g.demoMode,
            "attract demo must not start before 504 idle frames (frame=" + i + ")");
    }
    simulateFixed(g, FIXED_DT);
    requireSelfTest(g.demoMode && g.state == "playing" && g.world == 1 && g.level == 1 &&
        g.soundEvents.find("silence_music") != null,
        "attract demo must start silently on frame 504");
    g.soundEvents.clear();

    // Advance 40 frames of demo: Mario must move right and stay silent, preserving highScore/continueWorld.
    for(local i=0; i<40; i+=1) {
        simulateFixed(g, FIXED_DT);
        requireSelfTest(g.soundEvents.len() == 0, "attract demo must remain silent");
    }
    requireSelfTest(g.demoMode && g.player.x > 40.0 && g.highScore == 12300 && g.continueWorld == 4,
        "attract demo must drive Mario with ROM inputs without clobbering highScore/continueWorld");

    // Start interrupt exits demo immediately into a clean New Game.
    g.input.startQueued = true;
    simulateFixed(g, FIXED_DT);
    g.input.startQueued = false;
    requireSelfTest(!g.demoMode && g.state == "newGameLoad",
        "Start during attract demo must immediately exit into newGameLoad");
    local loaded = stepUntil(g, 220, function(s) { return s.state == "playing"; });
    requireSelfTest(loaded >= 0 && !g.demoMode && g.world == 1 && g.level == 1 &&
        g.lives == 3 && g.score == 0 && g.highScore == 12300,
        "Start interrupt from demo must launch clean New Game");

    // Demo death returns cleanly to titleLoad -> titleScreen without clobbering highScore/continueWorld.
    local g2 = createGame();
    beginTitleBoot(g2);
    g2.highScore = 45600;
    g2.continueWorld = 6;
    startTitleDemo(g2);
    g2.score = 999900;
    g2.player.dead = true;
    simulateFixed(g2, FIXED_DT);
    requireSelfTest(!g2.demoMode && g2.state == "titleLoad",
        "demo death must return to titleLoad");
    local back = stepUntil(g2, 40, function(s) { return s.state == "titleScreen"; });
    requireSelfTest(back >= 0 && g2.highScore == 45600 && g2.continueWorld == 6,
        "demo death return must preserve highScore and continueWorld");

    // Demo table end (0x00) returns cleanly to titleLoad -> titleScreen.
    local g3 = createGame();
    beginTitleBoot(g3);
    g3.highScore = 55500;
    g3.continueWorld = 7;
    startTitleDemo(g3);
    g3.score = 888800;
    g3.demoActionIndex = ROM_DEMO_TIMINGS.len() - 2;
    g3.demoActionTimer = 0;
    simulateFixed(g3, FIXED_DT);
    requireSelfTest(!g3.demoMode && g3.state == "titleLoad",
        "demo table terminator 0x00 must return to titleLoad");
    local back3 = stepUntil(g3, 40, function(s) { return s.state == "titleScreen"; });
    requireSelfTest(back3 >= 0 && g3.highScore == 55500 && g3.continueWorld == 7,
        "demo table end return must preserve highScore and continueWorld");
    print("CARTRIDGE_PASS attract-demo\n");
}

// 3. In-Game Start Pause / Unpause & 43-Frame Debounce
{
    local g = createGame();
    g.input.right = true;
    for(local i=0; i<10; i+=1) simulateFixed(g, FIXED_DT);
    local xBefore = g.player.x;
    local frameBefore = g.nesFrameCounter;
    local simBefore = g.simTime;
    requireSelfTest(xBefore > 40.0, "player must move before pause test");

    g.soundEvents.clear();
    g.input.startQueued = true;
    simulateFixed(g, FIXED_DT);
    g.input.startQueued = false;
    requireSelfTest(g.paused && g.pauseDebounceFrames == 43 &&
        g.soundEvents.find("pause_music") != null && g.soundEvents.find("pause") != null &&
        g.player.x == xBefore && g.nesFrameCounter == frameBefore && g.simTime == simBefore,
        "Start must pause gameplay, set 43-frame debounce, and emit pause_music + pause SFX");

    // During the 42 remaining debounce frames, Start presses must be ignored and simulation frozen.
    for(local i=0; i<42; i+=1) {
        g.soundEvents.clear();
        g.input.startQueued = true;
        simulateFixed(g, FIXED_DT);
        g.input.startQueued = false;
        requireSelfTest(g.paused && g.player.x == xBefore && g.nesFrameCounter == frameBefore &&
            g.soundEvents.len() == 0,
            "pause debounce must ignore Start and keep simulation frozen (step=" + i + ")");
    }
    requireSelfTest(g.pauseDebounceFrames == 1, "debounce counter should be 1 before 43rd step");

    // 43rd step decrements debounce to 0 and allows unpause on Start.
    g.soundEvents.clear();
    g.input.startQueued = true;
    simulateFixed(g, FIXED_DT);
    g.input.startQueued = false;
    requireSelfTest(!g.paused && g.pauseDebounceFrames == 43 &&
        g.soundEvents.find("unpause_music") != null && g.soundEvents.find("pause") != null &&
        g.nesFrameCounter != frameBefore && g.player.x > xBefore,
        "Start after 43-frame debounce must unpause, emit unpause_music + pause SFX, and resume gameplay");
    print("CARTRIDGE_PASS pause-debounce\n");
}

// 4. A + Start World Continue for Worlds 2..8
{
    foreach(w in [2, 3, 4, 5, 6, 7, 8]) {
        local g = createGame();
        startLevel(g, w, 1);
        simulateFixed(g, FIXED_DT);
        requireSelfTest(g.continueWorld == w, "playing World " + w + " must record continueWorld");
        beginTitleReturn(g);
        local atTitle = stepUntil(g, 40, function(s) { return s.state == "titleScreen"; });
        requireSelfTest(atTitle >= 0 && g.continueWorld == w,
            "title return must preserve continueWorld=" + w);
        g.input.jumpDown = true;
        g.input.startQueued = true;
        simulateFixed(g, FIXED_DT);
        g.input.startQueued = false;
        g.input.jumpDown = false;
        requireSelfTest(g.state == "newGameLoad", "A+Start must enter newGameLoad for World " + w);
        local started = stepUntil(g, 220, function(s) { return s.state == "playing"; });
        requireSelfTest(started >= 0 && g.world == w && g.level == 1 && g.lives == 3 && g.score == 0,
            "A+Start must launch fresh 3-life game at World " + w + "-1 (got " + g.world + "-" + g.level + ")");
    }
    print("CARTRIDGE_PASS world-continue\n");
}

// 5. Post-8-4 Return to Title + B-Button World Select 1..8 -> Second Quest
{
    local g = createGame();
    startLevel(g, 8, 4);
    g.state = "world84EndWorld";
    g.world84.interval = 10;
    g.world84.worldEndTimer = 1;
    g.input.runDown = true;
    simulateFixed(g, FIXED_DT);
    requireSelfTest(g.state == "world84EndWorld" && !g.hardWorldFlag,
        "world84EndWorld must wait for worldEndTimer == 0 before returning");

    g.world84.worldEndTimer = 0;
    simulateFixed(g, FIXED_DT);
    g.input.runDown = false;
    requireSelfTest(g.hardWorldFlag && g.primaryHardMode && g.selectedWorld == 1 &&
        g.state == "titleLoad",
        "B press at world84EndWorld (timer 0) must set hardWorldFlag/primaryHardMode and return to titleLoad");

    local atTitle = stepUntil(g, 40, function(s) { return s.state == "titleScreen"; });
    requireSelfTest(atTitle >= 0 && g.hardWorldFlag && g.selectedWorld == 1,
        "titleLoad after 8-4 must reach titleScreen with hardWorldFlag active");

    // Verify B-button cycles 1..8..1 with 16-frame debounce and resets demoTimer = 24.
    g.title.demoTimer = 5;
    g.input.runDown = true;
    simulateFixed(g, FIXED_DT);
    requireSelfTest(g.selectedWorld == 2 && g.title.bDebounce == 16 && g.title.demoTimer == 24,
        "B press on titleScreen must advance selectedWorld to 2, set 16-frame debounce, and reset demoTimer");
    for(local i=0; i<15; i+=1) {
        simulateFixed(g, FIXED_DT);
        requireSelfTest(g.selectedWorld == 2, "B debounce must prevent re-triggering for 15 frames");
    }
    simulateFixed(g, FIXED_DT);
    requireSelfTest(g.selectedWorld == 3, "B held past 16-frame debounce must advance selectedWorld to 3");

    // Advance through 4, 5, 6, 7, 8, wrap to 1, then stop at 5.
    foreach(expected in [4, 5, 6, 7, 8, 1, 2, 3, 4, 5]) {
        for(local i=0; i<16; i+=1) simulateFixed(g, FIXED_DT);
        requireSelfTest(g.selectedWorld == expected,
            "B cycling must reach world " + expected + " (got " + g.selectedWorld + ")");
    }
    g.input.runDown = false;
    g.input.startQueued = true;
    simulateFixed(g, FIXED_DT);
    g.input.startQueued = false;
    local launched = stepUntil(g, 220, function(s) { return s.state == "playing"; });
    requireSelfTest(launched >= 0 && g.world == 5 && g.level == 1 &&
        g.primaryHardMode && g.hardWorldFlag && g.lives == 3,
        "Start after B-select must launch 5-1 with primaryHardMode == true");

    // Also verify Start works at world84EndWorld (timer 0) to return to title.
    local gStart = createGame();
    startLevel(gStart, 8, 4);
    gStart.state = "world84EndWorld";
    gStart.world84.worldEndTimer = 0;
    gStart.input.startQueued = true;
    simulateFixed(gStart, FIXED_DT);
    requireSelfTest(gStart.hardWorldFlag && gStart.primaryHardMode && gStart.state == "titleLoad",
        "Start press at world84EndWorld (timer 0) must also unlock hard mode and return to titleLoad");

    print("CARTRIDGE_PASS world84-second-quest\n");
}

print("CARTRIDGE_LOOP_REGRESSION_OK\n");
eve_init=function() {};eve_update=function(dt) {};eve_render=function() {};eve_quit=function() {};
