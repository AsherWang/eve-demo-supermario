// Dual-backend gamepad polling (native XInput + lazy SDL Pad), Select input,
// and pixel-perfect integer scale / borderless fullscreen display management.

PAD_A <- 0x01;
PAD_B <- 0x02;
PAD_SELECT <- 0x04;
PAD_START <- 0x08;
PAD_UP <- 0x10;
PAD_DOWN <- 0x20;
PAD_LEFT <- 0x40;
PAD_RIGHT <- 0x80;

GAMEPAD_AXIS_DEADZONE <- 0.35;

if (!("renderScale" in getroottable())) renderScale <- PIXEL_SCALE;
if (!("viewportOffsetX" in getroottable())) viewportOffsetX <- 0.0;
if (!("viewportOffsetY" in getroottable())) viewportOffsetY <- 0.0;
if (!("viewportClientW" in getroottable())) viewportClientW <- LOGICAL_WIDTH * PIXEL_SCALE;
if (!("viewportClientH" in getroottable())) viewportClientH <- LOGICAL_HEIGHT * PIXEL_SCALE;
if (!("viewportFullscreen" in getroottable())) viewportFullscreen <- false;
if (!("displayHotkeyState" in getroottable())) {
    displayHotkeyState <- {
        f10Down = false,
        f11Down = false,
        altEnterDown = false,
        enterConsumed = false,
        scaleKeysDown = [false, false, false, false]
    };
}
if (!("sdlJoystick" in getroottable())) sdlJoystick <- null;
if (!("sdlJoystickProbed" in getroottable())) sdlJoystickProbed <- false;
if (!("virtualGamepads" in getroottable())) virtualGamepads <- null;

function computeIntegerViewportSq(clientW, clientH, isFullscreen = false) {
    local cw = clientW.tointeger();
    local ch = clientH.tointeger();
    if (cw <= 0 || ch <= 0) {
        return {
            clientW = cw,
            clientH = ch,
            scale = 1,
            offsetX = 0,
            offsetY = 0,
            isFullscreen = isFullscreen ? true : false
        };
    }
    local scaleX = cw / LOGICAL_WIDTH;
    local scaleY = ch / LOGICAL_HEIGHT;
    local sc = scaleX < scaleY ? scaleX : scaleY;
    if (sc < 1) sc = 1;
    local ox = (cw - LOGICAL_WIDTH * sc) / 2;
    local oy = (ch - LOGICAL_HEIGHT * sc) / 2;
    if (ox < 0) ox = 0;
    if (oy < 0) oy = 0;
    return {
        clientW = cw,
        clientH = ch,
        scale = sc,
        offsetX = ox,
        offsetY = oy,
        isFullscreen = isFullscreen ? true : false
    };
}

function lockParityDisplayViewport() {
    renderScale = PIXEL_SCALE;
    viewportOffsetX = 0.0;
    viewportOffsetY = 0.0;
    viewportClientW = LOGICAL_WIDTH * PIXEL_SCALE;
    viewportClientH = LOGICAL_HEIGHT * PIXEL_SCALE;
    viewportFullscreen = false;
}

function applyViewportInfo(vp) {
    if ("parityIsEnabled" in getroottable() && parityIsEnabled()) {
        lockParityDisplayViewport();
        return;
    }
    if (vp == null) return;
    local cw = LOGICAL_WIDTH * PIXEL_SCALE;
    local ch = LOGICAL_HEIGHT * PIXEL_SCALE;
    local sc = PIXEL_SCALE;
    local ox = 0;
    local oy = 0;
    local fs = false;
    if (typeof vp == "array" && vp.len() >= 6) {
        cw = vp[0].tointeger();
        ch = vp[1].tointeger();
        sc = vp[2].tointeger();
        ox = vp[3].tointeger();
        oy = vp[4].tointeger();
        fs = vp[5] ? true : false;
    } else if (typeof vp == "table") {
        cw = ("clientW" in vp) ? vp.clientW.tointeger() : cw;
        ch = ("clientH" in vp) ? vp.clientH.tointeger() : ch;
        sc = ("scale" in vp) ? vp.scale.tointeger() : sc;
        ox = ("offsetX" in vp) ? vp.offsetX.tointeger() : 0;
        oy = ("offsetY" in vp) ? vp.offsetY.tointeger() : 0;
        fs = ("isFullscreen" in vp && vp.isFullscreen) ? true : false;
    } else {
        return;
    }
    if (sc < 1) sc = 1;
    renderScale = sc;
    viewportOffsetX = ox.tofloat();
    viewportOffsetY = oy.tofloat();
    viewportClientW = cw > 0 ? cw : LOGICAL_WIDTH * sc;
    viewportClientH = ch > 0 ? ch : LOGICAL_HEIGHT * sc;
    viewportFullscreen = fs;
}

