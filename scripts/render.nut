dofile("scripts/generated/oam_cells.nut");
dofile("scripts/generated/luigi_oam_cells.nut");
foreach(entry in LUIGI_OAM_CELLS) OAM_TEXTURE_CELLS.append(entry);
dofile("scripts/oam.nut");
if (!("oamTextureCells" in getroottable())) oamTextureCells <- {};
if (!("renderOffsetY" in getroottable())) renderOffsetY <- 0.0;
if (!("renderScale" in getroottable())) renderScale <- PIXEL_SCALE;
if (!("viewportOffsetX" in getroottable())) viewportOffsetX <- 0.0;
if (!("viewportOffsetY" in getroottable())) viewportOffsetY <- 0.0;
if (!("viewportClientW" in getroottable())) viewportClientW <- LOGICAL_WIDTH * PIXEL_SCALE;
if (!("viewportClientH" in getroottable())) viewportClientH <- LOGICAL_HEIGHT * PIXEL_SCALE;
if (!("renderGameDepth" in getroottable())) renderGameDepth <- 0;

function loadTexture(path) {
    local texture = gfx.newTextureFromFile(path);
    oamTexturePaths[texture] <- path;
    // NES CHR pixels are discrete samples.  EVEngine textures default to
    // linear filtering, which blends neighbouring texels and shifts edge
    // coverage as the camera moves.  Point sampling preserves the PPU image.
    gfx.setTextureSampler(texture, "nearest", "none", 1.0, 0.0);
    foreach(entry in OAM_TEXTURE_CELLS) if(entry[0]==path) {
        local cells=[];
        foreach(cellPath in entry[3]) cells.append(loadTexture(cellPath));
        oamTextureCells[texture] <- {columns=entry[1],rows=entry[2],cells=cells};
        break;
    }
    return texture;
}

function narrowPlatformTexture() {
    if (!("narrowPlatform" in assets)) {
        if ("world53" in assets && "platform" in assets.world53) {
            assets.narrowPlatform <- assets.world53.platform;
        } else {
            assets.narrowPlatform <- loadTexture("assets/world53/platform.png");
        }
    }
    return assets.narrowPlatform;
}

function screenOamTexture(texture,x,y,width,height,clipX=null,lowerRowCarry=0,hiddenRows=0) {
    if (!(texture in oamTextureCells)) {
        screenTexture(texture,x,y,width,height);
        return;
    }
    local data=oamTextureCells[texture];
    if(clipX==null) clipX=x;
    for(local row=0;row<data.rows;row+=1) {
        if(row<hiddenRows) continue;
        // Hide offscreen OAM rows before byte wrapping so they cannot
        // reappear at the opposite edge of the screen.
        local oamY=floor(y).tointeger()-1+row*8+(row>0?lowerRowCarry:0);
        if(oamY<0 || oamY>=239) continue;
        for(local column=0;column<data.columns;column+=1) {
            local cellX=floor(x).tointeger()+column*8;
            local maskX=floor(clipX).tointeger()+column*8;
            // GetXOffscreenBits includes the left edge in the hidden cell:
            // an edge/object difference of zero selects mask $80.
            if(maskX<=0 || maskX>=256) continue;
            local key=(oamBase+row*8+column*4)&255;
            local cell=data.cells[row*data.columns+column];
            if(oamCollecting) {
                oamEntries[key] <- {x=cellX,y=oamY+1,texture=cell};continue;
            }
            if(oamMasking) cell=priorityMaskedOamCell(cell,key,cellX,oamY+1);
            if(cell!=null) screenTexture(cell,cellX,oamY+1,8,8);
        }
    }
}

function loadSmallMarioSet(path) {
    return {
        standRight = loadTexture(path + "/stand-right.png"),
        standLeft = loadTexture(path + "/stand-left.png"),
        walkRight = [
            loadTexture(path + "/walk-1-right.png"),
            loadTexture(path + "/walk-2-right.png"),
            loadTexture(path + "/walk-3-right.png")
        ],
        walkLeft = [
            loadTexture(path + "/walk-1-left.png"),
            loadTexture(path + "/walk-2-left.png"),
            loadTexture(path + "/walk-3-left.png")
        ],
        jumpRight = loadTexture(path + "/jump-right.png"),
        jumpLeft = loadTexture(path + "/jump-left.png"),
        climbRight = [
            loadTexture(path + "/climb-1-right.png"),
            loadTexture(path + "/climb-2-right.png")
        ],
        climbLeft = [
            loadTexture(path + "/climb-1-left.png"),
            loadTexture(path + "/climb-2-left.png")
        ],
        skidRight = loadTexture(path + "/skid-right.png"),
        skidLeft = loadTexture(path + "/skid-left.png")
    };
}

function loadBigMarioSet(path) {
    local result = loadSmallMarioSet(path);
    result.crouchRight <- loadTexture(path + "/crouch-right.png");
    result.crouchLeft <- loadTexture(path + "/crouch-left.png");
    return result;
}

function loadAssets() {
    if (assets != null) return;

    assets = {
        world12 = {
            questions = [loadTexture("assets/world12/question-0.png"),loadTexture("assets/world12/question-1.png"),
                loadTexture("assets/world12/question-2.png"),loadTexture("assets/world12/question-3.png"),
                loadTexture("assets/world12/question-4.png"),loadTexture("assets/world12/question-5.png")],
            goombas = [loadTexture("assets/world12/goomba-0.png"),loadTexture("assets/world12/goomba-1.png")],
            goombaDefeated = loadTexture("assets/world12/goomba-defeated.png"),
            plants = [loadTexture("assets/world12/piranha-0.png"),loadTexture("assets/world12/piranha-1.png")],
            platform = loadTexture("assets/world12/platform.png")
        },
        tiles = {
            ground = loadTexture("assets/tiles/ground.png"),
            solid = loadTexture("assets/tiles/solid.png"),
            brick = loadTexture("assets/tiles/brick.png"),
            question = loadTexture("assets/tiles/question.png"),
            questions = [
                loadTexture("assets/tiles/question-0.png"),
                loadTexture("assets/tiles/question-1.png"),
                loadTexture("assets/tiles/question-2.png"),
                loadTexture("assets/tiles/question-3.png"),
                loadTexture("assets/tiles/question-4.png"),
                loadTexture("assets/tiles/question-5.png")
            ],
            used = loadTexture("assets/tiles/used.png"),
            pipeTopLeft = loadTexture("assets/tiles/pipe-top-left.png"),
            pipeTopRight = loadTexture("assets/tiles/pipe-top-right.png"),
            pipeShaftLeft = loadTexture("assets/tiles/pipe-shaft-left.png"),
            pipeShaftRight = loadTexture("assets/tiles/pipe-shaft-right.png"),
            undergroundBrick = loadTexture("assets/tiles/underground-brick.png"),
            undergroundGround = loadTexture("assets/tiles/underground-ground.png"),
            undergroundPipeShaftLeft =
                loadTexture("assets/tiles/underground-pipe-shaft-left.png"),
            sidePipeTopEnd = loadTexture("assets/tiles/side-pipe-top-end.png"),
            sidePipeTopShaft = loadTexture("assets/tiles/side-pipe-top-shaft.png"),
            sidePipeTopJoint = loadTexture("assets/tiles/side-pipe-top-joint.png"),
            sidePipeBottomEnd = loadTexture("assets/tiles/side-pipe-bottom-end.png"),
            sidePipeBottomShaft = loadTexture("assets/tiles/side-pipe-bottom-shaft.png"),
            sidePipeBottomJoint = loadTexture("assets/tiles/side-pipe-bottom-joint.png")
        },
        mario = {
            standRight = loadTexture("assets/mario/stand-right.png"),
            standLeft = loadTexture("assets/mario/stand-left.png"),
            walkRight = [
                loadTexture("assets/mario/walk-1-right.png"),
                loadTexture("assets/mario/walk-2-right.png"),
                loadTexture("assets/mario/walk-3-right.png")
            ],
            walkLeft = [
                loadTexture("assets/mario/walk-1-left.png"),
                loadTexture("assets/mario/walk-2-left.png"),
                loadTexture("assets/mario/walk-3-left.png")
            ],
            jumpRight = loadTexture("assets/mario/jump-right.png"),
            jumpLeft = loadTexture("assets/mario/jump-left.png"),
            climbRight = [
                loadTexture("assets/mario/climb-1-right.png"),
                loadTexture("assets/mario/climb-2-right.png")
            ],
            climbLeft = [
                loadTexture("assets/mario/climb-1-left.png"),
                loadTexture("assets/mario/climb-2-left.png")
            ],
            skidRight = loadTexture("assets/mario/skid-right.png"),
            skidLeft = loadTexture("assets/mario/skid-left.png"),
            deadRight = loadTexture("assets/mario/dead-right.png"),
            deadLeft = loadTexture("assets/mario/dead-left.png")
        },
        marioBig = {
            standRight = loadTexture("assets/mario-big/stand-right.png"),
            standLeft = loadTexture("assets/mario-big/stand-left.png"),
            walkRight = [
                loadTexture("assets/mario-big/walk-1-right.png"),
                loadTexture("assets/mario-big/walk-2-right.png"),
                loadTexture("assets/mario-big/walk-3-right.png")
            ],
            walkLeft = [
                loadTexture("assets/mario-big/walk-1-left.png"),
                loadTexture("assets/mario-big/walk-2-left.png"),
                loadTexture("assets/mario-big/walk-3-left.png")
            ],
            jumpRight = loadTexture("assets/mario-big/jump-right.png"),
            jumpLeft = loadTexture("assets/mario-big/jump-left.png"),
            climbRight = [
                loadTexture("assets/mario-big/climb-1-right.png"),
                loadTexture("assets/mario-big/climb-2-right.png")
            ],
            climbLeft = [
                loadTexture("assets/mario-big/climb-1-left.png"),
                loadTexture("assets/mario-big/climb-2-left.png")
            ],
            crouchRight = loadTexture("assets/mario-big/crouch-right.png"),
            crouchLeft = loadTexture("assets/mario-big/crouch-left.png"),
            skidRight = loadTexture("assets/mario-big/skid-right.png"),
            skidLeft = loadTexture("assets/mario-big/skid-left.png")
        },
        marioFire = {
            standRight = loadTexture("assets/mario-fire/stand-right.png"),
            standLeft = loadTexture("assets/mario-fire/stand-left.png"),
            walkRight = [
                loadTexture("assets/mario-fire/walk-1-right.png"),
                loadTexture("assets/mario-fire/walk-2-right.png"),
                loadTexture("assets/mario-fire/walk-3-right.png")
            ],
            walkLeft = [
                loadTexture("assets/mario-fire/walk-1-left.png"),
                loadTexture("assets/mario-fire/walk-2-left.png"),
                loadTexture("assets/mario-fire/walk-3-left.png")
            ],
            jumpRight = loadTexture("assets/mario-fire/jump-right.png"),
            jumpLeft = loadTexture("assets/mario-fire/jump-left.png"),
            climbRight = [
                loadTexture("assets/mario-fire/climb-1-right.png"),
                loadTexture("assets/mario-fire/climb-2-right.png")
            ],
            climbLeft = [
                loadTexture("assets/mario-fire/climb-1-left.png"),
                loadTexture("assets/mario-fire/climb-2-left.png")
            ],
            crouchRight = loadTexture("assets/mario-fire/crouch-right.png"),
            crouchLeft = loadTexture("assets/mario-fire/crouch-left.png"),
            skidRight = loadTexture("assets/mario-fire/skid-right.png"),
            skidLeft = loadTexture("assets/mario-fire/skid-left.png"),
            throwRight = loadTexture("assets/mario-fire/fireball-right.png"),
            throwLeft = loadTexture("assets/mario-fire/fireball-left.png")
        },
        enemies = {
            goombas = [
                loadTexture("assets/enemies/goomba-1.png"),
                loadTexture("assets/enemies/goomba-2.png")
            ],
            goomba = loadTexture("assets/enemies/goomba.png"),
            goombaDefeated = loadTexture("assets/enemies/goomba-defeated.png"),
            koopaRight = [
                loadTexture("assets/enemies/green-koopa-1-right.png"),
                loadTexture("assets/enemies/green-koopa-2-right.png")
            ],
            koopaLeft = [
                loadTexture("assets/enemies/green-koopa-1-left.png"),
                loadTexture("assets/enemies/green-koopa-2-left.png")
            ],
            greenShell = [
                loadTexture("assets/enemies/green-shell-1.png"),
                loadTexture("assets/enemies/green-shell-2.png")
            ]
        },
        items = {
            coin = loadTexture("assets/items/coin.png"),
            hudCoins = [
                loadTexture("assets/items/hud-coin-0.png"),
                loadTexture("assets/items/hud-coin-1.png"),
                loadTexture("assets/items/hud-coin-2.png"),
                loadTexture("assets/items/hud-coin-3.png"),
                loadTexture("assets/items/hud-coin-4.png"),
                loadTexture("assets/items/hud-coin-5.png")
            ],
            hudCoinsBg = [
                loadTexture("assets/items/hud-coin-bg-0-4x.png"),
                loadTexture("assets/items/hud-coin-bg-1-4x.png"),
                loadTexture("assets/items/hud-coin-bg-2-4x.png"),
                loadTexture("assets/items/hud-coin-bg-3-4x.png"),
                loadTexture("assets/items/hud-coin-bg-4-4x.png"),
                loadTexture("assets/items/hud-coin-bg-5-4x.png")
            ],
            hudCoinsUnderground = [
                loadTexture("assets/items/hud-coin-underground-0.png"),
                loadTexture("assets/items/hud-coin-underground-1.png"),
                loadTexture("assets/items/hud-coin-underground-2.png"),
                loadTexture("assets/items/hud-coin-underground-3.png"),
                loadTexture("assets/items/hud-coin-underground-4.png"),
                loadTexture("assets/items/hud-coin-underground-5.png")
            ],
            hudCoinLives = loadTexture("assets/items/hud-coin-lives.png"),
            jumpCoins = [
                loadTexture("assets/items/jump-coin-0.png"),
                loadTexture("assets/items/jump-coin-1.png"),
                loadTexture("assets/items/jump-coin-2.png"),
                loadTexture("assets/items/jump-coin-3.png")
            ],
            score200 = loadTexture("assets/items/score-200.png"),
            score100 = loadTexture("assets/items/score-100.png"),
            flagScores = [
                loadTexture("assets/items/flag-score-5000.png"),
                loadTexture("assets/items/flag-score-2000.png"),
                loadTexture("assets/items/flag-score-800.png"),
                loadTexture("assets/items/flag-score-400.png"),
                loadTexture("assets/items/flag-score-100.png")
            ],
            mushroom = loadTexture("assets/items/mushroom.png"),
            flower = loadTexture("assets/items/fire-flower.png"),
            oneUp = loadTexture("assets/items/one-up.png"),
            star = loadTexture("assets/items/star.png"),
            fireballs = [
                loadTexture("assets/items/fireball-1.png"),
                loadTexture("assets/items/fireball-2.png")
            ],
            fireballExplosions = [
                loadTexture("assets/items/fireball-explosion-1.png"),
                loadTexture("assets/items/fireball-explosion-2.png"),
                loadTexture("assets/items/fireball-explosion-3.png")
            ],
            brickFragment = loadTexture("assets/items/brick-fragment.png"),
            undergroundCoins = [
                loadTexture("assets/items/underground-coin-0.png"),
                loadTexture("assets/items/underground-coin-1.png"),
                loadTexture("assets/items/underground-coin-2.png"),
                loadTexture("assets/items/underground-coin-3.png"),
                loadTexture("assets/items/underground-coin-4.png"),
                loadTexture("assets/items/underground-coin-5.png")
            ]
        },
        hudFont = [
            loadTexture("assets/hud-font/00.png"),
            loadTexture("assets/hud-font/01.png"),
            loadTexture("assets/hud-font/02.png"),
            loadTexture("assets/hud-font/03.png"),
            loadTexture("assets/hud-font/04.png"),
            loadTexture("assets/hud-font/05.png"),
            loadTexture("assets/hud-font/06.png"),
            loadTexture("assets/hud-font/07.png"),
            loadTexture("assets/hud-font/08.png"),
            loadTexture("assets/hud-font/09.png"),
            loadTexture("assets/hud-font/0A.png"),
            loadTexture("assets/hud-font/0B.png"),
            loadTexture("assets/hud-font/0C.png"),
            loadTexture("assets/hud-font/0D.png"),
            loadTexture("assets/hud-font/0E.png"),
            loadTexture("assets/hud-font/0F.png"),
            loadTexture("assets/hud-font/10.png"),
            loadTexture("assets/hud-font/11.png"),
            loadTexture("assets/hud-font/12.png"),
            loadTexture("assets/hud-font/13.png"),
            loadTexture("assets/hud-font/14.png"),
            loadTexture("assets/hud-font/15.png"),
            loadTexture("assets/hud-font/16.png"),
            loadTexture("assets/hud-font/17.png"),
            loadTexture("assets/hud-font/18.png"),
            loadTexture("assets/hud-font/19.png"),
            loadTexture("assets/hud-font/1A.png"),
            loadTexture("assets/hud-font/1B.png"),
            loadTexture("assets/hud-font/1C.png"),
            loadTexture("assets/hud-font/1D.png"),
            loadTexture("assets/hud-font/1E.png"),
            loadTexture("assets/hud-font/1F.png"),
            loadTexture("assets/hud-font/20.png"),
            loadTexture("assets/hud-font/21.png"),
            loadTexture("assets/hud-font/22.png"),
            loadTexture("assets/hud-font/23.png"),
            loadTexture("assets/hud-font/24.png"),
            loadTexture("assets/hud-font/25.png"),
            loadTexture("assets/hud-font/26.png"),
            loadTexture("assets/hud-font/27.png"),
            loadTexture("assets/hud-font/28.png"),
            loadTexture("assets/hud-font/29.png"),
            loadTexture("assets/hud-font/2A.png"),
            loadTexture("assets/hud-font/2B.png"),
            loadTexture("assets/hud-font/2C.png"),
            loadTexture("assets/hud-font/2D.png"),
            loadTexture("assets/hud-font/2E.png")
        ],
        scenery = {
            bushLeft = loadTexture("assets/scenery/bush-left.png"),
            bushMiddle = loadTexture("assets/scenery/bush-middle.png"),
            bushRight = loadTexture("assets/scenery/bush-right.png"),
            hillLeft = loadTexture("assets/scenery/hill-left.png"),
            hillLeftBottom = loadTexture("assets/scenery/hill-left-bottom.png"),
            hillMiddleTop = loadTexture("assets/scenery/hill-middle-top.png"),
            hillMiddleBottom = loadTexture("assets/scenery/hill-middle-bottom.png"),
            hillRight = loadTexture("assets/scenery/hill-right.png"),
            hillRightBottom = loadTexture("assets/scenery/hill-right-bottom.png"),
            cloudLeft = loadTexture("assets/scenery/cloud-left.png"),
            cloudMiddle = loadTexture("assets/scenery/cloud-middle.png"),
            cloudRight = loadTexture("assets/scenery/cloud-right.png"),
            cloudBottomLeft = loadTexture("assets/scenery/cloud-bottom-left.png"),
            cloudBottomMiddle = loadTexture("assets/scenery/cloud-bottom-middle.png"),
            cloudBottomRight = loadTexture("assets/scenery/cloud-bottom-right.png"),
            flagBall = loadTexture("assets/scenery/flag-ball.png"),
            flagShaft = loadTexture("assets/scenery/flag-shaft.png"),
            flagpoleFlag = loadTexture("assets/scenery/flagpole-flag.png"),
            castleFlag = loadTexture("assets/scenery/castle-flag.png"),
            castleTop = loadTexture("assets/scenery/castle-top.png"),
            castleTopBrick = loadTexture("assets/scenery/castle-top-brick.png"),
            castleWall = loadTexture("assets/scenery/castle-wall.png"),
            castleWindowLeft = loadTexture("assets/scenery/castle-window-left.png"),
            castleWindowRight = loadTexture("assets/scenery/castle-window-right.png"),
            castleEntranceTop = loadTexture("assets/scenery/castle-entrance-top.png"),
            castleEntranceBottom = loadTexture("assets/scenery/castle-entrance-bottom.png")
        },
        marioPalettes = [
            null,
            {
                small = loadSmallMarioSet("assets/mario-small-palette-1"),
                big = loadBigMarioSet("assets/mario-big-palette-1")
            },
            {
                small = loadSmallMarioSet("assets/mario-small-palette-2"),
                big = loadBigMarioSet("assets/mario-big-palette-2")
            },
            {
                small = loadSmallMarioSet("assets/mario-small-palette-3"),
                big = loadBigMarioSet("assets/mario-big-palette-3")
            }
        ]
    };
    local luigiSmall = loadSmallMarioSet("assets/luigi");
    luigiSmall.deadRight <- loadTexture("assets/luigi/dead-right.png");
    luigiSmall.deadLeft <- loadTexture("assets/luigi/dead-left.png");
    assets.luigi <- luigiSmall;
    assets.luigiBig <- loadBigMarioSet("assets/luigi-big");
    assets.luigiGrowth <- [];
    for (local i = 0; i < 3; i += 1) {
        assets.luigiGrowth.append([
            loadTexture("assets/luigi-growth/grow-" + i + "-right.png"),
            loadTexture("assets/luigi-growth/grow-" + i + "-left.png")
        ]);
    }
    local luigiSwim = {}, luigiSwimKick = {};
    foreach (size in ["small", "big"]) {
        local frames = [], kicks = [];
        for (local i = 0; i < 3; i += 1) {
            frames.append([
                loadTexture("assets/luigi-water/luigi-" + size + "-swim-" + i + "-right.png"),
                loadTexture("assets/luigi-water/luigi-" + size + "-swim-" + i + "-left.png")
            ]);
            kicks.append([
                loadTexture("assets/luigi-water/luigi-" + size + "-swim-kick-" + i + "-right.png"),
                loadTexture("assets/luigi-water/luigi-" + size + "-swim-kick-" + i + "-left.png")
            ]);
        }
        luigiSwim[size] <- frames;
        luigiSwimKick[size] <- kicks;
    }
    assets.luigiWater <- { swim = luigiSwim, swimKick = luigiSwimKick };
    assets.world12.metatiles <- {};
    foreach(column in ROM_WORLD_1_2_METATILES) foreach(meta in column) {
        if(!(meta in assets.world12.metatiles))
            assets.world12.metatiles[meta]<-loadTexture("assets/world12/metatile-"+meta+".png");
    }
    foreach(column in ROM_WORLD_1_2_BONUS_METATILES) foreach(meta in column) {
        if(!(meta in assets.world12.metatiles))
            assets.world12.metatiles[meta]<-loadTexture("assets/world12/metatile-"+meta+".png");
    }
}

