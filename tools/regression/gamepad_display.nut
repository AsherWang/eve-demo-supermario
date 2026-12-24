// Headless regression for Roadmap Item 1 (gamepad-display):
// - Native mario_audio.dll XInput & integer viewport bindings under --no-window
// - Dual-backend gamepad mask merging (D-pad, analog deadzone, A/B/Start/Select, raw fallback)
// - 2-controller P1/P2 routing vs single-pad + keyboard fallback
// - Display hotkeys (F6..F9, Alt+1..4, F11, Alt+Enter consumption)
// - Integer scale / letterbox bar math across 1x..4x, 1080p, 1440p, 4K
// - Parity-mode lock (3x, offset 0,0; ignores hotkeys/gamepad/letterbox)

eve_init <- function() {};eve_update <- function(dt) {};eve_render <- function() {};eve_quit <- function() {};
dofile("main.nut");
loadTexture = function(path) { return path; };
PARITY_MOVIE_ENABLED = false;
PARITY_FRAME_MASKS = [];

function assertClose(actual, expected, msg) {
    local diff = actual - expected;
    if (diff < 0) diff = -diff;
    requireSelfTest(diff < 0.001, msg + " (got " + actual + ", expected " + expected + ")");
}

// 1. Native plugin bindings (mario_audio.dll) under --no-window
{
    local root = eve.Filesystem().getSource();
    local plugins = eve.Plugins();
    requireSelfTest(plugins.load(root + "/native/bin/mario_audio.dll"),
        "mario_audio.dll must load cleanly under --no-window");
    local plat = eve.NativeAudio();
    requireSelfTest(plat.pollXInput(-1) == 0 && plat.pollXInput(4) == 0,
        "out-of-range XInput slot must return 0");
    local xCount = plat.connectedXInputCount();
    requireSelfTest(xCount >= 0 && xCount <= 4,
        "connectedXInputCount must be in 0..4");
    for (local i = 0; i < 4; i += 1) {
        local m = plat.pollXInput(i);
        requireSelfTest(m >= 0 && m <= 255, "pollXInput mask must fit in 8 bits");
    }

    local cases = [
        [256, 240, 1, 0, 0],
        [512, 480, 2, 0, 0],
        [768, 720, 3, 0, 0],
        [1024, 960, 4, 0, 0],
        [1920, 1080, 4, 448, 60],
        [2560, 1440, 6, 512, 0],
        [3840, 2160, 9, 768, 0]
    ];
    foreach (c in cases) {
        local vp = plat.computeIntegerViewport(c[0], c[1]);
        requireSelfTest(vp.len() == 6 && vp[0] == c[0] && vp[1] == c[1] &&
            vp[2] == c[2] && vp[3] == c[3] && vp[4] == c[4] && !vp[5],
            "native computeIntegerViewport mismatch for " + c[0] + "x" + c[1]);
    }

    // Safe no-op window operations under --no-window.
    local q = plat.queryViewport();
    requireSelfTest(q.len() == 6 && q[2] == 3 && q[3] == 0 && q[4] == 0 && !q[5],
        "headless queryViewport must default to 3x windowed");
    local s2 = plat.setWindowedScale(2);
    requireSelfTest(s2[0] == 512 && s2[1] == 480 && s2[2] == 2 && !s2[5],
        "headless setWindowedScale(2) must return 512x480 2x");
    local fs = plat.setBorderlessFullscreen(true);
    requireSelfTest(fs.len() == 6 && !fs[5],
        "headless setBorderlessFullscreen(true) must be a safe no-op");
    plat.setWindowedScale(3);
    print("GAMEPAD_DISPLAY_PASS native-plugin-bindings\n");
}

