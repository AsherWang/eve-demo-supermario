#include "Apu2A03.h"
#include "Mixer.h"
#include "Platform.h"
#include "SmbAudioTables.h"
#include "SmbSoundEngine.h"
#include <array>
#include <cmath>
#include <filesystem>
#include <fstream>
#include <iostream>
#include <stdexcept>
#include <string_view>
#include <vector>

using namespace mario::audio;
void require(bool condition) { if (!condition) throw std::runtime_error("Mixer assertion failed"); }

namespace {

int dumpApuWrites(std::string_view scenario) {
    SmbSoundEngine engine;
    auto runFrames = [&](int startFrame, int count, auto&& perFrame) {
        for (int f = startFrame; f < startFrame + count; ++f) {
            perFrame(f);
            engine.stepFrame([f](std::uint16_t addr, std::uint8_t val) {
                std::cout << f << ',' << addr << ',' << static_cast<int>(val) << '\n';
            });
        }
    };

    if (scenario == "overworld") {
        engine.queueMusic("overworld");
        runFrames(0, 300, [](int) {});
        return 0;
    }
    if (scenario == "channel_stealing") {
        engine.queueMusic("overworld");
        runFrames(0, 140, [&](int f) {
            if (f == 20) engine.queueEffect("jump");
            if (f == 50) engine.queueEffect("coin");
            if (f == 80) engine.queueEffect("break");
            if (f == 105) engine.queueEffect("powerup");
        });
        return 0;
    }
    if (scenario == "all_tracks") {
        runFrames(0, 400, [&](int f) {
            if (f == 0) engine.queueMusic("underground");
            if (f == 40) engine.queueMusic("water");
            if (f == 80) engine.queueMusic("castle_theme");
            if (f == 120) engine.queueMusic("star");
            if (f == 160) engine.queueMusic("hurry");
            if (f == 280) engine.queueMusic("death");
            if (f == 320) engine.queueMusic("course_clear");
            if (f == 360) engine.queueMusic("castle_clear");
        });
        return 0;
    }
    std::cerr << "Unknown dump scenario: " << scenario << '\n';
    return 2;
}

void runApuAndSoundEngineTests() {
    // 1. Nonlinear DAC compression (subadditivity) & zero silence.
    require(Apu2A03::mixNonlinear(0, 0, 0.0f, 0, 0) == 0.0f);
    const float singlePulse = Apu2A03::mixNonlinear(15, 0, 0.0f, 0, 0);
    const float dualPulse = Apu2A03::mixNonlinear(15, 15, 0.0f, 0, 0);
    require(singlePulse > 0.1f && dualPulse > singlePulse && dualPulse < 2.0f * singlePulse);
    const float triOnly = Apu2A03::mixNonlinear(0, 0, 15.0f, 0, 0);
    const float triAndDmc = Apu2A03::mixNonlinear(0, 0, 15.0f, 0, 48);
    require(triOnly > 0.1f && triAndDmc > triOnly);

    // 2. Pulse 1 (one's-complement) vs Pulse 2 (two's-complement) negate sweep difference.
    {
        Apu2A03 apu;
        apu.writeRegister(0x4015, 0x03);
        apu.writeRegister(0x4002, 0x00);
        apu.writeRegister(0x4003, 0x0A);  // period = 0x0200
        apu.writeRegister(0x4001, 0x89);  // sweep enabled, period=0, negate=1, shift=1
        apu.writeRegister(0x4006, 0x00);
        apu.writeRegister(0x4007, 0x0A);  // period = 0x0200
        apu.writeRegister(0x4005, 0x89);  // identical sweep
        apu.writeRegister(0x4017, 0x80);  // 5-step immediate quarter+half clock
        require(apu.pulse1TimerPeriod() == 0x00FF);  // 0x200 - 0x100 - 1
        require(apu.pulse2TimerPeriod() == 0x0100);  // 0x200 - 0x100
    }

    // 3. SmbSoundEngine Overworld startup, DMC ramp, Square 1/2 & Noise channel stealing.
    {
        SmbSoundEngine engine;
        Apu2A03 apu;
        std::vector<ApuRegWrite> trace;
        engine.queueMusic("overworld");
        engine.stepFrame(apu, 1, &trace);
        require(trace.size() >= 6);
        require(trace[0] == (ApuRegWrite{0x4017, 0xFF}));
        require(trace[1] == (ApuRegWrite{0x4015, 0x0F}));
        require(engine.readRam(0x00F4) == 0x01);

        // Ramp DMC to 0x30 over 50 frames of Overworld.
        for (int f = 0; f < 50; ++f) engine.stepFrame(apu, 1);
        require(apu.dmcLevel() == 0x30);

        // Square 1 "jump" channel stealing + recovery.
        engine.queueEffect("jump");
        trace.clear();
        engine.stepFrame(apu, 1, &trace);
        require(engine.readRam(0x00F1) == 0x80);
        bool sawJumpSweep = false;
        for (const auto& w : trace) {
            if (w.address == 0x4001 && w.value == 0xA7) sawJumpSweep = true;
        }
        require(sawJumpSweep);
        for (int f = 0; f < 40; ++f) engine.stepFrame(apu, 1);
        require(engine.readRam(0x00F1) == 0);
        // Next frame should resume Square 1 music writes.
        trace.clear();
        engine.stepFrame(apu, 1, &trace);
        bool sawSq1MusicResume = false;
        for (const auto& w : trace) {
            if (w.address == 0x4000) sawSq1MusicResume = true;
        }
        require(sawSq1MusicResume);

        // Square 2 "coin" channel stealing + recovery.
        engine.queueEffect("coin");
        trace.clear();
        engine.stepFrame(apu, 1, &trace);
        require(engine.readRam(0x00F2) == 0x01);
        bool sawCoinCtrl = false;
        for (const auto& w : trace) {
            if (w.address == 0x4004 && w.value == 0x8D) sawCoinCtrl = true;
        }
        require(sawCoinCtrl);
        for (int f = 0; f < 53; ++f) engine.stepFrame(apu, 1);
        require(engine.readRam(0x00F2) == 0);
        trace.clear();
        engine.stepFrame(apu, 1, &trace);
        bool sawSq2MusicResume = false;
        for (const auto& w : trace) {
            if (w.address == 0x4004) sawSq2MusicResume = true;
        }
        require(sawSq2MusicResume);

        // Noise "break" channel stealing.
        engine.queueEffect("break");
        engine.stepFrame(apu, 1);
        require(engine.readRam(0x00F3) == 0x01);
        for (int f = 0; f < 32; ++f) engine.stepFrame(apu, 1);
        require(engine.readRam(0x00F3) == 0);
    }

    // 4. Authentic NES $00FA Pause/Unpause chime + music freeze/resume.
    {
        SmbSoundEngine engine;
        Apu2A03 apu;
        engine.queueMusic("overworld");
        for (int f = 0; f < 25; ++f) engine.stepFrame(apu, 1);
        const std::uint8_t savedF7 = engine.readRam(0x00F7);
        const std::uint8_t savedF8 = engine.readRam(0x00F8);
        const std::uint8_t savedF9 = engine.readRam(0x00F9);
        const std::uint8_t savedB4 = engine.readRam(0x07B4);

        engine.setPaused(true);
        require(engine.isPaused());
        int chimeNotes = 0;
        bool sawEndSilence = false;
        for (int f = 0; f < 42; ++f) {
            std::vector<ApuRegWrite> trace;
            engine.stepFrame(apu, 1, &trace);
            for (const auto& w : trace) {
                if (w.address == 0x4000 && w.value == tables::kPauseControl) ++chimeNotes;
                if (f == 41 && w.address == 0x4015 && w.value == 0x00) sawEndSilence = true;
            }
        }
        require(chimeNotes == 4);
        require(sawEndSilence);
        // Music pointers must be completely frozen during pause chime and idle pause.
        for (int f = 0; f < 10; ++f) engine.stepFrame(apu, 1);
        require(engine.readRam(0x00F7) == savedF7);
        require(engine.readRam(0x00F8) == savedF8);
        require(engine.readRam(0x00F9) == savedF9);
        require(engine.readRam(0x07B4) == savedB4);

        // Unpause plays 4-step chime, then resumes music from frozen state.
        engine.setPaused(false);
        require(!engine.isPaused());
        int unpauseNotes = 0;
        for (int f = 0; f < 42; ++f) {
            std::vector<ApuRegWrite> trace;
            engine.stepFrame(apu, 1, &trace);
            for (const auto& w : trace) {
                if (w.address == 0x4000 && w.value == tables::kPauseControl) ++unpauseNotes;
            }
        }
        require(unpauseNotes == 4);
        require(engine.readRam(0x07C6) == 0);
        // Advance 20 frames; music pointers must now advance!
        for (int f = 0; f < 20; ++f) engine.stepFrame(apu, 1);
        require(engine.readRam(0x00F7) != savedF7 || engine.readRam(0x07B4) != savedB4);
    }

    // 5. Hurry transition into fast area track must not double-restart on playMusic("overworld_fast").
    {
        SmbSoundEngine engine;
        Apu2A03 apu;
        engine.queueMusic("overworld");
        for (int f = 0; f < 10; ++f) engine.stepFrame(apu, 1);
        engine.queueMusic("hurry");
        for (int f = 0; f < 200; ++f) {
            engine.stepFrame(apu, 1);
            if (engine.readRam(0x07B1) == 0 && engine.readRam(0x00F4) == 0x01) break;
        }
        require(engine.readRam(0x07C4) == 8);
        require(engine.readRam(0x00F4) == 0x01);
        engine.queueMusic("overworld_fast");
        require(engine.readRam(0x00FB) == 0);
    }

    // 6. Full-track ApuSynthesizer PCM check: zero clipping, non-silent RMS, low DC offset.
    const std::array<const char*, 11> tracks = {
        "overworld", "underground", "water", "castle_theme", "star",
        "overworld_fast", "death", "course_clear", "castle_clear", "victory", "game_over"
    };
    std::vector<std::int16_t> pcm(48000 * 2);  // 1 second stereo
    for (const char* track : tracks) {
        ApuSynthesizer synth;
        synth.playMusic(track);
        // Trigger simultaneous 4-channel SFX stress midway through each track.
        const std::size_t half = pcm.size() / 2;
        synth.render(std::span(pcm).subspan(0, half));
        synth.playEffect("jump");
        synth.playEffect("coin");
        synth.playEffect("break");
        synth.render(std::span(pcm).subspan(half));

        require(synth.clippedSamples() == 0);
        double sum = 0.0;
        double sumSq = 0.0;
        const std::size_t monoFrames = pcm.size() / 2;
        for (std::size_t i = 0; i < monoFrames; ++i) {
            require(pcm[i * 2] == pcm[i * 2 + 1]);
            const double s = static_cast<double>(pcm[i * 2]);
            sum += s;
            sumSq += s * s;
        }
        const double mean = sum / static_cast<double>(monoFrames);
        const double rms = std::sqrt(sumSq / static_cast<double>(monoFrames));
        require(rms > 500.0);
        require(std::abs(mean) < 250.0);
    }
}

}  // namespace

