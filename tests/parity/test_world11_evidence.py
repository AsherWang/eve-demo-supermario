from __future__ import annotations

import hashlib
import json
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
EVIDENCE_PATH = ROOT / "tests" / "fixtures" / "world11_evidence.json"
MOVIES_DIR = ROOT / "tests" / "parity" / "movies"


def sha256_file(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open("rb") as stream:
        for chunk in iter(lambda: stream.read(1024 * 1024), b""):
            digest.update(chunk)
    return digest.hexdigest()


class World11EvidenceTests(unittest.TestCase):
    def setUp(self) -> None:
        self.evidence = json.loads(EVIDENCE_PATH.read_text(encoding="utf-8"))

    def test_whole_level_acceptance_fixture(self) -> None:
        self.assertEqual(self.evidence["schema"], "world11-whole-route-evidence-v1")
        self.assertTrue(self.evidence["whole_level_accepted"])
        self.assertEqual(set(self.evidence["routes"].keys()), {"main", "underground"})

        for route_name, expected_case in (
            ("main", "world-1-1-main-complete"),
            ("underground", "world-1-1-branch-underground"),
        ):
            with self.subTest(route=route_name):
                route = self.evidence["routes"][route_name]
                self.assertEqual(route["case"], expected_case)
                self.assertTrue(route["passed"])
                self.assertTrue(route["normal_origin"])
                self.assertTrue(route["canonical_identity"])

                movie_path = MOVIES_DIR / f"{expected_case}.json"
                self.assertTrue(movie_path.is_file())
                movie = json.loads(movie_path.read_text(encoding="utf-8"))
                self.assertEqual(movie["schema"], "smb-parity-movie-v1")
                self.assertEqual(movie["world"], 1)
                self.assertEqual(movie["level"], 1)
                self.assertEqual(movie["level_id"], "1-1")
                self.assertEqual(movie["origin"], "normal-entrance")
                self.assertNotIn("capture_frames", movie)
                self.assertEqual(route["movie_sha256"], sha256_file(movie_path))
                self.assertEqual(route["frames"], movie["frames"])

                for gate in ("artifacts", "frames", "states", "events", "apu", "audio"):
                    self.assertTrue(route["six_gates"][gate]["passed"], f"{route_name}:{gate}")
                    self.assertEqual(route["six_gates"][gate]["exit_code"], 0)

                for side in ("reference", "actual"):
                    trace = route["traces"][side]
                    self.assertTrue(trace["passed"])
                    self.assertEqual(trace["normal_entrance_x"], 40)
                    self.assertEqual(trace["lives_min"], 3)
                    self.assertEqual(trace["death_frames"], [])
                    self.assertEqual(trace["destination"], [1, 2, "underground"])
                    self.assertGreaterEqual(trace["controlled_tail_frames"], 40)
                    self.assertGreater(trace["tail_x"][1], trace["tail_x"][0])

        ug_ref = self.evidence["routes"]["underground"]["traces"]["reference"]
        self.assertIsNotNone(ug_ref["underground_entered_frame"])
        self.assertIsNotNone(ug_ref["underground_returned_frame"])
        self.assertEqual(ug_ref["underground_return_x"], 2616)
        self.assertEqual(
            self.evidence["routes"]["underground"]["loaded_area_sequence"],
            ["0xa690", "0xad7b", "0xa690", "0xa834", "0xac37"],
        )
        self.assertEqual(
            self.evidence["routes"]["main"]["loaded_area_sequence"],
            ["0xa690", "0xa834", "0xac37"],
        )


if __name__ == "__main__":
    unittest.main()
