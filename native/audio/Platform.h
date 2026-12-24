#pragma once

#include <cstdint>

namespace mario::platform {

inline constexpr int kLogicalWidth = 256;
inline constexpr int kLogicalHeight = 240;
inline constexpr int kDefaultScale = 3;
inline constexpr int kMinWindowedScale = 1;
inline constexpr int kMaxWindowedScale = 4;

// NES controller bit order matching scripts/parity.nut:
// A, B, Select, Start, Up, Down, Left, Right.
inline constexpr std::uint8_t kNesButtonA = 0x01;
inline constexpr std::uint8_t kNesButtonB = 0x02;
inline constexpr std::uint8_t kNesButtonSelect = 0x04;
inline constexpr std::uint8_t kNesButtonStart = 0x08;
inline constexpr std::uint8_t kNesButtonUp = 0x10;
inline constexpr std::uint8_t kNesButtonDown = 0x20;
inline constexpr std::uint8_t kNesButtonLeft = 0x40;
inline constexpr std::uint8_t kNesButtonRight = 0x80;

// Standard XInput button bits and left-thumbstick deadzone.
inline constexpr std::uint16_t kXInputDpadUp = 0x0001;
inline constexpr std::uint16_t kXInputDpadDown = 0x0002;
inline constexpr std::uint16_t kXInputDpadLeft = 0x0004;
inline constexpr std::uint16_t kXInputDpadRight = 0x0008;
inline constexpr std::uint16_t kXInputStart = 0x0010;
inline constexpr std::uint16_t kXInputBack = 0x0020;
inline constexpr std::uint16_t kXInputA = 0x1000;
inline constexpr std::uint16_t kXInputB = 0x2000;
inline constexpr std::uint16_t kXInputX = 0x4000;
inline constexpr int kXInputLeftThumbDeadzone = 7849;

struct RawXInputGamepad {
    std::uint16_t buttons = 0;
    std::int16_t thumbLX = 0;
    std::int16_t thumbLY = 0;
};

struct ViewportInfo {
    int clientW = kLogicalWidth * kDefaultScale;
    int clientH = kLogicalHeight * kDefaultScale;
    int scale = kDefaultScale;
    int offsetX = 0;
    int offsetY = 0;
    bool isFullscreen = false;

    bool operator==(const ViewportInfo&) const = default;
};

// Pure testable mappers.
std::uint8_t mapXInputToNesMask(const RawXInputGamepad& pad,
                                int deadzone = kXInputLeftThumbDeadzone) noexcept;
ViewportInfo computeIntegerViewport(int clientW, int clientH, bool isFullscreen = false) noexcept;

// Runtime Win32 platform controller: dynamic XInput polling and non-activating
// SDL_app window scale / borderless fullscreen management.
class PlatformController {
public:
    PlatformController() = default;
    ~PlatformController();

    PlatformController(const PlatformController&) = delete;
    PlatformController& operator=(const PlatformController&) = delete;

    // Dynamic XInput polling (slots 0..3). Safe no-op returning 0 if XInput is absent.
    int pollXInput(int index) noexcept;
    bool isXInputConnected(int index) noexcept;
    int connectedXInputCount() noexcept;

    // Win32 SDL_app window scaling and borderless fullscreen.
    // Safe no-op under --no-window; NEVER calls SetForegroundWindow.
    ViewportInfo setWindowedScale(int scale) noexcept;
    ViewportInfo setBorderlessFullscreen(bool enabled) noexcept;
    ViewportInfo toggleBorderlessFullscreen() noexcept;
    ViewportInfo queryViewport() noexcept;

private:
    struct XInputStateAbi;
    using XInputGetStateFn = unsigned long(__stdcall*)(unsigned long, XInputStateAbi*);

    void ensureXInputLoaded() noexcept;

    bool xinputLoaded_ = false;
    void* xinputModule_ = nullptr;
    XInputGetStateFn xinputGetState_ = nullptr;

    bool isFullscreen_ = false;
    bool hasSavedWindowed_ = false;
    int windowedScale_ = kDefaultScale;
    std::intptr_t savedStyle_ = 0;
    std::intptr_t savedExStyle_ = 0;
    int savedWindowLeft_ = 0;
    int savedWindowTop_ = 0;
    int savedWindowWidth_ = 0;
    int savedWindowHeight_ = 0;
};

}  // namespace mario::platform