function screenRect(x, y, width, height, r, g, b, a = 1.0) {
    if(oamCollecting) return;
    y+=renderOffsetY;
    local s = renderScale;
    gfx.drawSolidRect(floor(x * s).tofloat() + viewportOffsetX,
                      floor(y * s).tofloat() + viewportOffsetY,
                      floor(width * s).tofloat(), floor(height * s).tofloat(),
                      r.tofloat(), g.tofloat(), b.tofloat(), a.tofloat());
}

function visualCameraX(gm) {
    return ("displayCameraX" in gm) ? gm.displayCameraX : gm.cameraX;
}

function worldRect(gm, x, y, width, height, r, green, b, a = 1.0) {
    screenRect(x - visualCameraX(gm), y, width, height, r, green, b, a);
}

function screenTexture(texture, x, y, width, height) {
    if(oamCollecting) return;
    y+=renderOffsetY;
    local s = renderScale;
    gfx.drawTexturedRect(texture,
        floor(x * s).tofloat() + viewportOffsetX,
        floor(y * s).tofloat() + viewportOffsetY,
        floor(width * s).tofloat(), floor(height * s).tofloat(),
        1.0, 1.0, 1.0, 1.0);
}

function screenTextureTint(texture, x, y, width, height, r, g, b, a = 1.0) {
    if(oamCollecting) return;
    y+=renderOffsetY;
    local s = renderScale;
    gfx.drawTexturedRect(texture,
        floor(x * s).tofloat() + viewportOffsetX,
        floor(y * s).tofloat() + viewportOffsetY,
        floor(width * s).tofloat(), floor(height * s).tofloat(),
        r, g, b, a);
}

function worldTexture(gm, texture, x, y, width, height) {
    local cameraX = visualCameraX(gm);
    if (x + width < cameraX - 16.0 || x > cameraX + LOGICAL_WIDTH + 16.0) return;
    screenTexture(texture, x - cameraX, y, width, height);
}

function worldTextureRotated(gm, texture, x, y, width, height, degrees) {
    if(oamCollecting) return;
    local cameraX = visualCameraX(gm);
    if (x + width < cameraX - 16.0 || x > cameraX + LOGICAL_WIDTH + 16.0) return;
    local s = renderScale;
    gfx.drawTexturedRectRotated(texture,
        floor((x - cameraX + width * 0.5) * s).tofloat() + viewportOffsetX,
        floor((y + height * 0.5) * s).tofloat() + viewportOffsetY,
        floor(width * s).tofloat(), floor(height * s).tofloat(),
        degrees, 1.0, 1.0, 1.0, 1.0);
}

function backgroundMetatileTexture(value) {
    if (value == 0x80) return assets.scenery.cloudLeft;
    if (value == 0x81) return assets.scenery.cloudMiddle;
    if (value == 0x82) return assets.scenery.cloudRight;
    if (value == 0x83) return assets.scenery.cloudBottomLeft;
    if (value == 0x84) return assets.scenery.cloudBottomMiddle;
    if (value == 0x85) return assets.scenery.cloudBottomRight;
    if (value == 0x02) return assets.scenery.bushLeft;
    if (value == 0x03) return assets.scenery.bushMiddle;
    if (value == 0x04) return assets.scenery.bushRight;
    if (value == 0x05) return assets.scenery.hillLeft;
    if (value == 0x06) return assets.scenery.hillLeftBottom;
    if (value == 0x07) return assets.scenery.hillMiddleTop;
    if (value == 0x08) return assets.scenery.hillRight;
    if (value == 0x09) return assets.scenery.hillRightBottom;
    if (value == 0x0A) return assets.scenery.hillMiddleBottom;
    return null;
}

function positiveModulo(value, divisor) {
    local result = value % divisor;
    return result < 0 ? result + divisor : result;
}

function drawBackground(g) {
    if(isWarpDestinationEntry(g)) {drawWarpDestinationBackground(g);return;}
    if(isWorld42(g)) return;
    if(isWaterArea(g) || ((isWorld12(g) || isWorld22(g)) && g.stage=="intro")) return;
    if(usesGroundObjectRuntime(g)) {if(g.world==3 || isWorld61(g) || isWorld62(g)) screenRect(0,0,256,240,0,0,0);else if(g.area=="main") drawWorld13Background(g);return;}
    if(isWorld23(g)) {drawWorld23Background(g);return;}
    if(isWorld73(g)) {drawWorld73Background(g);return;}
    if(isWorld31(g)) {screenRect(0,0,256,240,0,0,0);return;}
    if(isWorld43(g)) {drawWorld43Background(g);return;}
    if(isWorld63(g)) {drawWorld63Background(g);return;}
    if(isWorld33(g)) {drawWorld33Background(g);return;}
    if(isWorld84(g)) {drawWorld84Background(g);return;}
    if(isWorld74(g)) {drawWorld74Background(g);return;}
    if(isWorld64(g)) {drawWorld64Background(g);return;}
    if(isWorld54(g)) {drawWorld54Background(g);return;}
    else if(isWorld44(g)) {drawWorld44Background(g);return;}
    if(isWorld34(g)) {drawWorld34Background(g);return;}
    if(isWorld51(g)) {screenRect(0,0,256,240,146.0/255,144.0/255,1.0);return;}
    if(isWorld41(g)) {screenRect(0,0,256,240,146.0/255,144.0/255,1.0);return;}
    if(isWorld24(g)) {drawWorld24Background(g);return;}
    if(g.level==3) {drawWorld13Background(g);return;}
    if(g.level==4) {drawWorld14Background(g);return;}
    if (g.area == "underground") return;
    // SMB's renderer selects one byte for every 16-pixel column. The upper
    // nibble is the vertical start row and the lower nibble selects a
    // three-metatile vertical object. The 48-column pattern repeats every
    // three nametable pages, exactly as it does in the ROM.
    local firstColumn = floor(visualCameraX(g) / TILE_SIZE).tointeger() - 1;
    local lastColumn = firstColumn + 19;
    local sceneryType=g.level==2 && g.stage=="intro"?1:ROM_WORLD_1_1_BACKGROUND_SCENERY;
    local sceneryOffset = ROM_BACK_SCENERY_OFFSETS[sceneryType - 1];

    for (local column = firstColumn; column <= lastColumn; column += 1) {
        if (column < 0) continue;
        local descriptor = ROM_BACK_SCENERY_DATA[
            sceneryOffset + positiveModulo(column, 48)
        ];
        local objectNumber = descriptor & 0x0F;
        if (objectNumber == 0) continue;

        local objectOffset = (objectNumber - 1) * 3;
        local startRow = (descriptor >> 4) + 2;
        for (local row = 0; row < 3; row += 1) {
            local metatile = ROM_BACK_SCENERY_METATILES[objectOffset + row];
            local texture = backgroundMetatileTexture(metatile);
            if (texture == null) continue;
            worldTexture(g, texture, column * TILE_SIZE,
                         (startRow + row) * TILE_SIZE, TILE_SIZE, TILE_SIZE);
        }
    }
}

