// World 8-4 main castle (0x65) unified 5-slot ROM enemy runtime:
// Piranha Plants (0x0d), Goomba groups (0x38 -> 0x06), Buzzy Beetles (0x02),
// Green Leaping Paratroopas (0x0e), Flying Cheep-Cheep frenzy (0x48/0x4a -> 0x14),
// Horizontal Platform (0x28), Hammer Bro (0x05) + hammers, Podoboo (0x0c),
// Bowser Flame Generator (0x15), Final Bowser (0x2d) with fire breath + hammers,
// and exact ROM row==14 pipe destination tracking.

function world84EnemyKind(id) {
    if (id == 0x00) return "koopa";
    if (id == 0x02) return "beetle";
    if (id == 0x05) return "hammerBro";
    if (id == 0x06) return "goomba";
    if (id == 0x0c) return "podoboo";
    if (id == 0x0d) return "plant";
    if (id == 0x0e) return "paratroopa";
    if (id == 0x14) return "flying_cheep";
    if (id == 0x22) return "bowser_flame";
    if (id == 0x28) return "platform";
    if (id == 0x2d) return "bowser";
    return "other";
}

function world84MakeSlotActor(w, slot, id, x, y, speed, direction, nesYSpeed, nesYMoveForce, stateRaw) {
    return {
        kind = world84EnemyKind(id), id = id, slot = slot,
        x = x.tofloat(), y = y.tofloat(),
        previousX = x.tofloat(), previousY = y.tofloat(),
        displayX = x.tofloat(), displayY = y.tofloat(),
        preparedX = x.tofloat(), preparedY = y.tofloat(),
        displayFrame = 0, preparedFrame = 0,
        displayDead = false, preparedDead = false,
        displayId = id, preparedId = id,
        displayDir = direction, preparedDir = direction,
        displayState = stateRaw, preparedState = stateRaw,
        displayInterval = 0, preparedInterval = 0,
        displayHidden = true, preparedHidden = true,
        speed = speed, direction = direction,
        nesYSpeed = nesYSpeed, nesYMoveForce = nesYMoveForce,
        nesYDummy = w.slotVerticalDummy[slot],
        stateRaw = stateRaw, state = "walking", erasedSlot = -1, intervalTimer = 0,
        collisionMask = 0, playerCollided = false, shellChain = 0,
        dead = false, alive = true,
        // Hammer Bro specific fields
        hbState = 0, jumpTimer = 0, throwTimer = 0, frameTimer = 0,
        facing = -1, xForce = 0, xSpeed = 0
    };
}

function world84InitFrenzyCommands() {
    local commands = [], data = ROM_WORLD_8_4_AREA, page = 0;
    for (local i = 2; i + 1 < data.len() && data[i] != 253; i += 2) {
        local a = data[i], b = data[i + 1], v = b & 127;
        if (b & 128) page += 1;
        if ((a & 15) == 13 && !(v & 64)) { page = v & 31; continue; }
        if ((a & 15) == 13 && (v == 0x48 || v == 0x4a))
            commands.append({column = page * 16 + (a >> 4), enabled = v == 0x48});
    }
    return commands;
}

function world84MoveHoriz(w, slot, e, signedSpeed) {
    local sum = w.slotXForce[slot] + (signedSpeed << 4);
    e.x += (sum >> 8);
    w.slotXForce[slot] = sum & 255;
}

function world84EnemyImposeGravity(e, gravity, maximum) {
    local sum = e.nesYDummy + e.nesYMoveForce;
    e.y += e.nesYSpeed + (sum >> 8);
    e.nesYDummy = sum & 255;
    local velocity = e.nesYMoveForce + gravity;
    e.nesYMoveForce = velocity & 255;
    e.nesYSpeed += velocity >> 8;
    if (e.nesYSpeed >= maximum && e.nesYMoveForce >= 128) {
        e.nesYSpeed = maximum;
        e.nesYMoveForce = 0;
    }
}

function world84StepFlyingCheep(e, gravity = 13, maximum = 5) {
    world84EnemyImposeGravity(e, gravity, maximum);
    if (!e.dead) {
        local reference = ROM_WORLD_7_3_FISH_Y_REFERENCE[e.nesYMoveForce >> 4];
        local delta = (e.y.tointeger() - reference) & 255;
        if (delta >= 128) delta = 256 - delta;
        if (delta < 8) e.nesYMoveForce = (e.nesYMoveForce + 16) & 255;
    }
}

