import sys
import unittest
from pathlib import Path
sys.path.insert(0, str(Path(__file__).resolve().parents[2] / 'tools/parity'))
from run_world6_campaign import validate_campaign


class World6CampaignTest(unittest.TestCase):
    def rows(self):
        stages = [(6, 1), (6, 2), (6, 3), (6, 4), (7, 1), (7, 1)]
        return [dict(frame=f, world=w, level=s, state='playing', lives=3, dead=False, x=70 if f == 5 else 40) for f, (w, s) in enumerate(stages)]

    def test_complete(self):
        self.assertTrue(validate_campaign(self.rows(), dict(world=6, level=1, frames=5))['passed'])

    def test_rejects_incomplete_or_failed_campaigns(self):
        for i, key, value in [(1, 'level', 3), (2, 'dead', True), (3, 'lives', 2), (4, 'frame', 99), (5, 'x', 40), (5, 'state', 'nextStageLoad')]:
            with self.subTest(field=key):
                rows = self.rows()
                rows[i][key] = value
                self.assertFalse(validate_campaign(rows, dict(world=6, level=1, frames=5))['passed'])