function tileTexture(g, tile) {
    if (tile == TILE_HIDDEN_COIN) return null;
    if (tile == TILE_BRICK_POWERUP || tile == TILE_BRICK_ONEUP || tile == TILE_BRICK_VINE)
        return g.area == "underground" ? assets.tiles.undergroundBrick : assets.tiles.brick;
    if (g.area == "underground" && tile == TILE_GROUND)
        return assets.tiles.undergroundGround;
    if (g.area == "underground" &&
        (tile == TILE_SOLID || tile == TILE_BRICK))
        return assets.tiles.undergroundBrick;
    if (g.area == "underground" && tile == TILE_PIPE_SHAFT_LEFT)
        return assets.tiles.undergroundPipeShaftLeft;
    if (tile == TILE_GROUND) return assets.tiles.ground;
    if (tile == TILE_SOLID) return assets.tiles.solid;
    if (tile == TILE_BRICK || tile == TILE_BRICK_COIN || tile == TILE_BRICK_STAR)
        return assets.tiles.brick;
    if (tile == TILE_QUESTION || tile == TILE_POWERUP_BLOCK) return assets.tiles.question;
    if (tile == TILE_USED) return assets.tiles.used;
    if (tile == TILE_PIPE_TOP_LEFT) return assets.tiles.pipeTopLeft;
    if (tile == TILE_PIPE_TOP_RIGHT) return assets.tiles.pipeTopRight;
    if (tile == TILE_PIPE_SHAFT_LEFT) return assets.tiles.pipeShaftLeft;
    if (tile == TILE_PIPE_SHAFT_RIGHT) return assets.tiles.pipeShaftRight;
    if (tile == TILE_SIDE_PIPE_TOP_END) return assets.tiles.sidePipeTopEnd;
    if (tile == TILE_SIDE_PIPE_TOP_SHAFT) return assets.tiles.sidePipeTopShaft;
    if (tile == TILE_SIDE_PIPE_TOP_JOINT) return assets.tiles.sidePipeTopJoint;
    if (tile == TILE_SIDE_PIPE_BOTTOM_END) return assets.tiles.sidePipeBottomEnd;
    if (tile == TILE_SIDE_PIPE_BOTTOM_SHAFT) return assets.tiles.sidePipeBottomShaft;
    if (tile == TILE_SIDE_PIPE_BOTTOM_JOINT) return assets.tiles.sidePipeBottomJoint;
    return null;
}

function world21BlockBumpOffset(g) {
    if(!g.bump.active || g.bump.frame<=1) return 0.0;
    return g.bump.displayOffset.tofloat();
}

function drawTiles(g) {
    local first = floor(visualCameraX(g) / TILE_SIZE).tointeger() - 1;
    local last = first + 19;
    if (first < 0) first = 0;
    local maxWidth = isWorld13(g) ? 165 : g.areaWidth;
    if (last >= maxWidth) last = maxWidth - 1;

    for (local ty = 0; ty < LEVEL_HEIGHT; ty += 1) {
        for (local tx = first; tx <= last; tx += 1) {
            local tile = getTile(g, tx, ty);
            foreach (entry in g.displayTileOverrides) {
                if (entry.tx == tx && entry.ty == ty) {
                    tile = entry.tile;
                    break;
                }
            }
            if((isWorld12(g) || isWorld22(g)) && g.stage=="intro") {
                if(ty>=2 && ty<15 && tx>=0 && tx<ROM_WORLD_2_2_INTRO_METATILES.len()) {
                    local meta=ROM_WORLD_2_2_INTRO_METATILES[tx][ty-2];
                    if(meta in assets.world22.introTiles)
                        worldTexture(g,assets.world22.introTiles[meta],tx*16.0,ty*16.0,16,16);
                }
                continue;
            }
            if(isWorld42(g) && g.stage=="intro") {
                local texture=world42TileTexture(g,tx,ty,tile);
                if(texture!=null) worldTexture(g,texture,tx*16.0,ty*16.0,16,16);
                continue;
            }
            if(isWaterArea(g)) {
                local texture=waterAreaTileTexture(g,tx,ty);
                if(texture!=null) worldTexture(g,texture,tx*16.0,ty*16.0,16,16);
                continue;
            }
            if(usesGroundObjectRuntime(g)) {
                if(world21BlockRestorationPending(g,tx,ty) &&
                   !(g.bump.active && g.bump.tx==tx && g.bump.ty==ty)) continue;
                local texture=isWorld83(g)?world83TileTexture(g,tx,ty,tile):isWorld82(g)?world82TileTexture(g,tx,ty,tile):isWorld81(g)?world81TileTexture(g,tx,ty,tile):isWorld71(g)?world71TileTexture(g,tx,ty,tile):isWorld62(g)?world62TileTexture(g,tx,ty,tile):isWorld61(g)?world61TileTexture(g,tx,ty,tile):isWorld51(g)?world51TileTexture(g,tx,ty,tile):isWorld52(g)?world52TileTexture(g,tx,ty,tile):isWarpDestinationEntry(g)?warpDestinationTileTexture(g,tx,ty,tile):isWorld42(g)?world42TileTexture(g,tx,ty,tile):isWorld41(g)?world41TileTexture(g,tx,ty,tile):isWorld31(g)?world31TileTexture(g,tx,ty,tile):(isWorld32(g)?world32TileTexture(g,tx,ty,tile):world21TileTexture(g,tx,ty,tile));
                local vineBump=g.bump.active && g.bump.tile==TILE_BRICK_VINE &&
                    g.bump.tx==tx && g.bump.ty==ty && g.bump.frame>1;
                local offsetY=0.0;
                if(g.bump.active && g.bump.tx==tx && g.bump.ty==ty)
                    offsetY=world21BlockBumpOffset(g);
                // Moving block OAM and the underlying background have separate
                // lifetimes when scrolling defers the primary VRAM erase.
                if(!vineBump && g.bump.active && g.bump.tx==tx && g.bump.ty==ty &&
                   g.bump.frame>1 && "backgroundErasePending" in g.bump &&
                   g.bump.backgroundErasePending) {
                    local original=isWorld83(g)?world83TileTexture(g,tx,ty,g.bump.tile):isWorld82(g)?world82TileTexture(g,tx,ty,g.bump.tile):isWorld81(g)?world81TileTexture(g,tx,ty,g.bump.tile):isWorld71(g)?world71TileTexture(g,tx,ty,g.bump.tile):isWorld62(g)?world62TileTexture(g,tx,ty,g.bump.tile):isWorld61(g)?world61TileTexture(g,tx,ty,g.bump.tile):isWorld51(g)?world51TileTexture(g,tx,ty,g.bump.tile):isWorld52(g)?world52TileTexture(g,tx,ty,g.bump.tile):isWarpDestinationEntry(g)?warpDestinationTileTexture(g,tx,ty,g.bump.tile):isWorld42(g)?world42TileTexture(g,tx,ty,g.bump.tile):isWorld41(g)?world41TileTexture(g,tx,ty,g.bump.tile):isWorld31(g)?world31TileTexture(g,tx,ty,g.bump.tile):
                        world21TileTexture(g,tx,ty,g.bump.tile);
                    if(original!=null) worldTexture(g,original,tx*16.0,ty*16.0,16,16);
                }
                // Moving block sprites remain in front of status-bar background.
                if((isWorld42(g) || isWorld71(g) || isWorld81(g) || isWorld82(g) || isWorld83(g)) && g.bump.active && g.bump.tx==tx && g.bump.ty==ty && g.bump.frame>1)
                    continue;
                if(texture!=null && !vineBump) worldTexture(g,texture,tx*16.0,ty*16.0+offsetY,16,16);
                continue;
            }
            if(g.level>=3) {
                if(((isWorld13(g) || isWorld43(g) || isWorld53(g) || isWorld63(g) || isWorld73(g)) && g.bump.frame>1 || isWorld84(g) && g.bump.frame>1 && g.bump.frame<("hideUntilFrame" in g.bump ? g.bump.hideUntilFrame : 16) || isWorld14(g) && g.bump.frame>1 && (g.bump.frame<16 || ("restorePending" in g.bump && g.bump.restorePending)) || (isWorld64(g) || isWorld74(g)) && g.bump.frame>1 && g.bump.frame<16) && g.bump.active && g.bump.tx==tx && g.bump.ty==ty) {
                    if(isWorld73(g) && "backgroundErasePending" in g.bump && g.bump.backgroundErasePending)
                        worldTexture(g,assets.world73.questions[g.displayColorPhase%6],tx*TILE_SIZE,ty*TILE_SIZE,TILE_SIZE,TILE_SIZE);
                    continue; // Moving block OAM is composed after HUD background.
                }
                local texture=isWorld73(g)?world73TileTexture(g,tx,ty,tile):isWorld63(g)?world63TileTexture(g,tx,ty,tile):isWorld43(g)?world43TileTexture(g,tx,ty,tile):isWorld33(g)?world33TileTexture(g,tx,ty,tile):isWorld84(g)?world84TileTexture(g,tx,ty,tile):isWorld74(g)?world74TileTexture(g,tx,ty,tile):isWorld64(g)?world64TileTexture(g,tx,ty,tile):isWorld54(g)?world54TileTexture(g,tx,ty,tile):isWorld44(g)?world44TileTexture(g,tx,ty,tile):isWorld34(g)?world34TileTexture(g,tx,ty,tile):isWorld23(g)?world23TileTexture(g,tx,ty,tile):
                    (isWorld24(g)?world24TileTexture(g,tx,ty,tile):
                    (g.level==3?world13TileTexture(g,tx,ty,tile):world14TileTexture(g,tx,ty,tile)));
                local offsetY=0.0;
                if((isWorld14(g) || isWorld24(g) || isWorld34(g) || isWorld44(g) || isWorld54(g) || isWorld64(g) || isWorld74(g) || isWorld84(g) || isWorld43(g)) && g.bump.active && g.bump.tx==tx && g.bump.ty==ty && g.bump.frame>1) {
                    local offsets=[-1,-3,-5,-6,-6,-7,-7,-7,-6,-5,-4,-3,-1,1,0];
                    local index=g.bump.frame-2;if(index>=offsets.len()) index=offsets.len()-1;
                    offsetY=offsets[index].tofloat();
                }
                if(texture!=null) worldTexture(g,texture,tx*TILE_SIZE,ty*TILE_SIZE+offsetY,TILE_SIZE,TILE_SIZE);
                continue;
            }
            if (tile == TILE_EMPTY) continue;
            local texture = tileTexture(g, tile);
            if(g.level==2 && (g.stage=="underground" || g.stage=="bonus") && g.world12BaseTiles.len()>0 &&
               tile==g.world12BaseTiles[tileIndex(tx,ty)] && tile!=TILE_QUESTION && tile!=TILE_POWERUP_BLOCK) {
                local meta=g.world12Metatiles[tileIndex(tx,ty)];
                if(meta in assets.world12.metatiles) texture=assets.world12.metatiles[meta];
            }
            if (texture == null) continue;
            if ((g.world==1 && g.level==1) && world21BlockRestorationPending(g, tx, ty) &&
                !(g.bump.active && g.bump.tx == tx && g.bump.ty == ty)) continue;
            local offsetY = 0.0;
            if (g.bump.active && g.bump.tx == tx && g.bump.ty == ty) {
                if (g.world==1 && g.level==1) {
                    offsetY = world21BlockBumpOffset(g);
                    if (g.bump.frame > 1 && "backgroundErasePending" in g.bump && g.bump.backgroundErasePending) {
                        local origTex = g.bump.tile == TILE_QUESTION || g.bump.tile == TILE_POWERUP_BLOCK ?
                            assets.tiles.questions[g.displayColorPhase] :
                            (g.bump.tile == TILE_BRICK || g.bump.tile == TILE_BRICK_COIN || g.bump.tile == TILE_BRICK_POWERUP || g.bump.tile == TILE_BRICK_STAR ?
                                (g.area == "underground" ? assets.tiles.brickUnderground : assets.tiles.brick) : texture);
                        worldTexture(g, origTex, tx * 16.0, ty * 16.0, 16.0, 16.0);
                    }
                } else {
                // BlockObjMT_Updater prepares these fourteen OAM offsets.
                // Use the same buffered-frame relationship as the coin object.
                // ROM traces expose two carry-dependent block trajectories.
                // A normal brick uses the full -7 apex; the opening power-up
                // block reaches a -6 apex and has the adjacent intermediate
                // values below.  Preserve both observed 14-frame sequences.
                local bumpOffsets = g.bump.tile == TILE_POWERUP_BLOCK ?
                    [-1, -3, -4, -5, -6, -6, -6, -6, -6, -5, -4, -2, -1, 1] :
                    [-1, -3, -5, -6, -6, -7, -7, -7, -6, -5, -4, -3, -1, 1];
                // The hit frame and its first following capture still show
                // the nametable metatile; block-object OAM begins at -1 on
                // the second following capture.
                if (g.bump.frame > 1) {
                    local bumpIndex = g.bump.frame - 2;
                    if (bumpIndex >= bumpOffsets.len())
                        bumpIndex = bumpOffsets.len() - 1;
                    offsetY = bumpOffsets[bumpIndex].tofloat();
                }
                }
            }
            if (tile == TILE_QUESTION || tile == TILE_POWERUP_BLOCK) {
                // ColorRotation advances every eighth frame through the six
                // ROM palette entries; use the pre-rendered exact variants.
                local phase = g.displayColorPhase;
                local questionTextures=g.level==2 && g.area=="underground" ?
                    assets.world12.questions : assets.tiles.questions;
                worldTexture(g, questionTextures[phase], tx * 16.0,
                             ty * 16.0 + offsetY, 16.0, 16.0);
            } else {
                worldTexture(g, texture, tx * 16.0, ty * 16.0 + offsetY, 16.0, 16.0);
            }
        }
    }
}

function playerPalettePhase(g) {
    local p = g.player;
    local frameCounter = floor(g.simTime * NES_FRAME_RATE).tointeger();
    if (p.transformFrames > 0 && p.transformKind == "fire")
        return (frameCounter >> 2) & 3;
    if (p.starTimer > 0.0) {
        // StarInvincibleTimer below eight interval counts slows from a
        // two-frame to an eight-frame palette cadence.
        if (p.starTimer < (8.0 * NES_INTERVAL_FRAMES * FIXED_DT))
            return (frameCounter >> 3) & 3;
        return (frameCounter >> 1) & 3;
    }
    return 0;
}

function marioTextureFromSet(g, set) {
    local p = g.player;
    // PlayerGfxOffset is prepared with the same buffered OAM image as the
    // relative coordinates.  Do not re-decide the action from current RAM
    // flags here: on a take-off frame the visible image is still the prior
    // walking frame even though Player_State is already jumping.
    local visualFrame = p.displayAnimationFrame;
    local visualFacing = p.displayFacing;
    if (visualFrame == -5 || visualFrame == -6) {
        local climbFrame = visualFrame == -5 ? 0 : 1;
        return visualFacing > 0 ? set.climbRight[climbFrame] : set.climbLeft[climbFrame];
    }
    if (p.big) {
        if (visualFrame == -3)
            return visualFacing > 0 ? set.crouchRight : set.crouchLeft;
        if (visualFrame == -2)
            return visualFacing > 0 ? set.jumpRight : set.jumpLeft;
        if (visualFrame == -4)
            return visualFacing > 0 ? set.skidRight : set.skidLeft;
        if (visualFrame >= 0) {
            local bigFrame = visualFrame;
            return visualFacing > 0 ? set.walkRight[bigFrame] : set.walkLeft[bigFrame];
        }
        return visualFacing > 0 ? set.standRight : set.standLeft;
    }
    if (visualFrame == -2)
        return visualFacing > 0 ? set.jumpRight : set.jumpLeft;
    if (visualFrame == -4)
        return visualFacing > 0 ? set.skidRight : set.skidLeft;
    if (visualFrame >= 0) {
        local frame = visualFrame;
        return visualFacing > 0 ? set.walkRight[frame] : set.walkLeft[frame];
    }
    return visualFacing > 0 ? set.standRight : set.standLeft;
}

