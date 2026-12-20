from __future__ import annotations

import os
from pathlib import Path
import subprocess
import sys
import time
import unittest

TOOLS_PARITY = Path(__file__).resolve().parents[2] / "tools" / "parity"
if str(TOOLS_PARITY) not in sys.path:
    sys.path.insert(0, str(TOOLS_PARITY))

import window_guard as wg


class FakeWin32:
    """In-memory fake of _Win32Backend for deterministic unit testing."""

    def __init__(self) -> None:
        self.lock_calls: list[int] = []
        self.lock_result = True
        self.descendants: dict[int, set[int]] = {}
        self.windows: dict[int, dict] = {}
        self.foreground_hwnd = 0
        self.set_pos_calls: list[tuple[int, int, int, int, int, int, int]] = []
        self.set_exstyle_calls: list[tuple[int, int]] = []
        self.hook_callback = None
        self.hook_handle = 0xCAFE
        self.unhook_calls: list[int] = []

    def add_window(
        self,
        hwnd: int,
        *,
        pid: int,
        cls: str = "SDL_app",
        exstyle: int = 0,
        visible: bool = False,
        rect: tuple[int, int, int, int] = (100, 100, 868, 820),
    ) -> None:
        self.windows[hwnd] = {
            "pid": pid,
            "cls": cls,
            "exstyle": exstyle,
            "visible": visible,
            "rect": rect,
        }

    def lock_set_foreground(self, lock_code: int) -> bool:
        self.lock_calls.append(lock_code)
        return self.lock_result

    def descendant_pids(self, root_pid: int) -> set[int]:
        return set(self.descendants.get(root_pid, {root_pid}))

    def enum_windows(self) -> list[int]:
        return list(self.windows.keys())

    def get_window_pid(self, hwnd: int) -> int:
        return self.windows[hwnd]["pid"]

    def get_class_name(self, hwnd: int) -> str:
        return self.windows[hwnd]["cls"]

    def is_window(self, hwnd: int) -> bool:
        return hwnd in self.windows

    def is_window_visible(self, hwnd: int) -> bool:
        return bool(self.windows[hwnd]["visible"])

    def get_window_rect(self, hwnd: int) -> tuple[int, int, int, int] | None:
        return self.windows[hwnd]["rect"]

    def get_foreground_window(self) -> int:
        return self.foreground_hwnd

    def get_exstyle(self, hwnd: int) -> int:
        return self.windows[hwnd]["exstyle"]

    def set_exstyle(self, hwnd: int, exstyle: int) -> int:
        prev = self.windows[hwnd]["exstyle"]
        self.windows[hwnd]["exstyle"] = exstyle
        self.set_exstyle_calls.append((hwnd, exstyle))
        return prev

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
        self.set_pos_calls.append((hwnd, insert_after, x, y, cx, cy, flags))
        if not (flags & wg.SWP_NOMOVE):
            l, t, r, b = self.windows[hwnd]["rect"]
            w, h = r - l, b - t
            self.windows[hwnd]["rect"] = (x, y, x + w, y + h)
        return True

    def install_win_event_hook(self, callback):
        self.hook_callback = callback
        return self.hook_handle, callback

    def unhook_win_event(self, hook) -> None:
        self.unhook_calls.append(hook)

    def pump_messages(self) -> None:
        return None