function computeLetterboxRects(clientW, clientH, scale, offsetX, offsetY) {
    local gameW = (LOGICAL_WIDTH * scale).tofloat();
    local gameH = (LOGICAL_HEIGHT * scale).tofloat();
    local left = offsetX.tofloat();
    local top = offsetY.tofloat();
    local right = left + gameW;
    local bottom = top + gameH;
    local totalW = clientW.tofloat();
    local totalH = clientH.tofloat();
    if (totalW < right) totalW = right;
    if (totalH < bottom) totalH = bottom;

    local rects = [];
    if (left > 0.0) rects.append({ x = 0.0, y = 0.0, w = left, h = totalH });
    if (totalW > right) rects.append({ x = right, y = 0.0, w = totalW - right, h = totalH });
    if (top > 0.0) rects.append({ x = 0.0, y = 0.0, w = totalW, h = top });
    if (totalH > bottom) rects.append({ x = 0.0, y = bottom, w = totalW, h = totalH - bottom });
    return rects;
}

function drawViewportLetterbox() {
    if ("parityIsEnabled" in getroottable() && parityIsEnabled()) return;
    if (viewportOffsetX <= 0.0 && viewportOffsetY <= 0.0 &&
        viewportClientW <= LOGICAL_WIDTH * renderScale &&
        viewportClientH <= LOGICAL_HEIGHT * renderScale) {
        return;
    }
    if (!("gfx" in getroottable()) || gfx == null) return;
    local rects = computeLetterboxRects(
        viewportClientW, viewportClientH, renderScale, viewportOffsetX, viewportOffsetY);
    foreach (r in rects) {
        gfx.drawSolidRect(r.x, r.y, r.w, r.h, 0.0, 0.0, 0.0, 1.0);
    }
}

function syncDisplayViewport() {
    if ("parityIsEnabled" in getroottable() && parityIsEnabled()) {
        lockParityDisplayViewport();
        return;
    }
    if ("nativeAudio" in getroottable() && nativeAudio != null) {
        try {
            applyViewportInfo(nativeAudio.queryViewport());
        } catch (error) {}
    }
}

function setDisplayScale(scale) {
    if ("parityIsEnabled" in getroottable() && parityIsEnabled()) {
        lockParityDisplayViewport();
        return;
    }
    local clamped = scale.tointeger();
    if (clamped < 1) clamped = 1;
    if (clamped > 4) clamped = 4;
    if ("nativeAudio" in getroottable() && nativeAudio != null) {
        try {
            applyViewportInfo(nativeAudio.setWindowedScale(clamped));
            return;
        } catch (error) {}
    }
    applyViewportInfo(computeIntegerViewportSq(
        LOGICAL_WIDTH * clamped, LOGICAL_HEIGHT * clamped, false));
}

function setDisplayFullscreen(enabled) {
    if ("parityIsEnabled" in getroottable() && parityIsEnabled()) {
        lockParityDisplayViewport();
        return;
    }
    if ("nativeAudio" in getroottable() && nativeAudio != null) {
        try {
            applyViewportInfo(nativeAudio.setBorderlessFullscreen(enabled ? true : false));
            return;
        } catch (error) {}
    }
}

