"""ROM extraction reproducibility and isolated native Squirrel execution."""
import json
import os
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest

ROOT=Path(__file__).resolve().parents[2]
sys.path.insert(0,str(ROOT/"tools"))
from extract_hammer_bros import extract, ROM_SHA
from tool_paths import tool_path
from PIL import Image


class HammerBrosTests(unittest.TestCase):
    def test_assets_and_cpu_provenance(self):
        p=json.loads((ROOT/"assets/hammer-bros/provenance.json").read_text())
        self.assertEqual(p["rom_sha256"],ROM_SHA)
        self.assertEqual(p["bro_tiles"][0],[0x7d,0x7c,0xd1,0x8c,0xd3,0xd2])
        for path in (ROOT/"assets/hammer-bros").glob("*.png"):
            with Image.open(path) as image:
                self.assertEqual(image.mode,"RGBA")
                self.assertTrue(set(image.getchannel("A").getdata()) <= {0,255})
        data=json.loads((ROOT/"tests/fixtures/hammer_bros_gravity.json").read_text())
        self.assertEqual(data["rom_sha256"],ROM_SHA)
        self.assertEqual(data["engine"],"py65 MPU6502")
        self.assertEqual(sum(len(c["rows"]) for c in data["cases"]),384)

    def test_reextract_matches_committed_assets(self):
        rom=Path(os.environ.get("SMB_ROM",str(ROOT/"roms/Super Mario Bros. (World).nes")))
        if not rom.exists(): self.skipTest("set SMB_ROM to verified local ROM")
        with tempfile.TemporaryDirectory() as directory:
            output=Path(directory);extract(rom,output)
            for path in output.iterdir():
                self.assertEqual(path.read_bytes(),(ROOT/"assets/hammer-bros"/path.name).read_bytes(),path.name)

    def test_native_scenarios(self):
        eve=tool_path("eve")
        if not eve.is_file(): self.skipTest("set EVE_EXE for native Squirrel regression")
        result=subprocess.run([str(eve),"run","--no-window","-r","tools/regression/hammer_bros.nut"],
                              cwd=ROOT,capture_output=True,text=True,timeout=60)
        self.assertEqual(result.returncode,0,result.stdout+result.stderr)
        self.assertIn("HAMMER_BROS_REGRESSION_OK cpu_frames=384",result.stdout)
        self.assertIn("HAMMER_BROS_INTEGRATION_OK",result.stdout)

    def test_original_route_slot_reuse_and_lethal_contact(self):
        eve=tool_path("eve")
        if not eve.is_file(): self.skipTest("set EVE_EXE for native Squirrel regression")
        result=subprocess.run([str(eve),"run","--no-window","-r",
                               "tools/regression/hammer_bros_contact.nut"],
                              cwd=ROOT,capture_output=True,text=True,timeout=60)
        self.assertEqual(result.returncode,0,result.stdout+result.stderr)
        self.assertIn("HAMMER_BROS_CONTACT_OK frames=1199 death=1198",result.stdout)


if __name__=="__main__": unittest.main()
