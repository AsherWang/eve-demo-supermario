"""Prevent EVEngine test windows from stealing foreground focus on Windows.

EVEngine's windowed runtime creates an ``SDL_app`` window during boot and shows
it via Win32 ``ShowWindow(hwnd, SW_SHOW)``. Minimizing the window breaks Vulkan
swapchain capture (0x0 extent / inactive surface), so this helper instead:

1. Launches child processes with ``VK_LOADER_LAYERS_DISABLE=~implicit~`` if
   unset (avoiding known implicit Vulkan layer init failures) and
   ``STARTUPINFO(STARTF_USESHOWWINDOW, SW_SHOWNOACTIVATE)``.
2. On Windows (unless ``SMB_ALLOW_WINDOW_FOCUS=1``), creates a dedicated hidden
   Win32 desktop (``CreateDesktopW``) and launches the child on it via
   ``CreateProcessW`` with ``STARTUPINFOW.lpDesktop``. Because the child's
   ``SDL_app`` window lives on an isolated non-active desktop, it has a full
   non-minimized Vulkan swapchain for ``gfx.saveFramePng`` while being
   kernel-incapable of stealing foreground focus or flashing on screen.
3. If hidden desktop creation is unavailable (or caller uses ``subprocess.PIPE``),
   falls back to ``subprocess.Popen`` + ``WindowFocusGuard`` (best-effort
   ``LockSetForegroundWindow(LSFW_LOCK)`` + ``SetWinEventHook`` + 2ms
   ``EnumWindows`` poller that adds ``WS_EX_NOACTIVATE | WS_EX_TOOLWINDOW`` to
   ``GWL_EXSTYLE`` and keeps ``SDL_app`` at ``HWND_BOTTOM`` with
   ``SWP_NOSIZE | SWP_NOACTIVATE | SWP_NOOWNERZORDER | SWP_ASYNCWINDOWPOS``).
"""
from __future__ import annotations

from contextlib import contextmanager
import ctypes
import os
from pathlib import Path
import subprocess
_REAL_SUBPROCESS_POPEN = subprocess.Popen
import sys
import threading
import time
from typing import Any, Callable, Iterator, Mapping, Sequence
import uuid

ALLOW_FOCUS_ENV = "SMB_ALLOW_WINDOW_FOCUS"
VK_LAYERS_ENV = "VK_LOADER_LAYERS_DISABLE"
DEFAULT_VK_LAYERS_DISABLE = "~implicit~"

SW_SHOWNOACTIVATE = 4
GWL_EXSTYLE = -20
WS_EX_TOOLWINDOW = 0x00000080
WS_EX_NOACTIVATE = 0x08000000
NO_FOCUS_EXSTYLE = WS_EX_NOACTIVATE | WS_EX_TOOLWINDOW

HWND_BOTTOM = 1
SWP_NOSIZE = 0x0001
SWP_NOMOVE = 0x0002
SWP_NOACTIVATE = 0x0010
SWP_FRAMECHANGED = 0x0020
SWP_NOOWNERZORDER = 0x0200
SWP_ASYNCWINDOWPOS = 0x4000

LSFW_LOCK = 1
LSFW_UNLOCK = 2

EVENT_OBJECT_CREATE = 0x8000
EVENT_OBJECT_SHOW = 0x8002
WINEVENT_OUTOFCONTEXT = 0x0000
WINEVENT_SKIPOWNPROCESS = 0x0002
OBJID_WINDOW = 0
CHILDID_SELF = 0
PM_REMOVE = 0x0001
QS_ALLINPUT = 0x04FF
TH32CS_SNAPPROCESS = 0x00000002

DESKTOP_GENERIC_ALL = 0x10000000
STARTF_USESHOWWINDOW = 0x00000001
STARTF_USESTDHANDLES = 0x00000100
CREATE_UNICODE_ENVIRONMENT = 0x00000400
DUPLICATE_SAME_ACCESS = 0x00000002
STD_INPUT_HANDLE = -10
STD_OUTPUT_HANDLE = -11
STD_ERROR_HANDLE = -12
WAIT_OBJECT_0 = 0x00000000
WAIT_TIMEOUT = 0x00000102
INFINITE = 0xFFFFFFFF

DEFAULT_TARGET_CLASSES = ("SDL_app",)
DEFAULT_OFFSCREEN_POS: tuple[int, int] | None = (-3200, -3200)
DEFAULT_POLL_INTERVAL = 0.002


def no_focus_enabled(
    env: Mapping[str, str] | None = None,
    *,
    platform: str | None = None,
) -> bool:
    """Return True when the Windows no-focus guard should be active."""
    active_platform = sys.platform if platform is None else platform
    if active_platform != "win32":
        return False
    source_env = os.environ if env is None else env
    raw = str(source_env.get(ALLOW_FOCUS_ENV, "")).strip().lower()
    return raw not in {"1", "true", "yes", "on"}


