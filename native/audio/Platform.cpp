#include "Platform.h"

#include <windows.h>

#include <algorithm>

namespace mario::platform {

struct PlatformController::XInputStateAbi {
    std::uint32_t dwPacketNumber;
    struct {
        std::uint16_t wButtons;
        std::uint8_t bLeftTrigger;
        std::uint8_t bRightTrigger;
        std::int16_t sThumbLX;
        std::int16_t sThumbLY;
        std::int16_t sThumbRX;
        std::int16_t sThumbRY;
    } Gamepad;
};

std::uint8_t mapXInputToNesMask(const RawXInputGamepad& pad, int deadzone) noexcept {
    const int dz = (std::max)(0, deadzone);
    std::uint8_t mask = 0;
    if (pad.buttons & kXInputA) mask |= kNesButtonA;
    if (pad.buttons & (kXInputX | kXInputB)) mask |= kNesButtonB;
    if (pad.buttons & kXInputBack) mask |= kNesButtonSelect;
    if (pad.buttons & kXInputStart) mask |= kNesButtonStart;
    if ((pad.buttons & kXInputDpadUp) || static_cast<int>(pad.thumbLY) > dz)
        mask |= kNesButtonUp;
    if ((pad.buttons & kXInputDpadDown) || static_cast<int>(pad.thumbLY) < -dz)
        mask |= kNesButtonDown;
    if ((pad.buttons & kXInputDpadLeft) || static_cast<int>(pad.thumbLX) < -dz)
        mask |= kNesButtonLeft;
    if ((pad.buttons & kXInputDpadRight) || static_cast<int>(pad.thumbLX) > dz)
        mask |= kNesButtonRight;
    return mask;
}

ViewportInfo computeIntegerViewport(int clientW, int clientH, bool isFullscreen) noexcept {
    ViewportInfo vp{};
    vp.clientW = clientW;
    vp.clientH = clientH;
    vp.isFullscreen = isFullscreen;
    if (clientW <= 0 || clientH <= 0) {
        vp.scale = 1;
        vp.offsetX = 0;
        vp.offsetY = 0;
        return vp;
    }
    const int scaleX = clientW / kLogicalWidth;
    const int scaleY = clientH / kLogicalHeight;
    vp.scale = (std::max)(1, (std::min)(scaleX, scaleY));
    vp.offsetX = (std::max)(0, (clientW - kLogicalWidth * vp.scale) / 2);
    vp.offsetY = (std::max)(0, (clientH - kLogicalHeight * vp.scale) / 2);
    return vp;
}

namespace {

struct WindowSearchState {
    DWORD pid = 0;
    HWND visibleMatch = nullptr;
    HWND anyMatch = nullptr;
};

BOOL CALLBACK findSdlAppWindowProc(HWND hwnd, LPARAM lparam) noexcept {
    auto* state = reinterpret_cast<WindowSearchState*>(lparam);
    DWORD windowPid = 0;
    GetWindowThreadProcessId(hwnd, &windowPid);
    if (windowPid != state->pid) return TRUE;
    wchar_t className[64]{};
    const int len = GetClassNameW(hwnd, className, static_cast<int>(std::size(className)));
    if (len != 7 || wcscmp(className, L"SDL_app") != 0) return TRUE;
    if (!state->anyMatch) state->anyMatch = hwnd;
    if (IsWindowVisible(hwnd)) {
        state->visibleMatch = hwnd;
        return FALSE;
    }
    return TRUE;
}

HWND findProcessSdlWindow() noexcept {
    WindowSearchState state{};
    state.pid = GetCurrentProcessId();
    EnumWindows(&findSdlAppWindowProc, reinterpret_cast<LPARAM>(&state));
    return state.visibleMatch ? state.visibleMatch : state.anyMatch;
}

}  // namespace

PlatformController::~PlatformController() {
    if (xinputModule_) {
        FreeLibrary(static_cast<HMODULE>(xinputModule_));
        xinputModule_ = nullptr;
    }
    xinputGetState_ = nullptr;
}

void PlatformController::ensureXInputLoaded() noexcept {
    static_assert(sizeof(XInputStateAbi) == 16,
                  "XInputStateAbi must match Win32 XINPUT_STATE ABI");
    if (xinputLoaded_) return;
    xinputLoaded_ = true;
    static constexpr const wchar_t* kDlls[] = {
        L"xinput1_4.dll",
        L"xinput9_1_0.dll",
        L"xinput1_3.dll",
    };
    for (const wchar_t* dllName : kDlls) {
        HMODULE mod = LoadLibraryW(dllName);
        if (!mod) continue;
        auto* proc = reinterpret_cast<XInputGetStateFn>(GetProcAddress(mod, "XInputGetState"));
        if (proc) {
            xinputModule_ = mod;
            xinputGetState_ = proc;
            return;
        }
        FreeLibrary(mod);
    }
}

int PlatformController::pollXInput(int index) noexcept {
    if (index < 0 || index > 3) return 0;
    ensureXInputLoaded();
    if (!xinputGetState_) return 0;
    XInputStateAbi state{};
    if (xinputGetState_(static_cast<DWORD>(index), &state) != ERROR_SUCCESS) return 0;
    RawXInputGamepad raw{};
    raw.buttons = state.Gamepad.wButtons;
    raw.thumbLX = state.Gamepad.sThumbLX;
    raw.thumbLY = state.Gamepad.sThumbLY;
    return static_cast<int>(mapXInputToNesMask(raw, kXInputLeftThumbDeadzone));
}

bool PlatformController::isXInputConnected(int index) noexcept {
    if (index < 0 || index > 3) return false;
    ensureXInputLoaded();
    if (!xinputGetState_) return false;
    XInputStateAbi state{};
    return xinputGetState_(static_cast<DWORD>(index), &state) == ERROR_SUCCESS;
}

int PlatformController::connectedXInputCount() noexcept {
    ensureXInputLoaded();
    if (!xinputGetState_) return 0;
    int count = 0;
    for (DWORD i = 0; i < 4; ++i) {
        XInputStateAbi state{};
        if (xinputGetState_(i, &state) == ERROR_SUCCESS) ++count;
    }
    return count;
}

ViewportInfo PlatformController::setWindowedScale(int scale) noexcept {
    const int clamped = (std::clamp)(scale, kMinWindowedScale, kMaxWindowedScale);
    windowedScale_ = clamped;
    HWND hwnd = findProcessSdlWindow();
    if (!hwnd) {
        isFullscreen_ = false;
        return computeIntegerViewport(kLogicalWidth * clamped, kLogicalHeight * clamped, false);
    }
    if (isFullscreen_) {
        if (hasSavedWindowed_) {
            SetWindowLongPtrW(hwnd, GWL_STYLE, static_cast<LONG_PTR>(savedStyle_) | WS_VISIBLE);
            SetWindowLongPtrW(hwnd, GWL_EXSTYLE, static_cast<LONG_PTR>(savedExStyle_));
        } else {
            LONG_PTR style = GetWindowLongPtrW(hwnd, GWL_STYLE);
            style = (style & ~static_cast<LONG_PTR>(WS_POPUP)) | WS_OVERLAPPEDWINDOW | WS_VISIBLE;
            SetWindowLongPtrW(hwnd, GWL_STYLE, style);
        }
        isFullscreen_ = false;
    }

    const DWORD style = static_cast<DWORD>(GetWindowLongPtrW(hwnd, GWL_STYLE));
    const DWORD exStyle = static_cast<DWORD>(GetWindowLongPtrW(hwnd, GWL_EXSTYLE));
    RECT rect{0, 0, kLogicalWidth * clamped, kLogicalHeight * clamped};
    AdjustWindowRectEx(&rect, style, FALSE, exStyle);
    const int outerW = rect.right - rect.left;
    const int outerH = rect.bottom - rect.top;

    int x = 0;
    int y = 0;
    MONITORINFO mi{};
    mi.cbSize = sizeof(mi);
    HMONITOR monitor = MonitorFromWindow(hwnd, MONITOR_DEFAULTTONEAREST);
    if (monitor && GetMonitorInfoW(monitor, &mi)) {
        const int workW = mi.rcWork.right - mi.rcWork.left;
        const int workH = mi.rcWork.bottom - mi.rcWork.top;
        x = mi.rcWork.left + (workW - outerW) / 2;
        y = mi.rcWork.top + (workH - outerH) / 2;
        if (x < mi.rcWork.left) x = mi.rcWork.left;
        if (y < mi.rcWork.top) y = mi.rcWork.top;
    } else {
        RECT cur{};
        if (GetWindowRect(hwnd, &cur)) {
            x = cur.left;
            y = cur.top;
        }
    }

    // Never call SetForegroundWindow; keep SWP_NOZORDER | SWP_NOACTIVATE.
    // SWP_NOSENDCHANGING prevents SDL's non-resizable WM_GETMINMAXINFO clamp
    // from rejecting explicit integer-scale window size changes.
    SetWindowPos(hwnd, nullptr, x, y, outerW, outerH,
                 SWP_NOZORDER | SWP_NOACTIVATE | SWP_FRAMECHANGED | SWP_NOSENDCHANGING);

    RECT client{};
    if (GetClientRect(hwnd, &client) && client.right > client.left && client.bottom > client.top) {
        return computeIntegerViewport(client.right - client.left, client.bottom - client.top, false);
    }
    return computeIntegerViewport(kLogicalWidth * clamped, kLogicalHeight * clamped, false);
}

ViewportInfo PlatformController::setBorderlessFullscreen(bool enabled) noexcept {
    HWND hwnd = findProcessSdlWindow();
    if (!hwnd) {
        isFullscreen_ = false;
        return computeIntegerViewport(kLogicalWidth * windowedScale_,
                                      kLogicalHeight * windowedScale_, false);
    }
    if (enabled == isFullscreen_) {
        return queryViewport();
    }

    if (enabled) {
        savedStyle_ = static_cast<std::intptr_t>(GetWindowLongPtrW(hwnd, GWL_STYLE));
        savedExStyle_ = static_cast<std::intptr_t>(GetWindowLongPtrW(hwnd, GWL_EXSTYLE));
        WINDOWPLACEMENT placement{};
        placement.length = sizeof(placement);
        RECT savedRect{};
        if (GetWindowRect(hwnd, &savedRect)) {
            savedWindowLeft_ = savedRect.left;
            savedWindowTop_ = savedRect.top;
            savedWindowWidth_ = savedRect.right - savedRect.left;
            savedWindowHeight_ = savedRect.bottom - savedRect.top;
        } else if (GetWindowPlacement(hwnd, &placement)) {
            savedWindowLeft_ = placement.rcNormalPosition.left;
            savedWindowTop_ = placement.rcNormalPosition.top;
            savedWindowWidth_ = placement.rcNormalPosition.right - placement.rcNormalPosition.left;
            savedWindowHeight_ = placement.rcNormalPosition.bottom - placement.rcNormalPosition.top;
        }
        hasSavedWindowed_ = true;

        MONITORINFO mi{};
        mi.cbSize = sizeof(mi);
        HMONITOR monitor = MonitorFromWindow(hwnd, MONITOR_DEFAULTTONEAREST);
        if (!monitor || !GetMonitorInfoW(monitor, &mi)) {
            return queryViewport();
        }
        const int monX = mi.rcMonitor.left;
        const int monY = mi.rcMonitor.top;
        const int monW = mi.rcMonitor.right - mi.rcMonitor.left;
        const int monH = mi.rcMonitor.bottom - mi.rcMonitor.top;

        const LONG_PTR popupStyle =
            (static_cast<LONG_PTR>(savedStyle_) & ~static_cast<LONG_PTR>(WS_OVERLAPPEDWINDOW)) |
            WS_POPUP | WS_VISIBLE;
        const LONG_PTR cleanExStyle =
            static_cast<LONG_PTR>(savedExStyle_) &
            ~static_cast<LONG_PTR>(WS_EX_DLGMODALFRAME | WS_EX_CLIENTEDGE |
                                   WS_EX_STATICEDGE | WS_EX_WINDOWEDGE);
        SetWindowLongPtrW(hwnd, GWL_STYLE, popupStyle);
        SetWindowLongPtrW(hwnd, GWL_EXSTYLE, cleanExStyle);
        SetWindowPos(hwnd, nullptr, monX, monY, monW, monH,
                     SWP_NOZORDER | SWP_NOACTIVATE | SWP_FRAMECHANGED | SWP_NOSENDCHANGING);
        isFullscreen_ = true;
    } else {
        if (hasSavedWindowed_) {
            SetWindowLongPtrW(hwnd, GWL_STYLE, static_cast<LONG_PTR>(savedStyle_) | WS_VISIBLE);
            SetWindowLongPtrW(hwnd, GWL_EXSTYLE, static_cast<LONG_PTR>(savedExStyle_));
            if (savedWindowWidth_ > 0 && savedWindowHeight_ > 0) {
                SetWindowPos(hwnd, nullptr, savedWindowLeft_, savedWindowTop_,
                             savedWindowWidth_, savedWindowHeight_,
                             SWP_NOZORDER | SWP_NOACTIVATE | SWP_FRAMECHANGED | SWP_NOSENDCHANGING);
            } else {
                isFullscreen_ = false;
                return setWindowedScale(windowedScale_);
            }
        } else {
            isFullscreen_ = false;
            return setWindowedScale(windowedScale_);
        }
        isFullscreen_ = false;
    }

    return queryViewport();
}

ViewportInfo PlatformController::toggleBorderlessFullscreen() noexcept {
    return setBorderlessFullscreen(!isFullscreen_);
}

ViewportInfo PlatformController::queryViewport() noexcept {
    HWND hwnd = findProcessSdlWindow();
    if (!hwnd) {
        return computeIntegerViewport(kLogicalWidth * windowedScale_,
                                      kLogicalHeight * windowedScale_, false);
    }
    RECT client{};
    if (!GetClientRect(hwnd, &client) || client.right <= client.left || client.bottom <= client.top) {
        return computeIntegerViewport(kLogicalWidth * windowedScale_,
                                      kLogicalHeight * windowedScale_, isFullscreen_);
    }
    return computeIntegerViewport(client.right - client.left, client.bottom - client.top,
                                  isFullscreen_);
}

}  // namespace mario::platform
