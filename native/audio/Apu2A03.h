#pragma once

#include "SmbSoundEngine.h"

#include <cstdint>
#include <span>
#include <string_view>

namespace mario::audio {

// Cycle-stepped Ricoh 2A03 NTSC APU hardware synthesizer.
// Zero allocations during synthesis; outputs 48 kHz 16-bit signed stereo PCM.
class Apu2A03 {
public:
    static constexpr double kCpuClockHz = 1789773.0;
    static constexpr double kNmiFrameHz = 60.0988;
    static constexpr double kCpuCyclesPerFrame = 29780.5;
    static constexpr unsigned kSampleRate = 48000;
    static constexpr double kCpuCyclesPerSample = kCpuClockHz / static_cast<double>(kSampleRate);

    Apu2A03();

    void reset();
    void writeRegister(std::uint16_t address, std::uint8_t value);

    // Step one CPU cycle and return the instantaneous nonlinear DAC level [0..1].
    float stepCpuCycle();

    // Render one 48 kHz sample by averaging the DAC over ~37-38 CPU cycles and
    // passing the result through the NES analogue RC filter chain.
    std::int16_t renderSample();

    // Static nonlinear DAC helper exposed for unit testing.
    static float mixNonlinear(std::uint8_t p1, std::uint8_t p2, float tri,
                              std::uint8_t noise, std::uint8_t dmc);

    std::uint64_t clippedSamples() const { return clipped_; }
    std::uint16_t pulse1TimerPeriod() const { return pulse1_.timerPeriod; }
    std::uint16_t pulse2TimerPeriod() const { return pulse2_.timerPeriod; }
    std::uint8_t dmcLevel() const { return dmcLevel_; }

private:
    struct Envelope {
        bool start = false;
        bool loop = false;
        bool constantVolume = false;
        std::uint8_t period = 0;
        std::uint8_t divider = 0;
        std::uint8_t decay = 0;

        void clock();
        std::uint8_t output() const { return constantVolume ? period : decay; }
    };

    struct PulseChannel {
        bool isChannel1 = false;
        bool enabled = false;
        std::uint8_t duty = 0;
        std::uint8_t dutyStep = 0;
        bool lengthHalt = false;
        std::uint8_t lengthCounter = 0;
        std::uint16_t timerPeriod = 0;
        std::uint16_t timerValue = 0;
        Envelope envelope{};

        bool sweepEnabled = false;
        bool sweepNegate = false;
        bool sweepReload = false;
        std::uint8_t sweepPeriod = 0;
        std::uint8_t sweepShift = 0;
        std::uint8_t sweepDivider = 0;

        std::int32_t sweepTargetPeriod() const;
        bool isMuted() const;
        void clockTimer();
        void clockLength();
        void clockSweep();
        std::uint8_t output() const;
    };

    struct TriangleChannel {
        bool enabled = false;
        bool controlFlag = false;
        bool linearReloadFlag = false;
        std::uint8_t linearReloadValue = 0;
        std::uint8_t linearCounter = 0;
        std::uint8_t lengthCounter = 0;
        std::uint16_t timerPeriod = 0;
        std::uint16_t timerValue = 0;
        std::uint8_t seqStep = 0;

        void clockTimer();
        void clockLinear();
        void clockLength();
        float output() const;
    };

    struct NoiseChannel {
        bool enabled = false;
        bool mode = false;
        bool lengthHalt = false;
        std::uint8_t lengthCounter = 0;
        std::uint16_t timerPeriod = 4;
        std::uint16_t timerValue = 0;
        std::uint16_t lfsr = 1;
        Envelope envelope{};

        void clockTimer();
        void clockLength();
        std::uint8_t output() const;
    };

    struct FilterState {
        float hp90PrevIn = 0.0f;
        float hp90PrevOut = 0.0f;
        float hp440PrevIn = 0.0f;
        float hp440PrevOut = 0.0f;
        float lp14k = 0.0f;

        void reset();
        float process(float sample);
    };

    void clockQuarterFrame();
    void clockHalfFrame();

    PulseChannel pulse1_{};
    PulseChannel pulse2_{};
    TriangleChannel triangle_{};
    NoiseChannel noise_{};
    std::uint8_t dmcLevel_ = 0;

    bool fiveStepMode_ = false;
    std::uint32_t frameCycle_ = 0;
    std::uint64_t cpuCycle_ = 0;
    double sampleCycleAccum_ = 0.0;

    FilterState filter_{};
    std::uint64_t clipped_ = 0;
};

// High-level real-time synthesizer facade owning SmbSoundEngine + Apu2A03.
// Steps SmbSoundEngine automatically once per NTSC frame (29780.5 CPU cycles).
class ApuSynthesizer {
public:
    ApuSynthesizer();

    void reset();
    void playMusic(std::string_view name);
    void playEffect(std::string_view name);
    void setMusicPaused(bool paused);
    bool isMusicPaused() const { return engine_.isPaused(); }
    void stopMusic();
    void stopAll();

    // Fill interleaved 48 kHz 16-bit signed stereo PCM buffer.
    void render(std::span<std::int16_t> output);

    std::uint64_t clippedSamples() const { return apu_.clippedSamples(); }
    SmbSoundEngine& engine() { return engine_; }
    const SmbSoundEngine& engine() const { return engine_; }
    Apu2A03& apu() { return apu_; }
    const Apu2A03& apu() const { return apu_; }

private:
    SmbSoundEngine engine_{};
    Apu2A03 apu_{};
    double frameCycleAccum_ = 0.0;
};

}  // namespace mario::audio
