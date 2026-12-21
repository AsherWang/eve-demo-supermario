"""Verify checked-in World 1-2 strict 6-gate whole-level acceptance evidence."""
from __future__ import annotations

import hashlib
import json
from pathlib import Path
import unittest

ROOT = Path(__file__).resolve().parents[2]
EVIDENCE_PATH = ROOT / "tests/fixtures/world12_evidence.json"
EXPECTED_ROUTES = {
    "main": ("world-1-2-main-complete", ["0xa834", "0xac37", "0xa690"]),
    "coin-room": ("world-1-2-branch-coin-room", ["0xa834", "0xac37", "0xad7b", "0xac37", "0xa690"]),
    "warp-4": ("world-1-2-warp-4", ["0xa834", "0xac37"]),
    "warp-3": ("world-1-2-warp-3", ["0xa834", "0xac37"]),
    "warp-2": ("world-1-2-warp-2", ["0xa834", "0xac37"]),
}


def sha256_file(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


class World12EvidenceTests(unittest.TestCase):
    def test_whole_level_evidence_accepted(self):
        self.assertTrue(EVIDENCE_PATH.is_file(), f"Missing {EVIDENCE_PATH}")
        data = json.loads(EVIDENCE_PATH.read_text(encoding="utf-8"))
        self.assertEqual(data.get("schema"), "world12-whole-route-evidence-v1")
        self.assertTrue(data.get("whole_level_accepted"))
        routes = data.get("routes", {})
        self.assertEqual(set(routes.keys()), set(EXPECTED_ROUTES.keys()))
        for route, (movie_name, expected_prefix) in EXPECTED_ROUTES.items():
            with self.subTest(route=route):
                entry = routes[route]
                self.assertTrue(entry["passed"])
                self.assertTrue(entry["normal_origin"])
                self.assertTrue(entry["canonical_identity"])
                self.assertTrue(entry["route_topology"])
                self.assertEqual(entry["loaded_area_sequence"][:len(expected_prefix)], expected_prefix)
                movie_path = ROOT / "tests/parity/movies" / f"{movie_name}.json"
                self.assertTrue(movie_path.is_file())
                self.assertEqual(entry["movie_sha256"], sha256_file(movie_path))
                movie = json.loads(movie_path.read_text(encoding="utf-8"))
                self.assertEqual((movie["world"], movie["level"], movie["origin"]), (1, 2, "normal-entrance"))
                self.assertEqual(movie["capture_frames"], list(range(movie["frames"])))
                self.assertEqual(
                    set(entry["six_gates"].keys()),
                    {"artifacts", "frames", "states", "events", "apu", "audio"},
                )
                for gate, result in entry["six_gates"].items():
                    self.assertTrue(result["passed"], f"{route} gate {gate} failed")
                    self.assertEqual(result["exit_code"], 0)
                for side in ("reference", "actual"):
                    trace = entry["traces"][side]
                    self.assertTrue(trace["passed"])
                    self.assertEqual(trace["death_or_life_loss_frames"], [])
                    self.assertGreaterEqual(trace["control_tail_frames"], 40)


if __name__ == "__main__":
    unittest.main()