function world84SpawnFlyingCheep(g, slot) {
    local w = g.world84, p = g.player, r = w.random;
    w.frenzyTimer = [16, 96, 32, 72][r[slot + 1] & 3];
    if (slot >= 4) return false;
    local seed = r[slot] & 3;
    local group = p.nesXSpeed == 0 ? 0 : ((p.nesXSpeed & 255) < 0x19 ? 4 : 8);
    local index = group + seed;
    local randomIndex = (r[slot + 1] & 3) != 0 ? (r[slot + 2] & 15) : index;
    local speed = [14, 5, 6, 14, 28, 32, 16, 12, 30, 34, 24, 20][index], direction = 1;
    local offsetIndex = p.nesXSpeed == 0 ? randomIndex : index;
    if (p.nesXSpeed == 0 && (offsetIndex & 2)) { speed = -speed; direction = 2; }
    local offset = [128, 48, 64, 128, 48, 80, 80, 112, 32, 64, 128, 160, 112, 64, 144, 104][offsetIndex];
    local x = floor(p.x).tointeger() + ((offsetIndex & 2) ? offset : -offset);
    local fish = world84MakeSlotActor(w, slot, 0x14, x, 248, speed, direction, -5, 0, 0);
    w.firebarSlots[slot] = fish;
    w.slotYSpeeds[slot] = -5; w.slotYForces[slot] = 0;
    return true;
}

function world84ConsumeEnemyStream(g, slot, camera) {
    local w = g.world84, d = ROM_WORLD_8_4_ENEMY;
    local boundary = floor((camera + 303.0) / 16.0) * 16.0;
    while (w.enemyCursor < d.len() && d[w.enemyCursor] != 255) {
        local a = d[w.enemyCursor], b = d[w.enemyCursor + 1], row = a & 15;
        if (slot >= 5 && row != 14) return false;
        if ((b & 128) != 0 && !w.enemyPageSelected) { w.enemyPage += 1; w.enemyPageSelected = true; }
        if (row == 15 && !w.enemyPageSelected) {
            w.enemyPage = b & 63; w.enemyPageSelected = true; w.enemyCursor += 2; continue;
        }
        local x = w.enemyPage * 256 + (a & 240);
        if (x > boundary) return false;
        if (row == 14) {
            local c = d[w.enemyCursor + 2];
            if ((c >> 5) == 7) {
                w.activeDestPtr = b & 0x7f;
                w.activeDestPage = c & 0x1f;
            }
            w.enemyCursor += 3; w.enemyPageSelected = false;
            return true;
        }
        w.enemyCursor += 2; w.enemyPageSelected = false;
        if (x < camera + 255) return true;
        local id = b & 63;
        local y = row * 16 + 8;
        local walkMag = isPrimaryHardMode(g) ? 12 : 8;
        if (id == 0x38) {
            // SpawnEnemyGroup: snapshots right screen edge (camera + 255) and allocates
            // up to 3 Goombas spaced 24px apart across free slots >= slot in one pass.
            local baseX = floor(camera).tointeger() + 255;
            local target = slot;
            local groupId = isPrimaryHardMode(g) ? 0x02 : 0x06;
            for (local i = 0; i < 3; i += 1) {
                while (target < 5 && w.firebarSlots[target] != null) target += 1;
                if (target >= 5) break;
                local goomba = world84MakeSlotActor(w, target, groupId, baseX + i * 24, y, -walkMag, 2, 0, 0, 0);
                w.firebarSlots[target] = goomba;
                w.slotYSpeeds[target] = 0; w.slotYForces[target] = 0;
                target += 1;
            }
            return true;
        } else if (id == 0x02) {
            local beetle = world84MakeSlotActor(w, slot, 0x02, x, y, -walkMag, 2, 0, 0, 0);
            w.firebarSlots[slot] = beetle;
            w.slotYSpeeds[slot] = 0; w.slotYForces[slot] = 0;
            return true;
        } else if (id == 0x0e) {
            local para = world84MakeSlotActor(w, slot, 0x0e, x, y, -walkMag, 2, w.slotYSpeeds[slot], w.slotYForces[slot], 0);
            w.firebarSlots[slot] = para;
            return true;
        } else if (id == 0x05) {
            local hb = world84MakeSlotActor(w, slot, 0x05, x, y, 0, 2, 0, 0, 0);
            hb.intervalTimer = 0x80;
            hb.jumpTimer = w.slotJumpTimers[slot];
            hb.throwTimer = 0;
            hb.hbState = 0;
            hb.frameTimer = 0;
            hb.facing = -1;
            w.firebarSlots[slot] = hb;
            return true;
        } else if (id == 0x28) {
            // Horizontal oscillating platform
            local plat = {
                kind = "platform", id = 0x28, slot = slot,
                spawnX = x.tofloat(), x = x.tofloat(), y = (row * 16).tofloat(),
                previousX = x.tofloat(), previousY = (row * 16).tofloat(), drawY = (row * 16).tofloat(),
                width = 32.0, awake = true, retired = false, fresh = true,
                fraction = w.slotXForce[slot] / 256.0,
                secondaryCounter = 0, primaryCounter = 0, speed = 0.0
            };
            w.firebarSlots[slot] = plat;
            g.platforms.append(plat);
            return true;
        } else if (id == 0x0c) {
            local pod = {
                kind = "podoboo", id = 0x0c, slot = slot,
                x = x.tofloat(), y = 258.0, awake = true, retired = false, fresh = true,
                timer = 1, previousY = 258.0, previousSpeed = 0,
                drawY = 258.0, drawSpeed = 0,
                verticalY = 258, verticalSpeed = 0, verticalForce = 0,
                verticalDummy = w.slotVerticalDummy[slot],
                width = 16.0, height = 16.0
            };
            w.firebarSlots[slot] = pod;
            w.podoboos.append(pod);
            return true;
        } else if (id == 0x15) {
            w.flameSourceX = x.tofloat();
            return true;
        } else if (id == 0x2d) {
            // Final Bowser needs 2 slots (slot + next free slot)
            local rearSlot = -1;
            for (local i = slot + 1; i < 5; i += 1)
                if (w.firebarSlots[i] == null) { rearSlot = i; break; }
            if (rearSlot < 0) {
                // Retry next pass
                w.enemyCursor -= 2;
                return false;
            }
            local b = w.bowser;
            b.x = x.tofloat(); b.y = (row * 16).tofloat();
            b.originX = b.x; b.drawX = b.x; b.drawY = b.y;
            b.verticalY = row * 16;
            b.slot = slot; b.rearSlot = rearSlot;
            b.awake = true; b.justSpawned = true;
            b.verticalDummy = w.slotVerticalDummy[slot];
            w.firebarSlots[slot] = b;
            w.firebarSlots[rearSlot] = b;
            return true;
        } else if (id == 0x35) {
            // Princess Peach retainer
            w.retainer = {x = x.tofloat(), y = 184.0, width = 16.0, height = 24.0};
            return true;
        }
        return true;
    }
    return false;
}