// 2. SDL GameController + Raw Joystick Adapter & Deadzone Math
{
    // Analog deadzone 0.35: inclusive <= 0.35 neutral; > 0.35 triggers.
    // SDL Y axis: negative = Up, positive = Down.
    requireSelfTest(axisToGamepadMask(0.0, 0.0) == 0, "neutral stick must be 0");
    requireSelfTest(axisToGamepadMask(0.35, -0.35) == 0, "exact +0.35/-0.35 boundary must stay neutral");
    requireSelfTest(axisToGamepadMask(-0.35, 0.35) == 0, "exact -0.35/+0.35 boundary must stay neutral");
    requireSelfTest(axisToGamepadMask(0.36, 0.0) == PAD_RIGHT, "+X past deadzone -> Right");
    requireSelfTest(axisToGamepadMask(-0.36, 0.0) == PAD_LEFT, "-X past deadzone -> Left");
    requireSelfTest(axisToGamepadMask(0.0, -0.36) == PAD_UP, "-Y past deadzone -> Up");
    requireSelfTest(axisToGamepadMask(0.0, 0.36) == PAD_DOWN, "+Y past deadzone -> Down");
    requireSelfTest(axisToGamepadMask(-0.8, -0.9) == (PAD_LEFT | PAD_UP), "diagonal stick -> Left+Up");

    // Hat string mapping.
    requireSelfTest(hatToGamepadMask("c") == 0, "hat center -> 0");
    requireSelfTest(hatToGamepadMask("u") == PAD_UP, "hat u -> Up");
    requireSelfTest(hatToGamepadMask("d") == PAD_DOWN, "hat d -> Down");
    requireSelfTest(hatToGamepadMask("l") == PAD_LEFT, "hat l -> Left");
    requireSelfTest(hatToGamepadMask("r") == PAD_RIGHT, "hat r -> Right");
    requireSelfTest(hatToGamepadMask("lu") == (PAD_LEFT | PAD_UP), "hat lu -> Left+Up");
    requireSelfTest(hatToGamepadMask("rd") == (PAD_RIGHT | PAD_DOWN), "hat rd -> Right+Down");

    // Mock SDL GameController pad.
    local mockGamepad = {
        connected = true,
        buttons = { a = true, x = true, back = true, start = true, dpright = true },
        axes = { leftx = 0.0, lefty = -0.6 },
        isConnected = function() { return connected; },
        isGamepad = function() { return true; },
        isGamepadDown = function(name) { return (name in buttons) && buttons[name]; },
        getGamepadAxis = function(name) { return (name in axes) ? axes[name] : 0.0; }
    };
    local gpMask = readSdlPadMask(mockGamepad);
    requireSelfTest(gpMask == (PAD_A | PAD_B | PAD_SELECT | PAD_START | PAD_RIGHT | PAD_UP),
        "SDL GameController pad mapping mismatch: " + gpMask);

    // B button alias also maps to PAD_B.
    mockGamepad.buttons = { b = true };
    mockGamepad.axes = { leftx = 0.0, lefty = 0.0 };
    requireSelfTest(readSdlPadMask(mockGamepad) == PAD_B, "SDL B button must map to PAD_B");

    // Disconnected pad must return 0.
    mockGamepad.connected = false;
    requireSelfTest(readSdlPadMask(mockGamepad) == 0, "disconnected SDL pad must return 0");

    // Mock raw joystick fallback (non-GameController).
    local mockRaw = {
        isConnected = function() { return true; },
        isGamepad = function() { return false; },
        getHatCount = function() { return 1; },
        getHat = function(idx) { return "ld"; },
        getAxisCount = function() { return 2; },
        getAxis = function(idx) { return idx == 0 ? 0.5 : 0.0; },
        getButtonCount = function() { return 8; },
        isDown = function(btn) { return btn == 0 || btn == 2 || btn == 6 || btn == 7; }
    };
    local rawMask = readSdlPadMask(mockRaw);
    requireSelfTest(rawMask == (PAD_A | PAD_B | PAD_SELECT | PAD_START | PAD_LEFT | PAD_DOWN | PAD_RIGHT),
        "raw joystick fallback mapping mismatch: " + rawMask);

    print("GAMEPAD_DISPLAY_PASS sdl-pad-adapter\n");
}