class WindowGuardTests(unittest.TestCase):
    def test_no_focus_enabled_defaults_and_opt_out(self) -> None:
        self.assertTrue(wg.no_focus_enabled({}, platform="win32"))
        self.assertTrue(wg.no_focus_enabled({wg.ALLOW_FOCUS_ENV: "0"}, platform="win32"))
        self.assertTrue(wg.no_focus_enabled({wg.ALLOW_FOCUS_ENV: "false"}, platform="win32"))
        self.assertFalse(wg.no_focus_enabled({wg.ALLOW_FOCUS_ENV: "1"}, platform="win32"))
        self.assertFalse(wg.no_focus_enabled({wg.ALLOW_FOCUS_ENV: "TRUE"}, platform="win32"))
        self.assertFalse(wg.no_focus_enabled({}, platform="linux"))

    def test_build_child_env_sets_vk_layers_only_when_unset(self) -> None:
        env_default = wg.build_child_env({"PATH": "x"})
        self.assertEqual(env_default[wg.VK_LAYERS_ENV], wg.DEFAULT_VK_LAYERS_DISABLE)

        env_empty = wg.build_child_env({wg.VK_LAYERS_ENV: ""})
        self.assertEqual(env_empty[wg.VK_LAYERS_ENV], wg.DEFAULT_VK_LAYERS_DISABLE)

        env_custom = wg.build_child_env({wg.VK_LAYERS_ENV: "~all~"})
        self.assertEqual(env_custom[wg.VK_LAYERS_ENV], "~all~")

    def test_prepare_popen_kwargs_windows_and_opt_out(self) -> None:
        kwargs, enabled = wg.prepare_popen_kwargs({"env": {"FOO": "1"}}, platform="win32")
        self.assertTrue(enabled)
        self.assertEqual(kwargs["env"][wg.VK_LAYERS_ENV], wg.DEFAULT_VK_LAYERS_DISABLE)
        if sys.platform == "win32":
            si = kwargs["startupinfo"]
            self.assertIsInstance(si, subprocess.STARTUPINFO)
            self.assertTrue(si.dwFlags & subprocess.STARTF_USESHOWWINDOW)
            self.assertEqual(si.wShowWindow, wg.SW_SHOWNOACTIVATE)

        opt_out_kwargs, opt_out_enabled = wg.prepare_popen_kwargs(
            {"env": {wg.ALLOW_FOCUS_ENV: "1"}},
            platform="win32",
        )
        self.assertFalse(opt_out_enabled)
        self.assertNotIn("startupinfo", opt_out_kwargs)
        self.assertEqual(opt_out_kwargs["env"][wg.VK_LAYERS_ENV], wg.DEFAULT_VK_LAYERS_DISABLE)

        linux_kwargs, linux_enabled = wg.prepare_popen_kwargs({"env": {}}, platform="linux")
        self.assertFalse(linux_enabled)
        self.assertNotIn("startupinfo", linux_kwargs)

    def test_guard_applies_noactivate_toolwindow_while_hidden_and_tracks_descendants(self) -> None:
        fake = FakeWin32()
        fake.descendants[100] = {100, 200}
        fake.add_window(10, pid=200, cls="SDL_app", exstyle=0x00000100, visible=False)
        fake.add_window(11, pid=200, cls="OtherClass", exstyle=0, visible=False)
        fake.add_window(12, pid=999, cls="SDL_app", exstyle=0, visible=True)

        guard = wg.WindowFocusGuard(
            100,
            offscreen_pos=(-3200, -3200),
            enabled=True,
            win32=fake,
        )
        applied = guard.poll_once(force_pid_refresh=True)
        self.assertEqual(applied, 1)
        self.assertEqual(guard.guarded_hwnds, {10})

        # Style updated with WS_EX_NOACTIVATE | WS_EX_TOOLWINDOW without losing existing bits.
        self.assertEqual(fake.windows[10]["exstyle"], 0x00000100 | wg.NO_FOCUS_EXSTYLE)
        self.assertEqual(fake.windows[11]["exstyle"], 0)
        self.assertEqual(fake.windows[12]["exstyle"], 0)

        # Moved off-screen at HWND_BOTTOM asynchronously without activating or showing.
        self.assertEqual(len(fake.set_pos_calls), 1)
        hwnd, insert_after, x, y, cx, cy, flags = fake.set_pos_calls[0]
        self.assertEqual(hwnd, 10)
        self.assertEqual(insert_after, wg.HWND_BOTTOM)
        self.assertEqual((x, y), (-3200, -3200))
        self.assertEqual((cx, cy), (0, 0))
        self.assertTrue(flags & wg.SWP_NOSIZE)
        self.assertTrue(flags & wg.SWP_NOACTIVATE)
        self.assertTrue(flags & wg.SWP_NOOWNERZORDER)
        self.assertTrue(flags & wg.SWP_ASYNCWINDOWPOS)
        self.assertTrue(flags & wg.SWP_FRAMECHANGED)
        self.assertFalse(flags & wg.SWP_NOMOVE)
        self.assertFalse(flags & 0x0040)  # never SWP_SHOWWINDOW

        # Steady-state poll does not spam SetWindowPos.
        self.assertEqual(guard.poll_once(), 0)
        self.assertEqual(len(fake.set_pos_calls), 1)

        # Transition from hidden -> visible triggers a bottom Z-order re-assert.
        fake.windows[10]["visible"] = True
        self.assertEqual(guard.poll_once(), 1)
        self.assertEqual(len(fake.set_pos_calls), 2)

    def test_guard_on_screen_fallback_uses_swp_nomove(self) -> None:
        fake = FakeWin32()
        fake.descendants[100] = {100}
        fake.add_window(20, pid=100, cls="SDL_app", exstyle=0, visible=False, rect=(50, 60, 818, 780))

        guard = wg.WindowFocusGuard(100, offscreen_pos=None, enabled=True, win32=fake)
        self.assertEqual(guard.poll_once(force_pid_refresh=True), 1)
        _, insert_after, x, y, _, _, flags = fake.set_pos_calls[0]
        self.assertEqual(insert_after, wg.HWND_BOTTOM)
        self.assertEqual((x, y), (0, 0))
        self.assertTrue(flags & wg.SWP_NOMOVE)
        self.assertTrue(flags & wg.SWP_NOSIZE)
        self.assertTrue(flags & wg.SWP_NOACTIVATE)
        self.assertTrue(flags & wg.SWP_NOOWNERZORDER)
        self.assertTrue(flags & wg.SWP_ASYNCWINDOWPOS)
        self.assertEqual(fake.windows[20]["rect"], (50, 60, 818, 780))

    def test_guard_lifecycle_locks_foreground_and_handles_win_event_hook(self) -> None:
        fake = FakeWin32()
        fake.descendants[300] = {300}

        with wg.WindowFocusGuard(300, poll_interval=0.002, enabled=True, win32=fake) as guard:
            deadline = time.monotonic() + 1.0
            while fake.hook_callback is None and time.monotonic() < deadline:
                time.sleep(0.005)
            self.assertIsNotNone(fake.hook_callback)
            self.assertEqual(fake.lock_calls, [wg.LSFW_LOCK])

            # Simulate a newly spawned child process creating an SDL_app window.
            fake.descendants[300] = {300, 301}
            fake.add_window(42, pid=301, cls="SDL_app", exstyle=0, visible=False)
            fake.hook_callback(wg.EVENT_OBJECT_CREATE, 42, wg.OBJID_WINDOW, wg.CHILDID_SELF)
            self.assertIn(42, guard.guarded_hwnds)
            self.assertEqual(fake.windows[42]["exstyle"] & wg.NO_FOCUS_EXSTYLE, wg.NO_FOCUS_EXSTYLE)

        self.assertEqual(fake.lock_calls, [wg.LSFW_LOCK, wg.LSFW_UNLOCK])
        self.assertEqual(fake.unhook_calls, [fake.hook_handle])

    @unittest.skipUnless(sys.platform == "win32", "Windows-only Win32 backend check")
    def test_real_win32_backend_queries_current_process(self) -> None:
        backend = wg._Win32Backend()
        pids = backend.descendant_pids(os.getpid())
        self.assertIn(os.getpid(), pids)
        self.assertIsInstance(backend.get_foreground_window(), int)

    def test_can_use_hidden_desktop_filters_pipe_and_unknown_kwargs(self) -> None:
        self.assertTrue(wg._can_use_hidden_desktop({"cwd": ".", "stdout": None, "stderr": None, "text": True}))
        self.assertFalse(wg._can_use_hidden_desktop({"stdout": subprocess.PIPE}))
        self.assertFalse(wg._can_use_hidden_desktop({"stderr": subprocess.PIPE}))
        self.assertFalse(wg._can_use_hidden_desktop({"shell": True}))

    @unittest.skipUnless(sys.platform == "win32", "Windows-only hidden desktop test")
    def test_run_guarded_executes_on_hidden_desktop_with_stdout_file(self) -> None:
        import tempfile

        with tempfile.TemporaryDirectory() as tmp:
            out_path = Path(tmp) / "out.txt"
            err_path = Path(tmp) / "err.txt"
            with out_path.open("w", encoding="utf-8") as out_f, err_path.open("w", encoding="utf-8") as err_f:
                result = wg.run_guarded(
                    [sys.executable, "-c", "import os; print('ok', os.environ.get('VK_LOADER_LAYERS_DISABLE'))"],
                    stdout=out_f,
                    stderr=err_f,
                    timeout=15,
                )
            self.assertEqual(result.returncode, 0)
            self.assertIn("ok ~implicit~", out_path.read_text(encoding="utf-8"))
            self.assertEqual(err_path.read_text(encoding="utf-8"), "")


if __name__ == "__main__":
    unittest.main()
