// Headless regression for real-time C++ 2A03 APU synthesizer plugin bindings
// and F10 backend switching under --no-window (CI-safe, no audio device opened).

eve_init <- function() {};eve_update <- function(dt) {};eve_render <- function() {};eve_quit <- function() {};
dofile("config.nut");
dofile("main.nut");
loadTexture = function(path) { return path; };
PARITY_MOVIE_ENABLED = false;
PARITY_FRAME_MASKS = [];

function assertContains(haystack, needle, msg) {
    requireSelfTest(haystack.find(needle) != null,
        msg + " (expected '" + needle + "' in '" + haystack + "')");
}

// 1. Default config and native plugin load under --no-window
{
    requireSelfTest(("audioBackend" in config) && config.audioBackend == "apu",
        "config.audioBackend must default to 'apu'");

    local root = eve.Filesystem().getSource();
    local plugins = eve.Plugins();
    requireSelfTest(plugins.load(root + "/native/bin/mario_audio.dll"),
        "mario_audio.dll must load cleanly under --no-window");

    nativeAudio = eve.NativeAudio();
    nativeAudio.setBackend(config.audioBackend);

    requireSelfTest(nativeAudio.backend() == "apu",
        "default configured backend must be 'apu'");
    local sApu = nativeAudio.status();
    assertContains(sApu, "synth=apu-2a03", "APU status must report synth=apu-2a03");
    assertContains(sApu, "clipped_samples=0", "APU status must report clipped_samples=0");
    assertContains(sApu, "error=0", "APU status must report error=0");
    print("REALTIME_APU_PASS default-apu-status\n");
}

// 2. Backend switching (apu -> wav -> apu) and invalid backend error handling
{
    nativeAudio.setBackend("wav");
    requireSelfTest(nativeAudio.backend() == "wav", "setBackend('wav') must switch to wav");
    local sWav = nativeAudio.status();
    assertContains(sWav, "synth=wav-mixer", "WAV status must report synth=wav-mixer");
    assertContains(sWav, "clipped_samples=0", "WAV status must report clipped_samples=0");
    assertContains(sWav, "error=0", "WAV status must report error=0");

    nativeAudio.setBackend("apu");
    requireSelfTest(nativeAudio.backend() == "apu", "setBackend('apu') must switch back to apu");
    assertContains(nativeAudio.status(), "synth=apu-2a03", "status must return to synth=apu-2a03");

    local threw = false;
    try {
        nativeAudio.setBackend("invalid-backend");
    } catch (error) {
        threw = true;
    }
    requireSelfTest(threw, "invalid audio backend name must throw cleanly");
    requireSelfTest(nativeAudio.backend() == "apu",
        "invalid backend attempt must leave active backend unchanged");
    print("REALTIME_APU_PASS backend-switch-and-validation\n");
}

// 3. Headless pause/resume/stop controls in both apu and wav backends
{
    foreach (mode in ["apu", "wav"]) {
        nativeAudio.setBackend(mode);
        requireSelfTest(!nativeAudio.isMusicPaused(), mode + ": music must start unpaused");
        nativeAudio.setMusicPaused(true);
        requireSelfTest(nativeAudio.isMusicPaused(), mode + ": setMusicPaused(true) must set paused");
        nativeAudio.setMusicPaused(false);
        requireSelfTest(!nativeAudio.isMusicPaused(), mode + ": setMusicPaused(false) must clear paused");
        nativeAudio.stopMusic();
        nativeAudio.stopAll();
    }
    nativeAudio.setBackend("apu");
    print("REALTIME_APU_PASS headless-transport-controls\n");
}

// 4. F10 edge-triggered toggle and parityIsEnabled() lock without open()
{
    game = createGame();
    musicState = "ground";
    displayHotkeyState.f10Down = false;

    requireSelfTest(nativeAudio.backend() == "apu", "F10 test must start in apu");

    // Press F10 -> apu -> wav (must not throw even though nativeAudio.open() was not called)
    local changed1 = updateDisplayHotkeys({ f10 = true });
    requireSelfTest(changed1, "F10 press must report changed=true");
    requireSelfTest(nativeAudio.backend() == "wav", "first F10 press must switch apu -> wav");
    assertContains(nativeAudio.status(), "synth=wav-mixer", "status after first F10 must be wav-mixer");

    // Hold F10 -> edge-triggered, must stay wav
    local changed2 = updateDisplayHotkeys({ f10 = true });
    requireSelfTest(!changed2, "held F10 must not retrigger");
    requireSelfTest(nativeAudio.backend() == "wav", "held F10 must stay wav");

    // Release and press F10 again -> wav -> apu
    updateDisplayHotkeys({ f10 = false });
    local changed3 = updateDisplayHotkeys({ f10 = true });
    requireSelfTest(changed3, "second F10 press must report changed=true");
    requireSelfTest(nativeAudio.backend() == "apu", "second F10 press must switch wav -> apu");
    assertContains(nativeAudio.status(), "synth=apu-2a03", "status after second F10 must be apu-2a03");
    updateDisplayHotkeys({ f10 = false });

    // parityIsEnabled() lock must block F10 toggle
    local origParity = parityIsEnabled;
    parityIsEnabled = function() { return true; };
    local blocked = updateDisplayHotkeys({ f10 = true });
    requireSelfTest(!blocked, "parityIsEnabled() must block F10 hotkey");
    requireSelfTest(nativeAudio.backend() == "apu", "parityIsEnabled() must keep backend unchanged");
    parityIsEnabled = origParity;
    updateDisplayHotkeys({ f10 = false });

    print("REALTIME_APU_PASS f10-edge-toggle-and-parity-lock\n");
}

print("REALTIME_APU_REGRESSION_OK\n");