// 3. Edge Triggers, Select Input, Keyboard+Gamepad Merging, and 2P Controller Routing
{
    local g = createGame();
    requireSelfTest("selectDown" in g.input && "selectQueued" in g.input &&
        !g.input.selectDown && !g.input.selectQueued,
        "createGame() must initialize selectDown and selectQueued to false");

    local emptyKb = {
        left = false, right = false, up = false, down = false,
        run = false, jump = false, reset = false, start = false, select = false
    };

    // Rising edge on A, B, Start, Select via gamepad.
    applyCombinedInput(g, emptyKb, PAD_A | PAD_B | PAD_START | PAD_SELECT | PAD_RIGHT);
    requireSelfTest(g.input.right && g.input.jumpDown && g.input.jumpQueued &&
        g.input.run && g.input.runDown && g.input.fireQueued &&
        g.input.startDown && g.input.startQueued &&
        g.input.selectDown && g.input.selectQueued,
        "rising edge on A/B/Start/Select must queue all edge triggers");

    // Clear queues as main loop does, hold buttons -> no re-trigger.
    g.input.jumpQueued = false;
    g.input.fireQueued = false;
    g.input.startQueued = false;
    g.input.selectQueued = false;
    applyCombinedInput(g, emptyKb, PAD_A | PAD_B | PAD_START | PAD_SELECT | PAD_RIGHT);
    requireSelfTest(!g.input.jumpQueued && !g.input.fireQueued &&
        !g.input.startQueued && !g.input.selectQueued &&
        g.input.jumpDown && g.input.runDown && g.input.startDown && g.input.selectDown,
        "held buttons must not re-fire edge triggers");

    // Release and press Select via keyboard (Tab / Right Shift).
    applyCombinedInput(g, emptyKb, 0);
    requireSelfTest(!g.input.selectDown && !g.input.jumpDown && !g.input.startDown,
        "releasing buttons must clear down flags");
    local kbSelect = clone emptyKb;
    kbSelect.select = true;
    kbSelect.left = true;
    applyCombinedInput(g, kbSelect, PAD_A);
    requireSelfTest(g.input.left && g.input.jumpDown && g.input.jumpQueued &&
        g.input.selectDown && g.input.selectQueued,
        "keyboard + gamepad inputs must merge cleanly");

    // 2-controller routing for 2P mode vs single-pad fallback.
    g.playerCount <- 2;
    g.currentPlayer <- 0;
    virtualGamepads = [PAD_RIGHT | PAD_A, PAD_LEFT | PAD_B];
    local masks2 = pollConnectedGamepadMasks();
    requireSelfTest(masks2.len() == 2, "2 virtual pads must report count 2");
    requireSelfTest(selectActiveGamepadMask(g, masks2) == (PAD_RIGHT | PAD_A),
        "2P P1 (currentPlayer==0) with 2 pads must read Pad 0");
    g.currentPlayer = 1;
    requireSelfTest(selectActiveGamepadMask(g, masks2) == (PAD_LEFT | PAD_B),
        "2P P2 (currentPlayer==1) with 2 pads must read Pad 1");

    // Single-pad fallback in 2P mode: P2 falls back to Pad 0.
    virtualGamepads = [PAD_UP | PAD_START];
    local masks1 = pollConnectedGamepadMasks();
    requireSelfTest(masks1.len() == 1, "1 virtual pad must report count 1");
    requireSelfTest(selectActiveGamepadMask(g, masks1) == (PAD_UP | PAD_START),
        "2P P2 with 1 pad must fall back to Pad 0");

    // 0-pad fallback: keyboard remains active.
    virtualGamepads = [];
    requireSelfTest(selectActiveGamepadMask(g, pollConnectedGamepadMasks()) == 0,
        "0 pads must return mask 0");
    virtualGamepads = null;

    print("GAMEPAD_DISPLAY_PASS routing-and-merging\n");
}

