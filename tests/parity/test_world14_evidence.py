"""Whole-level strict 6-gate acceptance evidence and movie contract tests for World 1-4."""
import hashlib
import json
from pathlib import Path
import sys
import unittest

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / 'tools/parity'))
from common import load_movie, expand_input_masks


class World14EvidenceTests(unittest.TestCase):
    def test_evidence_fixture_all_six_gates_pass(self):
        evidence = json.loads((ROOT / 'tests/fixtures/world14_evidence.json').read_text(encoding='utf-8'))
        self.assertEqual(evidence['schema'], 'world14-whole-route-evidence-v1')
        self.assertTrue(evidence['whole_level_accepted'])
        self.assertEqual(set(evidence['routes']), {'main', 'powerup'})
        for route, movie_name in [('main', 'world-1-4-main-complete.json'),
                                  ('powerup', 'world-1-4-powerup-complete.json')]:
            entry = evidence['routes'][route]
            self.assertTrue(entry['passed'], route)
            self.assertTrue(entry['normal_origin'], route)
            self.assertEqual(entry['normal_destination'], [2, 1], route)
            self.assertTrue(entry['normal_mode_verified'], route)
            self.assertTrue(entry['powerup_verified'], route)
            self.assertTrue(entry['castle_clear_verified'], route)
            self.assertTrue(entry['canonical_identity'], route)
            self.assertTrue(entry['route_topology'], route)
            self.assertEqual(set(entry['six_gates']), {'artifacts', 'frames', 'states', 'events', 'apu', 'audio'})
            for gate, result in entry['six_gates'].items():
                self.assertTrue(result['passed'], f'{route}:{gate}')
                self.assertEqual(result['exit_code'], 0, f'{route}:{gate}')
            for side in ('reference', 'actual'):
                trace = entry['traces'][side]
                self.assertTrue(trace['passed'], f'{route}:{side}')
                self.assertGreaterEqual(trace['control_tail_frames'], 40, f'{route}:{side}')
                self.assertEqual(trace['destination'], [2, 1], f'{route}:{side}')
                self.assertEqual(trace['death_or_life_loss_frames'], [], f'{route}:{side}')
                self.assertGreater(trace['control_tail_x'][1], trace['control_tail_x'][0], f'{route}:{side}')
            movie_path = ROOT / 'tests/parity/movies' / movie_name
            self.assertEqual(entry['movie_sha256'], hashlib.sha256(movie_path.read_bytes()).hexdigest())

    def test_movies_are_controller_only_full_capture(self):
        for name in ('world-1-4-main-complete.json', 'world-1-4-powerup-complete.json'):
            movie = load_movie(ROOT / 'tests/parity/movies' / name)
            self.assertEqual(movie['schema'], 'smb-parity-movie-v1')
            self.assertEqual((movie['world'], movie['level'], movie['level_id']), (1, 4, '1-4'))
            self.assertEqual(movie['origin'], 'normal-entrance')
            self.assertEqual(movie['capture_frames'], list(range(movie['frames'])))
            self.assertEqual(len(expand_input_masks(movie)), movie['frames'])
            self.assertFalse(set(movie) & {'checkpoint_page', 'test_state', 'teleport', 'invulnerable'})
            self.assertTrue(all(set(section) == {'start', 'end', 'buttons'} for section in movie['inputs']))


if __name__ == '__main__':
    unittest.main()
