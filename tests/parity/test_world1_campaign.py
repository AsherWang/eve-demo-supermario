import json
import sys
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools/parity"))
from run_world1_campaign import EXPECTED_STAGES, validate_campaign


class World1CampaignTest(unittest.TestCase):
    def rows(self):
        rows = [
            dict(frame=0, world=1, level=1, area="main", state="playing", lives=3, dead=False, x=40),
            dict(frame=1, world=1, level=2, area="underground", state="playing", lives=3, dead=False, x=40),
            dict(frame=2, world=1, level=3, area="main", state="playing", lives=3, dead=False, x=40),
            dict(frame=3, world=1, level=4, area="castle", state="playing", lives=3, dead=False, x=40),
        ]
        for i in range(40):
            rows.append(dict(frame=4 + i, world=2, level=1, area="main", state="playing", lives=3, dead=False, x=40 + i))
        return rows

    def test_complete(self):
        self.assertTrue(validate_campaign(self.rows(), dict(world=1, level=1, frames=43))["passed"])

    def test_rejects_incomplete_or_failed_campaigns(self):
        for i, key, value in [
            (1, "level", 3),
            (2, "dead", True),
            (3, "lives", 2),
            (43, "world", 1),
        ]:
            with self.subTest(field=key):
                rows = self.rows()
                rows[i][key] = value
                self.assertFalse(validate_campaign(rows, dict(world=1, level=1, frames=43))["passed"])

    def test_checked_in_evidence(self):
        ev = json.loads((ROOT / "tests/fixtures/world1_campaign_gameplay_evidence.json").read_text(encoding="utf-8"))
        self.assertTrue(ev["passed"])
        self.assertEqual([tuple(s) for s in ev["stages"]], EXPECTED_STAGES)
        self.assertEqual(ev["death_frames"], [])
        self.assertGreaterEqual(ev["destination_control_frames"], 40)