function world84EnemyBoundBox(e) {
    if (e.id == 0x05) return {x = e.x + 4, y = e.y + 4, w = 9, h = 25};
    if (e.id == 0x14 || e.id == 0x06) return {x = e.x + 3, y = e.y + 14, w = 11, h = 7};
    return {x = e.x + 2, y = e.y + 9, w = 13, h = 13};
}

function world84DefeatSlotEnemy(g, e, scoreIdx = 2, stomp = false, camera = null) {
    local cam = camera == null ? g.cameraX : camera;
    awardStomp(g, e, scoreIdx);
    local score = g.floatingScores[g.floatingScores.len() - 1];
    score.x = floor(e.x - cam).tofloat();
    score.y = e.y - 1.0; score.displayY = score.y;
    e.dead = true;
    e.stateRaw = (e.stateRaw & 0x1f) | 0x20;
    e.y -= 2; e.nesYSpeed = -3;
    if (!stomp) e.nesYMoveForce = 0;
    emitSound(g, stomp ? "stomp" : "kick");
    parityRecordEvent(g, "gameplay", stomp ? "enemy_stomp" : "enemy_kick", ",\"enemy\":\"" + e.kind + "\"");
    if (stomp) {
        e.speed = 0; e.xSpeed = 0; e.nesYSpeed = 0; e.nesYMoveForce = 0;
        g.player.nesYSpeed = -3; g.player.vy = -3 * NES_FRAME_RATE; g.player.grounded = false;
    }
}