function marioTexture(g) {
    local p = g.player;
    local luigi = isLuigiActive(g);
    if((isWorld13(g) || isWorld14(g) || isWorld43(g) || isWorld53(g) || isWorld61(g) || isWorld63(g) || isWorld64(g) || isWorld71(g) || isWorld73(g) || isWorld74(g) || isWorld82(g) || isWorld83(g) || isWorld84(g)) && !p.dead && !p.fire &&
       p.displayAnimationFrame<=-30 && p.displayAnimationFrame>=-32) {
        if (luigi) return assets.luigiGrowth[-30-p.displayAnimationFrame][p.displayFacing>0?0:1];
        if(!("world43" in assets)) loadWorld43Assets();
        return assets.world43.growth[-30-p.displayAnimationFrame][p.displayFacing>0?0:1];
    }
    if(isWaterArea(g) && !p.dead && p.displayAnimationFrame<=-10) {
        local waterSet = luigi ? assets.luigiWater : assets.world22;
        return ((((isWorld52Water(g) || isWorld84Water(g))?(g.nesFrameCounter+254):(g.nesFrameCounter+255))&4)==0?waterSet.swimKick:waterSet.swim)[p.big?"big":"small"][p.displayAnimationFrame<=-10?(-10-p.displayAnimationFrame)%3:0][p.displayFacing>0?0:1];
    }
    if (usesGroundObjectRuntime(g)?p.displayAnimationFrame==-7:p.dead) {
        local deadSet = luigi ? assets.luigi : assets.mario;
        return p.facing > 0 ? deadSet.deadRight : deadSet.deadLeft;
    }
    local visualBig=(isWorld13(g) || isWorld14(g) || isWorld43(g) || isWorld53(g) || isWorld61(g) || isWorld63(g) || isWorld64(g) || isWorld71(g) || isWorld73(g) || isWorld74(g) || isWorld82(g) || isWorld83(g) || isWorld84(g)) && "world43DisplaySize" in p?p.world43DisplaySize==0:p.big;
    local palettePhase = playerPalettePhase(g);
    if (palettePhase > 0) {
        local set = visualBig ? assets.marioPalettes[palettePhase].big :
                            assets.marioPalettes[palettePhase].small;
        return marioTextureFromSet(g, set);
    }
    if (p.fire && p.throwingTimer > 0.0)
        return p.facing > 0 ? assets.marioFire.throwRight : assets.marioFire.throwLeft;
    local baseSet = p.fire ? assets.marioFire : (visualBig ? (luigi ? assets.luigiBig : assets.marioBig) : (luigi ? assets.luigi : assets.mario));
    return marioTextureFromSet(g, baseSet);
}

function drawPlayer(g) {
    oamBase=4;
    local p = g.player;
    if (g.state == "nextStageLoad" && g.stageLoadFrames == 165) return;
    if((usesGroundObjectRuntime(g) || (g.world==1 && g.level==1)) && g.state=="areaEntrance" && g.areaEntranceFrames==0) return;
    if (parityIsEnabled() && g.parity.originPending && (isWorld22(g) || isWorld42(g)) && g.stage=="intro") return;
    if ((g.state == "timeBonus" && p.courseClearHidden) || g.state == "raiseFlag" ||
        g.state == "fireworks" || g.state == "postClearDelay" ||
        g.state == "levelComplete" || g.state == "gameOver" || g.state == "warpComplete") return;
    if (p.invulnerable > 0.0 && floor(g.simTime * 14.0).tointeger() % 2 == 0) return;
    // Player_Rel_YPos is prepared before the current movement integration;
    // OAM therefore displays the preceding world Y while RAM already holds
    // the new position (visible during the death jump in particular).
    local spriteWorldY = p.previousY;
    local drawY = p.big && !p.crouching ? spriteWorldY : spriteWorldY - 16.0;
    local texture = marioTexture(g);
    if (p.transformFrames > 0 && p.transformKind != "fire" && !isWorld13(g) && !isWorld14(g) && !isWorld43(g) && !isWorld53(g) && !isWorld61(g) && !isWorld63(g) && !isWorld64(g) && !isWorld71(g) && !isWorld73(g) && !isWorld74(g) && !isWorld82(g) && !isWorld83(g) && !isWorld84(g)) {
        local frame = floor(p.transformFrames / 4).tointeger() % 2;
        local luigi = isLuigiActive(g);
        if (p.transformKind == "grow" && frame == 0) {
            local smallSet = luigi ? assets.luigi : assets.mario;
            texture = p.facing > 0 ? smallSet.standRight : smallSet.standLeft;
            drawY = p.y;
        } else if (p.transformKind == "shrink" && frame == 1) {
            local bigSet = luigi ? assets.luigiBig : assets.marioBig;
            texture = p.facing > 0 ? bigSet.standRight : bigSet.standLeft;
            drawY = p.y - 16.0;
        }
    }
    // OAM Y stores the scanline before the first visible sprite row.
    // Player_Rel_XPos is prepared alongside Player_Rel_YPos before movement
    // and scrolling.  previousX combined with the buffered display camera is
    // the same relative coordinate, without frame-dependent inset guesses.
    if (p.dead && !usesGroundObjectRuntime(g)) {
        worldTexture(g, texture, floor(p.previousX), floor(drawY) + 1.0,
                     16.0, 32.0);
    } else {
        screenOamTexture(texture, floor(p.displayRelX),
                      floor(p.displayRelY) + 1.0,
                      16.0, 32.0);
    }
}

function drawPowerUps(g, behindTiles, afterHud=false) {
    foreach (item in g.powerups) {
        if (!item.displayActive || !item.displayVisible) continue;
        if (item.displayEmerging != behindTiles) continue;
        local foregroundStar=usesGroundObjectRuntime(g) && item.kind=="star" && !item.displayEmerging;
        if(foregroundStar!=afterHud) continue;
        local texture = assets.items.mushroom;
        if (item.kind == "flower") texture = assets.items.flower;
        if (item.kind == "oneup") texture = assets.items.oneUp;
        if (item.kind == "star") texture = usesGroundObjectRuntime(g)?
            assets.world21.starPalettes[item.displayPalette]:assets.items.star;
        if(usesGroundObjectRuntime(g) || isWorld14(g) || isWorld64(g) || isWorld74(g) || isWorld84(g)) {
            oamBase=isWorld84(g)?world84OamOffset(g,5):isWorld74(g)?world74OamOffset(g,5):isWorld64(g)?world64OamOffset(g,5):isWorld14(g)?world14OamOffset(g,5):world21OamOffset(g,5);
            local drawX=floor(item.displayX-visualCameraX(g));
            local drawY=floor(item.displayRomY+POWERUP_DRAW_Y_OFFSET);
            if(isWorld83(g) && item.kind=="mushroom" && "hammerBros" in g && g.hammerBros.integrated) {
                // Misc slots 3 and 4 share OAM bytes $a8/$ac (top row) and $b0/$b4 (bottom row)
                // with enemy slot 5 (PowerUp). DrawHammer runs after DrawPowerUp and overwrites them.
                local hitTop=false,hitBottom=false;
                foreach(h in g.hammerBros.displayHammers) if(h!=null) {
                    if(h.slot==3) hitTop=true;
                    if(h.slot==4) hitBottom=true;
                }
                if(hitTop && hitBottom) continue;
                if(hitBottom) {screenOamTexture(assets.world83.mushroomTop,drawX,drawY,16,8);continue;}
                if(hitTop) {screenOamTexture(assets.world83.mushroomBottom,drawX,drawY+8,16,8);continue;}
                texture=assets.world83.mushroom;
            }
            screenOamTexture(texture,drawX,drawY,16,16);
        } else worldTexture(g, texture, floor(item.displayX),
                     floor(item.displayRomY + POWERUP_DRAW_Y_OFFSET), 16.0, 16.0);
    }
}

function drawLevelCoins(g) {
    foreach (coin in g.levelCoins) {
        if (!coin.active && !("visualErasePending" in coin && coin.visualErasePending)) continue;
        local phase = g.displayColorPhase;
        local texture = isWorld32(g)?world32CoinTexture(g):isWaterArea(g)?assets.world22.coins[phase]:isWorld43(g)?assets.world43.coins[phase]:isWorld33(g)?assets.world33.coins[phase]:isWorld84(g)?world84Assets.coins[phase]:isWorld74(g)?world74Assets.coins[phase]:isWorld64(g)?world64Assets.coins[phase]:isWorld54(g)?world54Assets.coins[phase]:isWorld44(g)?world44Assets.coins[phase]:isWorld34(g)?world34Assets.coins[phase]:isWorld24(g)?world24Assets.coins[phase]:isWorld23(g)?assets.world23.coins[phase]:isWorld73(g)?assets.world73.coins[phase]:
            g.level == 3 || (isWorld42(g) && g.stage=="vineWarp") || (isWorld41(g) && g.area=="main") || (isWorld52(g) && g.area=="main") || (isWorld61(g) && g.area=="main") || (isWorld81(g) && g.area=="main") || (usesGroundObjectRuntime(g) && g.area=="sky") ? assets.world13.coins[phase] :
            assets.items.undergroundCoins[phase];
        worldTexture(g, texture,
                     floor(coin.x), floor(coin.y), 16.0, 16.0);
    }
}

function drawFireballs(g) {
    foreach (fireball in g.fireballs) {
        if (!fireball.active) continue;
        if (fireball.exploding) {
            local frame = floor((6 - fireball.explosionFrames) / 2).tointeger();
            if (frame < 0) frame = 0;
            if (frame > 2) frame = 2;
            worldTexture(g, assets.items.fireballExplosions[frame],
                         floor(fireball.x - 4.0), floor(fireball.y - 4.0), 16.0, 16.0);
        } else {
            local frame = floor(g.simTime * 15.0).tointeger() % 2;
            worldTexture(g, assets.items.fireballs[frame],
                         floor(fireball.x), floor(fireball.y), 8.0, 8.0);
        }
    }
}