int main(int argc, char** argv) {
    try {
        if (argc == 3 && std::string_view(argv[1]) == "--dump-apu-writes") {
            return dumpApuWrites(argv[2]);
        }
        // Optional real-asset identity test: a single voice must preserve every sample.
        if (argc == 3) {
            auto clip = readWave(argv[1]);
            auto expected = clip.samples;
            Mixer mixer;
            mixer.load("reference", std::move(clip));
            mixer.play("reference", true);
            std::vector<std::int16_t> actual(expected.size());
            for (std::size_t i = 0; i < actual.size(); i += 960)
                mixer.render(std::span(actual).subspan(i, (std::min)(std::size_t(960), actual.size() - i)));
            require(actual == expected);
            require(mixer.clippedSamples() == 0);
            writeWave(argv[2], actual);
            require(readWave(argv[2]).samples == expected);
        }
        Mixer mixer;
        mixer.load("music", {{1, -1, 2, -2, 3, -3, 4, -4}});
        mixer.play("music", true);
        std::array<std::int16_t, 4> out{};
        mixer.render(out);
        require(out == std::array<std::int16_t, 4>{1, -1, 2, -2});
        mixer.load("effect", {{100, -100}});
        mixer.play("effect", false);
        mixer.render(out);
        require(out == std::array<std::int16_t, 4>{103, -103, 4, -4});
        mixer.render(out);
        require(out == std::array<std::int16_t, 4>{0, 0, 0, 0});
        mixer.play("music", true);
        mixer.play("effect", false);
        mixer.stopMusic();
        mixer.render(out);
        require(out == std::array<std::int16_t, 4>{100, -100, 0, 0});
        mixer.load("loud", {{32767, -32768}});
        mixer.play("loud", true);
        mixer.play("loud", false);
        mixer.render(out);
        require(out == std::array<std::int16_t, 4>{32767, -32768, 0, 0});
        require(mixer.clippedSamples() == 2);
        mixer.play("music", true);
        mixer.stopAll();
        mixer.render(out);
        require(out[0] == 0);
        // Music pause freezes cursor at exact sample while SFX still mix, then resumes cleanly.
        mixer.play("music", true);
        require(!mixer.isMusicPaused());
        mixer.render(out);
        require(out == std::array<std::int16_t, 4>{1, -1, 2, -2});
        mixer.setMusicPaused(true);
        require(mixer.isMusicPaused());
        mixer.play("effect", false);
        mixer.render(out);
        require(out == std::array<std::int16_t, 4>{100, -100, 0, 0});
        mixer.render(out);
        require(out == std::array<std::int16_t, 4>{0, 0, 0, 0});
        mixer.setMusicPaused(false);
        require(!mixer.isMusicPaused());
        mixer.render(out);
        require(out == std::array<std::int16_t, 4>{3, -3, 4, -4});
        mixer.setMusicPaused(true);
        mixer.stopMusic();
        require(!mixer.isMusicPaused());
        mixer.setMusicPaused(true);
        mixer.play("music", true);
        require(!mixer.isMusicPaused());
        mixer.stopAll();
        bool rejected = false;
        try { mixer.play("missing", false); } catch (const std::runtime_error&) { rejected = true; }
        require(rejected);
        const auto fixture = std::filesystem::current_path() / "audio-mixer-fixture.wav";
        const std::array<std::int16_t, 4> extrema{32767, -32768, 0, -1};
        writeWave(fixture.string(), extrema);
        require(readWave(fixture.string()).samples == std::vector<std::int16_t>(extrema.begin(), extrema.end()));
        // Truncation must fail before a declared data chunk can be consumed.
        std::filesystem::resize_file(fixture, 46);
        rejected = false;
        try { (void)readWave(fixture.string()); } catch (const std::runtime_error&) { rejected = true; }
        require(rejected);
        writeWave(fixture.string(), extrema);
        {
            std::fstream file(fixture, std::ios::in | std::ios::out | std::ios::binary);
            file.seekp(20);
            file.put(3);  // IEEE float is not PCM16.
        }
        rejected = false;
        try { (void)readWave(fixture.string()); } catch (const std::runtime_error&) { rejected = true; }
        require(rejected);
        std::filesystem::remove(fixture);

        // XInput deadzone + button-to-NES-mask mapping tests.
        using namespace mario::platform;
        require(mapXInputToNesMask({}) == 0);
        require(mapXInputToNesMask({kXInputA, 0, 0}) == kNesButtonA);
        require(mapXInputToNesMask({kXInputB, 0, 0}) == kNesButtonB);
        require(mapXInputToNesMask({kXInputX, 0, 0}) == kNesButtonB);
        require(mapXInputToNesMask({kXInputBack, 0, 0}) == kNesButtonSelect);
        require(mapXInputToNesMask({kXInputStart, 0, 0}) == kNesButtonStart);
        require(mapXInputToNesMask({kXInputDpadUp | kXInputDpadRight, 0, 0}) ==
                (kNesButtonUp | kNesButtonRight));
        require(mapXInputToNesMask({kXInputDpadDown | kXInputDpadLeft, 0, 0}) ==
                (kNesButtonDown | kNesButtonLeft));
        // Deadzone boundaries (7849 inclusive stays neutral, 7850 triggers).
        require(mapXInputToNesMask({0, 7849, 7849}) == 0);
        require(mapXInputToNesMask({0, -7849, -7849}) == 0);
        require(mapXInputToNesMask({0, 7850, 0}) == kNesButtonRight);
        require(mapXInputToNesMask({0, -7850, 0}) == kNesButtonLeft);
        require(mapXInputToNesMask({0, 0, 7850}) == kNesButtonUp);
        require(mapXInputToNesMask({0, 0, -7850}) == kNesButtonDown);
        // Int16 extrema must not overflow negation.
        require(mapXInputToNesMask({0, -32768, -32768}) == (kNesButtonLeft | kNesButtonDown));
        require(mapXInputToNesMask({0, 32767, 32767}) == (kNesButtonRight | kNesButtonUp));
        // Combined buttons + thumbstick.
        require(mapXInputToNesMask({kXInputA | kXInputX | kXInputStart | kXInputBack, 20000, -20000}) ==
                (kNesButtonA | kNesButtonB | kNesButtonStart | kNesButtonSelect |
                 kNesButtonRight | kNesButtonDown));

        // Pure integer viewport scaling tests across windowed & widescreen/UHD displays.
        require(computeIntegerViewport(256, 240, false) == ViewportInfo{256, 240, 1, 0, 0, false});
        require(computeIntegerViewport(512, 480, false) == ViewportInfo{512, 480, 2, 0, 0, false});
        require(computeIntegerViewport(768, 720, false) == ViewportInfo{768, 720, 3, 0, 0, false});
        require(computeIntegerViewport(1024, 960, false) == ViewportInfo{1024, 960, 4, 0, 0, false});
        require(computeIntegerViewport(1920, 1080, true) == ViewportInfo{1920, 1080, 4, 448, 60, true});
        require(computeIntegerViewport(2560, 1440, true) == ViewportInfo{2560, 1440, 6, 512, 0, true});
        require(computeIntegerViewport(3840, 2160, true) == ViewportInfo{3840, 2160, 9, 768, 0, true});
        require(computeIntegerViewport(1366, 768, true) == ViewportInfo{1366, 768, 3, 299, 24, true});
        require(computeIntegerViewport(100, 100, false) == ViewportInfo{100, 100, 1, 0, 0, false});
        require(computeIntegerViewport(0, 0, false) == ViewportInfo{0, 0, 1, 0, 0, false});

        // Headless PlatformController smoke (no SDL_app window in test process).
        PlatformController platform;
        require(platform.pollXInput(-1) == 0);
        require(platform.pollXInput(4) == 0);
        require(platform.connectedXInputCount() >= 0 && platform.connectedXInputCount() <= 4);
        require(platform.queryViewport() == ViewportInfo{768, 720, 3, 0, 0, false});
        require(platform.setWindowedScale(2) == ViewportInfo{512, 480, 2, 0, 0, false});
        require(platform.setWindowedScale(99) == ViewportInfo{1024, 960, 4, 0, 0, false});
        require(platform.setWindowedScale(0) == ViewportInfo{256, 240, 1, 0, 0, false});
        require(platform.setBorderlessFullscreen(true) == ViewportInfo{256, 240, 1, 0, 0, false});

        runApuAndSoundEngineTests();

        std::cout << "PASS: sample identity, continuity, stereo, mix, stop, EOF, clipping, invalid clip, xinput, viewport, apu-2a03\n";
    } catch (const std::exception& error) {
        std::cerr << error.what() << '\n';
        return 1;
    }
}