function world84StompSlotEnemy(g, e, camera = null) {
    local p = g.player;
    local cam = camera == null ? g.cameraX : camera;
    if (e.id == 0x14 || e.id == 0x05) {
        world84DefeatSlotEnemy(g, e, e.id == 0x05 ? 6 : 2, true, cam);
        return;
    }
    if (e.id == 0x06) {
        // Squashed Goomba
        e.stateRaw = 4; e.intervalTimer = 2;
        g.stompChain += 1;
        awardStomp(g, e, g.stompChain);
        local score = g.floatingScores[g.floatingScores.len() - 1];
        score.x = floor(e.x - cam).tofloat();
        score.y = e.y - 1.0; score.displayY = score.y;
        emitSound(g, "stomp");
        parityRecordEvent(g, "gameplay", "enemy_stomp", ",\"enemy\":\"goomba\"");
        p.nesYSpeed = -4; p.vy = -4 * NES_FRAME_RATE; p.grounded = false;
        return;
    }
    if (e.id == 0x0e) {
        e.id = 0x00; e.kind = "koopa"; e.stateRaw = 0;
        e.nesYSpeed = 0; e.nesYMoveForce = 0;
        local walkMag = isPrimaryHardMode(g) ? 12 : 8;
        e.direction = (e.x >= p.x) ? 1 : 2;
        e.speed = (e.direction == 1) ? walkMag : -walkMag;
        awardStomp(g, e, 3);
        local score = g.floatingScores[g.floatingScores.len() - 1];
        score.x = floor(e.x - cam).tofloat();
        score.y = e.y - 1.0; score.displayY = score.y;
        emitSound(g, "stomp");
        parityRecordEvent(g, "gameplay", "enemy_stomp", ",\"enemy\":\"paratroopa\"");
        p.nesYSpeed = -4; p.vy = -4 * NES_FRAME_RATE; p.grounded = false;
        return;
    }
    // Koopa (0x00) or Buzzy Beetle (0x02): enter shell (stateRaw=4)
    e.stateRaw = 4; e.intervalTimer = 0x10; e.speed = 0; e.shellChain = 0;
    g.stompChain += 1;
    awardStomp(g, e, g.stompChain);
    local score = g.floatingScores[g.floatingScores.len() - 1];
    score.x = floor(e.x - cam).tofloat();
    score.y = e.y - 1.0; score.displayY = score.y;
    emitSound(g, "stomp");
    parityRecordEvent(g, "gameplay", "enemy_stomp", ",\"enemy\":\"" + e.kind + "\"");
    p.nesYSpeed = -4; p.vy = -4 * NES_FRAME_RATE; p.grounded = false;
}

function world84BGCollisionSlotEnemy(g, e) {
    if (e.dead || (e.stateRaw & 0x20) != 0) return;
    if (e.id == 0x14) return;
    if (e.y < 0 || e.y >= 240) return;
    if (e.id == 0x0e) {
        local origin = e.y.tointeger() & 255;
        if (((origin + 0x3e) & 255) >= 0x44 && ((e.nesYSpeed + 2) & 255) >= 3 &&
            isSolidAt(g, floor((e.x + 8) / 16).tointeger(), floor((e.y + 24) / 16).tointeger())) {
            e.y = ((e.y.tointeger() & ~15) | 8).tofloat();
            e.nesYSpeed = -3; e.nesYMoveForce = 0;
        }
        if (e.y >= 32) {
            local probeX = (e.direction == 1) ? e.x + 16 : e.x;
            if (isSolidAt(g, floor(probeX / 16).tointeger(), floor((e.y + 20) / 16).tointeger())) {
                e.direction = 3 - e.direction; e.speed = -e.speed;
            }
        }
        return;
    }
    local col = floor((e.x + 8) / 16).tointeger();
    local row = floor((e.y + 24) / 16).tointeger();
    local lowState = e.stateRaw & 7;
    if (isSolidAt(g, col, row)) {
        if (lowState == 1 || (e.stateRaw & 0x40) != 0) {
            local nib = e.y.tointeger() & 0x0f;
            if (nib >= 8 && nib <= 12) {
                e.y = ((e.y.tointeger() & ~15) | 8).tofloat();
                e.nesYSpeed = 0; e.nesYMoveForce = 0;
                if (lowState == 1) {
                    local walkMag = isPrimaryHardMode(g) ? 12 : 8;
                    e.direction = (e.x >= g.player.x) ? 2 : 1;
                    e.speed = (e.direction == 1) ? walkMag : -walkMag;
                }
            }
            if (lowState == 1) e.stateRaw = 0;
            else e.stateRaw = e.stateRaw & ~0x40;
            return;
        }
    } else if (lowState == 0) {
        e.stateRaw = 1;
    } else if ((e.stateRaw & 0x80) != 0) {
        e.stateRaw = e.stateRaw | 0x40;
    }
    if ((e.stateRaw & 0x80) != 0 || lowState == 0) {
        local probeX = (e.direction == 1) ? e.x + 16 : e.x;
        if (isSolidAt(g, floor(probeX / 16).tointeger(), floor((e.y + 20) / 16).tointeger())) {
            e.direction = 3 - e.direction; e.speed = -e.speed;
            if ((e.stateRaw & 0x80) != 0) emitSound(g, "bump");
        }
    }
}

