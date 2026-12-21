import json
import sys
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools/parity"))
from run_full_campaign import EXPECTED_STAGES, validate_campaign


class FullGameCampaignTest(unittest.TestCase):
    def rows(self):
        rows = [
            dict(frame=0, world=1, level=1, area="main", state="playing", lives=3, dead=False, x=40, oper_mode=1, oper_mode_task=3, world_end_timer=-1),
            dict(frame=1, world=1, level=2, area="underground", state="playing", lives=3, dead=False, x=40, oper_mode=1, oper_mode_task=3, world_end_timer=-1),
            dict(frame=2, world=4, level=1, area="main", state="playing", lives=3, dead=False, x=40, oper_mode=1, oper_mode_task=3, world_end_timer=-1),
            dict(frame=3, world=4, level=2, area="underground", state="playing", lives=3, dead=False, x=40, oper_mode=1, oper_mode_task=3, world_end_timer=-1),
            dict(frame=4, world=8, level=1, area="main", state="playing", lives=3, dead=False, x=40, oper_mode=1, oper_mode_task=3, world_end_timer=-1),
            dict(frame=5, world=8, level=2, area="main", state="playing", lives=3, dead=False, x=40, oper_mode=1, oper_mode_task=3, world_end_timer=-1),
            dict(frame=6, world=8, level=3, area="main", state="playing", lives=3, dead=False, x=40, oper_mode=1, oper_mode_task=3, world_end_timer=-1),
            dict(frame=7, world=8, level=4, area="castle", state="playing", lives=3, dead=False, x=40, oper_mode=1, oper_mode_task=3, world_end_timer=-1),
            dict(frame=8, world=8, level=4, area="water", state="playing", lives=3, dead=False, x=40, oper_mode=1, oper_mode_task=3, world_end_timer=-1),
            dict(frame=9, world=8, level=4, area="castle", state="playing", lives=3, dead=False, x=4096, oper_mode=1, oper_mode_task=3, world_end_timer=-1),
        ]
        for i in range(40):
            rows.append(
                dict(
                    frame=10 + i,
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
        self.assertTrue(validate_campaign(self.rows(), dict(world=1, level=1, frames=49))["passed"])

    def test_rejects_incomplete_or_failed_campaigns(self):
        for i, key, value in [
            (1, "level", 3),
            (2, "dead", True),
            (3, "lives", 2),
            (8, "area", "castle"),
            (9, "frame", 99),
            (49, "state", "world84Rescue"),
            (49, "oper_mode_task", 3),
            (49, "world_end_timer", 1),
        ]:
            with self.subTest(field=key):
                rows = self.rows()
                rows[i][key] = value
                self.assertFalse(validate_campaign(rows, dict(world=1, level=1, frames=49))["passed"])

    def test_checked_in_evidence(self):
        ev = json.loads((ROOT / "tests/fixtures/full_game_campaign_evidence.json").read_text(encoding="utf-8"))
        self.assertTrue(ev["passed"])
        self.assertEqual([tuple(s) for s in ev["stages"]], EXPECTED_STAGES)
        self.assertEqual(ev["death_frames"], [])
        self.assertGreaterEqual(ev["ending_zero_timer_frames"], 40)
        self.assertEqual(ev["end"]["oper_mode"], 2)
        self.assertEqual(ev["end"]["oper_mode_task"], 4)
        self.assertEqual(ev["end"]["world_end_timer"], 0)
