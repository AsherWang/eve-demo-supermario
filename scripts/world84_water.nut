// World 8-4 underwater sub-area (area ptr 0x02) and all pipe/reload transitions.
function isWorld84Water(g) { return isWorld84(g) && g.area == "water"; }

// Extend shared water-area hooks cleanly without editing World 2-2/5-2/6-2 scripts.
_world84PrevIsWaterArea <- isWaterArea;
function isWaterArea(g) { return isWorld84Water(g) || _world84PrevIsWaterArea(g); }

_world84PrevWaterAreaState <- waterAreaState;
function waterAreaState(g) { return isWorld84Water(g) ? g.world84Water : _world84PrevWaterAreaState(g); }

_world84PrevUpdateWaterSwimming <- updateWaterAreaSwimming;
function updateWaterAreaSwimming(g, dt) {
    return isWorld84Water(g) ? updateWorld84WaterSwimming(g, dt) : _world84PrevUpdateWaterSwimming(g, dt);
}

_world84PrevParseWaterColumn <- parseWaterAreaColumn;
function parseWaterAreaColumn(g, task) {
    return isWorld84Water(g) ? parseWorld84WaterAreaColumn(g, task) : _world84PrevParseWaterColumn(g, task);
}

_world84PrevUpdateWaterEnemies <- updateWaterAreaEnemies;
function updateWaterAreaEnemies(g) {
    return isWorld84Water(g) ? updateWorld84WaterEnemies(g) : _world84PrevUpdateWaterEnemies(g);
}

_world84PrevUpdateWaterWhirlpools <- updateWaterAreaWhirlpools;
function updateWaterAreaWhirlpools(g) {
    return isWorld84Water(g) ? null : _world84PrevUpdateWaterWhirlpools(g);
}

_world84PrevDrawWaterEnemies <- drawWaterAreaEnemies;
function drawWaterAreaEnemies(g) {
    return isWorld84Water(g) ? drawWorld84WaterEnemies(g) : _world84PrevDrawWaterEnemies(g);
}

_world84PrevWaterTileTexture <- waterAreaTileTexture;
function waterAreaTileTexture(g, tx, ty) {
    return isWorld84Water(g) ? world84WaterTileTexture(g, tx, ty) : _world84PrevWaterTileTexture(g, tx, ty);
}

function world84WaterTileForMeta(meta) {
    if (meta == 0x12) return TILE_PIPE_TOP_LEFT;
    if (meta == 0x13) return TILE_PIPE_TOP_RIGHT;
    if (meta == 0x14) return TILE_PIPE_SHAFT_LEFT;
    if (meta == 0x15) return TILE_PIPE_SHAFT_RIGHT;
    if (meta == 0x62 || meta == 0x6b || meta == 0x6c) return TILE_SOLID;
    return TILE_EMPTY;
}

function world84WaterTileTexture(g, tx, ty) {
    if (ty < 2 || ty >= 15 || tx < 0 || tx >= ROM_WORLD_8_4_WATER_METATILES.len()) return null;
    local meta = ROM_WORLD_8_4_WATER_METATILES[tx][ty - 2];
    if (meta == 0) return null;
    return meta in assets.world22.metatiles ? assets.world22.metatiles[meta] :
        (meta in world84Assets.waterMetatiles ? world84Assets.waterMetatiles[meta] : null);
}

function world84WaterOamOffset(g, baseOffset) {
    local offsets = [0, 0x58, 0xa0];
    local value = baseOffset + offsets[g.world84Water.displayOamPhase];
    return value >= 256 ? (value + 0x28) & 255 : value;
}