function world84StepHammerBro(g, e, cameraX) {
    local w = g.world84, frame = g.nesFrameCounter;
    e.displayX = e.preparedX; e.displayY = e.preparedY;
    e.displayFrame = e.preparedFrame; e.displayDead = e.preparedDead;
    e.displayDir = e.preparedDir;
    e.displayHidden = e.preparedHidden; e.preparedHidden = false;
    e.previousX = e.x; e.previousY = e.y;
    e.preparedX = e.x; e.preparedY = e.y; e.preparedDead = e.dead;
    e.preparedDir = e.facing > 0 ? 1 : 2;
    e.preparedFrame = ((e.hbState & 8) != 0 ? 2 : 0) +
        ((e.hbState == 0 || (e.hbState & 8) != 0) && (frame & 8) == 0 ? 1 : 0);
    if (e.frameTimer > 0) e.frameTimer -= 1;
    if (!(e.hbState & 32)) {
        local footCol = floor((e.x + 8) / 16).tointeger(), footRow = floor((e.y + 24) / 16).tointeger();
        local supported = isSolidAt(g, footCol, footRow);
        if (supported && e.frameTimer == 0) {
            e.hbState = e.hbState & 0x88;
            e.y = ((e.y.tointeger() & ~15) | 8).tofloat();
            e.nesYSpeed = 0; e.nesYMoveForce = 0;
            local side = e.facing > 0 ? e.x + 16 : e.x;
            if (isSolidAt(g, floor(side / 16).tointeger(), floor((e.y + 12) / 16).tointeger())) {
                e.nesYSpeed = -6; e.hbState = e.hbState | 1;
                e.frameTimer = 32; e.jumpTimer = w.random[e.slot + 1] | 0xc0;
                w.slotJumpTimers[e.slot] = e.jumpTimer;
            }
        } else {
            e.hbState = e.hbState | 1;
        }
        // Fireballs + player contact
        local bb = world84EnemyBoundBox(e);
        foreach (f in g.fireballs) {
            if (f.active && !f.exploding && overlaps(bb.x, bb.y, bb.w, bb.h, f.x, f.y, 8, 8)) {
                e.hbState = 32; world84DefeatSlotEnemy(g, e, 6, false, cameraX); explodeFireball(f); break;
            }
        }
        if (!(e.hbState & 32) && g.state == "playing" && !g.player.dead && (frame & 1) == 0) {
            local p = g.player;
            local cx = ("world42CollisionX" in p) ? p.world42CollisionX : p.x;
            local cy = ("world42CollisionY" in p) ? p.world42CollisionY : p.y;
            local py = cy - (p.big ? 0 : 16);
            local hit = e.x >= g.cameraX && e.x < g.cameraX + 256 &&
                overlaps(floor(cx) + (p.big ? 2 : 3), floor(py) + (p.big ? 8 : 20), p.big ? 13 : 11, p.big ? 25 : 13,
                         bb.x, bb.y, bb.w, bb.h);
            if (!hit) e.playerCollided = false;
            else if (!e.playerCollided) {
                e.playerCollided = true;
                if (p.starTimer > 0) { e.hbState = 32; world84DefeatSlotEnemy(g, e, 6, false, cameraX); }
                else if (p.nesYSpeed > 0) { e.hbState = 32; world84DefeatSlotEnemy(g, e, 6, true, cameraX); }
                else { hurtPlayer(g, e); if (p.dead) return; }
            }
        }
    }
    if (!(e.hbState & 32)) {
        e.jumpTimer = w.slotJumpTimers[e.slot];
        if (e.jumpTimer == 0) {
            if ((e.hbState & 7) != 1) {
                local mask = 0, speed = -6;
                if (e.y < 128) {
                    speed = -3;
                    if (e.y < 112) mask = 1;
                    else if ((w.random[e.slot + 1] & 1) == 0) speed = -6;
                }
                e.nesYSpeed = speed; e.hbState = e.hbState | 1;
                e.frameTimer = (mask & w.random[e.slot + 2]) != 0 ? 0x37 : 0x20;
                e.jumpTimer = w.random[e.slot + 1] | 0xc0;
                w.slotJumpTimers[e.slot] = e.jumpTimer;
            }
        } else {
            e.jumpTimer -= 1;
            w.slotJumpTimers[e.slot] = e.jumpTimer;
            if (hammerBroCanThrow(e.x, cameraX)) {
                if (e.throwTimer == 0) {
                    // SecondaryHardMode=1 -> throwTimer = 0x1c
                    e.throwTimer = 0x1c;
                    if (world84SpawnHammerBroHammer(g, e)) e.hbState = e.hbState | 8;
                    else e.throwTimer -= 1;
                } else e.throwTimer -= 1;
            }
        }
        e.xSpeed = (frame & 64) != 0 ? -4 : 4;
        e.facing = e.x >= g.player.x ? -1 : 1;
        if (e.facing < 0 && e.intervalTimer == 0) e.xSpeed = -8;
        if ((e.hbState & 7) == 1) hammerBrosGravity(e, 0x3d, 3);
        local sum = e.xForce + (e.xSpeed << 4);
        e.x += (sum >> 8); e.xForce = sum & 255;
    } else {
        hammerBrosGravity(e, 0x3d, 3);
        local sum = e.xForce + (e.xSpeed << 4);
        e.x += (sum >> 8); e.xForce = sum & 255;
    }
}