def build_child_env(env: Mapping[str, str] | None = None) -> dict[str, str]:
    """Return a child environment with VK_LOADER_LAYERS_DISABLE set if unset."""
    merged = dict(os.environ if env is None else env)
    if not merged.get(VK_LAYERS_ENV):
        merged[VK_LAYERS_ENV] = DEFAULT_VK_LAYERS_DISABLE
    return merged


def build_startupinfo(
    *,
    no_focus: bool = True,
    base: Any = None,
    platform: str | None = None,
) -> Any:
    """Build a Windows STARTUPINFO requesting SW_SHOWNOACTIVATE."""
    active_platform = sys.platform if platform is None else platform
    if active_platform != "win32" or not no_focus:
        return base
    info = base if base is not None else subprocess.STARTUPINFO()
    info.dwFlags |= subprocess.STARTF_USESHOWWINDOW
    info.wShowWindow = SW_SHOWNOACTIVATE
    return info


def prepare_popen_kwargs(
    popen_kwargs: Mapping[str, Any] | None = None,
    *,
    platform: str | None = None,
) -> tuple[dict[str, Any], bool]:
    """Prepare Popen kwargs with child env and no-focus STARTUPINFO."""
    kwargs = dict(popen_kwargs or {})
    raw_env = kwargs.get("env")
    check_env = os.environ if raw_env is None else raw_env
    enabled = no_focus_enabled(check_env, platform=platform)
    kwargs["env"] = build_child_env(raw_env)
    if enabled:
        kwargs["startupinfo"] = build_startupinfo(
            no_focus=True,
            base=kwargs.get("startupinfo"),
            platform=platform,
        )
    return kwargs, enabled


