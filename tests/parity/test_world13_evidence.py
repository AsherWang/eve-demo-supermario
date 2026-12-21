import hashlib
import json
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
EVIDENCE_PATH = ROOT / "tests/fixtures/world13_evidence.json"
MOVIES = {
    "main": ROOT / "tests/parity/movies/world-1-3-main-complete.json",
    "powerup": ROOT / "tests/parity/movies/world-1-3-powerup-complete.json",
}
SIX_GATES = {"artifacts", "frames", "states", "events", "apu", "audio"}


def sha256_file(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


class World13EvidenceTests(unittest.TestCase):
    def test_evidence_schema_and_routes(self):
        evidence = json.loads(EVIDENCE_PATH.read_text(encoding="utf-8"))
        self.assertEqual(evidence["schema"], "world13-whole-route-evidence-v1")
        self.assertTrue(evidence["whole_level_accepted"])
        self.assertEqual(set(evidence["routes"]), {"main", "powerup"})

        for route_name, movie_path in MOVIES.items():
            with self.subTest(route=route_name):
                route = evidence["routes"][route_name]
                self.assertTrue(route["passed"])
                self.assertTrue(route["normal_origin"])
                self.assertTrue(route["canonical_identity"])
                self.assertEqual(route["loaded_area_sequence"], ["0xa6f5", "0xa1b1"])
                self.assertEqual(set(route["six_gates"]), SIX_GATES)
                for gate, result in route["six_gates"].items():
                    self.assertTrue(result["passed"], gate)
                    self.assertEqual(result["exit_code"], 0, gate)

                movie = json.loads(movie_path.read_text(encoding="utf-8"))
                self.assertEqual(movie["schema"], "smb-parity-movie-v1")
                self.assertEqual(movie["world"], 1)
                self.assertEqual(movie["level"], 3)
                self.assertEqual(movie["level_id"], "1-3")
                self.assertEqual(movie["origin"], "normal-entrance")
                self.assertEqual(movie["capture_frames"], list(range(movie["frames"])))
                self.assertEqual(route["movie_sha256"], sha256_file(movie_path))

                for side in ("reference", "actual"):
                    trace = route["traces"][side]
                    self.assertTrue(trace["passed"])
                    self.assertEqual(trace["normal_entrance_x"], 40)
                    self.assertEqual(trace["death_frames"], [])
                    self.assertGreaterEqual(trace["controlled_tail_frames"], 40)
                    self.assertEqual(trace["destination"], [1, 4])
                    self.assertGreater(trace["tail_x"][1], trace["tail_x"][0])
                    if route_name == "powerup":
                        self.assertTrue(trace["powerup_collected"])
                        self.assertTrue(trace["finished_with_powerup"])


if __name__ == "__main__":
    unittest.main()
