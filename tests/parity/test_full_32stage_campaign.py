import hashlib
import json
import sys
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools/parity"))
from run_full_32stage_campaign import EXPECTED_STAGES, validate_campaign


class Full32StageCampaignTest(unittest.TestCase):
    def rows(self):
        rows = []
        f = 0
        for w, s in EXPECTED_STAGES:
            area = "castle" if s == 4 else ("water" if (w, s) in ((2, 2), (7, 2)) else ("underground" if (w, s) in ((1, 2), (4, 2)) else "main"))
            rows.append(
                dict(frame=f, world=w, level=s, area=area, state="playing", lives=3, dead=False, x=40, oper_mode=1, oper_mode_task=3, world_end_timer=-1)
            )
            f += 1
        rows.append(dict(frame=f, world=8, level=4, area="water", state="playing", lives=3, dead=False, x=40, oper_mode=1, oper_mode_task=3, world_end_timer=-1))
        f += 1
        rows.append(dict(frame=f, world=8, level=4, area="castle", state="playing", lives=3, dead=False, x=4096, oper_mode=1, oper_mode_task=3, world_end_timer=-1))
        f += 1
        for i in range(40):
            rows.append(
                dict(
                    frame=f + i,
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
        rows = self.rows()
        self.assertTrue(validate_campaign(rows, dict(world=1, level=1, frames=len(rows) - 1))["passed"])

    def test_rejects_warps_or_failed_campaigns(self):
        rows0 = self.rows()
        total = len(rows0) - 1
        for i, key, value in [
            (2, "world", 4),  # warp skip
            (5, "dead", True),
            (10, "lives", 2),
            (32, "area", "castle"),  # missing 8-4 water
            (33, "frame", 999),
            (total, "state", "world84Rescue"),
            (total, "oper_mode_task", 3),
            (total, "world_end_timer", 1),
        ]:
            with self.subTest(idx=i, field=key):
                rows = self.rows()
                rows[i][key] = value
                self.assertFalse(validate_campaign(rows, dict(world=1, level=1, frames=total))["passed"])

    def test_checked_in_evidence(self):
        ev = json.loads((ROOT / "tests/fixtures/full_32stage_campaign_evidence.json").read_text(encoding="utf-8"))
        movie_path = ROOT / "tests/parity/movies/full-32stage-campaign-gameplay.json"
        self.assertTrue(ev["passed"])
        self.assertEqual([tuple(s) for s in ev["stages"]], EXPECTED_STAGES)
        self.assertEqual(ev["stage_count"], 32)
        self.assertEqual(ev["warps_used"], 0)
        self.assertEqual(ev["death_frames"], [])
        self.assertGreaterEqual(ev["end"]["lives"], ev["start"]["lives"])
        self.assertGreaterEqual(ev["ending_zero_timer_frames"], 40)
        self.assertEqual(ev["end"]["oper_mode"], 2)
        self.assertEqual(ev["end"]["oper_mode_task"], 4)
        self.assertEqual(ev["end"]["world_end_timer"], 0)
        self.assertEqual(ev["movie_sha256"], hashlib.sha256(movie_path.read_bytes()).hexdigest())