class _Win32Backend:
    """Thin ctypes wrapper over Win32 APIs used by WindowFocusGuard."""

    def __init__(self) -> None:
        from ctypes import wintypes as wt

        self._wt = wt
        self._user32 = ctypes.WinDLL("user32", use_last_error=True)
        self._kernel32 = ctypes.WinDLL("kernel32", use_last_error=True)
        self._winmm = ctypes.WinDLL("winmm", use_last_error=True)

        class _ProcessEntry(ctypes.Structure):
            _fields_ = [
                ("dwSize", wt.DWORD),
                ("cntUsage", wt.DWORD),
                ("pid", wt.DWORD),
                ("heap", ctypes.c_size_t),
                ("module", wt.DWORD),
                ("threads", wt.DWORD),
                ("parent", wt.DWORD),
                ("priority", wt.LONG),
                ("flags", wt.DWORD),
                ("exe", wt.WCHAR * 260),
            ]

        self._process_entry_cls = _ProcessEntry
        self._enum_proc_type = ctypes.WINFUNCTYPE(wt.BOOL, wt.HWND, wt.LPARAM)
        self._win_event_proc_type = ctypes.WINFUNCTYPE(
            None,
            wt.HANDLE,
            wt.DWORD,
            wt.HWND,
            wt.LONG,
            wt.LONG,
            wt.DWORD,
            wt.DWORD,
        )

        self._kernel32.CreateToolhelp32Snapshot.argtypes = [wt.DWORD, wt.DWORD]
        self._kernel32.CreateToolhelp32Snapshot.restype = wt.HANDLE
        self._kernel32.Process32FirstW.argtypes = [wt.HANDLE, ctypes.POINTER(_ProcessEntry)]
        self._kernel32.Process32FirstW.restype = wt.BOOL
        self._kernel32.Process32NextW.argtypes = [wt.HANDLE, ctypes.POINTER(_ProcessEntry)]
        self._kernel32.Process32NextW.restype = wt.BOOL
        self._kernel32.CloseHandle.argtypes = [wt.HANDLE]
        self._kernel32.CloseHandle.restype = wt.BOOL

        self._user32.EnumWindows.argtypes = [self._enum_proc_type, wt.LPARAM]
        self._user32.EnumWindows.restype = wt.BOOL
        self._user32.GetWindowThreadProcessId.argtypes = [wt.HWND, ctypes.POINTER(wt.DWORD)]
        self._user32.GetWindowThreadProcessId.restype = wt.DWORD
        self._user32.GetClassNameW.argtypes = [wt.HWND, wt.LPWSTR, ctypes.c_int]
        self._user32.GetClassNameW.restype = ctypes.c_int
        self._user32.IsWindow.argtypes = [wt.HWND]
        self._user32.IsWindow.restype = wt.BOOL
        self._user32.IsWindowVisible.argtypes = [wt.HWND]
        self._user32.IsWindowVisible.restype = wt.BOOL
        self._user32.GetWindowRect.argtypes = [wt.HWND, ctypes.POINTER(wt.RECT)]
        self._user32.GetWindowRect.restype = wt.BOOL
        self._user32.GetForegroundWindow.argtypes = []
        self._user32.GetForegroundWindow.restype = wt.HWND

        long_ptr = ctypes.c_ssize_t
        if hasattr(self._user32, "GetWindowLongPtrW"):
            self._get_window_long = self._user32.GetWindowLongPtrW
            self._set_window_long = self._user32.SetWindowLongPtrW
        else:
            self._get_window_long = self._user32.GetWindowLongW
            self._set_window_long = self._user32.SetWindowLongW
        self._get_window_long.argtypes = [wt.HWND, ctypes.c_int]
        self._get_window_long.restype = long_ptr
        self._set_window_long.argtypes = [wt.HWND, ctypes.c_int, long_ptr]
        self._set_window_long.restype = long_ptr

        self._user32.SetWindowPos.argtypes = [
            wt.HWND,
            wt.HWND,
            ctypes.c_int,
            ctypes.c_int,
            ctypes.c_int,
            ctypes.c_int,
            wt.UINT,
        ]
        self._user32.SetWindowPos.restype = wt.BOOL

        self._user32.LockSetForegroundWindow.argtypes = [wt.UINT]
        self._user32.LockSetForegroundWindow.restype = wt.BOOL

        self._user32.SetWinEventHook.argtypes = [
            wt.DWORD,
            wt.DWORD,
            wt.HMODULE,
            self._win_event_proc_type,
            wt.DWORD,
            wt.DWORD,
            wt.DWORD,
        ]
        self._user32.SetWinEventHook.restype = wt.HANDLE
        self._user32.UnhookWinEvent.argtypes = [wt.HANDLE]
        self._user32.UnhookWinEvent.restype = wt.BOOL

        self._user32.PeekMessageW.argtypes = [
            ctypes.POINTER(wt.MSG),
            wt.HWND,
            wt.UINT,
            wt.UINT,
            wt.UINT,
        ]
        self._user32.PeekMessageW.restype = wt.BOOL
        self._user32.DispatchMessageW.argtypes = [ctypes.POINTER(wt.MSG)]
        self._user32.DispatchMessageW.restype = long_ptr
        self._user32.MsgWaitForMultipleObjects.argtypes = [
            wt.DWORD,
            ctypes.c_void_p,
            wt.BOOL,
            wt.DWORD,
            wt.DWORD,
        ]
        self._user32.MsgWaitForMultipleObjects.restype = wt.DWORD
        self._winmm.timeBeginPeriod.argtypes = [wt.UINT]
        self._winmm.timeBeginPeriod.restype = wt.UINT
        self._winmm.timeEndPeriod.argtypes = [wt.UINT]
        self._winmm.timeEndPeriod.restype = wt.UINT

    def lock_set_foreground(self, lock_code: int) -> bool:
        return bool(self._user32.LockSetForegroundWindow(lock_code))

    def descendant_pids(self, root_pid: int) -> set[int]:
        snapshot = self._kernel32.CreateToolhelp32Snapshot(TH32CS_SNAPPROCESS, 0)
        invalid = self._wt.HANDLE(-1).value
        if snapshot == invalid:
            return {root_pid}
        parents: dict[int, int] = {}
        try:
            entry = self._process_entry_cls()
            entry.dwSize = ctypes.sizeof(entry)
            valid = self._kernel32.Process32FirstW(snapshot, ctypes.byref(entry))
            while valid:
                parents[int(entry.pid)] = int(entry.parent)
                valid = self._kernel32.Process32NextW(snapshot, ctypes.byref(entry))
        finally:
            self._kernel32.CloseHandle(snapshot)
        result = {root_pid}
        while True:
            added = {pid for pid, parent in parents.items() if parent in result} - result
            if not added:
                return result
            result.update(added)

    def enum_windows(self) -> list[int]:
        hwnds: list[int] = []

        @self._enum_proc_type
        def _visit(hwnd: int, _lparam: int) -> bool:
            hwnds.append(int(hwnd))
            return True

        self._user32.EnumWindows(_visit, 0)
        return hwnds

    def get_window_pid(self, hwnd: int) -> int:
        pid = self._wt.DWORD()
        self._user32.GetWindowThreadProcessId(hwnd, ctypes.byref(pid))
        return int(pid.value)

    def get_class_name(self, hwnd: int) -> str:
        buf = ctypes.create_unicode_buffer(128)
        length = self._user32.GetClassNameW(hwnd, buf, len(buf))
        return buf.value[:length] if length > 0 else ""

    def is_window(self, hwnd: int) -> bool:
        return bool(self._user32.IsWindow(hwnd))

    def is_window_visible(self, hwnd: int) -> bool:
        return bool(self._user32.IsWindowVisible(hwnd))

    def get_window_rect(self, hwnd: int) -> tuple[int, int, int, int] | None:
        rect = self._wt.RECT()
        if not self._user32.GetWindowRect(hwnd, ctypes.byref(rect)):
            return None
        return (int(rect.left), int(rect.top), int(rect.right), int(rect.bottom))

    def get_foreground_window(self) -> int:
        return int(self._user32.GetForegroundWindow() or 0)

    def get_exstyle(self, hwnd: int) -> int:
        return int(self._get_window_long(hwnd, GWL_EXSTYLE))

    def set_exstyle(self, hwnd: int, exstyle: int) -> int:
        return int(self._set_window_long(hwnd, GWL_EXSTYLE, exstyle))

    def set_window_pos(
        self,
        hwnd: int,
        insert_after: int,
        x: int,
        y: int,
        cx: int,
        cy: int,
        flags: int,
    ) -> bool:
        return bool(self._user32.SetWindowPos(hwnd, insert_after, x, y, cx, cy, flags))

    def install_win_event_hook(
        self,
        callback: Callable[[int, int, int, int], None],
    ) -> tuple[Any, Any]:
        @self._win_event_proc_type
        def _proc(
            _hook: Any,
            event: int,
            hwnd: int,
            id_object: int,
            id_child: int,
            _thread_id: int,
            _time_ms: int,
        ) -> None:
            callback(int(event), int(hwnd or 0), int(id_object), int(id_child))

        hook = self._user32.SetWinEventHook(
            EVENT_OBJECT_CREATE,
            EVENT_OBJECT_SHOW,
            0,
            _proc,
            0,
            0,
            WINEVENT_OUTOFCONTEXT | WINEVENT_SKIPOWNPROCESS,
        )
        return hook, _proc

    def unhook_win_event(self, hook: Any) -> None:
        if hook:
            self._user32.UnhookWinEvent(hook)

    def pump_messages(self) -> None:
        msg = self._wt.MSG()
        while self._user32.PeekMessageW(ctypes.byref(msg), 0, 0, 0, PM_REMOVE):
            self._user32.DispatchMessageW(ctypes.byref(msg))

    def wait_for_messages(self, timeout_ms: int) -> None:
        self._user32.MsgWaitForMultipleObjects(0, None, False, max(1, int(timeout_ms)), QS_ALLINPUT)

    def begin_timer_period(self, period_ms: int = 1) -> bool:
        return int(self._winmm.timeBeginPeriod(period_ms)) == 0

    def end_timer_period(self, period_ms: int = 1) -> None:
        self._winmm.timeEndPeriod(period_ms)


