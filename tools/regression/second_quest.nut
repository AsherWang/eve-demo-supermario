// Authentic NES Second Quest (PrimaryHardMode = 1) headless regression across all 32 stages.
eve_init <- function() {};
eve_update <- function(dt) {};
eve_render <- function() {};
eve_quit <- function() {};
dofile("main.nut");

local loadedPaths = [];
loadTexture = function(path) {
    if (path == null || path == "") throw "second_quest: null or empty texture path";
    loadedPaths.append(path);
    return path;
};
loadAssets();
PARITY_MOVIE_ENABLED = false;

// 1. Default First-Quest invariants.
local normalGame = createGame();
requireSelfTest(!isPrimaryHardMode(normalGame), "createGame must default primaryHardMode to false");
requireSelfTest(!normalGame.hardWorldFlag && normalGame.continueWorld == 1 && normalGame.selectedWorld == 1,
    "createGame must initialize hardWorldFlag=false, continueWorld=1, selectedWorld=1");
requireSelfTest(enemyWalkSpeed(normalGame) == KOOPA_WALK_SPEED, "normal walk speed must equal KOOPA_WALK_SPEED");
requireSelfTest(movingPlatformWidth(normalGame, 48.0) == 48.0, "normal platform width must remain 48.0");

local normalGoombaCount = 0;
foreach (e in normalGame.goombas) if (e.kind == "goomba") normalGoombaCount += 1;
requireSelfTest(normalGoombaCount == 16, "First Quest 1-1 must keep 16 Goombas");

// Capture First Quest 1-3 and 1-4 object counts for SecondaryHardMode comparison.
local fq13 = createGame();
startLevel(fq13, 1, 3);
local fq13BulletSources = fq13.world13BulletSources.len();
requireSelfTest(fq13BulletSources == 0, "First Quest 1-3 must have 0 Bullet Bill frenzy sources");

local fq14 = createGame();
startLevel(fq14, 1, 4);
local fq14Firebars = fq14.world14.firebars.len();
local fq14Podoboos = fq14.world14.podoboos.len();

// 2. Rule 1 & Rule 2 in World 1-1 (Goomba -> Buzzy Beetle, fireball immunity, 1.5x walk speed).
local sq11 = createGame();
sq11.primaryHardMode = true;
sq11.hardWorldFlag = true;
startLevel(sq11, 1, 1);
requireSelfTest(isPrimaryHardMode(sq11) && sq11.hardWorldFlag,
    "startLevel must preserve primaryHardMode and hardWorldFlag");
requireSelfTest(enemyWalkSpeed(sq11) == NES_FRAME_RATE * 0.75,
    "Second Quest walk speed must be 0.75 * NES_FRAME_RATE (12/16 px/frame)");

local sq11Goombas = 0, sq11Beetles = 0;
foreach (e in sq11.goombas) {
    if (e.kind == "goomba") sq11Goombas += 1;
    if (isBuzzyBeetle(e)) sq11Beetles += 1;
    requireSelfTest(abs(abs(e.vx) - NES_FRAME_RATE * 0.75) < 0.001,
        "Second Quest 1-1 enemy must walk at 1.5x speed");
}
requireSelfTest(sq11Goombas == 0 && sq11Beetles == 16,
    "Second Quest 1-1 must convert all 16 Goombas into Buzzy Beetles");

// Verify fireball immunity of Second Quest Buzzy Beetle.
local targetBeetle = null;
foreach (e in sq11.goombas) if (isBuzzyBeetle(e)) { targetBeetle = e; break; }
requireSelfTest(targetBeetle != null, "Expected a Buzzy Beetle in 1-1");
targetBeetle.awake = true;
targetBeetle.x = 122.0;
targetBeetle.y = 184.0;
sq11.player.big = true;
sq11.player.fire = true;
sq11.player.height = 32.0;
sq11.player.x = 112.0;
sq11.player.y = 176.0;
sq11.player.facing = 1;
spawnFireball(sq11);
updateFireballs(sq11, FIXED_DT);
requireSelfTest(targetBeetle.alive && targetBeetle.state == "walking",
    "Second Quest Buzzy Beetle must be immune to fireballs");
requireSelfTest(sq11.fireballs.len() == 1 && sq11.fireballs[0].exploding,
    "Fireball hitting Buzzy Beetle must explode");

// Verify Buzzy Beetle assets load cleanly for both ground and underground palettes.
loadBuzzyBeetleAssets();
requireSelfTest("buzzyBeetle" in assets && "ground" in assets.buzzyBeetle && "underground" in assets.buzzyBeetle,
    "Buzzy Beetle assets must load for ground and underground");
requireSelfTest(narrowPlatformTexture() != null, "Narrow 32px platform texture must load");
print("SECOND_QUEST_RULE1_RULE2_OK\n");