function toggleDisplayFullscreen() {
    if ("parityIsEnabled" in getroottable() && parityIsEnabled()) {
        lockParityDisplayViewport();
        return;
    }
    if ("nativeAudio" in getroottable() && nativeAudio != null) {
        try {
            applyViewportInfo(nativeAudio.toggleBorderlessFullscreen());
            return;
        } catch (error) {}
    }
}

function isAnyKeyDown(keys) {
    if (!("keyboard" in getroottable()) || keyboard == null) return false;
    foreach (k in keys) {
        if (keyboard.isDown(k)) return true;
    }
    return false;
}

function isAltModifierDown() {
    return isAnyKeyDown(["lalt", "LAlt", "Left Alt", "ralt", "RAlt", "Right Alt"]);
}

function updateDisplayHotkeys(kbOverride = null) {
    if ("parityIsEnabled" in getroottable() && parityIsEnabled()) {
        lockParityDisplayViewport();
        return false;
    }
    local altDown = false;
    local enterDown = false;
    local f10Down = false;
    local f11Down = false;
    local scaleKeys = [false, false, false, false];
    if (kbOverride != null) {
        altDown = ("alt" in kbOverride) && kbOverride.alt;
        enterDown = ("enter" in kbOverride) && kbOverride.enter;
        f10Down = ("f10" in kbOverride) && kbOverride.f10;
        f11Down = ("f11" in kbOverride) && kbOverride.f11;
        scaleKeys[0] = (("f6" in kbOverride) && kbOverride.f6) || (altDown && ("key1" in kbOverride) && kbOverride.key1);
        scaleKeys[1] = (("f7" in kbOverride) && kbOverride.f7) || (altDown && ("key2" in kbOverride) && kbOverride.key2);
        scaleKeys[2] = (("f8" in kbOverride) && kbOverride.f8) || (altDown && ("key3" in kbOverride) && kbOverride.key3);
        scaleKeys[3] = (("f9" in kbOverride) && kbOverride.f9) || (altDown && ("key4" in kbOverride) && kbOverride.key4);
    } else {
        altDown = isAltModifierDown();
        enterDown = isAnyKeyDown(["enter", "Enter", "return", "Return"]);
        f10Down = isAnyKeyDown(["F10", "f10"]);
        f11Down = isAnyKeyDown(["F11", "f11"]);
        scaleKeys[0] = isAnyKeyDown(["F6", "f6"]) || (altDown && isAnyKeyDown(["1"]));
        scaleKeys[1] = isAnyKeyDown(["F7", "f7"]) || (altDown && isAnyKeyDown(["2"]));
        scaleKeys[2] = isAnyKeyDown(["F8", "f8"]) || (altDown && isAnyKeyDown(["3"]));
        scaleKeys[3] = isAnyKeyDown(["F9", "f9"]) || (altDown && isAnyKeyDown(["4"]));
    }

    local changed = false;
    if (!("f10Down" in displayHotkeyState)) displayHotkeyState.f10Down <- false;
    if (f10Down && !displayHotkeyState.f10Down) {
        if ("toggleAudioBackend" in getroottable()) toggleAudioBackend();
        changed = true;
    }
    displayHotkeyState.f10Down = f10Down;

    if (f11Down && !displayHotkeyState.f11Down) {
        toggleDisplayFullscreen();
        changed = true;
    }
    displayHotkeyState.f11Down = f11Down;

    if (altDown && enterDown) {
        if (!displayHotkeyState.altEnterDown) {
            toggleDisplayFullscreen();
            changed = true;
        }
        displayHotkeyState.altEnterDown = true;
        displayHotkeyState.enterConsumed = true;
    } else {
        displayHotkeyState.altEnterDown = false;
        if (!enterDown) displayHotkeyState.enterConsumed = false;
    }

    for (local i = 0; i < 4; i += 1) {
        if (scaleKeys[i] && !displayHotkeyState.scaleKeysDown[i]) {
            setDisplayScale(i + 1);
            changed = true;
        }
        displayHotkeyState.scaleKeysDown[i] = scaleKeys[i];
    }
    return changed;
}