function loadWorld84Water(g) {
    loadWorld22Assets();
    if (world84Assets == null) loadWorld84Assets();
    clearAreaObjects(g);
    g.plants = []; g.platforms = []; g.enterablePipes = [];
    g.area = "water";
    g.areaWidth = ROM_WORLD_8_4_WATER_METATILES.len();
    g.cameraX = 0.0; g.displayCameraX = 0.0; g.previousScrollAmount = 0.0;
    g.sidePipeX = 68;
    g.world12SidePipeBottomRow <- 8;
    g.flagX = 100000.0; g.castleX = 100000.0;
    g.tiles = array(TILE_STRIDE * LEVEL_HEIGHT, TILE_EMPTY);
    for (local x = 0; x < g.areaWidth; x += 1) {
        for (local r = 0; r < 13; r += 1) {
            local meta = ROM_WORLD_8_4_WATER_METATILES[x][r];
            if (meta != 0 && !(meta in assets.world22.metatiles))
                assets.world22.metatiles[meta] <- loadTexture("assets/world22/metatile-" + meta + ".png");
            setTile(g, x, r + 2, world84WaterTileForMeta(meta));
        }
    }
    local waterState = {
        scrollLocked = false,
        scrollColumns = {},
        random = g.world84.random,
        slots = array(5, null),
        slotSpinHigh = array(5, 0),
        enemyCursor = 0,
        enemyPage = 0,
        enemyPageSelected = false,
        bubbles = [],
        bubbleTimer = 0,
        oamPhase = 0,
        displayOamPhase = 0,
        plant = {
            kind = "plant", id = 0x0d, x = 3 * 16.0 + 8.0, y = 11 * 16.0,
            baseY = 11 * 16.0, displayY = 11 * 16.0, previousY = 11 * 16.0,
            direction = 1, moving = false, timer = 0,
            active = true, awake = true, retired = false, slot = 0,
            preparedGfxFrame = 0, displayGfxFrame = 0
        },
        destAreaPtr = 0x65,
        destPage = 16
    };
    waterState.slots[0] = waterState.plant;
    for (local i = 0; i < 3; i += 1)
        waterState.bubbles.append({x = 0.0, y = 0, force = 0, drawX = 0.0, drawY = 248});
    g.world84Water <- waterState;
    g.world84.subArea = "water";
    g.world84.hudTimeHidden <- 2;
}

function initializeWorld84Swimmer(g) {
    local p = g.player;
    p.swimTimer <- 0; p.swimPreviousA <- false;
    p.swimGravity <- 0x28; p.swimWhirlpool <- false;
    p.fallForce = 0x28;
}

function updateWorld84WaterSwimming(g, dt) {
    local p = g.player;
    p.wasGrounded <- p.grounded;
    if (p.swimTimer > 0) p.swimTimer -= 1;
    if (g.input.jumpQueued) beginWorld52WaterSwim(g);
    local direction = (g.input.right ? 1 : 0) - (g.input.left ? 1 : 0);
    if (direction == 0 && p.movingDir == 0 && p.nesXSpeed == 0) {
        p.playerAnimTimerSet = 7; p.runningSpeed = 0;
    } else updateNesHorizontalPhysics(g, p, direction);
    if (direction != 0) p.facing = direction;
    local dx = nesHorizontalDelta(p);
    p.nesXScroll = dx; p.vx = dx / dt;
    local movement = p.nesXSpeed > 0 ? 1 : (p.nesXSpeed < 0 ? 2 : 0);
    movePlayerX(g, p, dt);
    if (p.vx == 0 && dx != 0) { p.nesXSpeed = 0; p.nesXForce = 0; p.nesXMoveForce = 0; }
    if (movement != 0) p.movingDir = movement;
    p.vx = p.nesXSpeed * 3.75;
    if (p.grounded) {
        p.vy = 0;
        if (playerHasFootSupport(g, p)) { p.nesYSpeed = 0; p.nesYMoveForce = 0; }
        else p.grounded = false;
    } else {
        p.grounded = false;
        if (p.nesYSpeed >= 0 || (!(g.input.jumpDown && p.swimPreviousA) &&
            ((p.jumpOriginY - p.y).tointeger() & 255) >= 1)) p.swimGravity = p.fallForce;
        if (p.y - (p.big ? 0 : 16) < 20) p.swimGravity = 24;
        local dy = world52WaterVerticalDelta(p, p.swimGravity, 4);
        p.vy = dy / dt; movePlayerY(g, p, dt, p.nesYSpeed >= 0);
        if (p.vy == 0 && (dy != 0 || p.headCollision)) {
            p.nesYSpeed = p.headCollision ? p.headCollisionSpeed : 0;
            if (!p.headCollision) p.nesYMoveForce = 0;
        } else p.vy = p.nesYSpeed * NES_FRAME_RATE;
    }
    p.swimPreviousA = g.input.jumpDown;
    if (p.x <= g.cameraX) { p.x = g.cameraX; if (p.nesXSpeed < 0) { p.nesXSpeed = 0; p.vx = 0; } }
    if (p.y > LOGICAL_HEIGHT + 32) killPlayer(g);
    handlePlayerBackgroundSides(g, p);
    if (g.input.fireQueued && p.fire && !p.dead && p.y - (p.big ? 0 : 16) < 208)
        spawnFireball(g);
}