function drawEnemy(g, e) {
    if(isCannonBullet(e)) {drawCannonBullet(g,e);return;}
    if(isWarpEntryBeetle(e)) {drawWarpEntryBeetle(g,e);return;}
    if(e.kind=="lakitu" || e.kind=="spiny") {drawLakituEnemy(g,e);return;}
    if(e.kind=="hammerBro") {drawHammerBro(g,e);return;}
    if(isWorld33(g) || isWorld43(g) || isWorld53(g)) oamBase=world33OamOffset(g,e.slot>=0?e.slot:e.erasedSlot);
    else if(usesGroundObjectRuntime(g) || (g.world==1 && g.level==1)) oamBase=world21OamOffset(g,e.slot>=0?e.slot:e.erasedSlot);
    if (!e.alive && e.erasedDisplayFrames <= 0) return;
    if(usesGroundObjectRuntime(g) && !e.displayGraphicsVisible) return;
    // EnemyGfxHandler suppresses the object once its origin is in the left
    // offscreen region (EnemyOffscrBitsMasked bit 2).  Letting the host clip
    // the corrected 16px texture would leak a one-pixel sliver that the NES
    // OAM writer has already hidden.
    if (e.x < g.cameraX && !(g.world==1 && g.level==1) && g.level!=3 && !usesGroundObjectRuntime(g)) return;
    local visualState = e.displayState;
    local levelTexture=isWorld52(g)?world52EnemyTexture(g,e,visualState):isWorld42(g)?world42EnemyTexture(g,e,visualState):(g.level==3 && !isWorld83(g))?world13EnemyTexture(g,e,visualState):null;
    local texture = null;
    // Shell collision bounds shorten while keeping the same feet position.
    // Recover the invariant sprite origin instead of mixing a delayed pose
    // with the live collision top (which moves down ten pixels on a stomp).
    local y = e.kind=="koopa"?e.y+e.height-24.0:e.y;
    if((g.level==3 || usesGroundObjectRuntime(g) || (g.world==1 && g.level==1)) && e.kind=="goomba") y=e.displayY;
    local height = 24.0;
    if (visualState == "flipped") {
        texture = e.kind == "koopa" ? assets.enemies.greenShell[0] : assets.enemies.goomba;
        if(levelTexture!=null) texture=levelTexture;
        local flippedY = e.y - (e.kind == "koopa" ? 10.0 : 8.0);
        worldTextureRotated(g, texture, floor(e.x - 1.0), floor(flippedY),
                            16.0, height, 180.0);
        return;
    } else if (e.kind == "goomba" && visualState == "defeated") {
        texture = g.level == 2 && g.area == "underground" ?
            (isWorld42(g)?assets.world42.goombaDefeated:assets.world12.goombaDefeated) : assets.enemies.goombaDefeated;
    } else if (e.kind == "koopa" &&
               (visualState == "shell" || visualState == "shellMoving")) {
        // The first image is the fully closed shell. The exposed-feet image
        // is a late revival warning, never the moving shell's normal frame.
        local shellFrame = visualState == "shellMoving" ? 0 : e.displayShellFrame;
        texture = assets.enemies.greenShell[shellFrame];
        if(levelTexture!=null) texture=levelTexture;
    } else if (e.kind == "koopa") {
        local frame = floor(g.simTime * 7.0).tointeger() % 2;
        // TimerControl suppresses EnemyGfxHandler's alternate CHR frame.
        if(usesGroundObjectRuntime(g) || (g.world==1 && g.level==1)) frame=e.displayGfxFrame;
        local facing=(usesGroundObjectRuntime(g) || (g.world==1 && g.level==1))?e.displayFacing:(e.vx<0?-1:1);
        texture = facing < 0 ? assets.enemies.koopaLeft[frame] :
                               assets.enemies.koopaRight[frame];
        if(levelTexture!=null) texture=levelTexture;
        if(usesGroundObjectRuntime(g) && "greenJump" in e && ((isWorld52(g) || isWorld62(g) || isWorld71(g) || isWorld81(g) || isWorld82(g) || isWorld83(g))?e.displayParatroopa:e.greenJump))
            texture=facing<0?assets.world21.wingsLeft[frame]:assets.world21.wingsRight[frame];
    } else {
        // EnemyGfxHandler sees the counter from the gameplay pass that built
        // the visible OAM buffer (two counts behind this render-side value).
        // TimerControl freezes the last prepared direction after Mario dies.
        local gfxCounter = (g.nesFrameCounter + (isWorld12(g) && hasPipeAreaTasks(g)?255:254)) & 0xFF;
        // Goombas animate by XOR-flipping their base left-facing attributes
        // when FrameCounter bit 3 is clear; the CHR image itself is unchanged.
        // The two extracted textures are those two horizontal orientations.
        local frame = (usesGroundObjectRuntime(g) || (g.world==1 && g.level==1))?e.displayGfxFrame:g.goombaVisualFrame;
        if (!g.player.dead && !usesGroundObjectRuntime(g) && !(g.world==1 && g.level==1)) {
            local counterBitSet = (gfxCounter & 0x08) != 0;
            local movingLeft = e.vx < 0.0;
            frame = counterBitSet == movingLeft ? 1 : 0;
        }
        texture = g.level == 2 && g.area == "underground" ?
            (isWorld42(g)?assets.world42.goombas[frame]:assets.world12.goombas[frame]) : assets.enemies.goombas[frame];
    }
    // RelativeEnemyPosition is prepared before EnemyMovementSubs.  With the
    // host-side post-movement coordinate, left-moving Goombas need a one-pixel
    // rollback and right-moving Goombas the opposite half-step compensation.
    // This is independent of ScrollAmount (notably during pipe-exit entrance).
    // The rollback only compensates a movement pass that has already changed
    // the host coordinate.  A lethal player collision skips EnemyMovementSubs
    // and TimerControl then freezes that pre-movement OAM position, so keeping
    // the one-pixel lead during the death sequence would move the frozen
    // Goomba one pixel to the right of the ROM image.
    local goombaMotionLead = g.player.dead ? 0.0 :
        (e.state == "defeated" ? e.stompDisplayLead :
            (e.vx > 0.0 ? -1.0 : 1.0));
    local defeatedGoomba = e.kind == "goomba" && visualState == "defeated";
    // State $04 uses only the bottom OAM row ($ef).  Its stored X is the
    // unadjusted relative coordinate and the 24px extracted canvas therefore
    // starts eight pixels above the host collision top.
    local drawX = defeatedGoomba ? e.x :
        (e.kind == "goomba" ? e.x + goombaMotionLead : e.x - 1.0);
    local drawY = defeatedGoomba ? y - 8.0 :
        (e.kind == "goomba" ? y - 9.0 : y);
    if((usesGroundObjectRuntime(g) || (g.world==1 && g.level==1)) && e.kind=="koopa" &&
        (visualState=="walking" || visualState=="falling")) {
        // OAM owns the buffered pre-movement origin; visible scanlines start
        // one pixel below the stored NES sprite Y coordinate.
        // A lethal collision stops movement before OAM is rebuilt on
        // subsequent frozen passes; the live origin then replaces old X.
        drawX=e.displayX;drawY=e.displayY+e.displayHeight-24.0+((usesGroundObjectRuntime(g) || (e.state=="walking" || e.state=="falling"))?1.0:0.0);
    }
    if((usesGroundObjectRuntime(g) || (g.world==1 && g.level==1)) && e.kind=="goomba" &&
        (visualState=="walking" || visualState=="falling" ||
         (visualState=="defeated" && "defeatedMotionRaw" in e && e.defeatedMotionRaw!=4))) drawX=e.displayX;
    if(usesGroundObjectRuntime(g) && e.kind=="koopa" && (visualState=="shell" || visualState=="shellMoving")) {
        drawX=e.displayX;drawY=e.displayY+e.displayHeight-24.0+(("beetle" in e && e.beetle)?2.0:3.0);
    }
    if (g.level == 3 && !isWorld83(g)) {
        if (e.kind == "koopa") {
            // RelativeEnemyPosition uses the pre-movement X and visible OAM
            // scanline Y for the red enemy slots.
            drawX += 1.0;
            drawY -= 1.0;
            if(visualState=="walking" || visualState=="falling") {
                drawY=e.displayY+e.displayHeight-24.0+1.0;
            }
            if(isWorld13(g) && (visualState=="shell" || visualState=="shellMoving")) {
                drawX=e.displayX;drawY=e.displayY+e.displayHeight-24.0+3.0;
            }
        }
        if(visualState=="walking" || visualState=="falling") drawX=e.displayX;
    }
    local overwrittenHead=false;
    if(usesGroundObjectRuntime(g) || isWorld13(g) || isWorld33(g) || isWorld43(g))
        foreach(score in g.floatingScores) if(score.owner==e && score.age>=1 && !((isWorld13(g) || isWorld52(g) || isWorld62(g) || isWorld71(g) || isWorld81(g) || isWorld82(g) || isWorld83(g)) && e.kind=="koopa" && (e.state=="walking" || e.state=="falling")))
            overwrittenHead=true;
    if(g.level==3 || usesGroundObjectRuntime(g) || (g.world==1 && g.level==1 && (oamCollecting || oamMasking || drawX <= visualCameraX(g) || drawX - visualCameraX(g) >= 240.0))) {
        screenOamTexture(texture,floor(drawX)-visualCameraX(g),floor(drawY),16.0,height,
            // World 2-1 edge bits belong to the same prepared OAM image.
            // Other paths retain their integer pre-movement reconstruction.
            (isWorld43(g) && "world43DisplayClipX" in e)?e.world43DisplayClipX:
            ((usesGroundObjectRuntime(g) || (g.world==1 && g.level==1))?floor(drawX):floor(e.previousX+(e.vx<0.0?0.5:0.0)))-
                visualCameraX(g),0,overwrittenHead?1:0);
    } else worldTexture(g, texture, floor(drawX), floor(drawY), 16.0, height);
}

function drawFlag(g) {
    renderOffsetY=g.displayBackgroundYOffset;
    for (local y = 48.0; y <= 176.0; y += 16.0)
        worldTexture(g, (isWorld83(g)?assets.world83.metatiles[0x25]:isWorld82(g)?assets.world82.metatiles[0x25]:isWorld81(g)?assets.world81.metatiles[0x25]:isWorld71(g)?assets.world71.metatiles[0x25]:isWorld63(g)?assets.world63.metatiles[0x25]:isWorld62(g)?assets.world62.metatiles[0x25]:isWorld61(g)?assets.world61.metatiles[0x25]:isWorld51(g)?assets.world51.metatiles[0x25]:isWorld52(g)?assets.world52.metatiles[0x25]:isWorld43(g)?assets.world43.metatiles[0x25]:isWorld31(g)?assets.world31.metatiles[0x25]:(isWorld32(g)?world32FlagpoleTexture(false):assets.scenery.flagShaft)), g.flagX, y, 16.0, 16.0);
    // The flagpole-ball metatile stores its eight visible scanlines in the
    // lower half of a 16px canvas.  FlagpoleObject places that metatile at
    // row 2, so its visible outline starts at y=40.
    worldTexture(g, (isWorld83(g)?assets.world83.metatiles[0x24]:isWorld82(g)?assets.world82.metatiles[0x24]:isWorld81(g)?assets.world81.metatiles[0x24]:isWorld71(g)?assets.world71.metatiles[0x24]:isWorld63(g)?assets.world63.metatiles[0x24]:isWorld62(g)?assets.world62.metatiles[0x24]:isWorld61(g)?assets.world61.metatiles[0x24]:isWorld51(g)?assets.world51.metatiles[0x24]:isWorld52(g)?assets.world52.metatiles[0x24]:isWorld43(g)?assets.world43.metatiles[0x24]:isWorld31(g)?assets.world31.metatiles[0x24]:(isWorld32(g)?world32FlagpoleTexture(true):assets.scenery.flagBall)), g.flagX, 32.0, 16.0, 16.0);
    renderOffsetY=0.0;
    // OAM Y is the scanline immediately above a sprite.  EnemyGfxHandler
    // writes the flag at g.flagY, and the PPU exposes its first pixel at +1.
    if((g.level==3 || usesGroundObjectRuntime(g) || isWorld22(g) || (g.world==1 && g.level==1)) && (!isWorld61(g) || g.flagX-8.0-visualCameraX(g)>=0.0) && (!isWorld83(g) || g.flagX-8.0-visualCameraX(g)>0.0) && g.flagX-8.0-visualCameraX(g)<240.0)
        screenOamTexture(isWorld63(g)?assets.world63.flag:assets.scenery.flagpoleFlag,g.flagX-8.0-visualCameraX(g),
            g.displayFlagY+1.0,16.0,16.0,g.flagX-g.cameraX,
            // FlagpoleGfxHandler adds 8 then 12 to relative X for the score
            // baseline. ADC #8 for the third sprite retains that carry.
            g.flagX-8.0-visualCameraX(g)>=236.0?1:0);
    else if(g.level!=3 && !usesGroundObjectRuntime(g) && !isWorld22(g) && !(g.world==1 && g.level==1)) worldTexture(g, assets.scenery.flagpoleFlag,
                 g.flagX - 8.0, g.displayFlagY + 1.0, 16.0, 16.0);
}

function drawFireworks(g) {
    foreach (burst in ((isWorld12Strict(g) || isWorld22(g) || g.world==3 || isWorld43(g) || isWorld51(g) || isWorld61(g) || isWorld62(g) || isWorld71(g) || isWorld73(g) || isWorld81(g) || isWorld82(g) || isWorld83(g)) && "displayFireworks" in g?g.displayFireworks:g.fireworks)) {
        local frame = floor((24 - burst.frames) / 8).tointeger();
        if (frame < 0) frame = 0;
        if (frame > 2) frame = 2;
        worldTexture(g, assets.items.fireballExplosions[frame],
                     burst.x-((isWorld12Strict(g) || isWorld22(g) || g.world==3 || isWorld43(g) || isWorld51(g) || isWorld61(g) || isWorld62(g) || isWorld71(g) || isWorld73(g) || isWorld81(g) || isWorld82(g) || isWorld83(g))?4:0), burst.y-((isWorld12Strict(g) || isWorld22(g) || g.world==3 || isWorld43(g) || isWorld51(g) || isWorld61(g) || isWorld62(g) || isWorld71(g) || isWorld73(g) || isWorld81(g) || isWorld82(g) || isWorld83(g))?3:0), 16.0, 16.0);
    }
}

function drawCastle(g) {
    if((isWorld12(g) || isWorld22(g) || isWorld42(g)) && g.stage=="intro") return;
    if(usesGroundObjectRuntime(g)) {
        if(g.castleFlagVisible && !isWorld83(g)) worldTexture(g,assets.scenery.castleFlag,
            g.castleX+32,g.displayCastleFlagY+1,16,16);
        return;
    }
    // World 1-3 carries its full castle in the area tilemap and has no
    // castle-object star flag. The course-clear flagpole flag is separate.
    if (g.level == 3) return;
    local x = g.castleX;
    local wall = assets.scenery.castleWall;
    // DrawStarFlag writes attribute $22: palette 2, behind opaque background.
    // Draw before the castle so the rising flag is hidden by its brickwork.
    // castleFlagY is the ROM OAM coordinate; pixels start one scanline later.
    if (g.castleFlagVisible)
        worldTexture(g, assets.scenery.castleFlag,
                     x + 32.0, (isWorld22(g)?g.displayCastleFlagY:((g.world==1 && g.level==1 && g.state=="raiseFlag")?g.displayCastleFlagY:g.castleFlagY)) + 1.0, 16.0, 16.0);
    // First five rows of CastleMetatiles ($45-$4b), consumed row-major by
    // CastleObject in World 1-1.  Keeping the ROM's metatile identities here
    // matters: several shapes look interchangeable at a glance but use
    // different CHR quadrants and palette pixels.
    for (local col = 1; col <= 3; col += 1)
        worldTexture(g, assets.scenery.castleTop,
                     x + col * 16.0, 128.0, 16.0, 16.0);
    worldTexture(g, assets.scenery.castleWindowLeft,
                 x + 16.0, 144.0, 16.0, 16.0);
    worldTexture(g, wall, x + 32.0, 144.0, 16.0, 16.0);
    worldTexture(g, assets.scenery.castleWindowRight,
                 x + 48.0, 144.0, 16.0, 16.0);
    worldTexture(g, assets.scenery.castleTop, x, 160.0, 16.0, 16.0);
    worldTexture(g, assets.scenery.castleTop, x + 64.0, 160.0, 16.0, 16.0);
    for (local col = 1; col <= 3; col += 1)
        worldTexture(g, assets.scenery.castleTopBrick,
                     x + col * 16.0, 160.0, 16.0, 16.0);
    for (local row = 1; row <= 2; row += 1)
        for (local col = 0; col < 5; col += 1)
            worldTexture(g, wall, x + col * 16.0,
                         160.0 + row * 16.0, 16.0, 16.0);
    worldTexture(g, assets.scenery.castleEntranceTop, x + 32.0, 176.0, 16.0, 16.0);
    worldTexture(g, assets.scenery.castleEntranceBottom, x + 32.0, 192.0, 16.0, 16.0);
}

function coinEffectDrawY(effect) {
    if (effect.displayPhase == "coin") {
        // Visible-top displacements from CoinBlock's spawn origin, including
        // the OAM/PPU scanline relationship. The reference block was at Y=144
        // (spawn Y=128); absolute captured screen coordinates must not be
        // reused for blocks on other rows. CoinBlock derives Y from the block
        // and ProcJumpCoin applies the same gravity regardless of that row.
        local offsets = [
            -5, -10, -15, -19, -22, -26, -29, -32,
            -34, -36, -38, -40, -41, -42, -43, -43,
            -43, -43, -42, -41, -40, -38, -36, -34,
            -32, -29, -26, -22, -19, -15, -10
        ];
        local index = effect.frame - 2;
        if (index < 0) index = 0;
        if (index >= offsets.len()) index = offsets.len() - 1;
        return effect.y + offsets[index] + effect.spawnCarryYOffset;
    }
    // DrawFloateyNumber_Coin retains the coin's Y, then raises the number.
    local scoreIndex = effect.scoreFrame-("scorePhaseOffset" in effect?effect.scorePhaseOffset:0);
    // A transition on an odd ROM frame retains the initial Y for one
    // extra presentation pass; its negative half-step must not be clamped.
    return effect.y - 5.0 - floor(scoreIndex / 2.0) + ("scoreOriginOffset" in effect?effect.scoreOriginOffset:0);
}

function drawCoinEffect(g, effect) {
    if (effect.active || ((usesGroundObjectRuntime(g) || isWorld14(g) || isWorld84(g) || (g.world==1 && g.level==1)) && effect.displayActive)) {
        if (effect.displayPhase == "coin") {
            // The misc object is initialized in RAM before its two OAM sprites
            // reach the visible DMA page.
            if (effect.frame <= ((usesGroundObjectRuntime(g) || isWorld14(g) || isWorld84(g) || (g.world==1 && g.level==1))?1:2)) return;
            // JCoinGfxHandler selects $60-$63 directly from
            // (FrameCounter >> 1) & 3.  The visible DMA page is three counter
            // values behind the render-side counter at this capture point.
            local visibleCounter = (g.nesFrameCounter + (isWorld42(g)?255:254)) & 0xFF;
            local tileFrame = (visibleCounter >> 1) & 3;
            worldTexture(g, assets.items.jumpCoins[tileFrame],
                         effect.x,
                         coinEffectDrawY(effect), 8.0, 16.0);
        } else {
            local texture = assets.items.score200;
            local sy = coinEffectDrawY(effect);
            if((isWorld52(g) || isWorld71(g) || isWorld83(g)) && oamMasking && "miscSlot" in effect && effect.miscSlot>=0) {
                local sx = floor(effect.displayX - visualCameraX(g));
                local offset = world21ShuffledOamOffset(g, 0x90 + effect.miscSlot * 8);
                texture = floatingScoreOamTexture(texture, sx, floor(sy), offset, null, 0, 0, 255, 255);
            }
            worldTexture(g, texture,
                         effect.displayX,
                         sy, 16.0, 8.0);
        }
    }
}