class HiddenDesktopProcess:
    """Popen-compatible Windows process running on a hidden Win32 desktop."""

    def __init__(
        self,
        command: Sequence[str],
        *,
        cwd: str | Path | None = None,
        env: Mapping[str, str] | None = None,
        stdin: Any = None,
        stdout: Any = None,
        stderr: Any = None,
        desktop_name: str | None = None,
    ) -> None:
        from ctypes import wintypes as wt
        import msvcrt

        self.args = list(command)
        self.returncode: int | None = None
        self.pid: int = 0
        self.desktop_name = desktop_name or f"eve_nofocus_{uuid.uuid4().hex[:12]}"
        self._hdesk: int | None = None
        self._hprocess: int | None = None
        self._hthread: int | None = None

        user32 = ctypes.WinDLL("user32", use_last_error=True)
        kernel32 = ctypes.WinDLL("kernel32", use_last_error=True)
        self._user32 = user32
        self._kernel32 = kernel32

        class _StartupInfoW(ctypes.Structure):
            _fields_ = [
                ("cb", wt.DWORD),
                ("lpReserved", wt.LPWSTR),
                ("lpDesktop", wt.LPWSTR),
                ("lpTitle", wt.LPWSTR),
                ("dwX", wt.DWORD),
                ("dwY", wt.DWORD),
                ("dwXSize", wt.DWORD),
                ("dwYSize", wt.DWORD),
                ("dwXCountChars", wt.DWORD),
                ("dwYCountChars", wt.DWORD),
                ("dwFillAttribute", wt.DWORD),
                ("dwFlags", wt.DWORD),
                ("wShowWindow", wt.WORD),
                ("cbReserved2", wt.WORD),
                ("lpReserved2", ctypes.c_void_p),
                ("hStdInput", wt.HANDLE),
                ("hStdOutput", wt.HANDLE),
                ("hStdError", wt.HANDLE),
            ]

        class _ProcessInformation(ctypes.Structure):
            _fields_ = [
                ("hProcess", wt.HANDLE),
                ("hThread", wt.HANDLE),
                ("dwProcessId", wt.DWORD),
                ("dwThreadId", wt.DWORD),
            ]

        user32.CreateDesktopW.argtypes = [
            wt.LPCWSTR, wt.LPCWSTR, ctypes.c_void_p, wt.DWORD, wt.DWORD, ctypes.c_void_p
        ]
        user32.CreateDesktopW.restype = wt.HANDLE
        user32.CloseDesktop.argtypes = [wt.HANDLE]
        user32.CloseDesktop.restype = wt.BOOL

        kernel32.GetCurrentProcess.argtypes = []
        kernel32.GetCurrentProcess.restype = wt.HANDLE
        kernel32.GetStdHandle.argtypes = [wt.DWORD]
        kernel32.GetStdHandle.restype = wt.HANDLE
        kernel32.DuplicateHandle.argtypes = [
            wt.HANDLE, wt.HANDLE, wt.HANDLE, ctypes.POINTER(wt.HANDLE),
            wt.DWORD, wt.BOOL, wt.DWORD,
        ]
        kernel32.DuplicateHandle.restype = wt.BOOL
        kernel32.CreateProcessW.argtypes = [
            wt.LPCWSTR, wt.LPWSTR, ctypes.c_void_p, ctypes.c_void_p, wt.BOOL,
            wt.DWORD, ctypes.c_void_p, wt.LPCWSTR,
            ctypes.POINTER(_StartupInfoW), ctypes.POINTER(_ProcessInformation),
        ]
        kernel32.CreateProcessW.restype = wt.BOOL
        kernel32.WaitForSingleObject.argtypes = [wt.HANDLE, wt.DWORD]
        kernel32.WaitForSingleObject.restype = wt.DWORD
        kernel32.GetExitCodeProcess.argtypes = [wt.HANDLE, ctypes.POINTER(wt.DWORD)]
        kernel32.GetExitCodeProcess.restype = wt.BOOL
        kernel32.TerminateProcess.argtypes = [wt.HANDLE, wt.UINT]
        kernel32.TerminateProcess.restype = wt.BOOL
        kernel32.CloseHandle.argtypes = [wt.HANDLE]
        kernel32.CloseHandle.restype = wt.BOOL

        hdesk = user32.CreateDesktopW(
            self.desktop_name, None, None, 0, DESKTOP_GENERIC_ALL, None
        )
        if not hdesk:
            raise OSError(f"CreateDesktopW failed (err={ctypes.get_last_error()})")
        self._hdesk = int(hdesk)

        cur_proc = kernel32.GetCurrentProcess()
        dup_handles: list[int] = []
        devnull_files: list[Any] = []

        def _make_inheritable(stream: Any, default_std: int, mode: str) -> int:
            if stream is subprocess.DEVNULL:
                f = open(os.devnull, mode)
                devnull_files.append(f)
                raw = msvcrt.get_osfhandle(f.fileno())
            elif stream is None:
                raw = kernel32.GetStdHandle(default_std & 0xFFFFFFFF)
            elif isinstance(stream, int):
                raw = msvcrt.get_osfhandle(stream)
            else:
                stream.flush()
                raw = msvcrt.get_osfhandle(stream.fileno())
            if not raw or raw == wt.HANDLE(-1).value:
                return 0
            dup = wt.HANDLE()
            if not kernel32.DuplicateHandle(
                cur_proc, raw, cur_proc, ctypes.byref(dup), 0, True, DUPLICATE_SAME_ACCESS
            ):
                raise OSError(f"DuplicateHandle failed (err={ctypes.get_last_error()})")
            dup_handles.append(int(dup.value))
            return int(dup.value)

        try:
            h_in = _make_inheritable(stdin, STD_INPUT_HANDLE, "rb")
            h_out = _make_inheritable(stdout, STD_OUTPUT_HANDLE, "wb")
            h_err = (
                h_out
                if stderr is subprocess.STDOUT
                else _make_inheritable(stderr, STD_ERROR_HANDLE, "wb")
            )

            si = _StartupInfoW()
            si.cb = ctypes.sizeof(_StartupInfoW)
            si.lpDesktop = self.desktop_name
            si.dwFlags = STARTF_USESHOWWINDOW | STARTF_USESTDHANDLES
            si.wShowWindow = SW_SHOWNOACTIVATE
            si.hStdInput = h_in
            si.hStdOutput = h_out
            si.hStdError = h_err

            pi = _ProcessInformation()
            cmdline = subprocess.list2cmdline([str(arg) for arg in command])
            cmd_buf = ctypes.create_unicode_buffer(cmdline)
            child_env = build_child_env(env)
            env_block = "\0".join(f"{k}={v}" for k, v in child_env.items()) + "\0\0"
            env_buf = ctypes.create_unicode_buffer(env_block)
            cwd_str = str(Path(cwd)) if cwd is not None else None

            ok = kernel32.CreateProcessW(
                None,
                cmd_buf,
                None,
                None,
                True,
                CREATE_UNICODE_ENVIRONMENT,
                ctypes.byref(env_buf),
                cwd_str,
                ctypes.byref(si),
                ctypes.byref(pi),
            )
            if not ok:
                raise OSError(f"CreateProcessW failed (err={ctypes.get_last_error()})")
            self._hprocess = int(pi.hProcess)
            self._hthread = int(pi.hThread)
            self.pid = int(pi.dwProcessId)
        except Exception:
            self.close()
            raise
        finally:
            for handle in dup_handles:
                kernel32.CloseHandle(handle)
            for f in devnull_files:
                f.close()

    def _read_exit_code(self) -> int:
        from ctypes import wintypes as wt

        code = wt.DWORD()
        if self._hprocess and self._kernel32.GetExitCodeProcess(self._hprocess, ctypes.byref(code)):
            self.returncode = int(code.value)
        elif self.returncode is None:
            self.returncode = 0
        return self.returncode

    def poll(self) -> int | None:
        if self.returncode is not None:
            return self.returncode
        if not self._hprocess:
            return self.returncode
        if self._kernel32.WaitForSingleObject(self._hprocess, 0) == WAIT_OBJECT_0:
            return self._read_exit_code()
        return None

    def wait(self, timeout: float | None = None) -> int:
        if self.returncode is not None:
            return self.returncode
        if not self._hprocess:
            return 0
        timeout_ms = INFINITE if timeout is None else max(0, int(round(timeout * 1000)))
        result = self._kernel32.WaitForSingleObject(self._hprocess, timeout_ms)
        if result == WAIT_TIMEOUT:
            raise subprocess.TimeoutExpired(self.args, timeout)
        return self._read_exit_code()

    def terminate(self) -> None:
        if self.returncode is None and self._hprocess:
            self._kernel32.TerminateProcess(self._hprocess, 1)

    def kill(self) -> None:
        self.terminate()

    def communicate(self, timeout: float | None = None) -> tuple[None, None]:
        self.wait(timeout=timeout)
        return (None, None)

    def close(self) -> None:
        if self._hthread:
            self._kernel32.CloseHandle(self._hthread)
            self._hthread = None
        if self._hprocess:
            self._kernel32.CloseHandle(self._hprocess)
            self._hprocess = None
        if self._hdesk:
            self._user32.CloseDesktop(self._hdesk)
            self._hdesk = None