function parseWorld84WaterAreaColumn(g, task) {
    if (!isWorld84Water(g) || (task != 7 && task != 3)) return;
    local column = floor(g.cameraX / 32).tointeger() * 2 + (task == 7 ? 22 : 23);
    if (column in g.world84Water.scrollColumns) return;
    g.world84Water.scrollColumns[column] <- true;
    local page = 0, data = ROM_WORLD_8_4_WATER_AREA;
    for (local i = 2; i + 1 < data.len(); i += 2) {
        local a = data[i], b = data[i + 1], row = a & 15, value = b & 127;
        if (a == 253) break;
        if (b & 128) page += 1;
        if (row == 13 && !(value & 64)) { page = value & 31; continue; }
        if (row == 13 && (value == 0x46 || value == 0x47) && page * 16 + (a >> 4) == column)
            g.world84Water.scrollLocked = !g.world84Water.scrollLocked;
    }
}

function updateWorld84WaterBubbles(g, tickTimer = true) {
    local state = g.world84Water, p = g.player;
    state.displayOamPhase = state.oamPhase;
    state.oamPhase = (state.oamPhase + 1) % 3;
    if (tickTimer && state.bubbleTimer > 0) state.bubbleTimer -= 1;
    for (local slot = 2; slot >= 0; slot -= 1) {
        local b = state.bubbles[slot], bit = state.random[slot + 1] & 1;
        b.drawX = b.x; b.drawY = (b.y == 0 || b.y >= 240) ? 248 : b.y;
        if (b.y == 248) {
            if (state.bubbleTimer > 0) continue;
            b.x = floor(p.x) + (p.facing > 0 ? 9 : 0);
            b.y = (p.y - (p.big ? 0 : 16) + 8).tointeger();
            state.bubbleTimer = bit ? 32 : 64;
        }
        local sum = b.force - (bit ? 80 : 255);
        b.force = sum & 255;
        if (sum < 0) b.y = (b.y - 1) & 255;
        if (b.y < 32) b.y = 248;
    }
}

function consumeWorld84WaterEnemy(g, slot, camera) {
    local s = g.world84Water, d = ROM_WORLD_8_4_WATER_ENEMY;
    local boundary = floor((camera + 303.0) / 16.0) * 16.0;
    while (s.enemyCursor < d.len() && d[s.enemyCursor] != 255) {
        local a = d[s.enemyCursor], b = d[s.enemyCursor + 1], row = a & 15;
        if ((b & 128) && !s.enemyPageSelected) { s.enemyPage += 1; s.enemyPageSelected = true; }
        if (row == 15 && !s.enemyPageSelected) {
            s.enemyPage = b & 63; s.enemyPageSelected = true; s.enemyCursor += 2; continue;
        }
        local x = s.enemyPage * 256 + (a & 240);
        if (x > boundary) return false;
        if (row == 14) {
            local c = d[s.enemyCursor + 2];
            s.destAreaPtr = b & 0x7f;
            s.destPage = c & 0x1f;
            s.enemyCursor += 3; s.enemyPageSelected = false;
            continue;
        }
        s.enemyCursor += 2; s.enemyPageSelected = false;
        if (x < camera + 255) return true;
        local id = b & 63;
        if (id >= 0x1b && id <= 0x1f) {
            local bar = {
                kind = "firebar", id = id, slot = slot,
                x = x + 4.0, y = row * 16.0 + 4.0,
                length = id == 0x1f ? 12 : 6,
                spinLow = 0, spinHigh = s.slotSpinHigh[slot], drawSpinHigh = s.slotSpinHigh[slot],
                spinSpeed = WORLD84_FIREBAR_SPEED[id - 0x1b],
                spinDirection = WORLD84_FIREBAR_DIRECTION[id - 0x1b],
                awake = true, retired = false
            };
            s.slots[slot] = bar;
            return true;
        } else if (id == 0x07) {
            local bl = {
                kind = "blooper", id = 0x07, slot = slot,
                x = x.tofloat(), y = row * 16 + 8,
                speed = 0, force = 0, phase = 0, timer = 0, direction = 2,
                previousX = x.tofloat(), previousY = row * 16 + 8,
                displayX = x.tofloat(), displayY = row * 16 + 8, displayFrame = 1,
                preparedX = x.tofloat(), preparedY = row * 16 + 8, preparedFrame = 1,
                dead = false, nesYSpeed = 0, nesYMoveForce = 0, nesYDummy = 0
            };
            s.slots[slot] = bl;
            s.slotSpinHigh[slot] = 0;
            return true;
        }
        return true;
    }
    return false;
}

