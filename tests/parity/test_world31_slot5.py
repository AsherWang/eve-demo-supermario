"""Original-route regression for shared slot 5 motion and flag timing."""
from pathlib import Path
import subprocess
import sys
import unittest

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools"))
from tool_paths import tool_path


class World31Slot5Tests(unittest.TestCase):
    def test_original_clear_route(self):
        eve = tool_path("eve")
        if not eve.is_file():
            self.skipTest("set EVE_EXE for native Squirrel regression")
        result = subprocess.run(
            [str(eve), "run", "--no-window", "-r", "tools/regression/world31_slot5.nut"],
            cwd=ROOT, capture_output=True, text=True, timeout=60)
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
        self.assertIn("WORLD31_SLOT5_OK frames=2193 lives=3", result.stdout)


if __name__ == "__main__":
    unittest.main()
