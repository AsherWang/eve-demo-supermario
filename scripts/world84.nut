// World 8-4 (CastleArea6 0x65 + underwater castle 0x02 + Final Princess Peach Ending).
// Terrain comes from the ROM's parser output; ROM and Mesen remain offline extraction tools only.
if(!("ROM_WORLD_8_4_AREA" in getroottable())) dofile("scripts/generated/world84_data.nut");
if(!("WORLD54_OAM_CELLS" in getroottable())) dofile("scripts/generated/world54_oam.nut");
if(!("WORLD84_OAM_CELLS" in getroottable())) dofile("scripts/generated/world84_oam.nut");
world84Assets <- null;
world84AudioAssets <- {
    theme = "assets/audio/castle_theme.wav",
    fast = "assets/audio/castle_fast.wav",
    clear = "assets/audio/castle_clear.wav",
    victory = "assets/audio/victory.wav",
    bowserFire = "assets/audio/bowser_fire.wav",
    bowserFall = "assets/audio/bowser_fall.wav",
    water = "assets/audio/water.wav",
    waterFast = "assets/audio/water_fast.wav"
};

WORLD84_FIREBAR_POS <- [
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
WORLD84_FIREBAR_OFFSETS <- [0,9,18,27,36,45,54,63,72,81,90,99];
WORLD84_FIREBAR_MIRROR <- [1,3,2,0];
WORLD84_FIREBAR_SPEED <- [0x28,0x38,0x28,0x38,0x28];
WORLD84_FIREBAR_DIRECTION <- [0,0,0x10,0x10,0];
WORLD84_FLAME_TIMERS <- [0xbf,0x40,0xbf,0xbf,0xbf,0x40,0x40,0xbf];
WORLD84_FLAME_Y <- [0x90,0x80,0x70,0x90];
// SMBDIS LoopCmdPageNumber / LoopCmdYPosition for WorldNumber == 7 (World 8-4):
// pages 6, 11, 16 all require impossible Y = 0xf0 -> walking past rewinds 4 pages.
WORLD84_LOOP_PAGES <- { [6]=0xf0, [11]=0xf0, [16]=0xf0 };

function loadWorld84Assets() {
    foreach(tbl in [WORLD54_OAM_CELLS, WORLD84_OAM_CELLS]) {
        foreach(entry in tbl) {
            local found=false;
            foreach(existing in OAM_TEXTURE_CELLS) if(existing[0]==entry[0]) {found=true;break;}
            if(!found) OAM_TEXTURE_CELLS.append(entry);
        }
    }
    local metatiles = {};
    foreach(column in ROM_WORLD_8_4_METATILES)
        foreach(meta in column)
            if(meta != 0 && !(meta in metatiles))
                metatiles[meta] <- loadTexture("assets/world44/metatile-" + meta + ".png");
    foreach(column in ROM_WORLD_8_4_RIGHT_GUARD)
        foreach(meta in column)
            if(meta != 0 && !(meta in metatiles))
                metatiles[meta] <- loadTexture("assets/world44/metatile-" + meta + ".png");
    if(!(0xC4 in metatiles)) metatiles[0xC4] <- loadTexture("assets/world44/metatile-196.png");
    local waterMetatiles = {};
    foreach(column in ROM_WORLD_8_4_WATER_METATILES)
        foreach(meta in column)
            if(meta != 0 && !(meta in waterMetatiles))
                waterMetatiles[meta] <- loadTexture("assets/world22/metatile-" + meta + ".png");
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
    local brosLeft=[], brosRight=[], brosBowserLeft=[], brosBowserRight=[];
    for(local f=0;f<4;f+=1) {
        brosLeft.append(loadTexture("assets/world84/bro-left-"+f+".png"));
        brosRight.append(loadTexture("assets/world84/bro-right-"+f+".png"));
        brosBowserLeft.append(loadTexture("assets/world84/bro-left-"+f+"-bowser.png"));
        brosBowserRight.append(loadTexture("assets/world84/bro-right-"+f+"-bowser.png"));
    }
    world84Assets = {
        bowserHalves=bowserHalves,
        plants=[loadTexture("assets/world44/plant-0.png"),loadTexture("assets/world44/plant-1.png")],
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
        waterMetatiles = waterMetatiles,
        platform = loadTexture("assets/world44/platform.png"),
        podoboo = loadTexture("assets/world44/podoboo.png"),
        peach = loadTexture("assets/world84/peach.png"),
        retainer = loadTexture("assets/world84/peach.png"),
        glyphPeriod = loadTexture("assets/world84/glyph-period.png"),
        usedBlockGrey = loadTexture("assets/world84/used-block-grey.png"),
        goombas = [loadTexture("assets/world84/goomba-0.png"), loadTexture("assets/world84/goomba-1.png")],
        goombaDefeated = loadTexture("assets/world84/goomba-defeated.png"),
        goombaFlipped = loadTexture("assets/world84/goomba-flipped.png"),
        beetleLeft = [loadTexture("assets/world84/beetle-left-0.png"), loadTexture("assets/world84/beetle-left-1.png")],
        beetleRight = [loadTexture("assets/world84/beetle-right-0.png"), loadTexture("assets/world84/beetle-right-1.png")],
        beetleShell = loadTexture("assets/world84/beetle-shell.png"),
        beetleFlipped = loadTexture("assets/world84/beetle-flipped.png"),
        koopaLeft = [loadTexture("assets/world84/koopa-left-0.png"), loadTexture("assets/world84/koopa-left-1.png")],
        koopaRight = [loadTexture("assets/world84/koopa-right-0.png"), loadTexture("assets/world84/koopa-right-1.png")],
        paraLeft = [loadTexture("assets/world84/paratroopa-left-0.png"), loadTexture("assets/world84/paratroopa-left-1.png")],
        paraRight = [loadTexture("assets/world84/paratroopa-right-0.png"), loadTexture("assets/world84/paratroopa-right-1.png")],
        shells = [loadTexture("assets/world84/shell-0.png"), loadTexture("assets/world84/shell-1.png")],
        shellFlipped = loadTexture("assets/world84/shell-flipped.png"),
        cheepLeft = [loadTexture("assets/world84/cheep-left-0.png"), loadTexture("assets/world84/cheep-left-1.png")],
        cheepRight = [loadTexture("assets/world84/cheep-right-0.png"), loadTexture("assets/world84/cheep-right-1.png")],
        cheepDeadLeft = loadTexture("assets/world84/cheep-dead-left.png"),
        cheepDeadRight = loadTexture("assets/world84/cheep-dead-right.png"),
        bros = {left=brosLeft, right=brosRight,
            deadLeft=loadTexture("assets/world84/bro-dead-left.png"),
            deadRight=loadTexture("assets/world84/bro-dead-right.png")},
        brosBowser = {left=brosBowserLeft, right=brosBowserRight,
            deadLeft=loadTexture("assets/world84/bro-dead-left-bowser.png"),
            deadRight=loadTexture("assets/world84/bro-dead-right-bowser.png")},
        firebar = [loadTexture("assets/world44/firebar-0.png"),
                   loadTexture("assets/world44/firebar-1.png")],
        bowserFlame = loadTexture("assets/world44/bowser-flame.png"),
        bowserFlameFlipped = loadTexture("assets/world44/bowser-flame-flipped.png"),
        hammers = null,
        audio = world84AudioAssets,
        manifest = "assets/world44/manifest.json"
    };
    local hammers = [];
    for(local frame = 0; frame < 4; frame += 1) {
        local cells = [];
        for(local cell = 0; cell < 2; cell += 1) {
            local tex = loadTexture("assets/world64/hammer-" + frame + "-sprite-" + cell + ".png");
            oamTextureCells[tex] <- {columns = 1, rows = 1, cells = [tex]};
            cells.append(tex);
        }
        hammers.append(cells);
    }
    world84Assets.hammers = hammers;
    local bumpedBlock = loadTexture("assets/world64/bumped-block.png");
    local bumpedCells = [];
    for(local cell = 0; cell < 4; cell += 1)
        bumpedCells.append(loadTexture("assets/world64/bumped-block-cell-" + cell + ".png"));
    oamTextureCells[bumpedBlock] <- {columns = 2, rows = 2, cells = bumpedCells};
    world84Assets.bumpedBlock <- bumpedBlock;
    local szMasks = [];
    for(local phase = 0; phase < 6; phase += 1)
        szMasks.append(loadTexture("assets/world64/sprite-zero-mask-" + phase + ".png"));
    world84Assets.spriteZeroMasks <- szMasks;
    if("assets" in getroottable() && assets != null) {
        assets.world84 <- world84Assets;
        if(!("world43" in assets)) loadWorld43Assets();
    }
    return world84Assets;
}

function world84TileForMeta(meta) {
    if(meta==0x10 || meta==0x12) return TILE_PIPE_TOP_LEFT;
    if(meta==0x11 || meta==0x13) return TILE_PIPE_TOP_RIGHT;
    if(meta==0x14) return TILE_PIPE_SHAFT_LEFT;
    if(meta==0x15) return TILE_PIPE_SHAFT_RIGHT;
    if(meta == 0x62 || meta == 0x61) return TILE_SOLID;
    if(meta == 0x52) return TILE_BRICK;
    if(meta == 0x5f) return TILE_HIDDEN_COIN;
    if(meta == 0xc0) return TILE_QUESTION;
    if(meta == 0xc1) return TILE_POWERUP_BLOCK;
    if(meta == 0xc4) return TILE_USED;
    if(meta == 0x89) return TILE_SOLID;
    return TILE_EMPTY;
}

function world84BuildCollision(g) {
    g.tiles = array(TILE_STRIDE * LEVEL_HEIGHT, TILE_EMPTY);
    g.levelCoins=[];
    for(local x = 0; x < g.world84.metatiles.len(); x += 1)
        for(local row = 0; row < 13; row += 1) {
            local meta = g.world84.metatiles[x][row];
            setTile(g, x, row + 2, world84TileForMeta(meta));
            if(meta==0xC2) g.levelCoins.append({x=x*16.0,y=(row+2)*16.0,
                width=16.0,height=16.0,active=true});
        }
}

function world84MakeBowserTemplate() {
    return {
        kind = "bowser", id = 0x2d,
        x = 295 * 16.0, y = 8 * 16.0, width = 32.0, height = 32.0,
        originX = 295 * 16.0, direction = -1, hp = 5, defeated = false,
        awake=false, justSpawned=false, slot=-1, rearSlot=-1, fireDefeated=false,
        drawX=295*16.0, drawY=8*16.0, drawMovingDir=0xDF, drawControls=0,
        falling = false, hidden = false, drawHidden=false, vy = 0.0, ySpeed = 0.0,
        fireTimer = 0xDF, feetTimer = 32, feetFrame = 0,
        bodyControls = 0, movementSpeed = 2, movingDir = 0xDF,
        maxRange = 0x21, flameTimerCtrl = 0, flameYOffset = 0,
        jumpTimer=32, verticalY=8*16, verticalSpeed=0, verticalForce=0, verticalDummy=0
    };
}

function world84AdvanceEnemyStreamToPage(g, page) {
    local w = g.world84, d = ROM_WORLD_8_4_ENEMY;
    w.enemyCursor = 0; w.enemyPage = 0; w.enemyPageSelected = false;
    w.pendingGroupCount = 0;
    w.activeDestPtr = 0x65; w.activeDestPage = 1;
    local minX = page * 256 + 255;
    local initMaxX = page * 256 + 303;
    while(w.enemyCursor < d.len() && d[w.enemyCursor] != 255) {
        local a = d[w.enemyCursor], b = d[w.enemyCursor + 1], row = a & 15;
        if((b & 128) != 0 && !w.enemyPageSelected) { w.enemyPage += 1; w.enemyPageSelected = true; }
        if(row == 15 && !w.enemyPageSelected) {
            w.enemyPage = b & 63; w.enemyPageSelected = true; w.enemyCursor += 2; continue;
        }
        local x = w.enemyPage * 256 + (a & 240);
        if(row == 14) {
            if(x > initMaxX) break;
            local c = d[w.enemyCursor + 2];
            w.activeDestPtr = b & 0x7f;
            w.activeDestPage = c & 0x1f;
            w.enemyCursor += 3; w.enemyPageSelected = false;
            continue;
        }
        if(x >= minX) break;
        w.enemyCursor += 2; w.enemyPageSelected = false;
    }
}

function world84ReloadCastleAtPage(g, page) {
    local w = g.world84;
    g.area = "castle";
    g.areaWidth = ROM_WORLD_8_4_METATILES.len();
    g.romBackgroundCollision = true;
    clearAreaObjects(g);
    g.plants = []; g.platforms = []; g.enterablePipes = []; g.sidePipeX = -1;
    g.flagX = 100000.0; g.castleX = 100000.0;
    g.cameraX = page * 256.0; g.displayCameraX = g.cameraX; g.previousScrollAmount = 0.0;
    w.subArea = "main";
    w.metatiles = [];
    foreach(column in ROM_WORLD_8_4_METATILES) w.metatiles.append(clone column);
    w.bowserPaletteReady = false;
    w.firebars = []; w.podoboos = []; w.projectiles = []; w.flames = [];
    w.bowser = world84MakeBowserTemplate();
    w.retainer = {x = 313 * 16.0, y = 184.0, width = 16.0, height = 24.0};
    w.flameSourceX = -1.0; w.ambientFlameTimer = 0;
    w.oamPhase = 0; w.drawGameplay = true; w.drawAllHidden = false;
    w.firebarSlots = array(5, null);
    w.firebarSlotHigh = array(5, 0);
    w.slotVerticalDummy = array(5, 0);
    w.slotXForce = array(5, 0);
    w.slotYSpeeds = array(5, 0);
    w.slotYForces = array(5, 0);
    w.slotJumpTimers = array(5, 0);
    w.hammers = array(9, null); w.preparedHammers = []; w.displayHammers = [];
    w.miscMoveForce = array(9, 0); w.miscDummy = array(9, 0);
    w.erasedDrawActors <- [];
    w.scrollLocked = false;
    w.parserColumn = page * 16 + 24;
    w.currentColumn = page * 16 + 24;
    w.loopCommand = false;
    w.loopLeftGuard = {}; w.loopBufferedColumns = {};
    w.loopDrawActors = null;
    w.frenzy = false; w.frenzyTimer = 0;
    w.frenzyCommands = world84InitFrenzyCommands();
    w.frenzyCursor = 0;
    while(w.frenzyCursor < w.frenzyCommands.len() && w.frenzyCommands[w.frenzyCursor].column < page * 16 + 24) {
        w.frenzy = w.frenzyCommands[w.frenzyCursor].enabled;
        w.frenzyCursor += 1;
    }
    world84BuildCollision(g);
    world84InitializePlants(g);
    // Spawn plants on pipes parsed during InitializeArea (columns page*16 .. page*16 + 23)
    local startCol = page * 16, endCol = page * 16 + 24;
    foreach(plant in g.plants) {
        local pc = ((plant.x - 8.0) / 16.0).tointeger();
        if(pc >= startCol && pc < endCol) {
            for(local slot = 0; slot < 5; slot += 1) if(w.firebarSlots[slot] == null) {
                plant.slot = slot; plant.awake = true; plant.active = true;
                w.firebarSlots[slot] = plant;
                break;
            }
        }
    }
    w.enemyCursor = 0; w.enemyPage = 0; w.enemyPageSelected = false;
    // Check loop commands within initial page window (page*16 .. page*16+23)
    foreach(lc in [52, 126, 227]) if(lc >= startCol && lc < endCol) w.loopCommand = true;
    // Check scroll lock within initial page window
    foreach(sl in w.scrollLockColumns) if(sl >= startCol && sl < endCol) w.scrollLocked = !w.scrollLocked;
}

function startWorld84(g) {
    if(world84Assets==null) loadWorld84Assets();
    g.world = 8;
    g.level = 4;
    g.stage = "world84";
    g.area = "castle";
    g.romBackgroundCollision = true;
    g.areaWidth = ROM_WORLD_8_4_METATILES.len();
    clearAreaObjects(g);
    g.plants = []; g.platforms = []; g.enterablePipes = []; g.sidePipeX = -1;
    g.flagX = 100000.0; g.castleX = 100000.0; g.castleFlagVisible = false;
    g.endLevelScrollLocked = false; g.fireworks = []; g.floatingScores = [];
    local scrollLockColumns = [];
    local areaPage = 0;
    for(local i=2;i+1<ROM_WORLD_8_4_AREA.len();i+=2) {
        local a=ROM_WORLD_8_4_AREA[i], b=ROM_WORLD_8_4_AREA[i+1];
        if((b&128)!=0) areaPage+=1;
        if((a&15)==13 && (b&64)==0) areaPage=b&31;
        if((a&15)==13 && ((b&127)==70 || (b&127)==71))
            scrollLockColumns.append(areaPage*16+(a>>4));
    }
    local resetWorld = {
        metatiles = [], bowserPaletteReady=false,
        baseMetatiles = ROM_WORLD_8_4_METATILES,
        firebars = [], bowser = null, retainer = null, podoboos = [],
        flameSourceX=-1.0, ambientFlameTimer=0, random=[65,97,227,32,230,167,106], interval=0,
        oamPhase=0, drawGameplay=true, drawAllHidden=false, wasTransforming=false,
        firebarSlots = array(5,null), firebarSlotHigh = array(5,0),
        slotVerticalDummy=array(5,0), slotXForce=array(5,0),
        slotYSpeeds=array(5,0), slotYForces=array(5,0), slotJumpTimers=array(5,0),
        projectiles = [], flames = [], hammers = array(9, null), preparedHammers = [], displayHammers = [],
        miscMoveForce = array(9, 0), miscDummy = array(9, 0),
        bridgeRight = 300, axeX = 301.0 * 16.0, stateFrames = 0, clearStarted = false,
        rescued = false, completeFrames = 0, axeSparkle = 0,
        bridgeOffset = 0, axeGone = false, chainGone = false,
        drawBridgeRight=300, drawAxeGone=false, drawChainGone=false,
        primaryMsgCounter = 0, secondaryMsgCounter = 0, worldEndFrames = 0,
        victoryTask=0, destinationPage=0, scrollFraction=0, worldEndTimer=0,
        scrollLocked=false, parserColumn=24, clearedFootCells={}, scrollLockColumns=scrollLockColumns,
        footEraseAges={}, drawClearedFootCells={},
        loopCommand=false, currentColumn=24, areaDataOffset=0, loopDecisions=[],
        loopLeftGuard={}, loopBufferedColumns={}, loopCount=0, loopDrawActors=null,
        loopDrawPlants=[], loopDrawPlantFrames=0,
        subArea="main", hudTimeHidden=0,
        enemyCursor=0, enemyPage=0, enemyPageSelected=false, pendingGroupCount=0,
        pendingGroupX=0, pendingGroupY=0, activeDestPtr=0x65, activeDestPage=1,
        frenzy=false, frenzyTimer=0, frenzyCommands=[], frenzyCursor=0,
        hardQuestUnlocked=false
    };
    if("world84" in g) g.world84 = resetWorld; else g.world84 <- resetWorld;
    world84ReloadCastleAtPage(g, 0);
    resetPlayerForArea(g, 40, 80);
    g.player.grounded = true;
    g.player.entranceFalling = false;
    g.player.fallForce = 0x28;
    g.cameraX = 0.0; g.displayCameraX = 0.0; g.previousScrollAmount = 0.0;
    g.checkpointPage = 0;
    g.time = 400; g.displayTime = 400; g.gameTimerControl = 23; g.hurryActive = false;
    g.state = "playing"; g.stateTimer = 0.0;
    g.soundEvents.append("resume_music");
    return g;
}

function world84BridgePresent(g) {
    if(!("world84" in g)) return false;
    return g.world84.bridgeRight >= 288;
}

function world84TileTexture(g, tx, ty, tile) {
    if(world84Assets == null) loadWorld84Assets();
    if(!("world84" in g) || tx < 0 || tx >= g.areaWidth || ty < 2 || ty >= LEVEL_HEIGHT)
        return null;
    local row = ty - 2, meta = g.world84.metatiles[tx][row];
    if((tx*13+row) in g.world84.drawClearedFootCells) return null;
    if(meta == 0 || meta==0xC2) return null;
    if(meta==0x52 && tile==TILE_EMPTY) return null;
    if(meta==0x5f) {
        if(tile == TILE_USED) return world84Assets.usedBlockGrey;
        return null;
    }
    if(g.world84.drawAxeGone && meta == 0xC5) return null;
    if(g.world84.drawChainGone && meta == 0x0C) return null;
    if(meta == 0x89 && tx > g.world84.drawBridgeRight) return null;
    if((meta == 0xC1 || meta==0xC0) && tile == TILE_USED) return world84Assets.metatiles[0xC4];
    if(meta in world84Assets.questions) return world84Assets.questions[meta][g.displayColorPhase];
    return meta in world84Assets.metatiles ? world84Assets.metatiles[meta] : null;
}

function drawWorld84Background(g) {
    foreach(column,tiles in g.world84.loopLeftGuard) foreach(row,meta in tiles)
        if(meta!=0 && meta in world84Assets.metatiles)
            worldTexture(g,world84Assets.metatiles[meta],column*16.0,(row+2)*16.0,16,16);
    if(world84Assets==null) loadWorld84Assets();
    foreach(index,column in ROM_WORLD_8_4_RIGHT_GUARD) foreach(row,meta in column)
        if(meta!=0 && meta in world84Assets.metatiles)
            worldTexture(g,world84Assets.metatiles[meta],(g.areaWidth+index)*16.0,(row+2)*16.0,16,16);
    return null;
}

function world84OverlapPlayer(g, x, y, width, height) {
    local p = g.player;
    return !p.dead && overlaps(p.x + 3.0, p.y + 3.0, 10.0, p.height - 4.0,
                               x, y, width, height);
}

function world84FirebarPoint(bar, index) {
    if(index==0) return {x=bar.x,y=bar.y};
    local horizontalNibble = bar.spinHigh & 0x0F;
    if(horizontalNibble >= 9) horizontalNibble = 16 - horizontalNibble;
    local verticalNibble = (bar.spinHigh + 8) & 0x0F;
    if(verticalNibble >= 9) verticalNibble = 16 - verticalNibble;
    local offset = WORLD84_FIREBAR_OFFSETS[index-1];
    local horizontal = WORLD84_FIREBAR_POS[offset + horizontalNibble];
    local vertical = WORLD84_FIREBAR_POS[offset + verticalNibble];
    local mirror = WORLD84_FIREBAR_MIRROR[(bar.spinHigh >> 3) & 0x03];
    if((mirror & 0x01) == 0) horizontal = -horizontal;
    if((mirror & 0x02) == 0) vertical = -vertical;
    return {x = bar.x + horizontal, y = bar.y + vertical};
}

function world84ToggleBit(value, mask) {
    return (value & mask) != 0 ? value - mask : value + mask;
}

function world84TickFirebar(bar) {
    local low = bar.spinLow, high = bar.spinHigh;
    if(bar.spinDirection == 0) {
        low += bar.spinSpeed;
        if(low > 0xFF) { low = low & 0xFF; high += 1; }
    } else {
        low -= bar.spinSpeed;
        if(low < 0) { low = low & 0xFF; high -= 1; }
    }
    high = high & 0x1F;
    if(bar.id == 0x1F && high == 0x08) high += 1;
    if(bar.id == 0x1F && high == 0x18) high += 1;
    bar.spinLow = low;
    bar.spinHigh = high;
}

function world84NextFlameTimer(b) {
    local timer = WORLD84_FLAME_TIMERS[b.flameTimerCtrl & 0x07];
    b.flameTimerCtrl = (b.flameTimerCtrl + 1) & 0x07;
    return timer;
}

function world84SpawnBowserFlame(g, ambient=false) {
    local w=g.world84, b=w.bowser;
    if(b==null || b.defeated) return false;
    local slot=-1;
    for(local i=0;i<5;i+=1) if(w.firebarSlots[i]==null) {slot=i;break;}
    if(slot<0) return false;
    local lane=w.random[slot]&3, target=WORLD84_FLAME_Y[lane].tofloat();
    w.slotVerticalDummy[slot]=lane; w.slotXForce[slot]=0;
    local shot={kind="bowser_flame", x=ambient?g.cameraX+287.0:b.x-14.0, y=ambient?target:b.y+8.0,
        width=24.0, height=8.0, vx=-1.375, vy=0.0, targetY=target, active=true, slot=slot, fresh=true};
    shot.drawX <- shot.x; shot.drawY <- shot.y;
    w.projectiles.append(shot); w.firebarSlots[slot]=shot;
    emitSound(g,"bowser_fire"); return true;
}

function world84HurtBowser(g) {
    local b = g.world84.bowser;
    if(b == null || b.defeated) return;
    b.hp -= 1;
    if(b.hp <= 0) {
        b.defeated = true; b.fireDefeated=true; b.falling = true; b.vy = -2.0;
        emitSound(g, "bowser_fall");
        parityRecordEvent(g, "gameplay", "bowser_defeated");
    }
}

function updateWorld84Actors(g) {
    if(!("world84" in g) || g.area != "castle" || g.player.dead) return;
    if(g.state != "playing" && g.state != "pipeDown" && g.state != "areaExitEntrance") return;
    local w = g.world84, p = g.player;
    local frame = g.nesFrameCounter;
    w.loopDrawActors=null;
    if(w.loopDrawPlantFrames > 0) w.loopDrawPlantFrames -= 1;
    if(g.state == "playing" && w.hudTimeHidden > 0) w.hudTimeHidden -= 1;
    world84PrepareActorGraphics(g);
    if(g.state == "playing") world84ProcessLoopCommand(g);
    local feedback=((w.random[0]&2)^(w.random[1]&2))!=0?128:0;
    for(local i=0;i<7;i+=1) {
        local next=(w.random[i]&1)*128;
        w.random[i]=(w.random[i]>>1)|feedback; feedback=next;
    }
    local wasTransforming = w.wasTransforming;
    w.wasTransforming = p.transformFrames > 0;
    if(p.transformFrames > 0) {
        foreach(pod in w.podoboos) {pod.previousY=pod.y;pod.previousSpeed=pod.verticalSpeed;}
        return;
    }
    local intervalTick = !wasTransforming && g.intervalTimerControl == 20;
    if(g.state == "playing") {
        if(world84CheckAxeContact(g)) return;
        world84CheckAxeSides(g);
    }
    local actorCamera=g.cameraX;
    if(g.state == "playing" && p.nesXScroll>0 && !p.scrollSideCollisionTimer) {
        local position=p.previousX-g.cameraX;
        if(position>=80.0) {
            local scroll=p.nesXScroll;
            if(position<112.0 && scroll>=2) scroll-=1;
            actorCamera+=scroll;
        }
    }
    local parserBoundary=floor((actorCamera+303.0)/16.0)*16.0;
    if(g.vramAreaParserTask == 7 || g.vramAreaParserTask == 3) {
        local pCol = floor(g.cameraX / 32.0).tointeger() * 2 + (g.vramAreaParserTask == 7 ? 22 : 23);
        while(w.frenzyCursor < w.frenzyCommands.len() && w.frenzyCommands[w.frenzyCursor].column <= pCol) {
            w.frenzy = w.frenzyCommands[w.frenzyCursor].enabled;
            w.frenzyCursor += 1;
        }
    }
    world84UpdatePlants(g);

    if(w.frenzyTimer > 0) w.frenzyTimer -= 1;
    // Unified 5-slot stream consumption + frenzy spawning + slot-owned enemies
    for(local slot = 0; slot < 5; slot += 1) {
        local entry = w.firebarSlots[slot];
        if(entry == null) {
            if((g.vramAreaParserTask & 7) == 7) continue;
            if(world84ConsumeEnemyStream(g, slot, actorCamera)) continue;
            if(w.frenzy && w.frenzyTimer == 0) world84SpawnFlyingCheep(g, slot);
            continue;
        }
        if("stateRaw" in entry) {
            world84StepSlotEnemy(g, entry, slot, actorCamera, intervalTick);
            if(p.dead) return;
        }
    }
    // ROM $c150..$c162: slot 5 (PowerUp slot) still consumes row==14 pipe pointers when empty.
    if((g.vramAreaParserTask & 7) != 7) {
        local puActive = false;
        foreach(pu in g.powerups) if(pu.active) { puActive = true; break; }
        if(!puActive) world84ConsumeEnemyStream(g, 5, actorCamera);
    }

    if(w.ambientFlameTimer>0) w.ambientFlameTimer-=1;
    if(w.flameSourceX>=0.0 && w.flameSourceX<=parserBoundary && w.bowser!=null && !w.bowser.awake) {
        if(w.ambientFlameTimer<=0 && (g.vramAreaParserTask&7)!=7 && world84SpawnBowserFlame(g,true)) {
            w.ambientFlameTimer=world84NextFlameTimer(w.bowser)+16;
            w.projectiles[w.projectiles.len()-1].x=actorCamera+287.0;
        }
    }
    local b = w.bowser;
    if(b != null && b.awake) {
        if(b.defeated && !b.hidden) {
            b.y+=b.vy; b.vy+=0.125;
            if(b.y>=240.0) {b.hidden=true;b.falling=false;}
        }
        if(b.justSpawned) {
            b.justSpawned = false;
        } else if(!b.defeated) {
            if(b.jumpTimer>0) b.jumpTimer-=1;
            if((b.bodyControls & 0x80)==0) {
                b.feetTimer -= 1;
                if(b.feetTimer <= 0) {
                    b.feetTimer = 32;
                    b.feetFrame = 1 - b.feetFrame;
                    b.bodyControls = world84ToggleBit(b.bodyControls, 0x01);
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
                    if(b.x==b.originX) b.maxRange=[33,65,17,49][w.random[b.slot]&3];
                    local delta = b.x - b.originX;
                    b.x += b.movementSpeed;
                    delta = b.x - b.originX;
                    if(delta < 0) delta = -delta;
                    if(b.movingDir!=1 && delta >= b.maxRange)
                        b.movementSpeed = b.x > b.originX ? -1 : 1;
                }
            }
            if(b.jumpTimer>0) {
                if(b.jumpTimer==1) {
                    b.verticalY=b.y.tointeger()-1;
                    b.verticalSpeed=254; b.verticalForce=0;
                    b.y=b.verticalY.tofloat();
                }
            } else {
                world84ImposeGravity(b,15,2); b.y=b.verticalY.tofloat();
                // World 8 Bowser throws hammers while airborne on every 4th frame...
                if((frame & 3) == 0) world84SpawnBowserHammer(g, b);
                if(b.y>=128.0) b.jumpTimer=[33,65,17,49][w.random[b.slot]&3];
            }
            // ...AND ROM $d149..$d153: World 8 (WorldNumber==7) ALSO breathes fire!
            b.fireTimer -= 1;
            if(b.fireTimer <= 0) {
                b.fireTimer = 32;
                b.bodyControls = world84ToggleBit(b.bodyControls, 0x80);
                if((b.bodyControls & 0x80) == 0) {
                    b.fireTimer = world84NextFlameTimer(b) - 16;
                    world84SpawnBowserFlame(g);
                }
            }
            if(g.state == "playing" && world84BowserHitsPlayer(g,b)) {
                hurtPlayer(g, {kind="bowser", x=b.x});
                if(p.dead) return;
            }
        }
        foreach(ball in g.fireballs) {
            if(!ball.active || ball.exploding) continue;
            if(overlaps(ball.x, ball.y, ball.width, ball.height,
                        b.x + 2.0, b.y + 2.0, 28.0, 30.0)) {
                explodeFireball(ball);
                world84HurtBowser(g);
            }
        }
    }

    for(local index = w.projectiles.len() - 1; index >= 0; index -= 1) {
        local shot = w.projectiles[index];
        if(shot.fresh) {shot.fresh=false; continue;}
        shot.x += shot.vx;
        w.slotXForce[shot.slot]=((shot.x-floor(shot.x))*256).tointeger();
        if(shot.y < shot.targetY) shot.y += 1.0;
        else if(shot.y > shot.targetY) shot.y -= 1.0;
        if(g.state == "playing" && world84FlameHitsPlayer(g,shot)) {
            shot.active = false;
            hurtPlayer(g, {kind="bowser_flame", x=shot.x});
            if(p.dead) return;
        }
        if(floor(shot.x) < actorCamera - 72.0) shot.active = false;
        if(!shot.active) {w.firebarSlots[shot.slot]=null; w.projectiles.remove(index);}
    }

    foreach(index,pod in w.podoboos) {
        if(pod.retired) continue;
        if("fresh" in pod && pod.fresh) { pod.fresh = false; continue; }
        if(pod.x<actorCamera-73.0) {
            world84ImposeGravity(pod,28,3); pod.y=pod.verticalY.tofloat();
            pod.retired=true;
            if(pod.slot>=0) {
                w.firebarSlots[pod.slot]=null;
                w.firebarSlotHigh[pod.slot]=pod.verticalSpeed;
                w.slotVerticalDummy[pod.slot]=pod.verticalDummy;
            }
            continue;
        }
        pod.previousY=pod.y; pod.previousSpeed=pod.verticalSpeed;
        if(intervalTick && pod.timer>0) pod.timer-=1;
        if(pod.timer==0) {
            local random=w.random[(pod.slot+1)%7];
            pod.verticalY=258; pod.verticalSpeed=249; pod.verticalForce=random|128;
            pod.timer=(random&15)|6;
        }
        world84ImposeGravity(pod,28,3); pod.y=pod.verticalY.tofloat();
        if(g.state == "playing" && pod.y<240.0 && (g.nesFrameCounter&1)==0 && world84OverlapPlayer(g,pod.x+2.0,pod.y+8.0,12.0,16.0)) {
            hurtPlayer(g,{kind="podoboo",x=pod.x}); if(p.dead) return;
        }
    }
    updateWorld84Platforms(g,actorCamera);
    world84UpdateHammers(g,actorCamera);
}

function world84RemoveBridgeSection(g) {
    local w = g.world84;
    if(w.bridgeOffset >= 15) return false;
    local offset = w.bridgeOffset;
    if(offset == 0) {
        w.axeGone = true;
    } else if(offset == 1) {
        w.chainGone = true;
    } else {
        local column = 300 - (offset - 2);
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

function updateWorld84Transition(g) {
    if(!("world84" in g)) return false;
    if(g.input.resetQueued && ["world84Axe","world84VictoryWalk","world84Rescue",
            "world84EndWorld","worldComplete"].find(g.state)!=null) {
        resetRound(g);
        return true;
    }
    local w = g.world84, p = g.player;
    local ending=["world84Axe","world84VictoryWalk","world84Rescue","world84EndWorld","worldComplete"].find(g.state)!=null;
    if(ending) {
        world84PrepareActorGraphics(g);
        g.displayCameraX=g.cameraX;
        if(g.colorPhasePending && g.vramBufferAddrCtrl!=6) {
            g.displayColorPhase=g.pendingColorPhase; g.colorPhasePending=false;
        }
        g.vramBufferAddrCtrl=0;
        w.interval-=1;
        if(w.interval<0) {
            w.interval=20;
            if(w.worldEndTimer>0) w.worldEndTimer-=1;
        }
    }
    if(g.state == "world84Axe") {
        w.stateFrames+=1;
        local b=w.bowser;
        if(w.victoryTask==1) {
            w.destinationPage=floor((g.cameraX+255.0)/256.0).tointeger()+1;
            w.retainer = {x = w.destinationPage * 256.0 + 144.0, y = 184.0, width = 16.0, height = 24.0};
            emitSound(g,"castle_clear"); w.clearStarted=true;
            w.victoryTask=2; g.state="world84VictoryWalk"; w.stateFrames=0;
            return true;
        }
        if(b==null || b.hidden || b.fireDefeated || (b.defeated && !b.falling) || (b.defeated && b.y>=224.0)) {
            if(b!=null) {b.hidden=true; b.falling=false;}
            w.victoryTask=1;
            g.soundEvents.append("silence_music"); parityRecordEvent(g,"music","silence");
            w.firebarSlots=array(5,null); w.projectiles=[]; w.hammers=array(9,null); w.preparedHammers=[]; w.displayHammers=[];
            foreach(bar in w.firebars) bar.retired=true;
            foreach(pod in w.podoboos) {pod.retired=true; pod.awake=false;}
            return true;
        }
        if(b.defeated) {
            world84ImposeGravity(b,15,2); b.y=b.verticalY.tofloat();
            return true;
        }
        b.feetTimer-=1;
        if(b.feetTimer==0) {
            b.feetTimer=4; b.bodyControls=world84ToggleBit(b.bodyControls,1);
            world84RemoveBridgeSection(g);
            if(w.bridgeOffset==15) {
                b.defeated=true; b.falling=true;
                b.verticalY=b.y.tointeger(); b.verticalSpeed=0; b.verticalForce=0;
                emitSound(g,"bowser_fall"); parityRecordEvent(g,"sound","bowser_fall");
            }
        }
        return true;
    }
    if(g.state == "world84VictoryWalk") {
        w.stateFrames+=1;
        local walking=floor(p.x/256.0).tointeger()!=w.destinationPage || (p.x.tointeger()&255)<96;
        local savedInput=g.input;
        g.input=clone savedInput;
        g.input.left=false; g.input.right=walking; g.input.run=false; g.input.runDown=false;
        g.input.jumpDown=false; g.input.jumpQueued=false; g.input.fireQueued=false;
        updatePlayer(g,FIXED_DT); g.input=savedInput;
        world84CheckAxeContact(g);
        local scrolling=floor(g.cameraX/256.0).tointeger()!=w.destinationPage;
        g.displayCameraX=g.cameraX; g.previousScrollAmount=0;
        if(scrolling) {
            w.scrollFraction+=128;
            local amount=1+(w.scrollFraction>>8); w.scrollFraction=w.scrollFraction&255;
            g.cameraX+=amount; g.previousScrollAmount=amount;
            updateVramAreaParserScheduler(g);
        }
        if(g.state=="world84VictoryWalk" && !walking && !scrolling) {
            w.rescued=true; w.victoryTask=3; g.state="world84Rescue"; w.stateFrames=0;
            parityRecordEvent(g,"gameplay","mushroom_retainer_saved");
        }
        return true;
    }
    if(g.state == "world84Rescue") {
        w.stateFrames += 1;
        p.nesXSpeed = 0; p.vx = 0.0; p.grounded = true;
        // ROM $83f6..$8460 PrintVictoryMessages for WorldNumber == 7 (World 8):
        if(w.secondaryMsgCounter == 0) {
            if(w.primaryMsgCounter == 0) {
                g.vramBufferAddrCtrl = 12; // THANK YOU MARIO!
            } else if(w.primaryMsgCounter == 3) {
                emitSound(g, "victory"); // EventMusicQueue = $04
                g.vramBufferAddrCtrl = 15; // YOUR QUEST IS OVER.
            } else if(w.primaryMsgCounter == 4) {
                g.vramBufferAddrCtrl = 16; // WE PRESENT YOU A NEW QUEST.
            } else if(w.primaryMsgCounter == 5) {
                g.vramBufferAddrCtrl = 17; // PUSH BUTTON B
            } else if(w.primaryMsgCounter == 6) {
                g.vramBufferAddrCtrl = 18; // TO SELECT A WORLD
            }
        }
        w.secondaryMsgCounter += 4;
        if(w.secondaryMsgCounter > 255) {
            w.secondaryMsgCounter = w.secondaryMsgCounter & 255;
            w.primaryMsgCounter += 1;
        }
        if(w.primaryMsgCounter >= 7) {
            w.worldEndTimer = 6;
            w.victoryTask = 4;
            g.state = "world84EndWorld";
            w.stateFrames = 0;
        }
        return true;
    }
    if(g.state == "world84EndWorld") {
        w.stateFrames += 1;
        p.nesXSpeed = 0; p.vx = 0.0; p.grounded = true;
        // ROM $8461..$849e PlayerEndWorld for World 8:
        // Waits for WorldEndTimer == 0, then unlocks HardWorldFlag ($07fc) on B/Start press.
        if(w.worldEndTimer == 0 && (g.input.runDown || g.input.startQueued)) {
            w.hardQuestUnlocked = true;
            g.hardWorldFlag = true;
            g.primaryHardMode = true;
            g.selectedWorld = 1;
            w.completeFrames += 1;
            if(!parityIsEnabled()) beginTitleReturn(g);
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

function world84DrawText(g, text, x, y) {
    local roomPage = floor(g.world84.retainer.x / 256.0) * 256.0;
    local baseX = roomPage + x - visualCameraX(g);
    for(local i = 0; i < text.len(); i += 1) {
        local ch = text[i];
        local drawX = baseX + i * 8.0;
        if(ch == 46) {
            screenTexture(world84Assets.glyphPeriod, drawX, y, 8.0, 8.0);
            continue;
        }
        local glyph = 0x24;
        if(ch >= 65 && ch <= 90) glyph = ch - 65 + 0x0A;
        else if(ch >= 48 && ch <= 57) glyph = ch - 48;
        else if(ch == 33) glyph = 0x2B;
        else if(ch == 45) glyph = 0x28;
        screenTexture(assets.hudFont[glyph], drawX, y, 8.0, 8.0);
    }
}

function drawWorld84Actors(g, behind) {
    if(world84Assets == null) loadWorld84Assets();
    if(!("world84" in g) || world84Assets == null) return;
    if(g.area == "water") {
        if(behind && "world84Water" in g) {
            local plant = g.world84Water.plant;
            if(plant != null && plant.active) {
                oamBase = world84WaterOamOffset(g, 0x30 + plant.slot * 24);
                screenOamTexture(world84Assets.plants[plant.displayGfxFrame],
                    plant.x - visualCameraX(g), plant.displayY + 1.0, 16.0, 24.0);
            }
        }
        return;
    }
    if(g.area != "castle") return;
    local w = g.world84;
    if(w.loopDrawActors!=null) w=w.loopDrawActors;
    if(w.drawAllHidden) return;
    if(behind) {
        if("loopDrawPlantFrames" in g.world84 && g.world84.loopDrawPlantFrames > 0) {
            foreach(plant in g.world84.loopDrawPlants) {
                oamBase=world84OamOffset(g,plant.slot);
                local pose = g.world84.loopDrawPlantFrames >= 2 ? plant.pose0 : plant.pose1;
                screenOamTexture(world84Assets.plants[pose],plant.x-visualCameraX(g),plant.y+1,16,24);
            }
        }
        foreach(plant in g.plants) if(plant.active && !("displayHidden" in plant && plant.displayHidden)) {
            oamBase=world84OamOffset(g,plant.slot);
            local pose="displayGfxFrame" in plant?plant.displayGfxFrame:0;
            screenOamTexture(world84Assets.plants[pose],plant.x-visualCameraX(g),plant.displayY+1,16,24);
        }
        return;
    }
    if(w.retainer != null && !("hideRetainer" in w && w.hideRetainer))
        worldTexture(g, world84Assets.peach, w.retainer.x, w.retainer.y + 1.0, 16.0, 24.0);
    local fireFrame=(g.nesFrameCounter+254)&255;
    local fireTexture = (fireFrame&8)!=0?world84Assets.firebarFlipped[(fireFrame>>2)&1]:world84Assets.firebar[(fireFrame>>2)&1];
    if(w.drawGameplay) foreach(bar in w.firebars) {
        if(!bar.awake || bar.retired || bar.x<=visualCameraX(g) || bar.x>visualCameraX(g)+255.0) continue;
        local drawBar=clone bar; drawBar.spinHigh=bar.drawSpinHigh;
        for(local index = 0; index < bar.length; index += 1) {
            local point = world84FirebarPoint(drawBar, index);
            oamBase=index>=6 && bar.duplicateSlot>=0?world84OamOffset(g,bar.duplicateSlot)+(index-6)*4:world84OamOffset(g,bar.slot)+index*4;
            local screenX=point.x-visualCameraX(g);
            if(screenX>=0 && screenX<256)
                screenOamTexture(fireTexture,screenX,point.y+1.0,8.0,8.0,1);
        }
    }
    if(w.drawGameplay) foreach(platform in g.platforms) {
        if(!platform.awake || platform.retired) continue;
        local ys=(platform.id==0x28 || platform.id==0x29)?[platform.previousY]:
            [platform.drawY,(platform.drawY+128.0)%256.0];
        foreach(row,y in ys) if(y>=32.0 && y<240.0) for(local x=0.0;x<platform.width;x+=8.0) {
            oamBase=world84OamOffset(g,platform.slot)+row*12+(x/8).tointeger()*4;
            screenOamTexture(world84Assets.platform,platform.previousX+x-visualCameraX(g),y+1.0,8.0,8.0);
        }
    }
    world84DrawSlotEnemies(g);
    local b = w.bowser;
    if(b != null && b.awake && !b.drawHidden) {
        local right=(b.drawMovingDir&1)!=0;
        local pose=((b.drawControls & 0x80)!=0?2:0)+(b.drawControls & 1);
        local facing=((b.drawMovingDir&2)!=0?"left":"right")+(w.bowserPaletteReady?"":"castle");
        oamBase=world84OamOffset(g,b.slot);
        screenOamTexture(world84Assets.bowserHalves["front"+facing][pose],b.drawX-visualCameraX(g),b.drawY+1,16,24);
        oamBase=world84OamOffset(g,b.rearSlot);
        screenOamTexture(world84Assets.bowserHalves["rear"+facing][pose],b.drawX+(right?-16:16)-visualCameraX(g),b.drawY+9,16,24);
    }
    if(w.drawGameplay) foreach(shot in w.projectiles) {
        oamBase=world84OamOffset(g,shot.slot);
        screenOamTexture((fireFrame&2)!=0?world84Assets.bowserFlameFlipped:world84Assets.bowserFlame,floor(shot.drawX)-visualCameraX(g),floor(shot.drawY)+1.0,24.0,8.0);
    }
    if(w.drawGameplay) foreach(pod in w.podoboos) if(pod.awake && !pod.retired && pod.drawY<240.0) {
        world84CollectPodobooBlankRow(g,pod);
        oamBase=world84OamOffset(g,pod.slot)+8;
        screenOamTexture(pod.drawSpeed<128?world84Assets.podobooDown:world84Assets.podoboo,
            pod.x-visualCameraX(g),pod.drawY+9.0,16.0,16.0);
    }
    if(w.drawGameplay) world84DrawHammers(g);
    if(g.state == "world84Rescue" || g.state == "world84EndWorld" || g.state == "worldComplete") {
        // Each VRAM buffer write becomes visible on the frame AFTER VRAM_Buffer_AddrCtrl is queued.
        if(g.state != "world84Rescue" || w.stateFrames >= 2)
            world84DrawText(g, isLuigiActive(g) ? "THANK YOU LUIGI!" : "THANK YOU MARIO!", 64.0, 80.0);
        if(w.primaryMsgCounter > 3 || (w.primaryMsgCounter == 3 && w.secondaryMsgCounter >= 8))
            world84DrawText(g, "YOUR QUEST IS OVER.", 56.0, 104.0);
        if(w.primaryMsgCounter > 4 || (w.primaryMsgCounter == 4 && w.secondaryMsgCounter >= 8))
            world84DrawText(g, "WE PRESENT YOU A NEW QUEST.", 24.0, 120.0);
        if(w.primaryMsgCounter > 5 || (w.primaryMsgCounter == 5 && w.secondaryMsgCounter >= 8))
            world84DrawText(g, "PUSH BUTTON B", 80.0, 144.0);
        if(w.primaryMsgCounter > 6 || (w.primaryMsgCounter == 6 && w.secondaryMsgCounter >= 8))
            world84DrawText(g, "TO SELECT A WORLD", 64.0, 160.0);
    }
}

function isWorld84(g) {return g.world==8 && g.level==4;}

function updateWorld84DeathReload(g) {
    g.deathReloadFrames+=1;
    if(g.deathReloadFrames==1) {
        g.checkpointPage=0; g.lives-=1;
        if(g.lives<=0) {g.lives=0; g.state="gameOver"; g.player.dead=false;
            emitSound(g,"game_over"); return;}
    }
    if(g.deathReloadFrames>=166) startLevel(g,8,4,true);
}

function world84ImposeDropGravity(actor) {
    local forceBefore=actor.verticalForce;
    local dummySum=actor.verticalDummy+forceBefore;
    local yCarry=dummySum>>8;
    actor.verticalDummy=dummySum&0xff;
    local forceSum=forceBefore+0x7f;
    local speedCarry=forceSum>>8;
    actor.verticalY+=world13SignedByte(actor.verticalSpeed)+yCarry;
    actor.verticalForce=forceSum&0xff;
    actor.verticalSpeed=(actor.verticalSpeed+speedCarry)&0xff;
    if(world13SignedByte(actor.verticalSpeed)>=2 && actor.verticalForce>=0x80) {
        actor.verticalSpeed=2;
        actor.verticalForce=0;
    }
}

function updateWorld84Platforms(g,actorCamera) {
    foreach(platform in g.platforms) {
        if(platform.retired) continue;
        if("fresh" in platform && platform.fresh) { platform.fresh = false; continue; }
        local oldX=platform.x, oldY=platform.y;
        platform.previousX=oldX; platform.previousY=oldY;
        if(platform.id==0x28) {
            if((g.nesFrameCounter&3)==0) {
                if((platform.primaryCounter&1)==0) {
                    if(platform.secondaryCounter==14) platform.primaryCounter+=1;
                    else platform.secondaryCounter+=1;
                } else {
                    if(platform.secondaryCounter==0) platform.primaryCounter+=1;
                    else platform.secondaryCounter-=1;
                }
            }
            local speed=platform.secondaryCounter;
            if((platform.primaryCounter&2)==0) speed=-speed;
            platform.fraction+=speed/16.0;
            local dx=floor(platform.fraction);
            platform.fraction-=dx; platform.x+=dx;
            g.world84.slotXForce[platform.slot]=(platform.fraction*256).tointeger();
            world84PlatformCollision(g,platform,oldX,oldY,platform.x,platform.y);
        }
        if(platform.x<actorCamera-72.0) {
            platform.retired=true;
            if(platform.slot>=0) {
                g.world84.firebarSlots[platform.slot]=null;
                g.world84.firebarSlotHigh[platform.slot]=0;
            }
        }
    }
}

function world84PlatformCollision(g,platform,oldX,oldY,newX,newY) {
    local p=g.player;
    local canonicalY=p.big&&!p.crouching?p.y:p.y-16.0;
    if(canonicalY<0.0 || canonicalY>=208.0 || p.dead || oldY<32.0) return;
    local left=p.x+(p.big&&!p.crouching?2.0:3.0), right=p.x+(p.big&&!p.crouching?14.0:13.0);
    local top=canonicalY+(p.big&&!p.crouching?8.0:20.0), bottom=canonicalY+32.0;
    local height=13.0;
    if(right<oldX || left>oldX+platform.width || bottom<oldY || top>oldY+height) return;
    local headDifference=oldY+height-top;
    if(headDifference>=0 && headDifference<4.0 && p.nesYSpeed<0) p.nesYSpeed=1;
    local feetDifference=bottom-oldY;
    if(feetDifference>=0.0 && feetDifference<6.0 && p.nesYSpeed>=0) {
        p.x+=newX-oldX; p.pendingPlatformXScroll+=(newX-oldX).tointeger();
        p.y=newY-p.height; p.grounded=true; p.entranceFalling=false;
        p.vy=0.0; p.nesYSpeed=0; p.nesYMoveForce=0;
        return;
    }
    if(right-oldX>=0.0 && right-oldX<8.0) impedePlayerMove(g,p,1);
    else if(oldX+platform.width-left-1.0>=0.0 && oldX+platform.width-left-1.0<9.0) impedePlayerMove(g,p,2);
}

function world84FlameHitsPlayer(g,shot) {
    local p=g.player;
    if(p.dead || (g.nesFrameCounter&1)!=0) return false;
    local cx=("world42CollisionX" in p)?p.world42CollisionX:p.x;
    local cy=("world42CollisionY" in p)?p.world42CollisionY:p.y;
    local big=p.big&&!p.crouching, canonicalY=floor(big?cy:cy-16.0);
    local left=floor(cx)+(big?2.0:3.0), right=floor(cx)+(big?14.0:13.0);
    local top=canonicalY+(big?8.0:20.0), bottom=canonicalY+32.0;
    local sx=floor(shot.x), sy=floor(shot.y);
    return right>=sx+6.0 && left<=sx+10.0 &&
        bottom>=sy+4.0 && top<=sy+8.0;
}

function world84BowserHitsPlayer(g,b) {
    if((g.nesFrameCounter&1)!=0) return false;
    local p=g.player, big=p.big&&!p.crouching, canonicalY=big?p.y:p.y-16.0;
    local left=p.x+(big?2.0:3.0), right=p.x+(big?14.0:13.0);
    local top=canonicalY+(big?8.0:20.0), bottom=canonicalY+32.0;
    foreach(rear in [false,true]) {
        local x=b.x+(rear?((b.movingDir&1)!=0?-16.0:16.0):0.0);
        local y=b.y+(rear?8.0:0.0);
        if(right>=x && left<=x+16.0 && bottom>=y+2.0 && top<=y+21.0) return true;
    }
    return false;
}

function world84RomMode(g) {
    if(g.state=="playing") return {oper_mode=1,oper_mode_task=3,game_engine_subroutine=g.player.dead?11:8};
    if(["world84Axe","world84VictoryWalk","world84Rescue","world84EndWorld","worldComplete"].find(g.state)!=null)
        return {oper_mode=2,oper_mode_task=g.world84.victoryTask,game_engine_subroutine=8};
    return null;
}

function world84ImposeGravity(actor,amount,maxSpeed) {
    local sum=actor.verticalDummy+actor.verticalForce;
    actor.verticalDummy=sum&255;
    actor.verticalY+=world13SignedByte(actor.verticalSpeed)+(sum>>8);
    sum=actor.verticalForce+amount;
    actor.verticalForce=sum&255; actor.verticalSpeed=(actor.verticalSpeed+(sum>>8))&255;
    if(((actor.verticalSpeed-maxSpeed)&128)==0 && actor.verticalForce>=128) {
        actor.verticalSpeed=maxSpeed; actor.verticalForce=0;
    }
}

function world84CheckAxeSides(g) {
    local p=g.player, w=g.world84;
    local canonicalY=p.big&&!p.crouching?p.y:p.y-16.0;
    foreach(side in [0,1]) foreach(offset in (p.big&&!p.crouching?[8.0,24.0]:[24.0])) {
        if(canonicalY<(offset==8.0?32.0:8.0) || canonicalY>=(offset==8.0?228.0:208.0)) continue;
        local x=floor((p.x+(side==0?2.0:13.0))/16.0).tointeger();
        local row=floor((canonicalY+offset)/16.0).tointeger()-2;
        if(x<0 || x>=w.metatiles.len() || row<0 || row>=13) continue;
        if(w.metatiles[x][row]==0xc5 && !(x*13+row in w.clearedFootCells)) {
            impedePlayerMove(g,p,side==0?2:1); return;
        }
    }
}

function world84CheckAxeContact(g) {
    local w=g.world84, p=g.player;
    local row=floor((p.y+p.height)/16.0).tointeger()-2;
    if(p.nesYSpeed<0 || row<0 || row>=13) return false;
    local left=floor((p.x+3.0)/16.0).tointeger(), right=floor((p.x+12.0)/16.0).tointeger();
    if(left<0 || right>=g.areaWidth) return false;
    local leftKey=left*13+row, rightKey=right*13+row;
    local a=leftKey in w.clearedFootCells?0:w.metatiles[left][row];
    local b=rightKey in w.clearedFootCells?0:w.metatiles[right][row];
    if((a!=0?a:b)!=0xC5) return false;
    w.clearedFootCells[rightKey] <- true;
    if(!(rightKey in w.footEraseAges)) w.footEraseAges[rightKey] <- 0;
    g.vramBufferAddrCtrl=6;
    local firstContact=g.state=="playing";
    g.state="world84Axe"; w.victoryTask=0; w.stateFrames=0;
    p.nesXSpeed=24; p.vx=p.nesXSpeed/16.0*NES_FRAME_RATE;
    if(firstContact) {
        foreach(platform in g.platforms) {platform.previousX=platform.x; platform.previousY=platform.y;}
        parityRecordEvent(g,"gameplay","axe_touched");
    }
    return true;
}

function parseWorld84AreaColumn(g,task) {
    if(g.area != "castle") return;
    if(task==4 || task==0) g.world84.currentColumn+=1;
    if(task==7) g.world84.parserColumn=floor(g.cameraX/32.0).tointeger()*2+22;
    if(task!=7 && task!=3) return;
    local column=g.world84.parserColumn+(task==3?1:0);
    foreach(plant in g.plants) if(!plant.awake && !plant.retired && (plant.x-8)/16==column) {
        plant.retired=true;
        for(local slot=0;slot<5;slot+=1) if(g.world84.firebarSlots[slot]==null) {
            plant.slot=slot; plant.awake=true; plant.active=true; plant.retired=false;
            g.world84.firebarSlots[slot]=plant; break;
        }
    }
    if(column==52 || column==126 || column==227)
        g.world84.loopCommand=true;
    if(column in g.world84.loopBufferedColumns) {
        delete g.world84.loopBufferedColumns[column];
        g.world84.metatiles[column]=clone ROM_WORLD_8_4_METATILES[column];
        foreach(row,meta in g.world84.metatiles[column]) setTile(g,column,row+2,world84TileForMeta(meta));
    }
    if(column==g.world84.axeX/16.0) g.vramBufferAddrCtrl=8;
    if(g.world84.scrollLockColumns.find(column)!=null)
        g.world84.scrollLocked=!g.world84.scrollLocked;
}

function world84ConsumeTimerPresentation(g, secondarySelected, discardPrimary) {
    local w=g.world84;
    if(discardPrimary) w.bowserPaletteReady=true;
    if(!("timerPacketValue" in w)) {
        w.timerPacketValue <- null; w.timerLastValue <- g.displayTime;
    }
    if(g.time!=w.timerLastValue) {
        w.timerLastValue=g.time; w.timerPacketValue=g.time;
    }
    if(discardPrimary) w.timerPacketValue=null;
    else if(!secondarySelected && w.timerPacketValue!=null) {
        g.displayTime=w.timerPacketValue; w.timerPacketValue=null;
    }
}

function world84PrepareActorGraphics(g) {
    local w=g.world84, b=w.bowser;
    foreach(key,age in w.footEraseAges) {
        w.footEraseAges[key]=age+1;
        w.drawClearedFootCells[key] <- true;
    }
    w.oamPhase=(w.oamPhase+1)%3; w.drawGameplay=g.state=="playing" || g.state=="pipeDown" || g.state=="areaExitEntrance";
    w.drawAllHidden=g.state=="world84Axe" && w.stateFrames==0 && !w.clearStarted;
    w.drawBridgeRight=w.bridgeRight; w.drawAxeGone=w.axeGone; w.drawChainGone=w.chainGone;
    foreach(bar in w.firebars) bar.drawSpinHigh=bar.spinHigh;
    if(b!=null) {b.drawX=b.x; b.drawY=b.y; b.drawMovingDir=b.movingDir; b.drawControls=b.bodyControls; b.drawHidden=b.hidden;}
    foreach(pod in w.podoboos) {pod.drawY=pod.previousY; pod.drawSpeed=pod.previousSpeed;}
    foreach(shot in w.projectiles) {shot.drawX=shot.x; shot.drawY=shot.y;}
    foreach(platform in g.platforms) platform.drawY=platform.previousY;
    w.displayHammers = w.preparedHammers;
    if("erasedDrawActors" in w && w.erasedDrawActors.len() > 0) {
        for(local i = w.erasedDrawActors.len() - 1; i >= 0; i -= 1) {
            w.erasedDrawActors[i].frames -= 1;
            if(w.erasedDrawActors[i].frames <= 0) w.erasedDrawActors.remove(i);
        }
    }
}

function world84OamOffset(g,slot) {
    local offsets=[0,0x58,0xa0]; local value=0x30+slot*24+offsets[(g.world84.oamPhase+2)%3];
    return value>=256?(value+0x28)&255:value;
}

function world84ProcessLoopCommand(g) {
    local w=g.world84;
    if(!w.loopCommand || (w.currentColumn&15)!=0 || (g.vramAreaParserTask&7)==7) return false;
    local free=false; foreach(slot in w.firebarSlots) if(slot==null) free=true;
    if(!free) return false;
    local page=w.currentColumn>>4;
    if(!(page in WORLD84_LOOP_PAGES)) return false;
    local p=g.player, canonicalY=(p.big&&!p.crouching?p.y:p.y-16).tointeger()&255;
    local correct=canonicalY==WORLD84_LOOP_PAGES[page] && p.grounded;
    local decision={page=page,y=canonicalY,grounded=p.grounded,correct=correct,rewound=!correct};
    w.loopDecisions.append(decision);
    w.loopCommand=false;
    if(correct) return true;
    local oldDraw=clone w;
    foreach(key in ["firebars","projectiles","podoboos"]) {
        oldDraw[key]=[];
        foreach(actor in w[key]) {
            local draw=clone actor; draw.x-=1024.0;
            if("drawX" in draw) draw.drawX-=1024.0;
            oldDraw[key].append(draw);
        }
    }
    oldDraw.firebarSlots=array(5,null);
    for(local s=0;s<5;s+=1) if(w.firebarSlots[s]!=null && ("stateRaw" in w.firebarSlots[s])) {
        local d=clone w.firebarSlots[s]; d.displayX-=1024.0; oldDraw.firebarSlots[s]=d;
    }
    if(w.bowser!=null) {oldDraw.bowser=clone w.bowser; oldDraw.bowser.drawX-=1024.0;}
    if(w.retainer!=null) {oldDraw.retainer=clone w.retainer; oldDraw.retainer.x-=1024.0;}
    w.loopDrawActors=oldDraw;
    w.loopDrawPlants = [];
    foreach(plant in g.plants) if(plant.active) {
        w.loopDrawPlants.append({
            slot = plant.slot,
            x = plant.x - 1024.0,
            y = "previousY" in plant ? plant.previousY : plant.y,
            pose0 = "preparedGfxFrame" in plant ? plant.preparedGfxFrame : 0,
            pose1 = ((g.nesFrameCounter & 8) == 0) ? 1 : 0
        });
    }
    w.loopDrawPlantFrames = w.loopDrawPlants.len() > 0 ? 2 : 0;
    local retained={};
    for(local column=w.currentColumn-32;column<w.currentColumn;column+=1)
        if(column>=0 && column<w.metatiles.len()) retained[column-64] <- clone w.metatiles[column];
    w.loopLeftGuard={}; w.loopBufferedColumns={}; w.loopCount+=1;
    foreach(column,tiles in retained) {
        if(column<0) w.loopLeftGuard[column] <- tiles;
        else {
            w.metatiles[column]=tiles; w.loopBufferedColumns[column] <- true;
            foreach(row,meta in tiles) setTile(g,column,row+2,world84TileForMeta(meta));
        }
    }
    p.x-=1024.0; p.previousX-=1024.0;
    g.cameraX-=1024.0; g.displayCameraX-=1024.0;
    w.currentColumn-=64; w.parserColumn-=64;
    w.firebarSlots=array(5,null); w.projectiles=[]; w.flames=[]; w.podoboos=[];
    w.hammers=array(9,null); w.preparedHammers=[];
    w.erasedDrawActors <- [];
    g.platforms=[];
    local savedDestPtr = w.activeDestPtr, savedDestPage = w.activeDestPage;
    world84InitializePlants(g);
    w.enemyCursor = 0; w.enemyPage = 0; w.enemyPageSelected = false;
    w.activeDestPtr = savedDestPtr;
    w.activeDestPage = savedDestPage;
    w.frenzy = false; w.frenzyTimer = 0; w.frenzyCursor = 0;
    while(w.frenzyCursor < w.frenzyCommands.len() && w.frenzyCommands[w.frenzyCursor].column < w.currentColumn) {
        w.frenzy = w.frenzyCommands[w.frenzyCursor].enabled; w.frenzyCursor += 1;
    }
    return true;
}

function world84InitializePlants(g) {
    g.plants=[];
    foreach(x,column in ROM_WORLD_8_4_METATILES) foreach(row,meta in column)
        if(meta==0x10 || meta==0x12) g.plants.append({kind="plant", id=0x0d, x=x*16.0+8,y=(row+2)*16.0,
            baseY=(row+2)*16.0,displayY=(row+2)*16.0,direction=1,moving=false,timer=0,
            active=false,awake=false,retired=false,slot=-1});
}

function world84UpdatePlants(g) {
    local p=g.player;
    local leftBound=world21PlantLeftBound(g.cameraX);
    foreach(plant in g.plants) if(plant.awake && (!plant.active || floor(plant.x)<leftBound)) {
        if(plant.slot>=0) {
            g.world84.slotYSpeeds[plant.slot]=plant.moving?1:0;
            g.world84.slotYForces[plant.slot]=plant.baseY.tointeger()&255;
            g.world84.slotVerticalDummy[plant.slot]=(plant.baseY.tointeger()-24)&255;
            g.world84.firebarSlots[plant.slot]=null;
        }
        plant.active=false; plant.slot=-1; plant.retired=true;
    }
    foreach(plant in g.plants) {
        if(!plant.active) continue;
        plant.displayY <- "previousY" in plant?plant.previousY:plant.y;
        plant.previousY <- plant.y;
        local wasWaiting=plant.timer>0;
        if(!p.dead && wasWaiting) plant.timer-=1;
        // ROM $e89b EnemyGfxHandler checks EnemyFrameTimer AFTER NMI DecTimers and BEFORE MovePiranhaPlant.
        plant.displayHidden <- "preparedHidden" in plant ? plant.preparedHidden : false;
        plant.preparedHidden <- (plant.direction > 0 && plant.timer > 0);
        if(p.dead) continue;
        if(!wasWaiting || plant.timer==0) {
            if(!plant.moving) {
                local distance=abs(floor(p.x).tointeger()-plant.x.tointeger()) & 255;
                if(plant.direction>0 && distance<33) continue;
                plant.direction=-plant.direction; plant.moving=true;
            }
            if((g.nesFrameCounter&1)!=0) {
                local target=plant.direction<0?plant.baseY-24:plant.baseY;
                plant.y=clampValue(plant.y+plant.direction,plant.baseY-24,plant.baseY);
                if(plant.y==target) {
                    plant.moving=false; plant.timer=64;
                }
            }
        }
        foreach(ball in g.fireballs) {
            if(ball.active && !ball.exploding && overlaps(ball.x,ball.y,ball.width,ball.height,
                plant.x+3,plant.y+1,10,22)) {
                plant.active=false; g.score+=200; explodeFireball(ball); emitSound(g,"kick");
            }
        }
        local tall=p.big && !p.crouching;
        local cx=("world42CollisionX" in p)?p.world42CollisionX:p.x;
        local cy=("world42CollisionY" in p)?p.world42CollisionY:p.y;
        local touchingPlant=g.state=="playing" && (g.nesFrameCounter&1)==0 && overlaps(
            floor(cx)+(tall?2:3),floor(cy)+(tall?8:4),tall?13:11,tall?25:13,
            floor(plant.x)+3,floor(plant.y)+14,11,7);
        if(plant.active && plant.y<plant.baseY && !p.dead && touchingPlant) {
            if(p.starTimer>0) {plant.active=false; g.score+=200;}
            else hurtPlayer(g);
        }
    }
    foreach(plant in g.plants) if(plant.active) {
        plant.displayGfxFrame <- "preparedGfxFrame" in plant?plant.preparedGfxFrame:((((g.nesFrameCounter+255)&8)==0)?1:0);
        plant.preparedGfxFrame <- ((g.nesFrameCounter&8)==0)?1:0;
        g.world84.firebarSlotHigh[plant.slot]=plant.moving?1:0;
        g.world84.slotYSpeeds[plant.slot]=plant.moving?1:0;
        g.world84.slotYForces[plant.slot]=plant.baseY.tointeger()&255;
        g.world84.slotVerticalDummy[plant.slot]=(plant.baseY.tointeger()-24)&255;
    }
}

function world84CollectPodobooBlankRow(g,pod) {
    if(!oamCollecting || pod.drawY<0 || pod.drawY>=239) return;
    foreach(column in [0,1]) {
        local x=floor(pod.x-visualCameraX(g)).tointeger()+column*8;
        if(x>0 && x<256) oamEntries[(world84OamOffset(g,pod.slot)+column*4)&255] <- {y=pod.drawY+1};
    }
}

function world84SpawnBowserHammer(g, b) {
    local w = g.world84, r = w.random[1], slot = r & 7;
    if(slot == 0) slot = r & 8;
    if(w.hammers[slot] != null) return false;
    local alias = 4 + (slot / 3).tointeger();
    if(alias < 5 && w.firebarSlots[alias] != null) return false;
    local puActive = false;
    foreach(pu in g.powerups) if(pu.active) puActive = true;
    if(alias == 5 && puActive) return false;
    w.hammers[slot] = {
        owner = b, ownerIsBro = false, state = 0x90, x = b.x + 2.0, y = b.y - 10.0,
        xSpeed = 0, nesYSpeed = 0,
        nesYMoveForce = w.miscMoveForce[slot], nesYDummy = w.miscDummy[slot], contact = false
    };
    return true;
}

function world84HammerCanDraw(x, cameraX) {
    local screenRight = cameraX + 255.0;
    return x >= cameraX && x + 8.0 <= screenRight;
}

function world84HammerHitsPlayer(g, h) {
    local p = g.player;
    if(p.dead) return false;
    local big = p.big && !p.crouching, canonicalY = big ? p.y : p.y - 16.0;
    local left = p.x + (big ? 2.0 : 3.0), right = p.x + (big ? 14.0 : 13.0);
    local top = canonicalY + (big ? 8.0 : 20.0), bottom = canonicalY + 32.0;
    return right >= h.x && left <= h.x + 8.0 && bottom >= h.y && top <= h.y + 8.0;
}

function world84UpdateHammers(g, actorCamera) {
    local w = g.world84, p = g.player;
    w.preparedHammers = [];
    for(local i = 0; i < 9; i += 1) {
        local h = w.hammers[i];
        if(h == null) continue;
        local phase = h.state & 127;
        if(phase >= 2) {
            if(phase == 2) {
                h.nesYSpeed = -2;
                if("ownerIsBro" in h && h.ownerIsBro) {
                    h.xSpeed = h.owner.facing > 0 ? 1 : -1;
                    h.owner.hbState = h.owner.hbState & ~8;
                } else {
                    h.xSpeed = (h.owner.movingDir == 1) ? 1 : -1;
                }
            }
            h.state -= 1;
            h.x = h.owner.x + 2.0;
            h.y = h.owner.y - 10.0;
        } else {
            hammerBrosGravity(h, 0x10, 4);
            w.miscMoveForce[i] = h.nesYMoveForce;
            w.miscDummy[i] = h.nesYDummy;
            h.x += h.xSpeed;
            if(g.state == "playing" && !p.dead && (g.nesFrameCounter & 1) != 0 &&
               h.x >= g.cameraX && h.x + 8.0 <= g.cameraX + 256.0 && h.y >= 0.0) {
                local contact = world84HammerHitsPlayer(g, h);
                if(contact && !h.contact) {
                    h.xSpeed = -h.xSpeed;
                    if(p.starTimer <= 0.0) hurtPlayer(g, {kind="hammer", x=h.x});
                }
                h.contact = contact;
            }
        }
        if(!hammerBroCanThrow(h.x, actorCamera) || h.y >= 224.0) {
            w.hammers[i] = null;
        } else if(h.y >= -8.0) {
            w.preparedHammers.append({
                slot = i, x = h.x, y = h.y,
                frame = (h.state & 127) == 1 ? ((g.nesFrameCounter >> 2) & 3) : 0
            });
        }
    }
}

function drawWorld84MovingBlock(g) {
    if(!g.bump.active || g.bump.frame <= 1 || g.bump.frame >= 16) return;
    local offsets = [-1,-3,-5,-6,-6,-7,-7,-7,-6,-5,-4,-3,-1,1,0];
    local index = g.bump.frame - 2;
    if(index >= offsets.len()) index = offsets.len() - 1;
    local blockOffsets = [0xd8, 0x58, 0xa0];
    oamBase = blockOffsets[(g.world84.oamPhase + 2) % 3];
    screenOamTexture(world84Assets.bumpedBlock, g.bump.tx * 16.0 - visualCameraX(g), g.bump.ty * 16.0 + offsets[index], 16.0, 16.0);
}

function world84DrawHammers(g) {
    local w = g.world84;
    if(w.displayHammers.len() == 0) return;
    if(!("hammerBros" in assets)) loadHammerBrosAssets();
    local xs = [[4,4],[0,8],[4,4],[0,8]];
    local ys = [[0,8],[4,4],[0,8],[4,4]];
    local hammerSet = ("hammers" in world84Assets && world84Assets.hammers != null) ? world84Assets.hammers : assets.hammerBros.hammers;
    foreach(h in w.displayHammers) {
        local rawOffset = 0x90 + h.slot * 8;
        local offsets = [0, 0x58, 0xa0];
        local shifted = rawOffset + offsets[(w.oamPhase + 2) % 3];
        local oamOff = shifted >= 256 ? ((shifted + 0x28) & 255) : shifted;
        for(local cell = 0; cell < 2; cell += 1) {
            oamBase = (oamOff + cell * 4) & 255;
            screenOamTexture(hammerSet[h.frame][cell],
                h.x - visualCameraX(g) + xs[h.frame][cell],
                h.y + ys[h.frame][cell] + 1.0, 8.0, 8.0);
        }
    }
}