function world84SpawnHammerBroHammer(g, e) {
    local w = g.world84, r = w.random[1], slot = r & 7;
    if (slot == 0) slot = r & 8;
    if (w.hammers[slot] != null) return false;
    local alias = 4 + (slot / 3).tointeger();
    if (alias < 5 && w.firebarSlots[alias] != null) return false;
    local puActive = false;
    foreach (pu in g.powerups) if (pu.active) puActive = true;
    if (alias == 5 && puActive) return false;
    w.hammers[slot] = {
        owner = e, ownerIsBro = true, state = 0x90, x = e.x + 2.0, y = e.y - 10.0,
        xSpeed = 0, nesYSpeed = 0,
        nesYMoveForce = w.miscMoveForce[slot], nesYDummy = w.miscDummy[slot], contact = false
    };
    return true;
}

function world84StepSlotEnemy(g, e, slot, camera, intervalTick) {
    local w = g.world84, p = g.player, fc = g.nesFrameCounter;
    if (e.kind == "hammerBro") {
        if (intervalTick && e.intervalTimer > 0) e.intervalTimer -= 1;
        if (e.y > 255) {
            e.alive = false; w.firebarSlots[slot] = null; return;
        }
        world84StepHammerBro(g, e, camera);
        if (e.x < camera - 73) {
            e.alive = false; w.firebarSlots[slot] = null;
        }
        return;
    }
    if (intervalTick && e.intervalTimer > 0) e.intervalTimer -= 1;
    if (e.y > 255) {
        if (!e.dead && e.id == 0x14) w.slotXForce[slot] = (w.slotXForce[slot] + (e.speed << 4)) & 255;
        e.alive = false; w.firebarSlots[slot] = null; return;
    }
    e.displayX = e.preparedX; e.displayY = e.preparedY;
    e.displayFrame = e.preparedFrame; e.displayDead = e.preparedDead;
    e.displayId = e.preparedId; e.displayDir = e.preparedDir;
    e.displayState = e.preparedState; e.displayInterval = e.preparedInterval;
    e.displayHidden = e.preparedHidden; e.preparedHidden = false;
    e.previousX = e.x; e.previousY = e.y;
    e.preparedX = e.x; e.preparedY = e.y;
    e.preparedDead = e.dead; e.preparedId = e.id;
    e.preparedDir = e.direction; e.preparedState = e.stateRaw; e.preparedInterval = e.intervalTimer;
    local animFrozen = e.dead || (e.stateRaw & 0xa0) != 0 || ((e.stateRaw & 7) == 4 && (e.id == 0x06 || e.intervalTimer >= 5));
    if (animFrozen) e.preparedFrame = 0;
    else if (e.id == 0x06) e.preparedFrame = (((fc & 8) != 0) != (e.direction == 1)) ? 1 : 0;
    else e.preparedFrame = (fc & 8) != 0 ? 0 : 1;

    // 1. BG collision
    world84BGCollisionSlotEnemy(g, e);

    // 2. Enemy-to-enemy collision (odd frames)
    if ((fc & 1) != 0 && !e.dead && (e.stateRaw & 0x20) == 0 && e.x >= g.cameraX && e.x < g.cameraX + 256) {
        local ba = world84EnemyBoundBox(e);
        for (local other = slot - 1; other >= 0; other -= 1) {
            local o = w.firebarSlots[other];
            if (o == null || !("stateRaw" in o) || o.dead || (o.stateRaw & 0x20) != 0) continue;
            if (o.id == 0x14 || o.id == 0x05) continue;
            if (o.x < g.cameraX || o.x >= g.cameraX + 256) continue;
            local bb = world84EnemyBoundBox(o);
            local hit = overlaps(ba.x, ba.y, ba.w, ba.h, bb.x, bb.y, bb.w, bb.h);
            local bit = 1 << other;
            if (!hit) { e.collisionMask = e.collisionMask & ~bit; continue; }
            local shellA = (e.stateRaw & 0x80) != 0, shellB = (o.stateRaw & 0x80) != 0;
            if (!shellA && !shellB) {
                if ((e.collisionMask & bit) != 0) continue;
                e.collisionMask = e.collisionMask | bit;
                if (o.id == 0x00 || o.id == 0x02 || o.id == 0x06 || o.id == 0x0e) { o.direction = 3 - o.direction; o.speed = -o.speed; }
                if (e.id == 0x00 || e.id == 0x02 || e.id == 0x06 || e.id == 0x0e) { e.direction = 3 - e.direction; e.speed = -e.speed; }
            } else if (shellA && !shellB) {
                world84DefeatSlotEnemy(g, o, 4 + e.shellChain, false, camera);
                o.speed = (e.direction == 1) ? 8 : -8; e.shellChain += 1;
            } else if (shellB && !shellA) {
                world84DefeatSlotEnemy(g, e, 4 + o.shellChain, false, camera);
                e.speed = (o.direction == 1) ? 8 : -8; o.shellChain += 1;
            }
        }
    }

    // 3. Fireball + Player collision
    if (!e.dead && !((e.stateRaw & 7) == 4 && e.id == 0x06)) {
        local bb = world84EnemyBoundBox(e);
        foreach (fireball in g.fireballs) {
            if (fireball.active && !fireball.exploding && overlaps(fireball.x, fireball.y, 8, 8, bb.x, bb.y, bb.w, bb.h)) {
                explodeFireball(fireball);
                if (e.id != 0x02) {
                    world84DefeatSlotEnemy(g, e, 2, false, camera);
                    e.speed = (fireball.vx >= 0) ? 8 : -8;
                    parityRecordEvent(g, "gameplay", "fireball_enemy_hit", ",\"enemy\":\"" + e.kind + "\"");
                } else {
                    emitSound(g, "bump");
                }
                break;
            }
        }
        local cx = ("world42CollisionX" in p) ? p.world42CollisionX : p.x;
        local cy = ("world42CollisionY" in p) ? p.world42CollisionY : p.y;
        local py = cy - (p.big ? 0 : 16);
        if (!e.dead && g.state == "playing" && !p.dead && !(fc & 1)) {
            local hit = e.x >= g.cameraX && e.x < g.cameraX + 256 &&
                overlaps(floor(cx) + (p.big ? 2 : 3), floor(py) + (p.big ? 8 : 20), p.big ? 13 : 11, p.big ? 25 : 13,
                         bb.x, bb.y, bb.w, bb.h);
            if (!hit) e.playerCollided = false;
            else if (!e.playerCollided) {
                e.playerCollided = true;
                if (p.starTimer > 0) {
                    world84DefeatSlotEnemy(g, e, 2, false, camera);
                    e.speed = (p.facing >= 0) ? 8 : -8;
                } else if ((e.stateRaw & 0x80) == 0 && (e.stateRaw & 7) >= 2 && e.id != 0x06) {
                    e.stateRaw = e.stateRaw | 0x80;
                    e.direction = (p.x <= e.x) ? 1 : 2;
                    e.speed = (e.direction == 1) ? 0x30 : -0x30;
                    e.shellChain = 0;
                    awardStomp(g, e, 3);
                    local score = g.floatingScores[g.floatingScores.len() - 1]; score.x = floor(e.x - camera).tofloat(); score.y = e.y - 1.0; score.displayY = score.y;
                    emitSound(g, "kick");
                    parityRecordEvent(g, "gameplay", "shell_kick", ",\"enemy\":\"" + e.kind + "\"");
                } else if (p.nesYSpeed > 0 || (e.id >= 7 && py + 12 < e.y)) {
                    world84StompSlotEnemy(g, e, camera);
                } else {
                    hurtPlayer(g, e); if (p.dead || p.transformFrames > 0) return;
                }
            }
        }
    }

    // 4. Movement
    if (e.dead) {
        if (e.id == 0x14) {
            world84MoveHoriz(w, slot, e, e.speed);
            world84StepFlyingCheep(e, 28, 3);
        } else {
            world84EnemyImposeGravity(e, 0x3d, 3);
            world84MoveHoriz(w, slot, e, e.speed);
        }
    } else if (e.id == 0x14) {
        world84MoveHoriz(w, slot, e, e.speed);
        world84StepFlyingCheep(e, 13, 5);
    } else if (e.id == 0x0e) {
        world84EnemyImposeGravity(e, 0x1c, 3);
        world84MoveHoriz(w, slot, e, e.speed);
    } else {
        local lowState = e.stateRaw & 7;
        if ((e.stateRaw & 0x80) != 0) {
            if ((e.stateRaw & 0x40) != 0) world84EnemyImposeGravity(e, 0x3d, 3);
            world84MoveHoriz(w, slot, e, e.speed);
        } else if (lowState == 0) {
            world84MoveHoriz(w, slot, e, e.speed);
        } else if (lowState == 1) {
            world84EnemyImposeGravity(e, 0x3d, 3);
            world84MoveHoriz(w, slot, e, e.speed);
        } else if (lowState >= 3) {
            if (e.id == 0x06) {
                if (e.intervalTimer == 0) {
                    e.alive = false; w.firebarSlots[slot] = null;
                    if (!("erasedDrawActors" in w)) w.erasedDrawActors <- [];
                    w.erasedDrawActors.append({actor = clone e, frames = 2});
                    return;
                }
            } else if (e.intervalTimer == 0) {
                local walkMag = isPrimaryHardMode(g) ? 12 : 8;
                e.stateRaw = 0;
                e.direction = (fc & 1) + 1;
                e.speed = (e.direction == 1) ? walkMag : -walkMag;
            }
        }
    }
    w.slotYSpeeds[slot] = e.nesYSpeed;
    w.slotYForces[slot] = e.nesYMoveForce;
    w.slotVerticalDummy[slot] = e.nesYDummy;
    if (e.x < camera - 73 || e.x >= camera + 328) {
        e.alive = false; w.firebarSlots[slot] = null;
    }
}

