#include "Mixer.h"
#include "Platform.h"
#include <array>
#include <filesystem>
#include <fstream>
#include <iostream>
#include <stdexcept>

using namespace mario::audio;
void require(bool condition) { if (!condition) throw std::runtime_error("Mixer assertion failed"); }
int main(int argc, char** argv) {
    try {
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

        std::cout << "PASS: sample identity, continuity, stereo, mix, stop, EOF, clipping, invalid clip, xinput, viewport\n";
    } catch (const std::exception& error) {
        std::cerr << error.what() << '\n';
        return 1;
    }
}
