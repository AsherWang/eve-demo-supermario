"""Keep the sky roundtrip's boundary transitions aligned with original RAM."""
import hashlib
import json
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[2]


class World31SkyMotionTests(unittest.TestCase):
    def test_original_sky_boundary_states(self):
        fixture = json.loads((ROOT / 'tests/fixtures/world31_sky_motion.json').read_text())
        movie = ROOT / 'tests/parity/movies/world-3-1-branch-sky.json'
        self.assertEqual(hashlib.sha256(movie.read_bytes()).hexdigest(), fixture['movie_sha256'])
        with tempfile.TemporaryDirectory() as directory:
            output = Path(directory) / 'replay'
            result = subprocess.run([
                sys.executable, str(ROOT / 'tools/parity/run_world3_simulation.py'),
                '--movie', str(movie), '--output', str(output),
            ], cwd=ROOT, capture_output=True, text=True, timeout=150)
            self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
            rows = [json.loads(line) for line in (output / 'state.jsonl').read_text().splitlines()]
        self.assertEqual(len(rows), 2332)
        for expected in fixture['rows']:
            actual = rows[expected['frame']]
            with self.subTest(frame=expected['frame']):
                for key, value in expected.items():
                    if isinstance(value, dict):
                        self.assertEqual({k: actual[key][k] for k in value}, value)
                    else:
                        self.assertEqual(actual[key], value)


if __name__ == '__main__':
    unittest.main()