function axisToGamepadMask(lx, ly, deadzone = GAMEPAD_AXIS_DEADZONE) {
    local mask = 0;
    if (lx < -deadzone) mask = mask | PAD_LEFT;
    if (lx > deadzone) mask = mask | PAD_RIGHT;
    // SDL GameController Y axis is negative-up, positive-down.
    if (ly < -deadzone) mask = mask | PAD_UP;
    if (ly > deadzone) mask = mask | PAD_DOWN;
    return mask;
}

function hatToGamepadMask(hat) {
    if (hat == null || typeof hat != "string") return 0;
    local mask = 0;
    if (hat.find("u") != null) mask = mask | PAD_UP;
    if (hat.find("d") != null) mask = mask | PAD_DOWN;
    if (hat.find("l") != null) mask = mask | PAD_LEFT;
    if (hat.find("r") != null) mask = mask | PAD_RIGHT;
    return mask;
}

function readSdlPadMask(pad) {
    if (pad == null) return 0;
    try {
        if (!pad.isConnected()) return 0;
        local mask = 0;
        if (pad.isGamepad()) {
            if (pad.isGamepadDown("a")) mask = mask | PAD_A;
            if (pad.isGamepadDown("b") || pad.isGamepadDown("x")) mask = mask | PAD_B;
            if (pad.isGamepadDown("back")) mask = mask | PAD_SELECT;
            if (pad.isGamepadDown("start")) mask = mask | PAD_START;
            if (pad.isGamepadDown("dpup")) mask = mask | PAD_UP;
            if (pad.isGamepadDown("dpdown")) mask = mask | PAD_DOWN;
            if (pad.isGamepadDown("dpleft")) mask = mask | PAD_LEFT;
            if (pad.isGamepadDown("dpright")) mask = mask | PAD_RIGHT;
            local lx = pad.getGamepadAxis("leftx");
            local ly = pad.getGamepadAxis("lefty");
            mask = mask | axisToGamepadMask(lx, ly, GAMEPAD_AXIS_DEADZONE);
        } else {
            if (pad.getHatCount() > 0) mask = mask | hatToGamepadMask(pad.getHat(0));
            if (pad.getAxisCount() >= 2) {
                mask = mask | axisToGamepadMask(
                    pad.getAxis(0), pad.getAxis(1), GAMEPAD_AXIS_DEADZONE);
            }
            local bc = pad.getButtonCount();
            if (bc > 0 && pad.isDown(0)) mask = mask | PAD_A;
            if ((bc > 1 && pad.isDown(1)) || (bc > 2 && pad.isDown(2))) mask = mask | PAD_B;
            if (bc > 6 && pad.isDown(6)) mask = mask | PAD_SELECT;
            if (bc > 7 && pad.isDown(7)) mask = mask | PAD_START;
        }
        return mask;
    } catch (error) {
        return 0;
    }
}

function getSdlJoystick() {
    if ("parityIsEnabled" in getroottable() && parityIsEnabled()) return null;
    if (sdlJoystickProbed) return sdlJoystick;
    sdlJoystickProbed = true;
    try {
        if ("eve" in getroottable() && eve != null && "Joystick" in eve) {
            sdlJoystick = eve.Joystick();
        }
    } catch (error) {
        sdlJoystick = null;
    }
    return sdlJoystick;
}