function floatingScoreDrawY(g,score) {
    // A falling Koopa can enter the stopped-shell state without shortening
    // its collision box. Convert that retained 24px box to the 14px shell
    // origin used by the score record before applying the OAM Y offset.
    local originCorrection=isWorld31(g) && score.owner.kind=="koopa" &&
        (score.owner.state=="shell" || score.owner.state=="shellMoving") ?
        score.owner.height-14.0 : 0.0;
    local y=score.displayY+originCorrection;
    return y-((!isWorld13(g) && !isWorld53(g) && !isWorld52(g) && !isWorld61(g) && !isWorld62(g) && !isWorld63(g) && !isWorld71(g) && !isWorld81(g) && !isWorld83(g) && y<24.0)?8.0:7.0);
}

function floatingScorePixelCovered(column,row,offset,covers) {
    local key=offset+(column<8?0:4);
    foreach(cover in covers) {
        if(cover.key>=key) continue;
        // Score positions are integral screen pixels stored as floats.
        // Squirrel's bit shifts require an integer scanline index.
        local cx=(column-cover.dx).tointeger(),cy=(row-cover.dy).tointeger();
        if(cx>=0 && cx<8 && cy>=0 && cy<8 && (cover.rows&(1<<cy))!=0 &&
           cover.pixels.getPixelA(cx,cy)>0) return true;
    }
    return false;
}

if (!("floatingScorePriorityTextures" in getroottable())) floatingScorePriorityTextures <- {};
function floatingScoreOamTexture(texture,x,y,offset,cover,dx,dy,leftMask,rightMask) {
    // FloateyNumbersRoutine replaces two enemy OAM cells. Drawing the number
    // after all enemies must not let it cover an opaque lower-index enemy.
    // Keep the two cell indexes separate across the 16px score texture.
    local keys=[];
    foreach(key,entry in oamEntries)
        if(key<offset+4 && "texture" in entry && entry.x<x+16 && entry.x+8>x &&
           entry.y<y+8 && entry.y+8>y) keys.append(key);
    if(keys.len()==0) return occludedOamTexture(texture,cover,dx,dy,leftMask,rightMask);
    keys.sort();
    local covers=[],variant=""+offset+":"+leftMask+":"+rightMask+":"+
        (cover==null?"none":oamTexturePaths[cover])+":"+dx+":"+dy;
    foreach(key in keys) {
        local entry=oamEntries[key],rows=key in oamLineMasks?oamLineMasks[key]:255;
        if(rows==0) continue;
        local cx=entry.x-x,cy=entry.y-y;
        covers.append({key=key,dx=cx,dy=cy,rows=rows,
            pixels=eve.Image().newImageDataFromFile(oamTexturePaths[entry.texture])});
        variant+=":"+key+":"+oamTexturePaths[entry.texture]+":"+cx+":"+cy+":"+rows;
    }
    if(!(texture in floatingScorePriorityTextures)) floatingScorePriorityTextures[texture] <- {};
    local cache=floatingScorePriorityTextures[texture];
    if(variant in cache) return cache[variant];
    local pixels=eve.Image().newImageDataFromFile(oamTexturePaths[texture])["clone"]();
    local block=cover==null?null:eve.Image().newImageDataFromFile(oamTexturePaths[cover]);
    for(local row=0;row<8;row+=1) for(local column=0;column<16;column+=1) {
        local hidden=((column<8?leftMask:rightMask)&(1<<row))==0;
        local bx=column-dx,by=row-dy;
        if(block!=null && bx>=0 && bx<block.getWidth() && by>=0 && by<block.getHeight() &&
           block.getPixelA(bx,by)>0) hidden=true;
        if(hidden || floatingScorePixelCovered(column,row,offset,covers))
            pixels.setPixel(column,row,0.0,0.0,0.0,0.0);
    }
    local clipped=gfx.newTexture(pixels,false,false);
    gfx.setTextureSampler(clipped,"nearest","none",1.0,0.0);
    cache[variant] <- clipped;
    return clipped;
}

function drawEffects(g) {
    foreach (effect in g.archivedCoinEffects) drawCoinEffect(g, effect);
    drawCoinEffect(g, g.coinEffect);
    foreach (piece in g.brickDebris) {
        if (!piece.active) continue;
        worldTexture(g, assets.items.brickFragment,
                     floor(piece.x), floor(piece.y), 8.0, 8.0);
    }
    local w82TopScoreSlot = -1;
    if (isWorld82(g)) {
        foreach (sc in g.floatingScores) if (sc.age > 0) {
            local s = sc.owner.slot >= 0 ? sc.owner.slot : sc.owner.erasedSlot;
            if (s > w82TopScoreSlot) w82TopScoreSlot = s;
        }
    }
    local maxWorld83HbScoreSlot = -1;
    if (isWorld83(g)) {
        // FloateyNumbersRoutine ($8523) writes every Hammer Bro's score to the
        // same shared OAM offset ($06ec); the highest active slot overwrites lower slots.
        foreach (s in g.floatingScores) {
            if (s.age <= 0 || s.owner.kind != "hammerBro") continue;
            local sl = s.owner.slot >= 0 ? s.owner.slot : s.owner.erasedSlot;
            if (sl > maxWorld83HbScoreSlot) maxWorld83HbScoreSlot = sl;
        }
    }
    foreach (score in g.floatingScores) {
        if (score.age <= 0) continue;
        if (isWorld82(g) && w82TopScoreSlot >= 0) {
            local s = score.owner.slot >= 0 ? score.owner.slot : score.owner.erasedSlot;
            if (s >= 0 && s < w82TopScoreSlot) continue;
        }
        if (isWorld83(g) && score.owner.kind == "hammerBro") {
            local sl = score.owner.slot >= 0 ? score.owner.slot : score.owner.erasedSlot;
            if (sl < maxWorld83HbScoreSlot) continue;
        }
        if((isWorld13(g) || isWorld43(g) || isWorld53(g) || isWorld61(g) || isWorld63(g) || isWorld64(g) || isWorld73(g) || isWorld74(g) || isWorld84(g)) && score.control==6 && !("world43" in assets)) loadWorld43Assets();
        local texture = score.control == 1 ? assets.items.score100 :
                        (score.control == 2 ? assets.items.score200 :
                         (score.control == 3 ? assets.items.flagScores[3] :
                          ((isWorld13(g) || isWorld14(g) || isWorld43(g) || isWorld53(g) || isWorld61(g) || isWorld63(g) || isWorld64(g) || isWorld73(g) || isWorld74(g) || isWorld84(g)) && score.control==6?assets.world43.score1000:
                           (isWorld52(g) && score.control==6?assets.world52.score1000:
                            ((isWorld71(g) || isWorld82(g) || isWorld83(g)) && score.control==6?(isWorld83(g)?assets.world83.score1000:isWorld82(g)?assets.world82.score1000:assets.world71.score1000):null)))));
        if (texture != null) {
            // The first enemy OAM row is replaced, not an additional pair.
            local y=floatingScoreDrawY(g,score);
            if(usesGroundObjectRuntime(g) || isWorld14(g) || isWorld33(g) || isWorld43(g) || isWorld53(g) || isWorld63(g) || isWorld64(g) || isWorld73(g) || isWorld74(g) || isWorld84(g)) {
                local slot=score.owner.slot>=0?score.owner.slot:score.owner.erasedSlot;
                if(slot>=0) {
                    local offset=isWorld84(g)?world84OamOffset(g,slot):isWorld74(g)?world74OamOffset(g,slot):isWorld73(g)?world73OamOffset(g,slot):isWorld64(g)?world64OamOffset(g,slot):isWorld14(g)?world14OamOffset(g,slot):(isWorld33(g) || isWorld43(g) || isWorld53(g) || isWorld63(g))?world33OamOffset(g,slot):
                        (isWorld82(g)?world21ShuffledOamOffset(g,0xd8):((isWorld52(g) || isWorld71(g) || isWorld83(g))?world21ShuffledOamOffset(g,0xd8+slot*8):world21OamOffset(g,slot)));
                    if(oamCollecting) {
                        if((isWorld52(g) || isWorld71(g) || isWorld82(g) || isWorld83(g)) && texture in oamTextureCells) {
                            local cells=oamTextureCells[texture].cells;
                            oamEntries[offset] <- {x=floor(score.x).tointeger(),y=floor(y).tointeger(),texture=cells[0]};
                            oamEntries[(offset+4)&255] <- {x=floor(score.x).tointeger()+8,y=floor(y).tointeger(),texture=cells[1]};
                        } else {
                            oamEntries[offset] <- {y=floor(y).tointeger()};
                            oamEntries[offset+4] <- {y=floor(y).tointeger()};
                        }
                        continue;
                    }
                    local leftMask=oamMasking && offset in oamLineMasks?oamLineMasks[offset]:255;
                    local rightMask=oamMasking && (offset+4) in oamLineMasks?oamLineMasks[offset+4]:255;
                    local cover=null,dx=0,dy=0;
                    if(usesGroundObjectRuntime(g) && g.bump.active && g.bump.frame>1 && "slot" in g.bump &&
                       world21ShuffledOamOffset(g,0xd8+g.bump.slot*16)<offset) {
                        dx=floor(g.bump.tx*16.0-visualCameraX(g)-score.x).tointeger();
                        dy=floor(g.bump.ty*16.0+world21BlockBumpOffset(g)-y).tointeger();
                        local tile=getTile(g,g.bump.tx,g.bump.ty);
                        cover=isWorld83(g)?world83TileTexture(g,g.bump.tx,g.bump.ty,tile):isWorld82(g)?world82TileTexture(g,g.bump.tx,g.bump.ty,tile):isWorld81(g)?world81TileTexture(g,g.bump.tx,g.bump.ty,tile):isWorld71(g)?world71TileTexture(g,g.bump.tx,g.bump.ty,tile):isWorld42(g)?world42BlockSpriteTexture(g,tile):isWorld52(g)?world52TileTexture(g,g.bump.tx,g.bump.ty,tile):isWorld31(g)?world31TileTexture(g,g.bump.tx,g.bump.ty,tile):
                            world21TileTexture(g,g.bump.tx,g.bump.ty,tile);
                    }
                    texture=(isWorld31(g) || isWorld52(g) || isWorld61(g) || isWorld62(g) || isWorld71(g) || isWorld81(g) || isWorld82(g) || isWorld83(g)) && oamMasking?
                        floatingScoreOamTexture(texture,score.x,y,offset,cover,dx,dy,leftMask,rightMask):
                        occludedOamTexture(texture,cover,dx,dy,leftMask,rightMask);
                }
            }
            screenTexture(texture,score.x,y,16.0,8.0);
        }
    }
    // FlagpoleScore becomes visible after the same two-stage OAM handoff as
    // the other enemy-object sprites.  It is composed before Mario, whose
    // lower OAM index masks the overlapping digits while he changes sides.
    if (g.flagScoreAge >= 1 && g.flagScoreIndex >= 0 && g.flagScoreIndex < 5 &&
        (!isWorld61(g) || g.flagX - 8.0 - visualCameraX(g) >= 0.0) &&
        (!isWorld83(g) || g.flagX - 8.0 - visualCameraX(g) > 0.0))
        worldTexture(g, isWorld63(g)?assets.world63.flagScores[g.flagScoreIndex]:assets.items.flagScores[g.flagScoreIndex],
                     g.flagX + 12.0, g.displayFlagScoreY + 1.0, 16.0, 8.0);
}

function drawHudGlyphs(glyphs, x, y) {
    for (local i = 0; i < glyphs.len(); i += 1)
        screenTexture(assets.hudFont[glyphs[i]], x + i * 8.0, y, 8.0, 8.0);
}

function drawHudNumber(value, digits, x, y, blankLeading = false) {
    local divisor = 1;
    for (local i = 1; i < digits; i += 1) divisor *= 10;
    local shown = !blankLeading;
    for (local i = 0; i < digits; i += 1) {
        local digit = floor(value / divisor).tointeger() % 10;
        if (digit != 0 || i == digits - 1) shown = true;
        local glyph = shown ? digit : 0x24;
        screenTexture(assets.hudFont[glyph], x + i * 8.0, y, 8.0, 8.0);
        divisor = divisor / 10;
    }
}

