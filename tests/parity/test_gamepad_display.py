import subprocess
import sys
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools"))
from tool_paths import tool_path


class GamepadDisplayTest(unittest.TestCase):
    def test_config_modules_preserved_for_headless(self):
        config_text = (ROOT / "config.nut").read_text(encoding="utf-8")
        self.assertIn('modules = ["gfx", "keyboard"]', config_text)
        self.assertNotIn('"joystick"', config_text)
        self.assertNotIn('"window"', config_text)

    def test_platform_cpp_never_steals_focus(self):
        platform_cpp = (ROOT / "native/audio/Platform.cpp").read_text(encoding="utf-8")
        self.assertNotIn("SetForegroundWindow(", platform_cpp)
        self.assertIn("SWP_NOZORDER | SWP_NOACTIVATE", platform_cpp)

    def test_gamepad_display_headless_regression(self):
        result = subprocess.run(
            [str(tool_path("eve")), "run", "--no-window", "-r", "tools/regression/gamepad_display.nut"],
            cwd=ROOT,
            capture_output=True,
            text=True,
            timeout=90,
        )
        output = result.stdout + "\n" + result.stderr
        self.assertEqual(result.returncode, 0, f"gamepad_display.nut failed:\n{output}")
        for marker in (
            "GAMEPAD_DISPLAY_PASS native-plugin-bindings",
            "GAMEPAD_DISPLAY_PASS sdl-pad-adapter",
            "GAMEPAD_DISPLAY_PASS routing-and-merging",
            "GAMEPAD_DISPLAY_PASS hotkeys-and-alt-enter",
            "GAMEPAD_DISPLAY_PASS viewport-letterbox-and-parity-lock",
            "GAMEPAD_DISPLAY_REGRESSION_OK",
        ):
            self.assertIn(marker, output)


if __name__ == "__main__":
    unittest.main()
