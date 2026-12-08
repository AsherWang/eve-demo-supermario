"""Verifier unit tests use synthetic RAM only, never gameplay acceptance evidence."""
import contextlib
import io
import json
from pathlib import Path
import sys
import tempfile
import unittest

sys.path.insert(0, str(Path(__file__).resolve().parents[2] / 'tools/parity'))
from world31_branch_reference import verify_roundtrip

class BranchVerifierTests(unittest.TestCase):
    def verify(self, positions, target='sky'):
        base = 0xabd9 if target == 'sky' else 0xad7b
        rows = []
        for frame, (area, x) in enumerate([(0xa61b, 40), *[(base, x) for x in positions], (0xa61b, 2600)]):
            ram = bytearray(2048)
            ram[0xe7], ram[0xe8] = area & 255, area >> 8
            ram[0xe], ram[0x772], ram[0x75a] = 8, 3, 2
            ram[0x6d], ram[0x86] = x >> 8, x & 255
            ram[0x75f], ram[0x75c] = 2, 0
            rows.append(dict(frame=frame, ram_hex=ram.hex()))
        with tempfile.TemporaryDirectory() as tmp, contextlib.redirect_stdout(io.StringIO()):
            out = Path(tmp)
            (out / 'ram-trace.jsonl').write_text(''.join(json.dumps(r)+'\n' for r in rows))
            return verify_roundtrip(out, dict(branch_target=target, frames=len(rows)))

    def test_sky_immediate_fall_is_not_traversal(self):
        report = self.verify([75, 100])
        self.assertIsNotNone(report['returned_control'])
        self.assertFalse(report['passed'])
        self.assertFalse(report['traversed'])

    def test_sky_requires_far_end(self):
        self.assertFalse(self.verify([75, 1327])['passed'])
        self.assertTrue(self.verify([75, 1328])['passed'])

    def test_underground_traversal_uses_distance_not_absolute_page(self):
        self.assertFalse(self.verify([1048, 1049], 'underground')['passed'])
        self.assertTrue(self.verify([1048, 1219], 'underground')['passed'])
        self.assertTrue(self.verify([24, 195], 'underground')['passed'])

if __name__ == '__main__':
    unittest.main()