function drawHud(g) {
    if("loadingHideHud" in g && g.loadingHideHud) {
        if(isWorld84(g)) screenTexture(world84Assets.spriteZero,88,25,8,8);
        if(isWorld74(g)) screenTexture(world74Assets.spriteZero,88,25,8,8);
        if(isWorld64(g)) screenTexture(world64Assets.spriteZero,88,25,8,8);
        if(isWorld54(g)) screenTexture(world54Assets.spriteZero,88,25,8,8);
        else if(isWorld44(g)) screenTexture(world44Assets.spriteZero,88,25,8,8);
        else if(isWorld34(g)) screenTexture(world34Assets.spriteZero,88,25,8,8);
        else if(isWorld24(g)) screenTexture(world24Assets.spriteZero,88,25,8,8);
        else if(isWorld14(g)) screenTexture(world14Assets.spriteZero,88,25,8,8);
        return;
    }
    drawHudGlyphs(isLuigiActive(g) ? [0x15, 0x1E, 0x12, 0x10, 0x12] : [0x16, 0x0A, 0x1B, 0x12, 0x18], 24.0, 16.0); // LUIGI / MARIO
    drawHudNumber(g.displayScore, 6, 24.0, 24.0);
    local colorPhase = g.displayColorPhase;
    local hudCoinSet = isWorld63(g)?assets.world63.hudCoins:isWaterArea(g)?assets.world22.hudCoins:g.area == "underground" ?
        assets.items.hudCoinsUnderground :
        (g.area == "castle" ? (isWorld84(g)?world84Assets.hudCoins:isWorld74(g)?world74Assets.hudCoins:isWorld64(g)?world64Assets.hudCoins:isWorld54(g)?world54Assets.hudCoins:isWorld44(g)?world44Assets.hudCoins:isWorld34(g)?world34Assets.hudCoins:(isWorld24(g)?world24Assets.hudCoins:world14Assets.hudCoins)) : (g.displayBackgroundYOffset > 0.0 ? assets.items.hudCoinsBg : assets.items.hudCoins));
    local hudCoinTex = (isWorld63(g) && "world63ColorRotated" in g && !g.world63ColorRotated && "world62" in assets) ?
        assets.world62.world63HudCoinInit : hudCoinSet[colorPhase];
    screenTexture(g.state=="gameOverScreen"?
        assets.items.hudCoinLives:hudCoinTex,
        88.0, 24.0, 8.0, 8.0);
    screenTexture(assets.hudFont[0x29], 96.0, 24.0, 8.0, 8.0);
    drawHudNumber(g.displayCoins, 2, 104.0, 24.0);
    drawHudGlyphs([0x20, 0x18, 0x1B, 0x15, 0x0D], 144.0, 16.0); // WORLD
    drawHudGlyphs([isWorld42(g)?world42SourceWorld(g):g.world, 0x28, isWorld42(g)?2:g.level], 152.0, 24.0);
    drawHudGlyphs([0x1D, 0x12, 0x16, 0x0E], 200.0, 16.0); // TIME
    if (!(parityIsEnabled() && g.parity.originPending) &&
        g.state != "nextStageLoad" && g.stageLoadFrames != 166 &&
        !(hasPipeAreaTasks(g) && !pipeAreaTaskState(g).hudTimeReady) &&
        g.state != "areaExitEntrance" && !(g.world==1 && g.level==1 && (g.state=="areaEntrance" || ("world11HudTimeHidden" in g && g.world11HudTimeHidden))) && !(usesGroundObjectRuntime(g) &&
            (g.state=="areaEntrance" || ("hudTimeHidden" in groundObjectState(g) && groundObjectState(g).hudTimeHidden))) &&
        !(isWorld84(g) && "hudTimeHidden" in g.world84 && g.world84.hudTimeHidden > 0) && g.state != "gameOverScreen" && g.state != "titleScreen")
        drawHudNumber(g.displayTime, 3, 208.0, 24.0,
            !(g.state == "timeBonus" || g.state == "raiseFlag" ||
              g.state == "fireworks" || g.state == "postClearDelay" ||
              g.state == "levelComplete"));

    if (g.state == "gameOver") {
        screenRect(0.0, 0.0, LOGICAL_WIDTH, LOGICAL_HEIGHT, 0.0, 0.0, 0.0);
        drawHudGlyphs([0x10, 0x0A, 0x16, 0x0E, 0x24,
                       0x18, 0x1F, 0x0E, 0x1B], 92.0, 112.0);
    } else if (g.state == "levelComplete" && !(g.world==1 && g.level==1) && g.level != 3 && !isWorld21(g) && !isWorld22(g) && !isWorld31(g) && !isWorld32(g) && !isWorld41(g) && !isWorld42(g) && !isWorld51(g) && !isWorld52(g) && !isWorld61(g) && !isWorld62(g) && !isWorld71(g) && !isWorld81(g) && !isWorld82(g)) {
        drawHudGlyphs([0x20, 0x18, 0x1B, 0x15, 0x0D], 88.0, 96.0);
        drawHudGlyphs([g.world, 0x28, g.level], 112.0, 112.0);
    } else if (g.state == "warpComplete") {
        drawHudGlyphs([0x20,0x18,0x1b,0x15,0x0d],88,96);
        drawHudGlyphs([g.warpWorld,0x28,1],112,112);
    }
}

function drawIntermediateLives(g) {
    screenRect(0.0, 0.0, LOGICAL_WIDTH, LOGICAL_HEIGHT, 0.0, 0.0, 0.0);
    drawHudGlyphs(isLuigiActive(g) ? [0x15, 0x1E, 0x12, 0x10, 0x12] : [0x16, 0x0A, 0x1B, 0x12, 0x18], 24.0, 16.0);
    drawHudNumber(g.score, 6, 24.0, 24.0);
    screenTexture(assets.items.hudCoinLives, 88.0, 24.0, 8.0, 8.0);
    screenTexture(assets.hudFont[0x29], 96.0, 24.0, 8.0, 8.0);
    drawHudNumber(g.coins, 2, 104.0, 24.0);
    drawHudGlyphs([0x20, 0x18, 0x1B, 0x15, 0x0D], 144.0, 16.0);
    drawHudGlyphs([isWorld42(g)?world42SourceWorld(g):g.world, 0x28, isWorld42(g)?2:g.level], 152.0, 24.0);
    drawHudGlyphs([0x1D, 0x12, 0x16, 0x0E], 200.0, 16.0);

    drawHudGlyphs([0x20, 0x18, 0x1B, 0x15, 0x0D, 0x24,
                  g.world, 0x28, g.level], 88.0, 80.0);
    local spritesCleared=g.state == "nextStageLoad" && g.stageLoadFrames >= 148;
    if(usesGroundObjectRuntime(g) && g.state=="deathReload" && "lifeScreenEnd" in groundObjectState(g))
        spritesCleared=g.deathReloadFrames>=groundObjectState(g).lifeScreenEnd+1;
    if (!spritesCleared)
        screenTexture(isLuigiActive(g) ? assets.luigi.standRight : assets.mario.standRight, 96.0, 89.0, 16.0, 32.0);
    screenTexture(assets.hudFont[0x29], 120.0, 112.0, 8.0, 8.0);
    screenTexture(assets.hudFont[g.lives], 144.0, 112.0, 8.0, 8.0);
}

// saveFramePng reads the last presented frame, so the parity capture observes
// the preceding draw.  Advance the blanking windows accordingly; otherwise the
// staged area spawn leaks onto the screen as a one-frame teleport.
function areaTransitionOverlay(g) {
    if (g.state == "areaReload") {
        if(isWorld84(g)) return world84TransitionOverlay(g);
        if(isWorld62(g)) {
            if(g.areaReloadTarget=="water") {
                if(g.areaReloadFrames>=22 && g.areaReloadFrames<=25) return "sky";
                return "black";
            }
            if((g.area=="water" || ("returnFromWater" in g.world62 && g.world62.returnFromWater)) &&
                g.areaReloadTarget=="main" && g.areaReloadFrames<=3) return "sky";
            if(g.areaReloadFrames<=25) return "black";
            return null;
        }
        if(usesGroundObjectRuntime(g) && g.areaReloadTarget=="main" &&
            (g.area=="sky" || world21ReturningFromSky(g) || isWorld52(g)) &&
            g.areaReloadFrames<=3) return isWorld31(g)?"black":"sky";
        if(usesGroundObjectRuntime(g) && g.areaReloadTarget=="sky" && g.areaReloadFrames<=3)
            return isWorld31(g)?"black":"sky";
        if(isWorld52(g) && g.areaReloadTarget=="water") {
            if(g.areaReloadFrames<=3 || (g.areaReloadFrames>=22 && g.areaReloadFrames<=25)) return "sky";
            return "black";
        }
        if (g.areaReloadTarget == "underground") {
            if (g.areaReloadFrames <= 3)
                return isWorld31(g)?"black":"sky";
            if (g.areaReloadFrames >= 4 && g.areaReloadFrames <= 25)
                return "black";
        } else {
            if (g.areaReloadFrames <= 22)
                return "black";
            if (g.areaReloadFrames >= 23 && g.areaReloadFrames <= 25)
                return isWorld31(g)?"black":"sky";
        }
        return null;
    }
    return null;
}

function renderGame(g) {
    renderGameDepth += 1;
    try {
        if(!oamCollecting && ((usesGroundObjectRuntime(g) || (g.world==1 && g.level==1) || isWorld23(g) || isWorld73(g) || isWorld33(g) || isWorld43(g) || isWorld63(g)) && g.area=="main" && (g.state=="playing" || g.state=="areaExitEntrance") || isWaterArea(g) || isWorld42(g) && g.state=="playing" || isWorld44(g) && (g.state=="playing" || g.state=="world44Axe" || g.state=="world44VictoryWalk") || isWorld54(g) && (g.state=="playing" || g.state=="world54Axe" || g.state=="world54VictoryWalk") || isWorld64(g) && (g.state=="playing" || g.state=="world64Axe" || g.state=="world64VictoryWalk") || isWorld74(g) && (g.state=="playing" || g.state=="world74Axe" || g.state=="world74VictoryWalk") || isWorld84(g) && (g.state=="playing" || g.state=="pipeDown" || g.state=="areaExitEntrance" || g.state=="world84Axe" || g.state=="world84VictoryWalk") || isWorld34(g) && (g.state=="playing" || g.state=="world34Axe" || g.state=="world34VictoryWalk") || isWorld24(g) && (g.state=="playing" || g.state=="world24Axe" || g.state=="world24VictoryWalk") || isWorld14(g) && (g.state=="playing" || g.state=="world14Axe" || g.state=="world14VictoryWalk"))) {
            try {
                oamEntries={};oamEntries[0] <- {y=25}; // fixed HUD sprite zero
                oamCollecting=true;
                renderGameScene(g);
                oamCollecting=false;
                oamLineMasks=evaluateOamScanlines(oamEntries);
                oamMasking=true;
                renderGameScene(g);
                oamMasking=false;
            } catch(error) {
                oamCollecting=false;oamMasking=false;
                throw error;
            }
        } else renderGameScene(g);
        if (renderGameDepth == 1 && !oamCollecting && !parityIsEnabled() &&
            ("drawViewportLetterbox" in getroottable())) {
            drawViewportLetterbox();
        }
    } catch (error) {
        renderGameDepth -= 1;
        throw error;
    }
    renderGameDepth -= 1;
}