def _can_use_hidden_desktop(popen_kwargs: Mapping[str, Any]) -> bool:
    """Return True when kwargs are compatible with HiddenDesktopProcess."""
    supported = {"cwd", "env", "stdin", "stdout", "stderr", "text", "encoding", "errors"}
    if not set(popen_kwargs.keys()).issubset(supported):
        return False
    for key in ("stdin", "stdout", "stderr"):
        if popen_kwargs.get(key) is subprocess.PIPE:
            return False
    return True


class WindowFocusGuard:
    """Background Win32 guard keeping target child windows non-activating."""

    def __init__(
        self,
        root_pid: int | None = None,
        *,
        target_classes: Sequence[str] = DEFAULT_TARGET_CLASSES,
        poll_interval: float = DEFAULT_POLL_INTERVAL,
        offscreen_pos: tuple[int, int] | None = DEFAULT_OFFSCREEN_POS,
        enabled: bool | None = None,
        win32: Any | None = None,
    ) -> None:
        self.root_pid = root_pid
        self.target_classes = frozenset(target_classes)
        self.poll_interval = max(0.001, float(poll_interval))
        self.offscreen_pos = offscreen_pos
        self.enabled = no_focus_enabled() if enabled is None else bool(enabled)
        self._win32 = win32
        self._stop_event = threading.Event()
        self._thread: threading.Thread | None = None
        self._pid_lock = threading.Lock()
        self._owned_pids: set[int] = {root_pid} if root_pid is not None else set()
        self._last_pid_refresh = 0.0
        self._seen_visibility: dict[int, bool] = {}
        self.guarded_hwnds: set[int] = set()
        self.apply_count = 0
        self.locked_foreground = False

    def _backend(self) -> Any:
        if self._win32 is None:
            self._win32 = _Win32Backend()
        return self._win32

    def lock_foreground(self) -> bool:
        """Best-effort LockSetForegroundWindow(LSFW_LOCK) before child spawn."""
        if not self.enabled or self.locked_foreground:
            return self.locked_foreground
        try:
            self.locked_foreground = bool(self._backend().lock_set_foreground(LSFW_LOCK))
        except Exception:
            self.locked_foreground = False
        return self.locked_foreground

    def unlock_foreground(self) -> None:
        """Release LockSetForegroundWindow if this guard acquired it."""
        if not self.locked_foreground:
            return
        try:
            self._backend().lock_set_foreground(LSFW_UNLOCK)
        except Exception:
            pass
        finally:
            self.locked_foreground = False

    def attach_pid(self, root_pid: int) -> None:
        with self._pid_lock:
            self.root_pid = root_pid
            self._owned_pids.add(root_pid)
            self._last_pid_refresh = 0.0

    def _refresh_pids(self, *, force: bool = False) -> set[int]:
        now = time.monotonic()
        with self._pid_lock:
            root = self.root_pid
            if root is None:
                return set()
            if not force and (now - self._last_pid_refresh) < 0.02:
                return set(self._owned_pids)
            self._last_pid_refresh = now
        try:
            pids = set(self._backend().descendant_pids(root))
        except Exception:
            pids = {root}
        with self._pid_lock:
            self._owned_pids = pids | {root}
            return set(self._owned_pids)

    def guard_window(self, hwnd: int, *, force_pos: bool = False) -> bool:
        """Apply no-focus extended style and bottom Z-order to a matched HWND."""
        win32 = self._backend()
        if not hwnd or not win32.is_window(hwnd):
            return False

        exstyle = win32.get_exstyle(hwnd)
        style_changed = (exstyle & NO_FOCUS_EXSTYLE) != NO_FOCUS_EXSTYLE
        if style_changed:
            win32.set_exstyle(hwnd, exstyle | NO_FOCUS_EXSTYLE)

        visible = bool(win32.is_window_visible(hwnd))
        prev_visible = self._seen_visibility.get(hwnd)
        self._seen_visibility[hwnd] = visible
        newly_seen = hwnd not in self.guarded_hwnds
        became_visible = visible and prev_visible is not True
        is_foreground = win32.get_foreground_window() == hwnd

        need_move = False
        if self.offscreen_pos is not None:
            rect = win32.get_window_rect(hwnd)
            if rect is None or (rect[0], rect[1]) != self.offscreen_pos:
                need_move = True

        if style_changed or newly_seen or became_visible or is_foreground or need_move or force_pos:
            flags = SWP_NOSIZE | SWP_NOACTIVATE | SWP_NOOWNERZORDER | SWP_ASYNCWINDOWPOS
            if style_changed:
                flags |= SWP_FRAMECHANGED
            if self.offscreen_pos is not None:
                x, y = self.offscreen_pos
            else:
                x, y = 0, 0
                flags |= SWP_NOMOVE
            win32.set_window_pos(hwnd, HWND_BOTTOM, x, y, 0, 0, flags)
            self.guarded_hwnds.add(hwnd)
            self.apply_count += 1
            return True

        self.guarded_hwnds.add(hwnd)
        return False

    def _inspect_hwnd(self, hwnd: int, owned_pids: set[int], *, allow_refresh: bool = False) -> bool:
        if not hwnd:
            return False
        win32 = self._backend()
        pid = win32.get_window_pid(hwnd)
        if pid not in owned_pids:
            if not allow_refresh:
                return False
            owned_pids = self._refresh_pids(force=True)
            if pid not in owned_pids:
                return False
        if self.target_classes:
            cls_name = win32.get_class_name(hwnd)
            if cls_name not in self.target_classes:
                return False
        return self.guard_window(hwnd)

    def poll_once(self, *, force_pid_refresh: bool = False) -> int:
        """Scan all top-level windows once and guard matching target windows."""
        if not self.enabled:
            return 0
        owned_pids = self._refresh_pids(force=force_pid_refresh)
        if not owned_pids:
            return 0
        applied = 0
        for hwnd in self._backend().enum_windows():
            if self._inspect_hwnd(hwnd, owned_pids, allow_refresh=False):
                applied += 1
        return applied

    def _run_loop(self) -> None:
        win32 = self._backend()
        hook = None
        _hook_proc_ref = None

        def _on_win_event(event: int, hwnd: int, id_object: int, id_child: int) -> None:
            if id_object != OBJID_WINDOW or id_child != CHILDID_SELF or not hwnd:
                return
            if event not in (EVENT_OBJECT_CREATE, EVENT_OBJECT_SHOW):
                return
            owned = self._refresh_pids(force=False)
            if not owned:
                return
            try:
                self._inspect_hwnd(hwnd, owned, allow_refresh=True)
            except Exception:
                pass

        try:
            hook, _hook_proc_ref = win32.install_win_event_hook(_on_win_event)
        except Exception:
            hook = None

        timer_raised = False
        try:
            if hasattr(win32, "begin_timer_period"):
                timer_raised = bool(win32.begin_timer_period(1))
        except Exception:
            timer_raised = False

        timeout_ms = max(1, int(round(self.poll_interval * 1000)))
        has_msg_wait = hook is not None and hasattr(win32, "wait_for_messages")
        try:
            first = True
            while not self._stop_event.is_set():
                try:
                    if hook:
                        win32.pump_messages()
                    self.poll_once(force_pid_refresh=first)
                    first = False
                except Exception:
                    pass
                if self._stop_event.is_set():
                    break
                if has_msg_wait:
                    try:
                        win32.wait_for_messages(timeout_ms)
                    except Exception:
                        self._stop_event.wait(self.poll_interval)
                else:
                    self._stop_event.wait(self.poll_interval)
        finally:
            if hook:
                try:
                    win32.unhook_win_event(hook)
                except Exception:
                    pass
            if timer_raised and hasattr(win32, "end_timer_period"):
                try:
                    win32.end_timer_period(1)
                except Exception:
                    pass

    def start(self) -> WindowFocusGuard:
        if not self.enabled:
            return self
        self.lock_foreground()
        if self._thread is not None and self._thread.is_alive():
            return self
        self._stop_event.clear()
        self._thread = threading.Thread(
            target=self._run_loop,
            name="evengine-window-focus-guard",
            daemon=True,
        )
        self._thread.start()
        return self

    def stop(self, timeout: float = 2.0) -> None:
        self._stop_event.set()
        thread = self._thread
        if thread is not None and thread.is_alive():
            thread.join(timeout=timeout)
        self._thread = None
        self.unlock_foreground()

    def __enter__(self) -> WindowFocusGuard:
        return self.start()

    def __exit__(self, *_exc: object) -> None:
        self.stop()


