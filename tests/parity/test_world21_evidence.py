"""Verify checked-in World 2-1 whole-level strict 6-gate acceptance evidence."""
import hashlib
import json
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
EVIDENCE_PATH = ROOT / "tests/fixtures/world21_evidence.json"
REQUIRED_ROUTES = ("main", "underground", "sky")
REQUIRED_GATES = {"artifacts", "frames", "states", "events", "apu", "audio"}
REQUIRED_REPORTS = {
    "apu-report.json",
    "artifact-report.json",
    "audio-report.json",
    "event-report.json",
    "report.json",
    "state-report.json",
    "summary.json",
}


class World21EvidenceTest(unittest.TestCase):
    def test_evidence_schema_movies_and_six_gates(self):
        data = json.loads(EVIDENCE_PATH.read_text(encoding="utf-8"))
        self.assertEqual(data["schema"], "world21-whole-route-evidence-v1")
        self.assertEqual(data["level_id"], "2-1")
        self.assertTrue(data["whole_level_accepted"])
        self.assertEqual(tuple(data["routes"].keys()), REQUIRED_ROUTES)

        for key in REQUIRED_ROUTES:
            route = data["routes"][key]
            with self.subTest(route=key):
                self.assertTrue(route["passed"])
                self.assertTrue(route["normal_origin"])
                self.assertTrue(route["canonical_identity"])
                self.assertTrue(route["exact_zero_tolerance_frames"])
                self.assertEqual(set(route["six_gates"].keys()), REQUIRED_GATES)
                for gate, info in route["six_gates"].items():
                    self.assertTrue(info["passed"], gate)
                    self.assertEqual(info["exit_code"], 0, gate)
                self.assertEqual(set(route["report_sha256"].keys()), REQUIRED_REPORTS)

                movie_path = ROOT / route["movie"]
                self.assertTrue(movie_path.is_file(), str(movie_path))
                self.assertEqual(
                    hashlib.sha256(movie_path.read_bytes()).hexdigest(),
                    route["movie_sha256"],
                )
                movie = json.loads(movie_path.read_text(encoding="utf-8"))
                self.assertEqual(movie["schema"], "smb-parity-movie-v1")
                self.assertEqual((movie["world"], movie["level"], movie["level_id"]), (2, 1, "2-1"))
                self.assertEqual(movie.get("checkpoint_page", 0), 0)
                self.assertEqual(movie["frames"], route["frames"])
                self.assertEqual(movie["capture_frames"], list(range(movie["frames"])))

                ref = route["traces"]["reference"]
                act = route["traces"]["actual"]
                self.assertEqual(ref, act)
                self.assertTrue(ref["passed"])
                self.assertEqual(ref["death_or_life_loss_frames"], [])
                self.assertGreaterEqual(ref["post_control_frames"], 40)
                self.assertGreater(ref["post_control_displacement"], 0)
                self.assertIsNotNone(ref["flag_frame"])
                self.assertIsNotNone(ref["exit_frame"])
                self.assertIsNotNone(ref["restored_control_frame"])
                if key in ("underground", "sky"):
                    self.assertIsNotNone(ref["branch_enter_frame"])
                    self.assertIsNotNone(ref["branch_return_frame"])
                    self.assertLess(ref["branch_enter_frame"], ref["branch_return_frame"])
                    self.assertLess(ref["branch_return_frame"], ref["flag_frame"])


if __name__ == "__main__":
    unittest.main()