function renderGameScene(g) {
    if(!oamCollecting) gfx.clear();
    renderOffsetY=0.0;
    if(g.state=="titleLoad" || g.state=="titleScreen" || g.state=="newGameLoad") {drawTitleFlow(g);return;}
    if(isTwoPlayerGame(g) && g.state=="twoPlayerSwitchLoad") {
        local frame=("twoPlayerSwitch" in g && g.twoPlayerSwitch!=null)?g.twoPlayerSwitch.frames:0;
        if(frame<=8 || frame>=149) {
            screenRect(0.0,0.0,LOGICAL_WIDTH,LOGICAL_HEIGHT,0.0,0.0,0.0);
        } else {
            drawIntermediateLives(g);
        }
        return;
    }
    if(isTwoPlayerGame(g) && g.state=="gameOver") {
        screenRect(0.0,0.0,LOGICAL_WIDTH,LOGICAL_HEIGHT,0.0,0.0,0.0);
        g.state="gameOverScreen";drawHud(g);g.state="gameOver";
        drawHudGlyphs([0x10,0x0a,0x16,0x0e,0x24,0x18,0x1f,0x0e,0x1b],88,128);
        return;
    }
    if(hasPipeAreaTasks(g)) {
        local t=pipeAreaTaskState(g);
        if(t.phase=="initialize" || t.phase=="screen" || t.phase=="secondary" || t.phase=="setup") {
            local sky=t.phase!="screen" || g.nesFrameCounter<=1 || t.screenTask>=(t.target=="water"?11:12);
            if((isWorld12(g) || isWorld42(g)) && g.area=="underground" && t.screenTask>=9) sky=false;
            if((isWorld12(g) || isWorld42(g)) && t.sourceUnderground && (t.phase=="initialize" || t.phase=="screen" && t.screenTask<=1)) sky=false;
            screenRect(0,0,256,240,sky?146.0/255:0,sky?144.0/255:0,sky?1.0:0);return;
        }
    }
    if((usesGroundObjectRuntime(g) || (g.world==1 && g.level==1)) && g.state=="areaReload" && g.areaReloadFrames==0) {
        g.state=g.areaReloadTarget=="underground"?"pipeDown":"pipeSide";
        renderGame(g);g.state="areaReload";
        return;
    }
    if(usesGroundObjectRuntime(g) && g.state=="gameOver") {
        if(groundObjectState(g).gameOverFrames==0) {
            g.state="playing";renderGame(g);g.state="gameOver";
        } else if(groundObjectState(g).gameOverFrames<=2) {
            screenRect(0.0,0.0,LOGICAL_WIDTH,LOGICAL_HEIGHT,146.0/255.0,144.0/255.0,1.0);
        } else {
            screenRect(0.0,0.0,LOGICAL_WIDTH,LOGICAL_HEIGHT,0.0,0.0,0.0);
            if(groundObjectState(g).gameOverFrames>=9) {
                g.state="gameOverScreen";drawHud(g);g.state="gameOver";
                drawHudGlyphs([0x10,0x0a,0x16,0x0e,0x24,0x18,0x1f,0x0e,0x1b],88,128);
            }
        }
        return;
    }
    if(drawWorld42WarpLoad(g)) return;
    if(g.state=="nextStageLoad" && "loadingWorldTransition" in g && g.loadingWorldTransition && g.stageLoadFrames<=2) {
        local scene=g.loadingScene;
        if(g.stageLoadFrames>=1) {
            if(isWorld84(scene)) scene.world84.hideRetainer <- true;else if(isWorld74(scene)) scene.world74.hideRetainer <- true;else if(isWorld64(scene)) scene.world64.hideRetainer <- true;else if(isWorld54(scene)) scene.world54.hideRetainer <- true;else if(isWorld44(scene)) scene.world44.hideRetainer <- true;else if(isWorld34(scene)) scene.world34.hideRetainer <- true;else if(isWorld24(scene)) scene.world24.hideRetainer <- true;else scene.world14.hideRetainer <- true;
        }
        scene.loadingHideHud <- g.stageLoadFrames==2;
        renderGame(scene);return;
    }
    if (g.state == "nextStageLoad" && g.stageLoadFrames == 0 &&
        "loadingRenderCameraX" in g) {
        // The first loader pass keeps the completed World 1-3 nametable on
        // screen while LevelNumber has already advanced.
        local savedWorld=g.world;
        local savedLevel = g.level;
        local savedState = g.state;
        local savedCameraX = g.cameraX;
        local savedDisplayCameraX = g.displayCameraX;
        local savedDead = g.player.dead;
        g.level = "loadingRenderLevel" in g?g.loadingRenderLevel:3;
        local worldTransition="loadingWorldTransition" in g && g.loadingWorldTransition;
        if(worldTransition) g.world=g.loadingRenderWorld;
        g.state = worldTransition?(isWorld84(g)?"world84EndWorld":isWorld74(g)?"world74EndWorld":isWorld64(g)?"world64EndWorld":isWorld54(g)?"world54EndWorld":isWorld44(g)?"world44EndWorld":isWorld34(g)?"world34EndWorld":isWorld24(g)?"world24EndWorld":"world14EndWorld"):"postClearDelay";
        g.cameraX = g.loadingRenderCameraX;
        g.displayCameraX = g.loadingRenderCameraX;
        g.player.dead = true;
        renderGame(g);
        g.player.dead = savedDead;
        g.displayCameraX = savedDisplayCameraX;
        g.cameraX = savedCameraX;
        g.state = savedState;
        g.level = savedLevel;g.world=savedWorld;
        return;
    }
    local world12EntryFrames=g.world12PipeMode=="side"?160:48;
    if (g.level == 2 && g.state == "world12Pipe" &&
        g.world12TransitionFrames > world12EntryFrames &&
        g.world12TransitionFrames < world12EntryFrames+27) {
        screenRect(0,0,LOGICAL_WIDTH,LOGICAL_HEIGHT,0,0,0);
        return;
    }
    local transitionOverlay = areaTransitionOverlay(g);
    if (transitionOverlay != null) {
        if (transitionOverlay == "black")
            screenRect(0.0, 0.0, LOGICAL_WIDTH, LOGICAL_HEIGHT, 0.0, 0.0, 0.0);
        else
            screenRect(0.0, 0.0, LOGICAL_WIDTH, LOGICAL_HEIGHT,
                       146.0 / 255.0, 144.0 / 255.0, 1.0);
        return;
    }
    if (g.state == "deathReload") {
        if(usesGroundObjectRuntime(g) && g.deathReloadFrames<=1) {
            g.state="playing";renderGame(g);g.state="deathReload";return;
        }
        if(usesGroundObjectRuntime(g)) {
            // ScreenRoutines and the NMI display/OAM handoff have separate
            // latency: retain the old scene, blank to its palette, show the
            // lives nametable, then restore the area's palette before sprites.
            local frame=g.deathReloadFrames;
            local end=("lifeScreenEnd" in groundObjectState(g))?groundObjectState(g).lifeScreenEnd:149;
            if(frame>=10 && frame<=end+1) drawIntermediateLives(g);
            else if(frame<=4 || frame>=end+15)
                screenRect(0.0,0.0,LOGICAL_WIDTH,LOGICAL_HEIGHT,146.0/255.0,144.0/255.0,1.0);
            else screenRect(0.0,0.0,LOGICAL_WIDTH,LOGICAL_HEIGHT,0.0,0.0,0.0);
            return;
        }
        local areaRenderStart=usesGroundObjectRuntime(g) && "lifeScreenEnd" in groundObjectState(g)?
            groundObjectState(g).lifeScreenEnd+1:149;
        // Screen disable first exposes the previous sky backdrop, then the
        // intermediate lives nametable.  The final twelve-count disable wait
        // exposes its black universal background before area rendering resumes.
        if (g.deathReloadFrames <= 8) {
            screenRect(0.0, 0.0, LOGICAL_WIDTH, LOGICAL_HEIGHT,
                       146.0 / 255.0, 144.0 / 255.0, 1.0);
        } else if ((usesGroundObjectRuntime(g) && g.deathReloadFrames==9) ||
                   g.deathReloadFrames >= areaRenderStart) {
            screenRect(0.0, 0.0, LOGICAL_WIDTH, LOGICAL_HEIGHT,
                       0.0, 0.0, 0.0);
        } else {
            drawIntermediateLives(g);
        }
        return;
    }
    if (g.state == "nextStageLoad" && g.stageLoadFrames < 165) {
        if((isWorld12(g) || isWorld22(g) || isWorld42(g) || isWorld43(g) || isWorld52(g) || isWorld82(g)) && g.stageLoadFrames>=162) {
            screenRect(0,0,256,240,146.0/255,144.0/255,1.0);return;
        }
        // Castle-to-daylight loading first blanks with the old black palette;
        // the destination universal color transfers before entrance sprites.
        if((isWorld21(g) || isWorld41(g) || isWorld51(g) || isWorld61(g) || isWorld71(g) || isWorld81(g) || isWarpDestinationEntry(g)) && "loadingWorldTransition" in g && g.loadingWorldTransition) {
            if(g.stageLoadFrames>=162) {if(isWarpDestinationEntry(g)) drawWarpDestinationBackground(g);else if(isWorld61(g)) screenRect(0,0,256,240,0,0,0);else screenRect(0,0,256,240,146.0/255,144.0/255,1.0);}
            else if(g.stageLoadFrames<=7 || g.stageLoadFrames>=149) screenRect(0,0,256,240,0,0,0);
            else drawIntermediateLives(g);
            return;
        }

        if(((g.world==1 && g.level==3) || isWorld23(g) || isWorld53(g) || isWorld73(g) || isWorld83(g)) && "loadingRenderLevel" in g && g.loadingRenderLevel==2 && g.stageLoadFrames>=162) {
            screenRect(0,0,256,240,146.0/255,144.0/255,1.0);return;
        }
        if (g.stageLoadFrames <= 3) {
            if(g.world==3 || g.world==6) screenRect(0,0,256,240,0,0,0);
            else screenRect(0.0, 0.0, LOGICAL_WIDTH, LOGICAL_HEIGHT,
                       146.0 / 255.0, 144.0 / 255.0, 1.0);
        } else if (g.stageLoadFrames <= (isWorld31(g)?7:8) || g.stageLoadFrames >= 149) {
            screenRect(0.0, 0.0, LOGICAL_WIDTH, LOGICAL_HEIGHT,
                       0.0, 0.0, 0.0);
        } else {
            drawIntermediateLives(g);
        }
        return;
    }
    if(isWaterArea(g)) {
        screenRect(0,0,256,36,146.0/255,144.0/255,1.0);
        screenRect(0,36,256,204,146.0/255,144.0/255,1.0);
    }
    if (g.area == "underground" || g.area == "castle")
        screenRect(0.0, 0.0, LOGICAL_WIDTH, LOGICAL_HEIGHT, 0.0, 0.0, 0.0);
    renderOffsetY=g.displayBackgroundYOffset;
    drawBackground(g);
    drawLevelCoins(g);
    renderOffsetY=0.0;
    drawPowerUps(g, true);
    drawFireballs(g);
    if ((g.world==1 || isWorld22(g)) && g.level == 2 && !isWorld12Strict(g)) drawWorld12Actors(g, true);
    if(isWorld63(g)) drawWorld63Actors(g,true);
    else if(isWorld53(g)) drawWorld53Actors(g,true);
    else if(isWorld43(g)) drawWorld43Actors(g,true);
    else if(isWorld33(g)) drawWorld33Actors(g,true);
    else if (g.world==1 && g.level == 3) drawWorld13Actors(g, true);
    if (isWorld84(g)) drawWorld84Actors(g, true);
    else if (isWorld74(g)) drawWorld74Actors(g, true);
    else if (isWorld64(g)) drawWorld64Actors(g, true);
    else if (isWorld54(g)) drawWorld54Actors(g, true);
    else if (isWorld44(g)) drawWorld44Actors(g, true);
    else if (isWorld34(g)) drawWorld34Actors(g, true);
    else if (isWorld24(g)) drawWorld24Actors(g, true);
    else if (g.level == 4) drawWorld14Actors(g, true);
    if(usesGroundObjectRuntime(g)) drawWorld21Actors(g,true);
    // Pipe/entrance movement sets OAM priority bit 5 for Mario.  Draw him
    // before the background metatiles so non-transparent pipe/ground pixels
    // occlude the sprite exactly as the PPU does.
    local playerBehindBackground = g.state == "pipeDown" ||
        g.state == "pipeSide" || g.state == "areaExitEntrance" ||
        (g.level == 2 && g.state == "world12Pipe") ||
        (hasPipeAreaTasks(g) &&
            (pipeAreaTaskState(g).behindPipe || pipeAreaTaskState(g).phase=="rise"));
    if((usesGroundObjectRuntime(g) || hasPipeAreaTasks(g) || isWorld84(g) || (g.world==1 && g.level==1)) && "displayBehindBackground" in g.player)
        playerBehindBackground=g.player.displayBehindBackground;
    local playerHidden = (g.state == "areaReload" && (!isWorld84(g) || g.areaReloadFrames > 0)) || (usesGroundObjectRuntime(g) && g.state=="deathEntrance") || ("displayVisible" in g.player && !g.player.displayVisible) || (isWorld44(g) && g.world44.drawAllHidden) || (isWorld54(g) && g.world54.drawAllHidden) || (isWorld64(g) && g.world64.drawAllHidden) || (isWorld74(g) && g.world74.drawAllHidden) || (isWorld84(g) && g.world84.drawAllHidden) || (isWorld34(g) && g.world34.drawAllHidden) || (isWorld24(g) && g.world24.drawAllHidden) || (isWorld14(g) && g.world14.drawAllHidden);
    if (playerBehindBackground && !playerHidden) drawPlayer(g);
    foreach(e in g.goombas) if(isCannonBullet(e)) drawCannonBullet(g,e,true);
    // DrawStarFlag uses OAM attribute $22: opaque castle metatiles
    // cover the rising flag, including the crenellations at its final height.
    if(usesGroundObjectRuntime(g) && g.area=="main") drawCastle(g);
    renderOffsetY=g.displayBackgroundYOffset;
    drawTiles(g);
    renderOffsetY=0.0;
    drawPowerUps(g, false);
    if (g.area == "main") {
        if (!(g.level == 2 && g.stage == "intro")) drawFlag(g);
        if(!usesGroundObjectRuntime(g)) drawCastle(g);
    }
    drawFireworks(g);
    local hudBeforeSprites=g.state!="gameOver" && g.state!="warpComplete" &&
        g.state!="levelComplete";
    if(hudBeforeSprites) {
        renderOffsetY=g.displayBackgroundYOffset;
        drawHud(g);
        renderOffsetY=0.0;
    }
    if(isWorld13(g)) drawWorld13MovingBlock(g);
    if(isWorld14(g)) drawWorld14MovingBlock(g);
    if(isWorld42(g)) drawWorld42MovingBlock(g);
    if(isWorld43(g)) drawWorld43MovingBlock(g);
    if(isWorld53(g)) drawWorld53MovingBlock(g);
    if(isWorld63(g)) drawWorld63MovingBlock(g);
    if(isWorld64(g)) drawWorld64MovingBlock(g);
    if(isWorld73(g)) drawWorld73MovingBlock(g);
    if(isWorld74(g)) drawWorld74MovingBlock(g);
    if(isWorld84(g)) drawWorld84MovingBlock(g);
    // Foreground star sprites cover the HUD background, like other OAM actors.
    if(usesGroundObjectRuntime(g)) drawPowerUps(g,false,true);
    // Lower OAM indexes win sprite-over-sprite priority on the PPU.  Draw
    // higher enemy slots first so slot 0 is composited last by the host.
    local enemyDrawOrder=[5,4,3,2,1,0];
    if(usesGroundObjectRuntime(g)) {
        // SpriteShuffler rotates the enemy OAM allocation every three passes.
        // Lower OAM addresses win overlap, independently of the enemy slot.
        // ROM adds $58/$48/$38 with carry rebased to $28; the cumulative
        // offsets are therefore $00/$58/$a0 before the cycle repeats.
        local offsets=[];
        for(local slot=0;slot<6;slot+=1) offsets.append(world21OamOffset(g,slot));
        enemyDrawOrder.sort(function(a,b) {return offsets[b]-offsets[a];});
    }
    local world71BlockOffset = ((isWorld71(g) || isWorld81(g) || isWorld82(g) || isWorld83(g)) && g.bump.active && g.bump.frame > 1 && g.bump.tile != TILE_BRICK_VINE && "slot" in g.bump)
        ? world21ShuffledOamOffset(g, 0xd8 + g.bump.slot * 16) : -1;
    foreach(slot in enemyDrawOrder) {
        if (world71BlockOffset >= 0 && world21OamOffset(g, slot) < world71BlockOffset) {
            if (isWorld83(g)) drawWorld83MovingBlock(g); else if (isWorld82(g)) drawWorld82MovingBlock(g); else if (isWorld81(g)) drawWorld81MovingBlock(g); else drawWorld71MovingBlock(g);
            world71BlockOffset = -1;
        }
        foreach (e in g.goombas)
            if (e.slot == slot || (!e.alive &&
                e.erasedDisplayFrames > 0 && e.erasedSlot == slot))
                drawEnemy(g, e);
    }
    if (world71BlockOffset >= 0) { if (isWorld83(g)) drawWorld83MovingBlock(g); else if (isWorld82(g)) drawWorld82MovingBlock(g); else if (isWorld81(g)) drawWorld81MovingBlock(g); else drawWorld71MovingBlock(g); }
    drawEffects(g);
    if(isWorld31(g) || isWorld52(g) || isWorld71(g) || isWorld83(g)) drawHammerBroProjectiles(g);
    if (g.world==1 && g.level == 2 && !isWorld12Strict(g)) drawWorld12Actors(g, false);
    if(isWorld63(g)) drawWorld63Actors(g,false);
    else if(isWorld53(g)) drawWorld53Actors(g,false);
    else if(isWorld43(g)) drawWorld43Actors(g,false);
    else if(isWorld33(g)) drawWorld33Actors(g,false);
    else if (g.world==1 && g.level == 3) drawWorld13Actors(g, false);
    if (isWorld84(g)) drawWorld84Actors(g, false);
    else if (isWorld74(g)) drawWorld74Actors(g, false);
    else if (isWorld64(g)) drawWorld64Actors(g, false);
    else if (isWorld54(g)) drawWorld54Actors(g, false);
    else if (isWorld44(g)) drawWorld44Actors(g, false);
    else if (isWorld34(g)) drawWorld34Actors(g, false);
    else if (isWorld24(g)) drawWorld24Actors(g, false);
    else if (g.level == 4) drawWorld14Actors(g, false);
    if(usesGroundObjectRuntime(g)) drawWorld21Actors(g,false);
    if(isWorld42(g)) drawWorld42Actors(g);
    if(isWaterArea(g)) drawWaterAreaEnemies(g);
    if(isWorld23(g)) drawWorld23Actors(g);
    if(isWorld73(g)) drawWorld73Actors(g);
    if (!playerBehindBackground && !playerHidden) drawPlayer(g);
    if(usesGroundObjectRuntime(g) && g.area!="underground" && g.displayBackgroundYOffset==0.0)
        screenTexture(assets.world21.spriteZeroMasks[g.displayColorPhase],88,25,8,8);
    if(isWorld42(g) && g.area=="underground") screenTexture(assets.world42.spriteZeroMasks[g.displayColorPhase],88,25,8,8);
    if(isWaterArea(g)) screenTexture(assets.world22.spriteZeroMasks[g.displayColorPhase],88,25,8,8);
    if(isWorld43(g)) screenTexture(assets.world43.spriteZeroMasks[g.displayColorPhase],88,25,8,8);
    if(isWorld63(g) && !("world63ColorRotated" in g && !g.world63ColorRotated)) screenTexture(assets.world63.spriteZeroMasks[g.displayColorPhase],88,25,8,8);
    if(isWorld73(g)) screenTexture(assets.world21.spriteZeroMasks[g.displayColorPhase],88,25,8,8);
    if(isWorld14(g) && hudBeforeSprites && !("loadingHideHud" in g && g.loadingHideHud))
        screenTexture(world14Assets.spriteZeroMasks[g.displayColorPhase],88,25,8,8);
    if(isWorld64(g) && hudBeforeSprites && !("loadingHideHud" in g && g.loadingHideHud))
        screenTexture(world64Assets.spriteZeroMasks[g.displayColorPhase],88,25,8,8);
    if(isWorld74(g) && hudBeforeSprites && !("loadingHideHud" in g && g.loadingHideHud))
        screenTexture(world74Assets.spriteZeroMasks[g.displayColorPhase],88,25,8,8);
    if(isWorld84(g) && g.area=="castle" && hudBeforeSprites && !("loadingHideHud" in g && g.loadingHideHud))
        screenTexture(world84Assets.spriteZeroMasks[g.displayColorPhase],88,25,8,8);
    if(!hudBeforeSprites) drawHud(g);
    if("displayScanlineEnableDot" in g && g.displayScanlineEnableDot>0) {
        local dot=g.displayScanlineEnableDot;
        screenRect(dot.tofloat(),1.0,(8-(dot&7)).tofloat(),1.0,1.0,254.0/255.0,1.0);
    }
}
