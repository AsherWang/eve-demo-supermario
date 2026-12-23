"""Authentic NES Second Quest (PrimaryHardMode = 1) regression across all 32 stages."""

from pathlib import Path
import subprocess
import sys
import unittest

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools"))
from tool_paths import tool_path


class SecondQuestTests(unittest.TestCase):
    def test_second_quest_all_32_stages_headless(self):
        eve = tool_path("eve")
        if not eve.is_file():
            self.skipTest("set EVE_EXE for native Second Quest regression")
        run = subprocess.run(
            [str(eve), "run", "--no-window", "-r", "tools/regression/second_quest.nut"],
            cwd=ROOT,
            capture_output=True,
            text=True,
            timeout=120,
        )
        output = run.stdout + run.stderr
        self.assertEqual(run.returncode, 0, output)
        self.assertIn("SECOND_QUEST_RULE1_RULE2_OK", output)
        self.assertIn("SECOND_QUEST_RULE3_RULE4_OK", output)
        self.assertIn("SECOND_QUEST_OK stages=32", output)
        for world in range(1, 9):
            for stage in range(1, 5):
                self.assertIn(f"STAGE_OK {world}-{stage}", output)


if __name__ == "__main__":
    unittest.main()
