#pragma once

#include <array>
#include <cstdint>
#include <functional>
#include <string_view>
#include <vector>

namespace mario::audio {

class Apu2A03;

struct ApuRegWrite {
    std::uint16_t address = 0;
    std::uint8_t value = 0;
    bool operator==(const ApuRegWrite&) const = default;
};

// Deterministic, zero-allocation C++ port of SMB's NMI SoundEngine
// (MusicHandler, Square1/Square2/Noise SFX handlers, PauseSound, and DMC ramp).
class SmbSoundEngine {
public:
    SmbSoundEngine() = default;

    void reset();

    // High-level game commands matching scripts/audio.nut.
    void queueMusic(std::string_view name);
    void queueEffect(std::string_view name);
    void setPaused(bool paused);
    bool isPaused() const { return paused_; }
    void stopMusic();
    void stopAll();

    // Low-level state access for 1:1 register-parity testing against SmbApuModel.
    std::uint8_t readRam(std::uint16_t address) const;
    void writeRam(std::uint16_t address, std::uint8_t value);

    // Execute one NTSC NMI frame (60.0988 Hz), emitting $4000..$4017 register writes.
    void stepFrame(const std::function<void(std::uint16_t, std::uint8_t)>& writeReg,
                   std::uint8_t operMode = 1);
    void stepFrame(Apu2A03& apu, std::uint8_t operMode = 1,
                   std::vector<ApuRegWrite>* trace = nullptr);

private:
    static constexpr std::uint16_t kSq1 = 0x4000;
    static constexpr std::uint16_t kSq2 = 0x4004;
    static constexpr std::uint16_t kTri = 0x4008;
    static constexpr std::uint16_t kNoise = 0x400C;
    static constexpr std::uint16_t kDac = 0x4011;
    static constexpr std::uint16_t kStatus = 0x4015;
    static constexpr std::uint16_t kFrameCounter = 0x4017;

    std::uint8_t r(std::uint16_t address) const;
    void s(std::uint16_t address, std::uint8_t value);
    std::uint8_t dec(std::uint16_t address);
    std::uint8_t inc(std::uint16_t address);

    std::uint8_t musicByte(std::uint8_t relative) const;
    std::pair<std::uint8_t, std::uint8_t> length(std::uint8_t value) const;
    std::pair<std::uint8_t, std::uint8_t> alternateLength(std::uint8_t value) const;
    std::uint8_t controlSeed() const;
    std::uint8_t envelope(std::uint8_t index) const;
    static std::uint8_t bitHeaderIndex(std::uint8_t value, std::uint8_t start);

    template <typename WriteFn>
    void stepFrameImpl(WriteFn&& write, std::uint8_t operMode);

    template <typename WriteFn>
    void setFrequency(WriteFn&& write, std::uint16_t reg, std::uint8_t note,
                      std::uint8_t& outHigh, std::uint8_t& outX, std::uint8_t& outY);
    template <typename WriteFn>
    void stopSquare1(WriteFn&& write);
    template <typename WriteFn>
    void stopSquare2(WriteFn&& write, bool clearBuffer = false);
    template <typename WriteFn>
    void playSquare1(WriteFn&& write, std::uint8_t note, std::uint8_t control, std::uint8_t sweep);
    template <typename WriteFn>
    void playSquare2(WriteFn&& write, std::uint8_t note, std::uint8_t control, std::uint8_t sweep);
    template <typename WriteFn>
    bool handlePauseSound(WriteFn&& write);
    template <typename WriteFn>
    void handleSquare1Sfx(WriteFn&& write);
    template <typename WriteFn>
    void handleSquare2Sfx(WriteFn&& write);
    template <typename WriteFn>
    void handleNoiseSfx(WriteFn&& write);
    template <typename WriteFn>
    void loadMusicHeader(WriteFn&& write, std::uint8_t y);
    template <typename WriteFn>
    void restartAreaMusic(WriteFn&& write, std::uint8_t value);
    template <typename WriteFn>
    bool loadMusicRequest(WriteFn&& write);
    template <typename WriteFn>
    void handleMusic(WriteFn&& write);

    // Zero-page $F0..$FF and SoundMemory $07B0..$07CF.
    std::array<std::uint8_t, 16> zp_{};
    std::array<std::uint8_t, 32> mem_{};
    bool paused_ = false;
    bool pendingSilenceAll_ = false;
};

}  // namespace mario::audio