function updateWorld84WaterEnemies(g, tickBubbleTimer = true) {
    local s = g.world84Water, p = g.player;
    world22AdvanceRandom(s.random);
    if (p.dead || p.transformFrames > 0) return;
    if (g.state == "playing" && g.world84.hudTimeHidden > 0) g.world84.hudTimeHidden -= 1;
    if (g.state == "playing" || g.state == "areaExitEntrance" || g.state == "pipeSide" || (g.state == "areaReload" && g.areaReloadFrames == 0)) updateWorld84WaterBubbles(g, tickBubbleTimer);
    else { s.displayOamPhase = s.oamPhase; s.oamPhase = (s.oamPhase + 1) % 3; }

    local camera = g.cameraX;
    if (!s.scrollLocked && p.nesXScroll > 0 && !p.scrollSideCollisionTimer && p.preparedRelX >= 80) {
        local scroll = p.nesXScroll;
        if (p.preparedRelX < 112 && scroll >= 2) scroll -= 1;
        camera += scroll;
    }
    local frame = g.nesFrameCounter & 255;

    // Fireballs vs water enemies
    if ((frame & 1) == 0) {
        foreach (fireball in g.fireballs) {
            if (!fireball.active || fireball.exploding) continue;
            for (local slot = 4; slot >= 0; slot -= 1) {
                local e = s.slots[slot];
                if (e == null || e.kind != "blooper" || e.dead || e.x < g.cameraX || e.x >= g.cameraX + 256) continue;
                if (!overlaps(fireball.x, fireball.y, fireball.width, fireball.height, e.x + 3, e.y + 14, 11, 7)) continue;
                e.dead = true; e.y -= 2; e.nesYSpeed = -1; e.nesYMoveForce = 0; e.nesYDummy = 0;
                awardScoreControl(g, 2); emitSound(g, "kick"); explodeFireball(fireball);
                parityRecordEvent(g, "gameplay", "fireball_enemy_hit", ",\"enemy\":\"blooper\"");
                break;
            }
        }
    }

    local leftBound = world21PlantLeftBound(camera);
    for (local slot = 0; slot < 5; slot += 1) {
        local e = s.slots[slot];
        if (e == null) {
            if ((g.vramAreaParserTask & 7) == 7) continue;
            consumeWorld84WaterEnemy(g, slot, camera);
            continue;
        }
        if (e.kind == "plant") {
            if (floor(e.x) < leftBound) {
                s.slots[slot] = null; e.active = false; continue;
            }
            e.displayY = e.previousY; e.previousY = e.y;
            e.displayGfxFrame = e.preparedGfxFrame;
            e.preparedGfxFrame = ((g.nesFrameCounter & 8) == 0) ? 1 : 0;
            if (g.state == "playing") {
                local wasWaiting = e.timer > 0;
                if (wasWaiting) e.timer -= 1;
                if (!wasWaiting || e.timer == 0) {
                    if (!e.moving) {
                        local dist = abs(floor(p.x).tointeger() - e.x.tointeger()) & 255;
                        if (e.direction > 0 && dist < 33) continue;
                        e.direction = -e.direction; e.moving = true;
                    }
                    if ((g.nesFrameCounter & 1) != 0) {
                        local target = e.direction < 0 ? e.baseY - 24 : e.baseY;
                        e.y = clampValue(e.y + e.direction, e.baseY - 24, e.baseY);
                        if (e.y == target) { e.moving = false; e.timer = 64; }
                    }
                }
                local tall = p.big && !p.crouching;
                if (e.y < e.baseY && (g.nesFrameCounter & 1) == 0 &&
                    overlaps(floor(p.x) + (tall ? 2 : 3), floor(p.y) + (tall ? 8 : 4), tall ? 13 : 11, tall ? 25 : 13,
                             floor(e.x) + 3, floor(e.y) + 14, 11, 7)) {
                    hurtPlayer(g, e); if (p.dead) return;
                }
            }
            s.slotSpinHigh[slot] = e.moving ? 1 : 0;
            continue;
        }
        if (e.kind == "firebar") {
            e.drawSpinHigh = e.spinHigh;
            if (e.x < camera - 72.0) { s.slots[slot] = null; continue; }
            if (e.x <= camera || e.x > camera + 255.0) continue;
            world84TickFirebar(e);
            s.slotSpinHigh[slot] = e.spinHigh;
            if (g.state == "playing") {
                for (local index = 0; index < e.length; index += 1) {
                    local point = world84FirebarPoint(e, index);
                    local canonicalY = p.big && !p.crouching ? p.y : p.y - 16.0;
                    local playerOamX = p.preparedRelX + 4.0;
                    local relX = point.x - camera;
                    local hit = false;
                    if (canonicalY >= 0 && canonicalY < 256 && relX >= 0 && relX < 240 && abs(playerOamX - relX) < 8.0) {
                        foreach (offset in (p.big && !p.crouching ? [0.0, 12.0, 24.0] : [24.0]))
                            if (abs(canonicalY + offset - point.y) < 8.0) hit = true;
                    }
                    if (hit && p.starTimer <= 0.0) {
                        hurtPlayer(g, {kind = "firebar", x = point.x});
                        if (p.dead) return;
                    }
                }
            }
            continue;
        }
        if (e.kind == "blooper") {
            if (e.timer > 0 && g.intervalTimerControl == 20) e.timer -= 1;
            e.displayX = e.preparedX; e.displayY = e.preparedY; e.displayFrame = e.preparedFrame;
            e.previousX = e.x; e.previousY = e.y;
            e.preparedX = e.x; e.preparedY = e.y; e.preparedFrame = e.timer == 1 ? 0 : 1;
            if (e.dead) {
                e.y += world22VerticalDelta(e, 0x0f, 2);
                if (e.y > 255) { s.slots[slot] = null; continue; }
            } else {
                local py = p.y - (p.big ? 0 : 16);
                if (g.state == "playing" && !(frame & 1) && e.x >= camera && e.x < camera + 256 &&
                    overlaps(p.x + (p.big ? 2 : 3), py + (p.big ? 8 : 20), p.big ? 13 : 11, p.big ? 25 : 13,
                             e.previousX + 3, e.previousY + 14, 11, 7)) {
                    if (p.starTimer > 0) {
                        e.dead = true; e.y -= 2; e.nesYSpeed = -1; e.nesYMoveForce = 0; e.nesYDummy = 0;
                        awardScoreControl(g, 2); emitSound(g, "kick");
                    } else {
                        hurtPlayer(g, e); if (p.dead || p.transformFrames > 0) return;
                    }
                }
                if (e.dead) e.y += world22VerticalDelta(e, 0x0f, 2);
                else {
                    stepWorld22Blooper(e, frame, s.random[slot + 1], p.x,
                        (p.y - (p.big ? 0 : 16)).tointeger() & 255, p.movingDir, true);
                    s.slotSpinHigh[slot] = e.phase;
                }
            }
            if (e.x < camera - 73 || e.x >= camera + 328) s.slots[slot] = null;
        }
    }
}