// 4. Display Hotkeys & Alt+Enter Consumption
{
    nativeAudio = null;
    lockParityDisplayViewport();
    displayHotkeyState.f11Down = false;
    displayHotkeyState.altEnterDown = false;
    displayHotkeyState.enterConsumed = false;
    displayHotkeyState.scaleKeysDown = [false, false, false, false];

    // F6..F9 scale switching.
    updateDisplayHotkeys({ f6 = true });
    requireSelfTest(renderScale == 1 && viewportClientW == 256 && viewportClientH == 240,
        "F6 must select 1x (256x240)");
    updateDisplayHotkeys({});
    updateDisplayHotkeys({ f7 = true });
    requireSelfTest(renderScale == 2 && viewportClientW == 512 && viewportClientH == 480,
        "F7 must select 2x (512x480)");
    updateDisplayHotkeys({});
    updateDisplayHotkeys({ f8 = true });
    requireSelfTest(renderScale == 3 && viewportClientW == 768 && viewportClientH == 720,
        "F8 must select 3x (768x720)");
    updateDisplayHotkeys({});
    updateDisplayHotkeys({ f9 = true });
    requireSelfTest(renderScale == 4 && viewportClientW == 1024 && viewportClientH == 960,
        "F9 must select 4x (1024x960)");
    updateDisplayHotkeys({});

    // Alt + 1..4 scale switching.
    updateDisplayHotkeys({ alt = true, key2 = true });
    requireSelfTest(renderScale == 2 && viewportClientW == 512 && viewportClientH == 480,
        "Alt+2 must select 2x");
    updateDisplayHotkeys({});
    updateDisplayHotkeys({ alt = true, key3 = true });
    requireSelfTest(renderScale == 3 && viewportClientW == 768 && viewportClientH == 720,
        "Alt+3 must select 3x");
    updateDisplayHotkeys({});

    // Alt+Enter must set enterConsumed so Enter does not also trigger Start/Pause.
    updateDisplayHotkeys({ alt = true, enter = true });
    requireSelfTest(displayHotkeyState.altEnterDown && displayHotkeyState.enterConsumed,
        "Alt+Enter must consume Enter");
    // Releasing Alt while Enter is still held keeps enterConsumed true.
    updateDisplayHotkeys({ alt = false, enter = true });
    requireSelfTest(!displayHotkeyState.altEnterDown && displayHotkeyState.enterConsumed,
        "releasing Alt before Enter must keep enterConsumed active until Enter releases");
    // Releasing Enter clears enterConsumed.
    updateDisplayHotkeys({ alt = false, enter = false });
    requireSelfTest(!displayHotkeyState.enterConsumed,
        "releasing Enter must clear enterConsumed");

    print("GAMEPAD_DISPLAY_PASS hotkeys-and-alt-enter\n");
}