function pollConnectedGamepadMasks() {
    if ("parityIsEnabled" in getroottable() && parityIsEnabled()) return [];

    if (virtualGamepads != null) {
        local masks = [];
        foreach (entry in virtualGamepads) {
            if (typeof entry == "integer") {
                masks.append(entry);
            } else if (typeof entry == "table") {
                if ("connected" in entry && !entry.connected) continue;
                if ("mask" in entry) masks.append(entry.mask.tointeger());
                else if ("isConnected" in entry) masks.append(readSdlPadMask(entry));
            } else if (entry != null) {
                masks.append(readSdlPadMask(entry));
            }
        }
        return masks;
    }

    local xinputMasks = [];
    if ("nativeAudio" in getroottable() && nativeAudio != null) {
        try {
            for (local i = 0; i < 4; i += 1) {
                if (nativeAudio.isXInputConnected(i)) {
                    xinputMasks.append(nativeAudio.pollXInput(i));
                }
            }
        } catch (error) {}
    }

    local sdlMasks = [];
    local js = getSdlJoystick();
    if (js != null) {
        try {
            local count = js.getJoystickCount();
            for (local i = 0; i < count; i += 1) {
                local pad = js.getJoystick(i);
                if (pad != null && pad.isConnected()) {
                    sdlMasks.append(readSdlPadMask(pad));
                }
            }
        } catch (error) {}
    }

    local total = xinputMasks.len() > sdlMasks.len() ? xinputMasks.len() : sdlMasks.len();
    local merged = [];
    for (local slot = 0; slot < total; slot += 1) {
        local m = 0;
        if (slot < xinputMasks.len()) m = m | xinputMasks[slot];
        if (slot < sdlMasks.len()) m = m | sdlMasks[slot];
        merged.append(m);
    }
    return merged;
}

function selectActiveGamepadMask(g, padMasks) {
    if (padMasks == null || padMasks.len() <= 0) return 0;
    local isPlayer2Turn = (g != null &&
                           ("playerCount" in g) && g.playerCount == 2 &&
                           ("currentPlayer" in g) && g.currentPlayer == 1);
    if (isPlayer2Turn && padMasks.len() >= 2) return padMasks[1];
    return padMasks[0];
}

function readKeyboardInputState(enterConsumed = false) {
    local altDown = isAltModifierDown();
    local enterRaw = isAnyKeyDown(["enter", "Enter", "return", "Return"]);
    return {
        left = isAnyKeyDown(["left", "a", "A"]),
        right = isAnyKeyDown(["right", "d", "D"]),
        up = isAnyKeyDown(["up", "w", "W"]),
        down = isAnyKeyDown(["down", "s", "S"]),
        run = isAnyKeyDown(["x", "X", "lshift", "LShift", "Left Shift"]),
        jump = isAnyKeyDown(["z", "Z", "space", "Space"]),
        reset = isAnyKeyDown(["r", "R"]),
        start = (!enterConsumed && !altDown) && enterRaw,
        select = isAnyKeyDown(["tab", "Tab", "rshift", "RShift", "Right Shift"])
    };
}

function applyCombinedInput(g, kb, padMask) {
    local left = (kb != null && ("left" in kb) && kb.left) || ((padMask & PAD_LEFT) != 0);
    local right = (kb != null && ("right" in kb) && kb.right) || ((padMask & PAD_RIGHT) != 0);
    local up = (kb != null && ("up" in kb) && kb.up) || ((padMask & PAD_UP) != 0);
    local down = (kb != null && ("down" in kb) && kb.down) || ((padMask & PAD_DOWN) != 0);
    local run = (kb != null && ("run" in kb) && kb.run) || ((padMask & PAD_B) != 0);
    local jump = (kb != null && ("jump" in kb) && kb.jump) || ((padMask & PAD_A) != 0);
    local reset = (kb != null && ("reset" in kb) && kb.reset);
    local start = (kb != null && ("start" in kb) && kb.start) || ((padMask & PAD_START) != 0);
    local selectBtn = (kb != null && ("select" in kb) && kb.select) || ((padMask & PAD_SELECT) != 0);

    g.input.left = left;
    g.input.right = right;
    g.input.up = up;
    g.input.down = down;

    if (run && !g.input.runDown) g.input.fireQueued = true;
    g.input.run = run;
    g.input.runDown = run;

    if (jump && !g.input.jumpDown) g.input.jumpQueued = true;
    g.input.jumpDown = jump;

    if (reset && !g.input.resetDown) g.input.resetQueued = true;
    g.input.resetDown = reset;

    if (start && !g.input.startDown) g.input.startQueued = true;
    g.input.startDown = start;

    if (!("selectDown" in g.input)) g.input.selectDown <- false;
    if (!("selectQueued" in g.input)) g.input.selectQueued <- false;
    if (selectBtn && !g.input.selectDown) g.input.selectQueued = true;
    g.input.selectDown = selectBtn;
}