function drawWorld84WaterEnemies(g) {
    local s = g.world84Water;
    // Bubbles
    if (g.player.y - (g.player.big ? 0 : 16) < 256) {
        for (local slot = 2; slot >= 0; slot -= 1) {
            local b = s.bubbles[slot];
            oamBase = slot == 0 ? 0x24 : world84WaterOamOffset(g, slot == 1 ? 0xf8 : 0xfc);
            if (b.drawY != 248) screenOamTexture(assets.world22.bubble, b.drawX - visualCameraX(g), b.drawY + 1, 8, 8);
        }
    }
    local fireFrame = (g.nesFrameCounter + 254) & 255;
    local fireTexture = (fireFrame & 8) != 0 ? world84Assets.firebarFlipped[(fireFrame >> 2) & 1] : world84Assets.firebar[(fireFrame >> 2) & 1];
    for (local slot = 4; slot >= 0; slot -= 1) {
        local e = s.slots[slot];
        if (e == null) continue;
        if (e.kind == "plant") continue; // Drawn behind pipe tiles if exposed
        if (e.kind == "firebar") {
            if (e.x <= visualCameraX(g) || e.x > visualCameraX(g) + 255.0) continue;
            local drawBar = clone e; drawBar.spinHigh = e.drawSpinHigh;
            for (local index = 0; index < e.length; index += 1) {
                local point = world84FirebarPoint(drawBar, index);
                oamBase = world84WaterOamOffset(g, 0x30 + slot * 24) + index * 4;
                local sx = point.x - visualCameraX(g);
                if (sx >= 0 && sx < 256) screenOamTexture(fireTexture, sx, point.y + 1.0, 8.0, 8.0, 1);
            }
        } else if (e.kind == "blooper") {
            oamBase = world84WaterOamOffset(g, 0x30 + slot * 24);
            local frame = e.displayFrame;
            local texture = e.dead ? assets.world22.deadBloopers[frame] : assets.world22.bloopers[frame];
            screenOamTexture(texture, e.displayX - visualCameraX(g),
                e.displayY + (frame == 1 ? 3 : 0) + 1, 16, 24);
        }
    }
}