// 5. Viewport Integer Scale, Letterbox Bars, Scaled Render Output & Parity-Mode Lock
{
    local vp1 = computeIntegerViewportSq(256, 240, false);
    requireSelfTest(vp1.scale == 1 && vp1.offsetX == 0 && vp1.offsetY == 0 &&
        computeLetterboxRects(vp1.clientW, vp1.clientH, vp1.scale, vp1.offsetX, vp1.offsetY).len() == 0,
        "1x viewport must have 0 letterbox bars");

    local vp4 = computeIntegerViewportSq(1024, 960, false);
    requireSelfTest(vp4.scale == 4 && vp4.offsetX == 0 && vp4.offsetY == 0 &&
        computeLetterboxRects(vp4.clientW, vp4.clientH, vp4.scale, vp4.offsetX, vp4.offsetY).len() == 0,
        "4x viewport must have 0 letterbox bars");

    local vp1080 = computeIntegerViewportSq(1920, 1080, true);
    requireSelfTest(vp1080.scale == 4 && vp1080.offsetX == 448 && vp1080.offsetY == 60,
        "1080p must compute scale=4, offset=(448,60)");
    local bars1080 = computeLetterboxRects(1920, 1080, 4, 448, 60);
    requireSelfTest(bars1080.len() == 4, "1080p must emit 4 letterbox/pillarbox bars");
    assertClose(bars1080[0].w, 448.0, "1080p left bar width");
    assertClose(bars1080[1].x, 1472.0, "1080p right bar x");
    assertClose(bars1080[1].w, 448.0, "1080p right bar width");
    assertClose(bars1080[2].h, 60.0, "1080p top bar height");
    assertClose(bars1080[3].y, 1020.0, "1080p bottom bar y");
    assertClose(bars1080[3].h, 60.0, "1080p bottom bar height");

    local vp1440 = computeIntegerViewportSq(2560, 1440, true);
    requireSelfTest(vp1440.scale == 6 && vp1440.offsetX == 512 && vp1440.offsetY == 0,
        "1440p must compute scale=6, offset=(512,0)");
    local bars1440 = computeLetterboxRects(2560, 1440, 6, 512, 0);
    requireSelfTest(bars1440.len() == 2 && bars1440[0].w == 512.0 && bars1440[1].x == 2048.0 && bars1440[1].w == 512.0,
        "1440p must emit 2 pillarbox bars of width 512");

    local vp4k = computeIntegerViewportSq(3840, 2160, true);
    requireSelfTest(vp4k.scale == 9 && vp4k.offsetX == 768 && vp4k.offsetY == 0,
        "4K must compute scale=9, offset=(768,0)");
    local bars4k = computeLetterboxRects(3840, 2160, 9, 768, 0);
    requireSelfTest(bars4k.len() == 2 && bars4k[0].w == 768.0 && bars4k[1].x == 3072.0 && bars4k[1].w == 768.0,
        "4K must emit 2 pillarbox bars of width 768");

    // Verify screenRect / screenTexture / drawViewportLetterbox use renderScale & viewportOffset.
    local calls = [];
    local prevGfx = ("gfx" in getroottable()) ? gfx : null;
    gfx <- {
        drawSolidRect = function(x, y, w, h, r, g, b, a) {
            calls.append({ kind = "solid", x = x, y = y, w = w, h = h, r = r, g = g, b = b, a = a });
        },
        drawTexturedRect = function(tex, x, y, w, h, r, g, b, a) {
            calls.append({ kind = "tex", x = x, y = y, w = w, h = h });
        },
        drawTexturedRectRotated = function(tex, cx, cy, w, h, deg, r, g, b, a) {
            calls.append({ kind = "rot", cx = cx, cy = cy, w = w, h = h });
        }
    };
    applyViewportInfo(vp1080);
    screenRect(10.0, 20.0, 16.0, 8.0, 1.0, 0.0, 0.0);
    screenTexture("tex", 2.0, 3.0, 8.0, 8.0);
    drawViewportLetterbox();
    requireSelfTest(calls.len() == 6, "expected 1 solid + 1 tex + 4 letterbox calls (got " + calls.len() + ")");
    assertClose(calls[0].x, 448.0 + 40.0, "screenRect x at 1080p");
    assertClose(calls[0].y, 60.0 + 80.0, "screenRect y at 1080p");
    assertClose(calls[0].w, 64.0, "screenRect w at 1080p");
    assertClose(calls[0].h, 32.0, "screenRect h at 1080p");
    assertClose(calls[1].x, 448.0 + 8.0, "screenTexture x at 1080p");
    assertClose(calls[1].y, 60.0 + 12.0, "screenTexture y at 1080p");
    for (local bi = 2; bi < 6; bi += 1) {
        requireSelfTest(calls[bi].kind == "solid" && calls[bi].r == 0.0 &&
            calls[bi].g == 0.0 && calls[bi].b == 0.0 && calls[bi].a == 1.0,
            "letterbox bars must be pure opaque black");
    }

    // Parity-mode lock: locks 3x (0,0), ignores display hotkeys, ignores gamepad, draws 0 letterbox bars.
    PARITY_MOVIE_ENABLED = true;
    PARITY_FRAME_MASKS = [0];
    virtualGamepads = [PAD_A | PAD_RIGHT];
    applyViewportInfo(vp1080);
    setDisplayScale(1);
    updateDisplayHotkeys({ f6 = true, f11 = true, alt = true, enter = true });
    requireSelfTest(renderScale == PIXEL_SCALE && viewportOffsetX == 0.0 && viewportOffsetY == 0.0 &&
        viewportClientW == 768 && viewportClientH == 720 && !viewportFullscreen,
        "parity mode must lock renderScale=3 and viewportOffset=(0,0)");
    requireSelfTest(pollConnectedGamepadMasks().len() == 0,
        "parity mode must ignore gamepad polling");
    calls.clear();
    drawViewportLetterbox();
    requireSelfTest(calls.len() == 0, "parity mode must not draw letterbox bars");

    PARITY_MOVIE_ENABLED = false;
    PARITY_FRAME_MASKS = [];
    virtualGamepads = null;
    if (prevGfx != null) gfx = prevGfx;

    print("GAMEPAD_DISPLAY_PASS viewport-letterbox-and-parity-lock\n");
}

print("GAMEPAD_DISPLAY_REGRESSION_OK\n");
eve_init = function() {};eve_update = function(dt) {};eve_render = function() {};eve_quit = function() {};