@contextmanager
def guarded_popen(
    command: Sequence[str],
    *,
    target_classes: Sequence[str] = DEFAULT_TARGET_CLASSES,
    offscreen_pos: tuple[int, int] | None = DEFAULT_OFFSCREEN_POS,
    poll_interval: float = DEFAULT_POLL_INTERVAL,
    use_hidden_desktop: bool = True,
    **popen_kwargs: Any,
) -> Iterator[Any]:
    """Spawn a subprocess with no-focus protection and clean up on exit."""
    prepared_kwargs, enabled = prepare_popen_kwargs(popen_kwargs)

    popen_is_patched = subprocess.Popen is not _REAL_SUBPROCESS_POPEN
    if enabled and use_hidden_desktop and not popen_is_patched and sys.platform == "win32" and _can_use_hidden_desktop(popen_kwargs):
        hidden_proc: HiddenDesktopProcess | None = None
        try:
            hidden_proc = HiddenDesktopProcess(
                command,
                cwd=popen_kwargs.get("cwd"),
                env=prepared_kwargs.get("env"),
                stdin=popen_kwargs.get("stdin"),
                stdout=popen_kwargs.get("stdout"),
                stderr=popen_kwargs.get("stderr"),
            )
        except OSError:
            hidden_proc = None
        if hidden_proc is not None:
            try:
                yield hidden_proc
            finally:
                hidden_proc.close()
            return

    guard = WindowFocusGuard(
        target_classes=target_classes,
        offscreen_pos=offscreen_pos,
        poll_interval=poll_interval,
        enabled=enabled and not popen_is_patched,
    )
    if guard.enabled:
        guard.lock_foreground()
    process: subprocess.Popen[Any] | None = None
    try:
        process = subprocess.Popen(command, **prepared_kwargs)
        if guard.enabled and isinstance(getattr(process, "pid", None), int):
            guard.attach_pid(process.pid)
            guard.start()
        yield process
    finally:
        guard.stop()


def run_guarded(
    command: Sequence[str],
    *,
    timeout: float | None = None,
    target_classes: Sequence[str] = DEFAULT_TARGET_CLASSES,
    offscreen_pos: tuple[int, int] | None = DEFAULT_OFFSCREEN_POS,
    poll_interval: float = DEFAULT_POLL_INTERVAL,
    use_hidden_desktop: bool = True,
    **popen_kwargs: Any,
) -> subprocess.CompletedProcess[Any]:
    """Drop-in guarded replacement for subprocess.run() when launching eve.exe."""
    with guarded_popen(
        command,
        target_classes=target_classes,
        offscreen_pos=offscreen_pos,
        poll_interval=poll_interval,
        use_hidden_desktop=use_hidden_desktop,
        **popen_kwargs,
    ) as process:
        try:
            stdout, stderr = process.communicate(timeout=timeout)
        except subprocess.TimeoutExpired:
            process.kill()
            stdout, stderr = process.communicate()
            raise subprocess.TimeoutExpired(command, timeout, output=stdout, stderr=stderr)
        return subprocess.CompletedProcess(command, process.returncode, stdout, stderr)