// All World 8-4 pipe entries (vertical castle pipes & underwater side pipe).
function tryWorld84Pipe(g) {
    local p = g.player;
    if (g.area == "castle" && g.input.down && p.grounded) {
        local leftCol = floor((p.x + 3.0) / 16.0).tointeger();
        local rightCol = floor((p.x + 12.0) / 16.0).tointeger();
        local footRow = floor((p.y + p.height) / 16.0).tointeger() - 2;
        if (leftCol >= 0 && rightCol == leftCol + 1 && rightCol < g.world84.metatiles.len() &&
            footRow >= 0 && footRow < 13 &&
            g.world84.metatiles[leftCol][footRow] == 0x10 &&
            g.world84.metatiles[rightCol][footRow] == 0x11) {
            local dest = world84ResolvePipeDestination(g, leftCol);
            g.world84.pendingPipeDest <- dest;
            g.transitionTimer = 0.0;
            g.areaTransitionFrames = 0;
            g.areaReloadTarget = dest.areaPtr == 0x02 ? "water" : "castle";
            g.state = "pipeDown";
            emitSound(g, "pipe");
            return true;
        }
        return false;
    }
    if (g.area == "water" && p.grounded && g.input.right && p.facing > 0 &&
        floor(p.x) + 13 >= g.sidePipeX * 16 && p.x < g.sidePipeX * 16 + 16 &&
        p.y >= 112 && abs(p.y + p.height - 144) < 1) {
        g.world84.pendingPipeDest <- {areaPtr = 0x65, page = 16};
        g.transitionTimer = 0.0;
        g.areaTransitionFrames = 0;
        g.areaReloadTarget = "castle";
        g.state = "pipeSide";
        emitSound(g, "pipe");
        return true;
    }
    return false;
}

function world84ResolvePipeDestination(g, pipeCol) {
    // Use the active AreaPointer/EntrancePage consumed from ROM_WORLD_8_4_ENEMY row==14 entries.
    local w = g.world84;
    if ("activeDestPtr" in w && w.activeDestPtr != null)
        return {areaPtr = w.activeDestPtr, page = w.activeDestPage};
    // Fallback derived directly from ROM_WORLD_8_4_ENEMY stream.
    return {areaPtr = 0x65, page = 1};
}

