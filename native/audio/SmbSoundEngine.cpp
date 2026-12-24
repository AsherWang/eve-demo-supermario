#include "SmbSoundEngine.h"

#include "Apu2A03.h"
#include "SmbAudioTables.h"

namespace mario::audio {
namespace {

constexpr std::array<std::uint8_t, 14> kStompEnvelopes = {
    0x9F, 0x9B, 0x98, 0x96, 0x95, 0x94, 0x92, 0x90, 0x90, 0x9A, 0x97, 0x95, 0x93, 0x92
};

constexpr std::array<std::uint8_t, 32> kRevealVineSequence = {
    0x14, 0x04, 0x22, 0x24, 0x16, 0x04, 0x24, 0x26,
    0x18, 0x04, 0x26, 0x28, 0x1A, 0x04, 0x28, 0x2A,
    0x1C, 0x04, 0x2A, 0x2C, 0x1E, 0x04, 0x2C, 0x2E,
    0x20, 0x04, 0x2E, 0x30, 0x22, 0x04, 0x30, 0x32
};

constexpr std::array<std::uint8_t, 27> kPowerupGrabSequence = {
    0x4C, 0x52, 0x4C, 0x48, 0x3E, 0x36, 0x3E, 0x36, 0x30,
    0x28, 0x4A, 0x50, 0x4A, 0x64, 0x3C, 0x32, 0x3C, 0x32,
    0x2C, 0x24, 0x3A, 0x64, 0x3A, 0x34, 0x2C, 0x22, 0x2C
};

constexpr std::array<std::uint8_t, 6> kOneUpSequence = {
    0x58, 0x02, 0x54, 0x56, 0x4E, 0x44
};

constexpr std::array<std::uint8_t, 16> kBrickFrequencies = {
    0x01, 0x0E, 0x0E, 0x0D, 0x0B, 0x06, 0x0C, 0x0F,
    0x0A, 0x09, 0x03, 0x0D, 0x08, 0x0D, 0x06, 0x0C
};

}  // namespace

void SmbSoundEngine::reset() {
    zp_.fill(0);
    mem_.fill(0);
    paused_ = false;
    pendingSilenceAll_ = false;
}

std::uint8_t SmbSoundEngine::readRam(std::uint16_t address) const {
    return r(address);
}

void SmbSoundEngine::writeRam(std::uint16_t address, std::uint8_t value) {
    s(address, value);
}

std::uint8_t SmbSoundEngine::r(std::uint16_t address) const {
    if (address >= 0x00F0 && address <= 0x00FF) return zp_[address - 0x00F0];
    if (address >= 0x07B0 && address <= 0x07CF) return mem_[address - 0x07B0];
    return 0;
}

void SmbSoundEngine::s(std::uint16_t address, std::uint8_t value) {
    if (address >= 0x00F0 && address <= 0x00FF) zp_[address - 0x00F0] = value;
    else if (address >= 0x07B0 && address <= 0x07CF) mem_[address - 0x07B0] = value;
}

std::uint8_t SmbSoundEngine::dec(std::uint16_t address) {
    const std::uint8_t value = static_cast<std::uint8_t>(r(address) - 1);
    s(address, value);
    return value;
}

std::uint8_t SmbSoundEngine::inc(std::uint16_t address) {
    const std::uint8_t value = static_cast<std::uint8_t>(r(address) + 1);
    s(address, value);
    return value;
}

std::uint8_t SmbSoundEngine::musicByte(std::uint8_t relative) const {
    const std::uint16_t pointer =
        static_cast<std::uint16_t>(r(0x00F5) | (static_cast<std::uint16_t>(r(0x00F6)) << 8));
    const std::uint16_t cpuAddr = static_cast<std::uint16_t>(pointer + relative);
    if (cpuAddr < tables::kMusicDataCpuBase) return 0;
    const std::size_t idx = static_cast<std::size_t>(cpuAddr - tables::kMusicDataCpuBase);
    if (idx >= tables::kMusicData.size()) return 0;
    return tables::kMusicData[idx];
}

std::pair<std::uint8_t, std::uint8_t> SmbSoundEngine::length(std::uint8_t value) const {
    const std::uint8_t index = static_cast<std::uint8_t>((value & 7) + r(0x00F0) + r(0x07C4));
    if (index >= tables::kLengthTable.size()) return {std::uint8_t{1}, index};
    return {tables::kLengthTable[index], index};
}

std::pair<std::uint8_t, std::uint8_t> SmbSoundEngine::alternateLength(std::uint8_t value) const {
    const std::uint8_t index = static_cast<std::uint8_t>(
        ((value >> 6) & 1) | (((value >> 7) & 1) << 1) | ((value & 1) << 2));
    return length(index);
}

std::uint8_t SmbSoundEngine::controlSeed() const {
    if (r(0x07B1) & 0x08) return 0x04;
    if (r(0x00F4) & 0x7D) return 0x08;
    return 0x28;
}

std::uint8_t SmbSoundEngine::envelope(std::uint8_t index) const {
    std::size_t base = tables::kEnvelopeWaterOffset;
    if (r(0x07B1) & 0x08) base = tables::kEnvelopeCastleOffset;
    else if (r(0x00F4) & 0x7D) base = tables::kEnvelopeNormalOffset;
    const std::size_t idx = base + index;
    if (idx >= tables::kEnvelopeTable.size()) return tables::kEnvelopeTable.back();
    return tables::kEnvelopeTable[idx];
}

std::uint8_t SmbSoundEngine::bitHeaderIndex(std::uint8_t value, std::uint8_t start) {
    std::uint8_t y = start;
    for (int i = 0; i < 8; ++i) {
        ++y;
        const bool carry = (value & 1) != 0;
        value >>= 1;
        if (carry) return y;
    }
    return y;
}

void SmbSoundEngine::queueMusic(std::string_view name) {
    pendingSilenceAll_ = false;
    // Starting any new track clears active pause state, matching Mixer::play(music).
    if (paused_) {
        paused_ = false;
        s(0x07C6, 0);
        s(0x07B2, 0);
        s(0x00FA, 0);
    }

    auto queueNormalArea = [this](std::uint8_t mask) {
        s(0x07C4, 0);
        s(0x00FB, mask);
    };
    auto queueFastArea = [this](std::uint8_t mask) {
        // Avoid double-restarting if "hurry" already transitioned into this exact fast track
        // (or is currently playing the hurry warning that will auto-transition into it).
        if (r(0x07C4) == 8 && r(0x00F4) == mask && r(0x07B1) == 0) return;
        if (r(0x07B1) == 0x40 && r(0x07C5) == mask) return;
        s(0x07C4, 8);
        s(0x00FB, mask);
    };

    // Normal area tracks
    if (name == "overworld") { queueNormalArea(0x01); return; }
    if (name == "water") { queueNormalArea(0x02); return; }
    if (name == "underground") { queueNormalArea(0x04); return; }
    if (name == "castle_theme" || name == "castle") { queueNormalArea(0x08); return; }
    if (name == "cloud") { queueNormalArea(0x10); return; }
    if (name == "pipe_intro") { queueNormalArea(0x20); return; }
    if (name == "star") { queueNormalArea(0x40); return; }

    // Fast/Hurry area tracks
    if (name == "overworld_fast") { queueFastArea(0x01); return; }
    if (name == "water_fast") { queueFastArea(0x02); return; }
    if (name == "underground_fast") { queueFastArea(0x04); return; }
    if (name == "castle_fast") { queueFastArea(0x08); return; }
    if (name == "star_fast") { queueFastArea(0x40); return; }

    // Event tracks
    if (name == "death") { s(0x00FC, 0x01); return; }
    if (name == "game_over") { s(0x00FC, 0x02); return; }
    if (name == "victory") { s(0x00FC, 0x04); return; }
    if (name == "castle_clear" || name == "end_castle") { s(0x00FC, 0x08); return; }
    if (name == "course_clear") { s(0x00FC, 0x20); return; }
    if (name == "hurry") { s(0x00FC, 0x40); return; }
    if (name == "silence_music" || name == "silence") { s(0x00FC, 0x80); return; }
}

void SmbSoundEngine::queueEffect(std::string_view name) {
    pendingSilenceAll_ = false;
    // Square 1 SFX ($FF)
    if (name == "jump") { s(0x00FF, 0x80); return; }
    if (name == "jump_big") { s(0x00FF, 0x01); return; }
    if (name == "bump") { s(0x00FF, 0x02); return; }
    if (name == "stomp") { s(0x00FF, 0x04); return; }
    if (name == "kick") { s(0x00FF, 0x08); return; }
    if (name == "pipe") { s(0x00FF, 0x10); return; }
    if (name == "fireball") { s(0x00FF, 0x20); return; }
    if (name == "flag") { s(0x00FF, 0x40); return; }

    // Square 2 SFX ($FE)
    if (name == "coin") { s(0x00FE, 0x01); return; }
    if (name == "powerup_reveal") { s(0x00FE, 0x02); return; }
    if (name == "vine") { s(0x00FE, 0x04); return; }
    if (name == "blast") { s(0x00FE, 0x08); return; }
    if (name == "timer_tick") { s(0x00FE, 0x10); return; }
    if (name == "powerup") { s(0x00FE, 0x20); return; }
    if (name == "oneup") { s(0x00FE, 0x40); return; }
    if (name == "bowser_fall") { s(0x00FE, 0x80); return; }

    // Noise SFX ($FD)
    if (name == "break") { s(0x00FD, 0x01); return; }
    if (name == "bowser_fire" || name == "bowser_flame") { s(0x00FD, 0x02); return; }
}

void SmbSoundEngine::setPaused(bool paused) {
    if (paused == paused_) return;
    paused_ = paused;
    s(0x00FA, paused ? 0x01 : 0x02);
}

void SmbSoundEngine::stopMusic() {
    paused_ = false;
    s(0x07C6, 0);
    s(0x07B2, 0);
    s(0x00FA, 0);
    s(0x00FB, 0);
    s(0x00FC, 0x80);  // Authentic ROM silence_music event
}

void SmbSoundEngine::stopAll() {
    reset();
    pendingSilenceAll_ = true;
}

template <typename WriteFn>
void SmbSoundEngine::setFrequency(WriteFn&& write, std::uint16_t reg, std::uint8_t note,
                                  std::uint8_t& outHigh, std::uint8_t& outX, std::uint8_t& outY) {
    outX = static_cast<std::uint8_t>(reg - kSq1);
    outY = note;
    if (static_cast<std::size_t>(note) + 1 >= tables::kFreqTable.size()) {
        outHigh = 0;
        return;
    }
    const std::uint8_t low = tables::kFreqTable[static_cast<std::size_t>(note) + 1];
    if (low == 0) {
        outHigh = 0;
        return;
    }
    write(static_cast<std::uint16_t>(reg + 2), low);
    const std::uint8_t high = static_cast<std::uint8_t>(tables::kFreqTable[note] | 0x08);
    write(static_cast<std::uint16_t>(reg + 3), high);
    outHigh = high;
}

template <typename WriteFn>
void SmbSoundEngine::stopSquare1(WriteFn&& write) {
    s(0x00F1, 0);
    write(kStatus, 0x0E);
    write(kStatus, 0x0F);
}

template <typename WriteFn>
void SmbSoundEngine::stopSquare2(WriteFn&& write, bool clearBuffer) {
    if (clearBuffer) s(0x00F2, 0);
    write(kStatus, 0x0D);
    write(kStatus, 0x0F);
}

template <typename WriteFn>
void SmbSoundEngine::playSquare1(WriteFn&& write, std::uint8_t note, std::uint8_t control,
                                 std::uint8_t sweep) {
    write(static_cast<std::uint16_t>(kSq1 + 1), sweep);
    write(kSq1, control);
    std::uint8_t h = 0, x = 0, y = 0;
    setFrequency(write, kSq1, note, h, x, y);
}

template <typename WriteFn>
void SmbSoundEngine::playSquare2(WriteFn&& write, std::uint8_t note, std::uint8_t control,
                                 std::uint8_t sweep) {
    write(kSq2, control);
    write(static_cast<std::uint16_t>(kSq2 + 1), sweep);
    std::uint8_t h = 0, x = 0, y = 0;
    setFrequency(write, kSq2, note, h, x, y);
}

template <typename WriteFn>
bool SmbSoundEngine::handlePauseSound(WriteFn&& write) {
    // Authentic SMB ROM PauseSound handler ($F2E3..$F34A).
    if (r(0x07C6) == 0 && r(0x00FA) != 0x01) {
        return false;
    }

    if (r(0x07B2) == 0) {
        const std::uint8_t queue = r(0x00FA);
        if (queue == 0) {
            return true;  // Paused and idle: keep music/SFX frozen.
        }
        s(0x07B2, queue);
        s(0x07C6, queue);
        write(kStatus, 0x00);
        s(0x00F1, 0);
        s(0x00F2, 0);
        s(0x00F3, 0);
        write(kStatus, 0x0F);
        s(0x07BB, tables::kPauseChimeLength);
        playSquare1(write, tables::kPauseNoteA, tables::kPauseControl, tables::kPauseSweep);
    } else {
        const std::uint8_t len = r(0x07BB);
        if (len == tables::kPauseStep2Threshold || len == tables::kPauseStep4Threshold) {
            playSquare1(write, tables::kPauseNoteB, tables::kPauseControl, tables::kPauseSweep);
        } else if (len == tables::kPauseStep3Threshold) {
            playSquare1(write, tables::kPauseNoteA, tables::kPauseControl, tables::kPauseSweep);
        }
    }

    if (dec(0x07BB) == 0) {
        write(kStatus, 0x00);
        if (r(0x07B2) == 0x02) {
            s(0x07C6, 0);  // Unpause chime finished -> resume music on next frame.
        }
        s(0x07B2, 0);
    }
    return true;
}

template <typename WriteFn>
void SmbSoundEngine::handleSquare1Sfx(WriteFn&& write) {
    const std::uint8_t queue = r(0x00FF);
    std::uint8_t selected = 0;
    bool starting = false;
    if (queue != 0) {
        s(0x00F1, queue);
        selected = queue;
        starting = true;
    } else {
        selected = r(0x00F1);
    }
    if (selected == 0) return;

    enum class Kind { SmallJump, BigJump, Bump, Stomp, Smack, Pipe, Fireball, Flag };
    Kind kind = Kind::Flag;
    if (selected & 0x80) kind = Kind::SmallJump;
    else if (selected & 0x01) kind = Kind::BigJump;
    else if (selected & 0x02) kind = Kind::Bump;
    else if (selected & 0x04) kind = Kind::Stomp;
    else if (selected & 0x08) kind = Kind::Smack;
    else if (selected & 0x10) kind = Kind::Pipe;
    else if (selected & 0x20) kind = Kind::Fireball;

    if (starting) {
        switch (kind) {
            case Kind::SmallJump:
            case Kind::BigJump:
                playSquare1(write, kind == Kind::SmallJump ? 0x26 : 0x18, 0x82, 0xA7);
                s(0x07BB, 0x28);
                break;
            case Kind::Bump:
                s(0x07BB, 0x0A);
                playSquare1(write, 0x0C, 0x9E, 0x93);
                break;
            case Kind::Stomp:
                s(0x07BB, 0x0E);
                playSquare1(write, 0x26, 0x9E, 0x9C);
                break;
            case Kind::Smack:
                s(0x07BB, 0x0E);
                playSquare1(write, 0x28, 0x9F, 0xCB);
                break;
            case Kind::Pipe:
                s(0x07BB, 0x2F);
                break;
            case Kind::Fireball:
                s(0x07BB, 0x05);
                playSquare1(write, 0x0C, 0x9E, 0x99);
                break;
            case Kind::Flag: {
                s(0x07BB, 0x40);
                std::uint8_t h = 0, x = 0, y = 0;
                setFrequency(write, kSq1, 0x62, h, x, y);
                write(static_cast<std::uint16_t>(kSq1 + 1), 0xBC);
                write(kSq1, 0x99);
                break;
            }
        }
    }

    std::uint8_t len = r(0x07BB);
    switch (kind) {
        case Kind::SmallJump:
        case Kind::BigJump:
            if (len == 0x25) {
                write(static_cast<std::uint16_t>(kSq1 + 1), 0xF6);
                write(kSq1, 0x5F);
            } else if (len == 0x20) {
                write(static_cast<std::uint16_t>(kSq1 + 1), 0xBC);
                write(kSq1, 0x48);
            }
            break;
        case Kind::Bump:
        case Kind::Fireball:
            if (len == 0x06) {
                write(static_cast<std::uint16_t>(kSq1 + 1), 0xBB);
            }
            break;
        case Kind::Stomp:
            if (len >= 1 && len <= kStompEnvelopes.size()) {
                write(kSq1, kStompEnvelopes[len - 1]);
            }
            if (len == 0x06) {
                write(static_cast<std::uint16_t>(kSq1 + 2), 0x9E);
            }
            break;
        case Kind::Smack:
            if (!starting) {
                if (len == 0x08) {
                    write(static_cast<std::uint16_t>(kSq1 + 2), 0xA0);
                    write(kSq1, 0x9F);
                } else {
                    write(kSq1, 0x90);
                }
            }
            break;
        case Kind::Pipe: {
            const std::uint8_t shifted = static_cast<std::uint8_t>(len >> 1);
            if (!(len & 1) && !(shifted & 1) && ((shifted >> 1) & 0x02)) {
                playSquare1(write, 0x44, 0x9A, 0x91);
            }
            break;
        }
        case Kind::Flag:
            break;
    }

    len = dec(0x07BB);
    if (len == 0) {
        stopSquare1(write);
    }
}

template <typename WriteFn>
void SmbSoundEngine::handleSquare2Sfx(WriteFn&& write) {
    const std::uint8_t buffer = r(0x00F2);
    const std::uint8_t queue = r(0x00FE);
    std::uint8_t selected = 0;
    bool starting = false;
    if (buffer & 0x40) {
        selected = buffer;
    } else if (queue != 0) {
        s(0x00F2, queue);
        selected = queue;
        starting = true;
    } else {
        selected = buffer;
    }
    if (selected == 0) return;

    enum class Kind { Bowser, Coin, Reveal, Vine, Blast, Timer, Grab, OneUp };
    Kind kind = Kind::OneUp;
    if (selected & 0x80) kind = Kind::Bowser;
    else if (selected & 0x01) kind = Kind::Coin;
    else if (selected & 0x02) kind = Kind::Reveal;
    else if (selected & 0x04) kind = Kind::Vine;
    else if (selected & 0x08) kind = Kind::Blast;
    else if (selected & 0x10) kind = Kind::Timer;
    else if (selected & 0x20) kind = Kind::Grab;

    if (kind == Kind::Reveal || kind == Kind::Vine) {
        if (starting) {
            s(0x07BD, kind == Kind::Reveal ? 0x10 : 0x20);
            write(static_cast<std::uint16_t>(kSq2 + 1), 0x7F);
            s(0x07BE, 0);
        }
        const std::uint8_t secondary = inc(0x07BE);
        const std::uint8_t index = static_cast<std::uint8_t>(secondary >> 1);
        if (index == r(0x07BD)) {
            stopSquare2(write, true);
            return;
        }
        write(kSq2, 0x9D);
        if (index < kRevealVineSequence.size()) {
            std::uint8_t h = 0, x = 0, y = 0;
            setFrequency(write, kSq2, kRevealVineSequence[index], h, x, y);
        }
        return;
    }

    if (starting) {
        switch (kind) {
            case Kind::Coin:
                s(0x07BD, 0x35);
                playSquare2(write, 0x42, 0x8D, 0x7F);
                break;
            case Kind::Blast:
                s(0x07BD, 0x20);
                playSquare2(write, 0x5E, 0x9F, 0x94);
                break;
            case Kind::Grab:
                s(0x07BD, 0x36);
                break;
            case Kind::OneUp:
                s(0x07BD, 0x30);
                break;
            case Kind::Timer:
                s(0x07BD, 0x06);
                playSquare2(write, 0x42, 0x98, 0x7F);
                break;
            case Kind::Bowser:
                s(0x07BD, 0x38);
                playSquare2(write, 0x18, 0x9F, 0xC4);
                break;
            default:
                break;
        }
    }

    std::uint8_t len = r(0x07BD);
    if ((kind == Kind::Coin || kind == Kind::Timer) && len == 0x30) {
        write(static_cast<std::uint16_t>(kSq2 + 2), 0x54);
    } else if (kind == Kind::Blast && len == 0x18) {
        playSquare2(write, 0x18, 0x9F, 0x93);
    } else if (kind == Kind::Grab && !(len & 1)) {
        const std::size_t idx = static_cast<std::size_t>(len >> 1) - 1;
        if (idx < kPowerupGrabSequence.size()) {
            playSquare2(write, kPowerupGrabSequence[idx], 0x5D, 0x7F);
        }
    } else if (kind == Kind::OneUp && (len & 7) == 0) {
        const std::size_t idx = static_cast<std::size_t>(len >> 3) - 1;
        if (idx < kOneUpSequence.size()) {
            playSquare2(write, kOneUpSequence[idx], 0x82, 0x7F);
        }
    } else if (kind == Kind::Bowser && len == 0x08) {
        playSquare2(write, 0x5A, 0x9F, 0xA4);
    }

    len = dec(0x07BD);
    if (len == 0) {
        stopSquare2(write, true);
    }
}

template <typename WriteFn>
void SmbSoundEngine::handleNoiseSfx(WriteFn&& write) {
    const std::uint8_t queue = r(0x00FD);
    std::uint8_t selected = 0;
    bool starting = false;
    if (queue != 0) {
        s(0x00F3, queue);
        selected = queue;
        starting = true;
    } else {
        selected = r(0x00F3);
    }
    if (selected == 0) return;

    if (selected & 1) {
        if (starting) s(0x07BF, 0x20);
        std::uint8_t len = r(0x07BF);
        if (len & 1) {
            const std::size_t index = static_cast<std::size_t>(len >> 1);
            if (index < tables::kBrickEnvelopes.size()) {
                write(kNoise, tables::kBrickEnvelopes[index]);
                write(static_cast<std::uint16_t>(kNoise + 2), kBrickFrequencies[index]);
                write(static_cast<std::uint16_t>(kNoise + 3), 0x18);
            }
        }
        len = dec(0x07BF);
        if (len == 0) {
            write(kNoise, 0xF0);
            s(0x00F3, 0);
        }
    } else if (selected & 2) {
        if (starting) s(0x07BF, 0x40);
        std::uint8_t len = r(0x07BF);
        const std::size_t index = static_cast<std::size_t>(len >> 1);
        if (index < tables::kFlameEnvelopes.size()) {
            write(kNoise, tables::kFlameEnvelopes[index]);
        }
        write(static_cast<std::uint16_t>(kNoise + 2), 0x0F);
        write(static_cast<std::uint16_t>(kNoise + 3), 0x18);
        len = dec(0x07BF);
        if (len == 0) {
            write(kNoise, 0xF0);
            s(0x00F3, 0);
        }
    }
}

template <typename WriteFn>
void SmbSoundEngine::loadMusicHeader(WriteFn&& write, std::uint8_t y) {
    if (y >= tables::kHeaderData.size()) return;
    const std::size_t header = 1u + static_cast<std::size_t>(tables::kHeaderData[y]);
    if (header + 5 >= tables::kHeaderData.size()) return;
    s(0x00F0, tables::kHeaderData[header]);
    s(0x00F5, tables::kHeaderData[header + 1]);
    s(0x00F6, tables::kHeaderData[header + 2]);
    s(0x00F9, tables::kHeaderData[header + 3]);
    s(0x00F8, tables::kHeaderData[header + 4]);
    s(0x07B0, tables::kHeaderData[header + 5]);
    s(0x07C1, tables::kHeaderData[header + 5]);
    s(0x07B4, 1);
    s(0x07B6, 1);
    s(0x07B9, 1);
    s(0x07BA, 1);
    s(0x00F7, 0);
    s(0x07CA, 0);
    write(kStatus, 0x0B);
    write(kStatus, 0x0F);
}

template <typename WriteFn>
void SmbSoundEngine::restartAreaMusic(WriteFn&& write, std::uint8_t value) {
    s(0x07B1, 0);
    s(0x00F4, value);
    std::uint8_t y = 0;
    if (value == 1) {
        y = inc(0x07C7);
        if (y == 0x31) {
            y = 0x11;
            s(0x07C7, y);
        }
    } else {
        y = bitHeaderIndex(value, 8);
    }
    loadMusicHeader(write, y);
}

template <typename WriteFn>
bool SmbSoundEngine::loadMusicRequest(WriteFn&& write) {
    const std::uint8_t event = r(0x00FC);
    if (event != 0) {
        s(0x07B1, event);
        if (event == 1) {
            stopSquare1(write);
            stopSquare2(write);
        }
        s(0x07C5, r(0x00F4));
        s(0x07C4, event == 0x40 ? 8 : 0);
        s(0x00F4, 0);
        loadMusicHeader(write, bitHeaderIndex(event, 0));
        return true;
    }

    const std::uint8_t area = r(0x00FB);
    if (area != 0) {
        if (area == 4) {
            stopSquare1(write);
        }
        s(0x07C7, 0x10);
        restartAreaMusic(write, area);
        return true;
    }
    return false;
}

template <typename WriteFn>
void SmbSoundEngine::handleMusic(WriteFn&& write) {
    const bool loaded = loadMusicRequest(write);
    if (!loaded && r(0x07B1) == 0 && r(0x00F4) == 0) {
        return;
    }

    while (true) {
        if (dec(0x07B4) != 0) break;
        std::uint8_t offset = r(0x00F7);
        s(0x00F7, static_cast<std::uint8_t>(offset + 1));
        std::uint8_t value = musicByte(offset);
        if (value == 0) {
            const std::uint8_t event = r(0x07B1);
            if (event == 0x40 && r(0x07C5) != 0) {
                restartAreaMusic(write, r(0x07C5));
                continue;
            }
            if (event & 0x04) {
                loadMusicHeader(write, bitHeaderIndex(event, 0));
                continue;
            }
            const std::uint8_t area = static_cast<std::uint8_t>(r(0x00F4) & 0x5F);
            if (area != 0) {
                restartAreaMusic(write, area);
                continue;
            }
            s(0x00F4, 0);
            s(0x07B1, 0);
            write(kTri, 0);
            write(kSq1, 0x90);
            write(kSq2, 0x90);
            return;
        }
        if (value & 0x80) {
            const auto [len, idx] = length(value);
            (void)idx;
            s(0x07B3, len);
            offset = r(0x00F7);
            s(0x00F7, static_cast<std::uint8_t>(offset + 1));
            value = musicByte(offset);
        }
        if (r(0x00F2) == 0) {
            std::uint8_t a = 0, x = 0, y = 0;
            setFrequency(write, kSq2, value, a, x, y);
            if (a != 0) {
                a = controlSeed();
                x = 0x82;
                y = 0x7F;
            }
            s(0x07B5, a);
            write(kSq2, x);
            write(static_cast<std::uint16_t>(kSq2 + 1), y);
        }
        s(0x07B4, r(0x07B3));
        break;
    }

    if (r(0x00F2) == 0 && !(r(0x07B1) & 0x91)) {
        const std::uint8_t y = r(0x07B5);
        if (y != 0) dec(0x07B5);
        write(kSq2, envelope(y));
        write(static_cast<std::uint16_t>(kSq2 + 1), 0x7F);
    }

    if (r(0x00F8) != 0) {
        if (dec(0x07B6) == 0) {
            std::uint8_t value = 0;
            while (true) {
                const std::uint8_t offset = r(0x00F8);
                s(0x00F8, static_cast<std::uint8_t>(offset + 1));
                value = musicByte(offset);
                if (value != 0) break;
                write(kSq1, 0x83);
                write(static_cast<std::uint16_t>(kSq1 + 1), 0x94);
                s(0x07CA, 0x94);
            }
            const auto [len, idx] = alternateLength(value);
            (void)idx;
            s(0x07B6, len);
            if (r(0x00F1) == 0) {
                std::uint8_t a = 0, x = 0, y = 0;
                setFrequency(write, kSq1, static_cast<std::uint8_t>(value & 0x3E), a, x, y);
                if (a != 0) {
                    a = controlSeed();
                    x = 0x82;
                    y = 0x7F;
                }
                s(0x07B7, a);
                write(static_cast<std::uint16_t>(kSq1 + 1), y);
                write(kSq1, x);
            }
        }
        if (r(0x00F1) == 0) {
            if (!(r(0x07B1) & 0x91)) {
                const std::uint8_t y = r(0x07B7);
                if (y != 0) dec(0x07B7);
                write(kSq1, envelope(y));
            }
            const std::uint8_t sweep = r(0x07CA);
            write(static_cast<std::uint16_t>(kSq1 + 1), sweep != 0 ? sweep : 0x7F);
        }
    }

    if (dec(0x07B9) == 0) {
        std::uint8_t offset = r(0x00F9);
        s(0x00F9, static_cast<std::uint8_t>(offset + 1));
        std::uint8_t value = musicByte(offset);
        if (value & 0x80) {
            const auto [len, idx] = length(value);
            (void)idx;
            s(0x07B8, len);
            write(kTri, 0x1F);
            offset = r(0x00F9);
            s(0x00F9, static_cast<std::uint8_t>(offset + 1));
            value = musicByte(offset);
        }
        if (value != 0) {
            std::uint8_t h = 0, x = 0, y = 0;
            setFrequency(write, kTri, value, h, x, y);
            const std::uint8_t len = r(0x07B8);
            s(0x07B9, len);
            const bool sustained = ((r(0x07B1) & 0x6E) != 0) || ((r(0x00F4) & 0x0A) != 0);
            if (sustained) {
                write(kTri, len >= 0x12 ? 0xFF : ((r(0x07B1) & 0x08) ? 0x0F : 0x1F));
            }
        } else {
            write(kTri, 0);
        }
    }

    if ((r(0x00F4) & 0xF3) != 0 && dec(0x07BA) == 0) {
        std::uint8_t value = 0;
        while (true) {
            const std::uint8_t offset = r(0x07B0);
            s(0x07B0, static_cast<std::uint8_t>(offset + 1));
            value = musicByte(offset);
            if (value != 0) break;
            s(0x07B0, r(0x07C1));
        }
        auto [len, y] = alternateLength(value);
        s(0x07BA, len);
        const std::uint8_t beat = static_cast<std::uint8_t>(value & 0x3E);
        std::uint8_t a = 0x10;
        std::uint8_t x = value;
        if (beat == 0x30) {
            a = 0x1C;
            x = 0x03;
            y = 0x58;
        } else if (beat == 0x20) {
            a = 0x1C;
            x = 0x0C;
            y = 0x18;
        } else if (beat & 0x10) {
            a = 0x1C;
            x = 0x03;
            y = 0x18;
        }
        write(kNoise, a);
        write(static_cast<std::uint16_t>(kNoise + 2), x);
        write(static_cast<std::uint16_t>(kNoise + 3), y);
    }
}

template <typename WriteFn>
void SmbSoundEngine::stepFrameImpl(WriteFn&& write, std::uint8_t operMode) {
    if (pendingSilenceAll_) {
        pendingSilenceAll_ = false;
        write(kStatus, 0x00);
        write(kDac, 0x00);
        return;
    }
    if (operMode == 0) {
        write(kStatus, 0x00);
        return;
    }
    write(kFrameCounter, 0xFF);
    write(kStatus, 0x0F);

    if (!handlePauseSound(write)) {
        handleSquare1Sfx(write);
        handleSquare2Sfx(write);
        handleNoiseSfx(write);
        handleMusic(write);
        s(0x00FB, 0);
        s(0x00FC, 0);
    }
    s(0x00FF, 0);
    s(0x00FE, 0);
    s(0x00FD, 0);
    s(0x00FA, 0);

    const std::uint8_t oldDac = r(0x07C0);
    if (r(0x00F4) & 3) {
        inc(0x07C0);
        if (oldDac >= 0x30) {
            dec(0x07C0);
        }
    } else if (oldDac != 0) {
        dec(0x07C0);
    }
    write(kDac, oldDac);
}

void SmbSoundEngine::stepFrame(const std::function<void(std::uint16_t, std::uint8_t)>& writeReg,
                               std::uint8_t operMode) {
    stepFrameImpl(writeReg, operMode);
}

void SmbSoundEngine::stepFrame(Apu2A03& apu, std::uint8_t operMode,
                               std::vector<ApuRegWrite>* trace) {
    stepFrameImpl(
        [&apu, trace](std::uint16_t addr, std::uint8_t val) {
            apu.writeRegister(addr, val);
            if (trace) trace->push_back(ApuRegWrite{addr, val});
        },
        operMode);
}

}  // namespace mario::audio
