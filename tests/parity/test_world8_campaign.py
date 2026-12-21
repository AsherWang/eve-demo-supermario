import sys
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[2] / "tools/parity"))
from run_world8_campaign import validate_campaign


class World8CampaignTest(unittest.TestCase):
    def rows(self):
        rows = [
            dict(frame=0, world=8, level=1, area="main", state="playing", lives=3, dead=False, x=40, oper_mode=1, oper_mode_task=3, world_end_timer=-1),
            dict(frame=1, world=8, level=2, area="main", state="playing", lives=3, dead=False, x=40, oper_mode=1, oper_mode_task=3, world_end_timer=-1),
            dict(frame=2, world=8, level=3, area="main", state="playing", lives=3, dead=False, x=40, oper_mode=1, oper_mode_task=3, world_end_timer=-1),
            dict(frame=3, world=8, level=4, area="castle", state="playing", lives=3, dead=False, x=40, oper_mode=1, oper_mode_task=3, world_end_timer=-1),
            dict(frame=4, world=8, level=4, area="water", state="playing", lives=3, dead=False, x=40, oper_mode=1, oper_mode_task=3, world_end_timer=-1),
            dict(frame=5, world=8, level=4, area="castle", state="playing", lives=3, dead=False, x=4096, oper_mode=1, oper_mode_task=3, world_end_timer=-1),
        ]
        for i in range(40):
            rows.append(
                dict(
                    frame=6 + i,
                    world=8,
                    level=4,
                    area="castle",
                    state="world84EndWorld",
                    lives=3,
                    dead=False,
                    x=4991,
                    oper_mode=2,
                    oper_mode_task=4,
                    world_end_timer=0,
                )
            )
        return rows

    def test_complete(self):
        self.assertTrue(validate_campaign(self.rows(), dict(world=8, level=1, frames=45))["passed"])

    def test_rejects_incomplete_or_failed_campaigns(self):
        for i, key, value in [
            (1, "level", 3),
            (2, "dead", True),
            (3, "lives", 2),
            (4, "area", "castle"),
            (5, "frame", 99),
            (45, "state", "world84Rescue"),
            (45, "oper_mode_task", 3),
            (45, "world_end_timer", 1),
        ]:
            with self.subTest(field=key):
                rows = self.rows()
                rows[i][key] = value
                self.assertFalse(validate_campaign(rows, dict(world=8, level=1, frames=45))["passed"])