function world84TransitionOverlay(g) {
    if (g.state != "areaReload" || g.areaReloadFrames <= 0) return null;
    if (g.areaReloadTarget == "water") {
        if (g.areaReloadFrames >= 22 && g.areaReloadFrames <= 25) return "sky";
        return "black";
    }
    if ("reloadFromWater" in g.world84 && g.world84.reloadFromWater && g.areaReloadFrames <= 3) return "sky";
    if (g.areaReloadFrames <= 25) return "black";
    return null;
}

function updateWorld84Reload(g) {
    g.areaReloadFrames += 1;
    local frame = g.areaReloadFrames;
    // NES NMI advances PseudoRandomBitReg on every reload frame except frame 2
    // (OperModeTask == 1, InitializeArea NMI disable). Frame 26 runs the first
    // actor/water-enemy pass directly, which advances RNG once.
    if (frame != 2 && frame != 26) world22AdvanceRandom(g.world84.random);
    if (frame == 1) {
        g.world84.reloadFromWater <- (g.area == "water");
        g.cameraX = 0.0; g.displayCameraX = 0.0;
        g.player.nesXForce = 0; g.player.nesXMoveForce = 0; g.player.nesXScroll = 0;
        g.player.nesYMoveForce = 0; g.player.nesYDummy = 0;
        g.colorRotateOffset = 0; g.displayColorPhase = 0; g.pendingColorPhase = 0;
        g.colorPhasePending = false;
        g.vramScrollThirtyTwo = 0; g.vramAreaParserTask = 0; g.vramBufferAddrCtrl = 0;
    } else if (frame == 2) {
        local dest = g.world84.pendingPipeDest;
        if (dest.areaPtr == 0x02) {
            loadWorld84Water(g);
        } else {
            world84ReloadCastleAtPage(g, dest.page);
        }
        g.world84.hudTimeHidden <- 2;
        resetPlayerForArea(g, 0, 0);
        g.nesFrameCounter = 0;
        parityRecordEvent(g, "music", "silence");
        g.soundEvents.append("silence_music");
    } else if (frame == 25) {
        parityRecordEvent(g, "music", g.area == "water" ? "water" : "castle");
        g.soundEvents.append("resume_music");
    } else if (frame == 26) {
        local dest = g.world84.pendingPipeDest;
        local exitX = (dest.areaPtr == 0x02 ? 0 : dest.page) * 256 + 56;
        resetPlayerForArea(g, exitX, 240);
        if (g.area == "water") {
            initializeWorld84Swimmer(g);
            // Entrance_GameTimerSetup calls SetupBubble directly with scratch $07=$91:
            // slot 0 starts at (p.x+9, 240+8-1=247), force=(256-249)&255=7, AirBubbleTimer=4.
            local bubble = g.world84Water.bubbles[0];
            bubble.x = g.player.x + 9.0;
            bubble.y = 247;
            bubble.force = (256 - ROM_WORLD_2_2_BUBBLE_ENTRANCE[0]) & 255;
            g.world84Water.bubbleTimer = ROM_WORLD_2_2_BUBBLE_ENTRANCE[1];
        }
        g.world84.hudTimeHidden <- 1;
        g.player.parityOriginFriction = true;
        g.player.fallForce = 0x28;
        g.areaEntranceFrames = 0;
        g.state = "areaExitEntrance";
        if (isWorld84Water(g)) updateWorld84WaterEnemies(g, false);
        else updateWorld84Actors(g);
    }
    if (frame == 3) g.vramBufferAddrCtrl = 3;
    else if (frame >= 9 && frame <= 20) g.vramBufferAddrCtrl = 6;
    else if (frame == 21) g.vramBufferAddrCtrl = g.areaReloadTarget == "water" ? 1 : 4;
}

function updateWorld84ExitEntrance(g) {
    g.areaEntranceFrames += 1;
    g.player.y -= 1.0;
    g.player.previousY = g.player.y;
    if (isWorld84Water(g)) updateWorld84WaterEnemies(g);
    else updateWorld84Actors(g);
    if (g.areaEntranceFrames >= 96) {
        g.player.grounded = true;
        g.player.pipeExitPresentationPending <- true;
        g.state = "playing";
    }
}