function world84DrawSlotEnemies(g) {
    local w = g.world84;
    if (!w.drawGameplay) return;
    for (local slot = 4; slot >= 0; slot -= 1) {
        local e = w.firebarSlots[slot];
        if (e == null || !("stateRaw" in e)) continue;
        if ("displayHidden" in e && e.displayHidden) continue;
        local sx = floor(e.displayX) - visualCameraX(g);
        if (sx < -16 || sx >= 256) continue;
        oamBase = world84OamOffset(g, slot);
        local tex = null, drawY = floor(e.displayY) + 1.0, hiddenRows = 0;
        if (e.displayId == 0x06) {
            if (e.displayDead) tex = world84Assets.goombaFlipped;
            else if ((e.displayState & 7) == 4) { tex = world84Assets.goombaDefeated; drawY += 1.0; hiddenRows = 1; }
            else tex = world84Assets.goombas[e.displayFrame];
        } else if (e.displayId == 0x02) {
            if (e.displayDead) tex = world84Assets.beetleFlipped;
            else if ((e.displayState & 7) >= 2) tex = world84Assets.beetleShell;
            else tex = (e.displayDir == 1 ? world84Assets.beetleRight : world84Assets.beetleLeft)[e.displayFrame];
        } else if (e.displayId == 0x0e) {
            if (e.displayDead) tex = world84Assets.shellFlipped;
            else tex = (e.displayDir == 1 ? world84Assets.paraRight : world84Assets.paraLeft)[e.displayFrame];
        } else if (e.displayId == 0x00) {
            if (e.displayDead) tex = world84Assets.shellFlipped;
            else if ((e.displayState & 7) >= 2) {
                local sf = ((e.displayState & 0x80) == 0 && e.displayInterval < 5 && ((g.nesFrameCounter & 8) != 0)) ? 1 : 0;
                tex = world84Assets.shells[sf];
            } else tex = (e.displayDir == 1 ? world84Assets.koopaRight : world84Assets.koopaLeft)[e.displayFrame];
        } else if (e.displayId == 0x14) {
            if (e.displayDead) tex = e.displayDir == 1 ? world84Assets.cheepDeadRight : world84Assets.cheepDeadLeft;
            else tex = (e.displayDir == 1 ? world84Assets.cheepRight : world84Assets.cheepLeft)[e.displayFrame];
        } else if (e.displayId == 0x05) {
            local set = w.bowserPaletteReady ? world84Assets.brosBowser : world84Assets.bros;
            if (e.displayDead) tex = e.displayDir == 1 ? set.deadRight : set.deadLeft;
            else tex = (e.displayDir == 1 ? set.right : set.left)[e.displayFrame];
        }
        if (e.displayId == 0x06) {
            foreach (sc in g.floatingScores) {
                if (sc.age > 0 && sc.owner == e) { if (hiddenRows < 1) hiddenRows = 1; break; }
            }
        }
        if (tex != null) screenOamTexture(tex, sx, drawY, 16.0, 24.0, null, 0, hiddenRows);
    }
    if ("erasedDrawActors" in w && w.erasedDrawActors.len() > 0) {
        foreach (item in w.erasedDrawActors) {
            local e = item.actor;
            local sx = floor(e.displayX) - visualCameraX(g);
            if (sx < -16 || sx >= 256) continue;
            oamBase = world84OamOffset(g, e.slot);
            screenOamTexture(world84Assets.goombaDefeated, sx, floor(e.displayY) + 2.0, 16.0, 24.0, null, 0, 1);
        }
    }
}

function world84FirstGoombaJson(g) {
    if (!("world84" in g) || g.area != "castle") return "{\"active\":false}";
    local w = g.world84;
    for (local slot = 0; slot < 5; slot += 1) {
        local e = w.firebarSlots[slot];
        if (e != null && ("id" in e) && e.id == 0x06 && ("alive" in e) && e.alive) {
            return "{\"active\":true,\"slot\":" + slot +
                ",\"x\":" + floor(e.x) + ",\"y\":" + floor(e.y) +
                ",\"id\":6,\"x_speed_raw\":" + e.speed +
                ",\"state_raw\":" + e.stateRaw +
                ",\"state\":\"" + (e.dead ? "flipped" : ((e.stateRaw & 7) == 4 ? "defeated" : "walking")) + "\"}";
        }
    }
    return "{\"active\":false}";
}
