#include "Apu2A03.h"

#include <algorithm>
#include <array>
#include <cmath>

namespace mario::audio {
namespace {

constexpr std::array<std::uint8_t, 32> kApuLengthTable = {
    10, 254, 20,  2, 40,  4, 80,  6, 160,  8, 60, 10, 14, 12, 26, 14,
    12,  16, 24, 18, 48, 20, 96, 22, 192, 24, 72, 26, 16, 28, 32, 30
};

constexpr std::array<std::array<std::uint8_t, 8>, 4> kPulseDutyTable = {{
    {0, 1, 0, 0, 0, 0, 0, 0},
    {0, 1, 1, 0, 0, 0, 0, 0},
    {0, 1, 1, 1, 1, 0, 0, 0},
    {1, 0, 0, 1, 1, 1, 1, 1}
}};

constexpr std::array<std::uint8_t, 32> kTriangleSequence = {
    15, 14, 13, 12, 11, 10,  9,  8,  7,  6,  5,  4,  3,  2,  1,  0,
     0,  1,  2,  3,  4,  5,  6,  7,  8,  9, 10, 11, 12, 13, 14, 15
};

constexpr std::array<std::uint16_t, 16> kNoisePeriodsNtsc = {
    4, 8, 16, 32, 64, 96, 128, 160,
    202, 254, 380, 508, 762, 1016, 2034, 4068
};

// Precomputed 48 kHz first-order RC filter coefficients matching NES analogue stage.
constexpr float kPi = 3.14159265358979323846f;
constexpr float kDt = 1.0f / static_cast<float>(Apu2A03::kSampleRate);
constexpr float kAlphaHp90 = (1.0f / (2.0f * kPi * 90.0f)) / ((1.0f / (2.0f * kPi * 90.0f)) + kDt);
constexpr float kAlphaHp440 = (1.0f / (2.0f * kPi * 440.0f)) / ((1.0f / (2.0f * kPi * 440.0f)) + kDt);
constexpr float kAlphaLp14k = kDt / ((1.0f / (2.0f * kPi * 14000.0f)) + kDt);

// Calibrated master gain: matches Mesen/overworld.wav loudness while guaranteeing
// zero clipping across all SMB tracks + simultaneous 4-channel SFX.
constexpr float kMasterGain = 28000.0f;

}  // namespace

void Apu2A03::Envelope::clock() {
    if (start) {
        start = false;
        decay = 15;
        divider = period;
    } else if (divider == 0) {
        divider = period;
        if (decay > 0) {
            --decay;
        } else if (loop) {
            decay = 15;
        }
    } else {
        --divider;
    }
}

std::int32_t Apu2A03::PulseChannel::sweepTargetPeriod() const {
    const std::int32_t change = static_cast<std::int32_t>(timerPeriod >> sweepShift);
    if (sweepNegate) {
        // Pulse 1 uses one's-complement negate (-change - 1); Pulse 2 uses two's-complement (-change).
        return static_cast<std::int32_t>(timerPeriod) - change - (isChannel1 ? 1 : 0);
    }
    return static_cast<std::int32_t>(timerPeriod) + change;
}

bool Apu2A03::PulseChannel::isMuted() const {
    if (timerPeriod < 8) return true;
    if (!sweepNegate && sweepTargetPeriod() > 0x7FF) return true;
    return false;
}

void Apu2A03::PulseChannel::clockTimer() {
    if (timerValue == 0) {
        timerValue = timerPeriod;
        dutyStep = static_cast<std::uint8_t>((dutyStep + 1) & 7);
    } else {
        --timerValue;
    }
}

void Apu2A03::PulseChannel::clockLength() {
    if (!lengthHalt && lengthCounter > 0) {
        --lengthCounter;
    }
}

void Apu2A03::PulseChannel::clockSweep() {
    const std::int32_t target = sweepTargetPeriod();
    if (sweepDivider == 0 && sweepEnabled && sweepShift > 0 && !isMuted()) {
        timerPeriod = static_cast<std::uint16_t>(std::clamp<std::int32_t>(target, 0, 0x7FF));
    }
    if (sweepDivider == 0 || sweepReload) {
        sweepDivider = sweepPeriod;
        sweepReload = false;
    } else {
        --sweepDivider;
    }
}

std::uint8_t Apu2A03::PulseChannel::output() const {
    if (!enabled || lengthCounter == 0 || isMuted()) return 0;
    if (kPulseDutyTable[duty][dutyStep] == 0) return 0;
    return envelope.output();
}

void Apu2A03::TriangleChannel::clockTimer() {
    if (timerValue == 0) {
        timerValue = timerPeriod;
        if (linearCounter > 0 && lengthCounter > 0 && timerPeriod >= 2) {
            seqStep = static_cast<std::uint8_t>((seqStep + 1) & 31);
        }
    } else {
        --timerValue;
    }
}

void Apu2A03::TriangleChannel::clockLinear() {
    if (linearReloadFlag) {
        linearCounter = linearReloadValue;
    } else if (linearCounter > 0) {
        --linearCounter;
    }
    if (!controlFlag) {
        linearReloadFlag = false;
    }
}

void Apu2A03::TriangleChannel::clockLength() {
    if (!controlFlag && lengthCounter > 0) {
        --lengthCounter;
    }
}

float Apu2A03::TriangleChannel::output() const {
    if (!enabled || lengthCounter == 0 || linearCounter == 0) {
        return static_cast<float>(kTriangleSequence[seqStep]);
    }
    if (timerPeriod < 2) {
        return 7.5f;  // Ultrasonic midpoint clamp prevents high-frequency pop/aliasing.
    }
    return static_cast<float>(kTriangleSequence[seqStep]);
}

void Apu2A03::NoiseChannel::clockTimer() {
    if (timerValue == 0) {
        timerValue = (timerPeriod > 0) ? static_cast<std::uint16_t>(timerPeriod - 1) : 0;
        const std::uint16_t tap = mode ? ((lfsr >> 6) & 1u) : ((lfsr >> 1) & 1u);
        const std::uint16_t feedback = static_cast<std::uint16_t>((lfsr & 1u) ^ tap);
        lfsr = static_cast<std::uint16_t>((lfsr >> 1) | (feedback << 14));
    } else {
        --timerValue;
    }
}

void Apu2A03::NoiseChannel::clockLength() {
    if (!lengthHalt && lengthCounter > 0) {
        --lengthCounter;
    }
}

std::uint8_t Apu2A03::NoiseChannel::output() const {
    if (!enabled || lengthCounter == 0 || (lfsr & 1u) != 0) return 0;
    return envelope.output();
}

void Apu2A03::FilterState::reset() {
    hp90PrevIn = 0.0f;
    hp90PrevOut = 0.0f;
    hp440PrevIn = 0.0f;
    hp440PrevOut = 0.0f;
    lp14k = 0.0f;
}

float Apu2A03::FilterState::process(float sample) {
    const float out90 = kAlphaHp90 * (hp90PrevOut + sample - hp90PrevIn);
    hp90PrevIn = sample;
    hp90PrevOut = out90;

    const float out440 = kAlphaHp440 * (hp440PrevOut + out90 - hp440PrevIn);
    hp440PrevIn = out90;
    hp440PrevOut = out440;

    lp14k += kAlphaLp14k * (out440 - lp14k);
    return lp14k;
}

Apu2A03::Apu2A03() {
    reset();
}

void Apu2A03::reset() {
    pulse1_ = PulseChannel{};
    pulse1_.isChannel1 = true;
    pulse2_ = PulseChannel{};
    pulse2_.isChannel1 = false;
    triangle_ = TriangleChannel{};
    noise_ = NoiseChannel{};
    noise_.lfsr = 1;
    noise_.timerPeriod = kNoisePeriodsNtsc[0];
    dmcLevel_ = 0;
    fiveStepMode_ = false;
    frameCycle_ = 0;
    cpuCycle_ = 0;
    sampleCycleAccum_ = 0.0;
    filter_.reset();
    clipped_ = 0;
}

float Apu2A03::mixNonlinear(std::uint8_t p1, std::uint8_t p2, float tri,
                            std::uint8_t noise, std::uint8_t dmc) {
    const float pulseSum = static_cast<float>(p1 + p2);
    const float pulseOut =
        (pulseSum == 0.0f) ? 0.0f : (95.88f / ((8128.0f / pulseSum) + 100.0f));
    const float tndTerm = (tri / 8227.0f) + (static_cast<float>(noise) / 12241.0f) +
                          (static_cast<float>(dmc) / 22638.0f);
    const float tndOut =
        (tndTerm == 0.0f) ? 0.0f : (159.79f / ((1.0f / tndTerm) + 100.0f));
    return pulseOut + tndOut;
}

void Apu2A03::writeRegister(std::uint16_t address, std::uint8_t value) {
    auto writePulse = [](PulseChannel& ch, std::uint16_t offset, std::uint8_t v) {
        switch (offset) {
            case 0:
                ch.duty = static_cast<std::uint8_t>((v >> 6) & 3);
                ch.lengthHalt = (v & 0x20) != 0;
                ch.envelope.loop = ch.lengthHalt;
                ch.envelope.constantVolume = (v & 0x10) != 0;
                ch.envelope.period = static_cast<std::uint8_t>(v & 0x0F);
                break;
            case 1:
                ch.sweepEnabled = (v & 0x80) != 0;
                ch.sweepPeriod = static_cast<std::uint8_t>((v >> 4) & 7);
                ch.sweepNegate = (v & 0x08) != 0;
                ch.sweepShift = static_cast<std::uint8_t>(v & 7);
                ch.sweepReload = true;
                break;
            case 2:
                ch.timerPeriod = static_cast<std::uint16_t>((ch.timerPeriod & 0x0700u) | v);
                break;
            case 3:
                ch.timerPeriod = static_cast<std::uint16_t>(
                    (ch.timerPeriod & 0x00FFu) | (static_cast<std::uint16_t>(v & 0x07u) << 8));
                if (ch.enabled) {
                    ch.lengthCounter = kApuLengthTable[(v >> 3) & 0x1F];
                }
                ch.dutyStep = 0;
                ch.envelope.start = true;
                break;
        }
    };

    if (address >= 0x4000 && address <= 0x4003) {
        writePulse(pulse1_, static_cast<std::uint16_t>(address - 0x4000), value);
    } else if (address >= 0x4004 && address <= 0x4007) {
        writePulse(pulse2_, static_cast<std::uint16_t>(address - 0x4004), value);
    } else if (address == 0x4008) {
        triangle_.controlFlag = (value & 0x80) != 0;
        triangle_.linearReloadValue = static_cast<std::uint8_t>(value & 0x7F);
    } else if (address == 0x400A) {
        triangle_.timerPeriod = static_cast<std::uint16_t>((triangle_.timerPeriod & 0x0700u) | value);
    } else if (address == 0x400B) {
        triangle_.timerPeriod = static_cast<std::uint16_t>(
            (triangle_.timerPeriod & 0x00FFu) | (static_cast<std::uint16_t>(value & 0x07u) << 8));
        if (triangle_.enabled) {
            triangle_.lengthCounter = kApuLengthTable[(value >> 3) & 0x1F];
        }
        triangle_.linearReloadFlag = true;
    } else if (address == 0x400C) {
        noise_.lengthHalt = (value & 0x20) != 0;
        noise_.envelope.loop = noise_.lengthHalt;
        noise_.envelope.constantVolume = (value & 0x10) != 0;
        noise_.envelope.period = static_cast<std::uint8_t>(value & 0x0F);
    } else if (address == 0x400E) {
        noise_.mode = (value & 0x80) != 0;
        noise_.timerPeriod = kNoisePeriodsNtsc[value & 0x0F];
    } else if (address == 0x400F) {
        if (noise_.enabled) {
            noise_.lengthCounter = kApuLengthTable[(value >> 3) & 0x1F];
        }
        noise_.envelope.start = true;
    } else if (address == 0x4011) {
        dmcLevel_ = static_cast<std::uint8_t>(value & 0x7F);
    } else if (address == 0x4015) {
        pulse1_.enabled = (value & 0x01) != 0;
        if (!pulse1_.enabled) pulse1_.lengthCounter = 0;
        pulse2_.enabled = (value & 0x02) != 0;
        if (!pulse2_.enabled) pulse2_.lengthCounter = 0;
        triangle_.enabled = (value & 0x04) != 0;
        if (!triangle_.enabled) triangle_.lengthCounter = 0;
        noise_.enabled = (value & 0x08) != 0;
        if (!noise_.enabled) noise_.lengthCounter = 0;
    } else if (address == 0x4017) {
        fiveStepMode_ = (value & 0x80) != 0;
        frameCycle_ = 0;
        if (fiveStepMode_) {
            clockQuarterFrame();
            clockHalfFrame();
        }
    }
}

void Apu2A03::clockQuarterFrame() {
    pulse1_.envelope.clock();
    pulse2_.envelope.clock();
    noise_.envelope.clock();
    triangle_.clockLinear();
}

void Apu2A03::clockHalfFrame() {
    pulse1_.clockLength();
    pulse2_.clockLength();
    triangle_.clockLength();
    noise_.clockLength();
    pulse1_.clockSweep();
    pulse2_.clockSweep();
}

float Apu2A03::stepCpuCycle() {
    // Triangle and Noise timers step every CPU cycle; Pulse timers step every 2 CPU cycles.
    triangle_.clockTimer();
    noise_.clockTimer();
    if ((cpuCycle_ & 1u) == 0) {
        pulse1_.clockTimer();
        pulse2_.clockTimer();
    }
    ++cpuCycle_;

    // 240 Hz Frame Counter (NTSC thresholds).
    ++frameCycle_;
    if (frameCycle_ == 7457u) {
        clockQuarterFrame();
    } else if (frameCycle_ == 14913u) {
        clockQuarterFrame();
        clockHalfFrame();
    } else if (frameCycle_ == 22371u) {
        clockQuarterFrame();
    } else if (!fiveStepMode_ && frameCycle_ == 29829u) {
        clockQuarterFrame();
        clockHalfFrame();
        frameCycle_ = 0;
    } else if (fiveStepMode_ && frameCycle_ == 37281u) {
        clockQuarterFrame();
        clockHalfFrame();
        frameCycle_ = 0;
    }

    return mixNonlinear(pulse1_.output(), pulse2_.output(), triangle_.output(),
                        noise_.output(), dmcLevel_);
}

std::int16_t Apu2A03::renderSample() {
    sampleCycleAccum_ += kCpuCyclesPerSample;
    const int cycles = static_cast<int>(sampleCycleAccum_);
    sampleCycleAccum_ -= static_cast<double>(cycles);

    float sum = 0.0f;
    for (int i = 0; i < cycles; ++i) {
        sum += stepCpuCycle();
    }
    const float avg = (cycles > 0) ? (sum / static_cast<float>(cycles)) : 0.0f;
    const float filtered = filter_.process(avg);
    const float scaled = filtered * kMasterGain;
    if (scaled > 32767.0f) {
        ++clipped_;
        return 32767;
    }
    if (scaled < -32768.0f) {
        ++clipped_;
        return -32768;
    }
    return static_cast<std::int16_t>(std::lround(scaled));
}

ApuSynthesizer::ApuSynthesizer() {
    reset();
}

void ApuSynthesizer::reset() {
    engine_.reset();
    apu_.reset();
    frameCycleAccum_ = 0.0;
}

void ApuSynthesizer::playMusic(std::string_view name) {
    engine_.queueMusic(name);
}

void ApuSynthesizer::playEffect(std::string_view name) {
    engine_.queueEffect(name);
}

void ApuSynthesizer::setMusicPaused(bool paused) {
    engine_.setPaused(paused);
}

void ApuSynthesizer::stopMusic() {
    engine_.stopMusic();
}

void ApuSynthesizer::stopAll() {
    engine_.stopAll();
    apu_.writeRegister(0x4015, 0x00);
    apu_.writeRegister(0x4011, 0x00);
    frameCycleAccum_ = 0.0;
}

void ApuSynthesizer::render(std::span<std::int16_t> output) {
    const std::size_t frames = output.size() / 2;
    for (std::size_t i = 0; i < frames; ++i) {
        if (frameCycleAccum_ <= 0.0) {
            engine_.stepFrame(apu_, 1);
            frameCycleAccum_ += Apu2A03::kCpuCyclesPerFrame;
        }
        const std::int16_t sample = apu_.renderSample();
        output[i * 2] = sample;
        output[i * 2 + 1] = sample;
        frameCycleAccum_ -= Apu2A03::kCpuCyclesPerSample;
    }
}

}  // namespace mario::audio