// 3. Rule 3 (32px lifts) & Rule 4 (SecondaryHardMode in Worlds 1-5).
local sq12 = createGame();
sq12.primaryHardMode = true;
startWorld12(sq12, "underground");
requireSelfTest(sq12.platforms.len() > 0, "1-2 underground must have moving platforms");
foreach (plat in sq12.platforms)
    requireSelfTest(plat.width == 32.0, "Second Quest 1-2 lifts must be 32px wide");
local sq12Beetles = 0;
foreach (e in sq12.goombas) if (isBuzzyBeetle(e)) sq12Beetles += 1;
requireSelfTest(sq12Beetles > 0, "Second Quest 1-2 underground must convert Goombas to Buzzy Beetles");

local sq13 = createGame();
sq13.primaryHardMode = true;
startLevel(sq13, 1, 3);
requireSelfTest(sq13.world13BulletSources.len() == 2,
    "Second Quest 1-3 must enable both bit-6 Bullet Bill frenzy sources");
foreach (plat in sq13.platforms)
    requireSelfTest(plat.width == 32.0, "Second Quest 1-3 platforms must be 32px wide");

local sq14 = createGame();
sq14.primaryHardMode = true;
startLevel(sq14, 1, 4);
requireSelfTest(sq14.world14.firebars.len() > fq14Firebars && sq14.world14.podoboos.len() > fq14Podoboos,
    "Second Quest 1-4 must enable bit-6 castle firebars and Podoboos");

local sq33 = createGame();
sq33.primaryHardMode = true;
startLevel(sq33, 3, 3);
foreach (plat in sq33.platforms)
    requireSelfTest(plat.width == 32.0, "Second Quest 3-3 platforms must be 32px wide");

local sq42 = createGame();
sq42.primaryHardMode = true;
startLevel(sq42, 4, 2);
buildWorld42Area(sq42, "underground");
requireSelfTest(sq42.platforms.len() > 0, "4-2 underground must have moving platforms");
foreach (plat in sq42.platforms)
    requireSelfTest(plat.width == 32.0, "Second Quest 4-2 lifts must be 32px wide");

local sq43 = createGame();
sq43.primaryHardMode = true;
startLevel(sq43, 4, 3);
foreach (plat in sq43.platforms)
    requireSelfTest(plat.width == 32.0, "Second Quest 4-3 platforms must be 32px wide");

local sq41 = createGame();
sq41.primaryHardMode = true;
startLevel(sq41, 4, 1);
requireSelfTest("lakitu" in sq41 && sq41.lakitu.hard,
    "Second Quest 4-1 must enable Lakitu hard mode");

local sq51 = createGame();
sq51.primaryHardMode = true;
startLevel(sq51, 5, 1);
requireSelfTest("cannons" in sq51 && sq51.cannons.hard,
    "Second Quest 5-1 must enable Cannon hard mode");

// Verify water Cheep-Cheep hard-mode 1.5x speed boost.
local testCheepNormal = { id = 10, x = 100.0, y = 100.0, xForce = 0, slot = 0, fishDummy = 0, fishDirection = 0, originY = 100.0 };
local testCheepHard = { id = 10, x = 100.0, y = 100.0, xForce = 0, slot = 0, fishDummy = 0, fishDirection = 0, originY = 100.0 };
for (local f = 0; f < 16; f += 1) {
    stepWorld22Cheep(testCheepNormal, false);
    stepWorld22Cheep(testCheepHard, true);
}
requireSelfTest(testCheepNormal.x == 96.0 && testCheepHard.x == 94.0,
    "Second Quest water Cheep-Cheep must swim 1.5x faster");
print("SECOND_QUEST_RULE3_RULE4_OK\n");

// 4. All 32 stages (1-1..8-4) under PrimaryHardMode = true: load + 120 frames each.
local stagesVerified = 0;
for (local world = 1; world <= 8; world += 1) {
    for (local stage = 1; stage <= 4; stage += 1) {
        local g = createGame();
        g.primaryHardMode = true;
        g.hardWorldFlag = true;
        startLevel(g, world, stage);
        requireSelfTest(isPrimaryHardMode(g) && g.world == world && g.level == stage,
            "Stage " + world + "-" + stage + " must preserve primaryHardMode");
        for (local f = 0; f < 120; f += 1) {
            g.input.right = (f >= 20 && f < 80);
            simulateFixed(g, FIXED_DT);
        }
        stagesVerified += 1;
        print("STAGE_OK " + world + "-" + stage + "\n");
    }
}
requireSelfTest(stagesVerified == 32, "Must verify all 32 stages");
print("SECOND_QUEST_OK stages=" + stagesVerified + " textures=" + loadedPaths.len() + "\n");
