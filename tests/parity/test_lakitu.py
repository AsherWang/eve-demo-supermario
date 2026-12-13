"""ROM component vectors, reproducible OAM assets, and native Squirrel checks.

These do not substitute for the normal-entry whole-level six-gate acceptance.
"""
import json
import os
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest

ROOT=Path(__file__).resolve().parents[2]
sys.path.insert(0,str(ROOT/"tools"))
from extract_lakitu import extract, ROM_SHA
from extract_lakitu_fixtures import extract as extract_fixtures
from tool_paths import tool_path


class LakituTests(unittest.TestCase):
    def rom(self):
        path=Path(os.environ.get("SMB_ROM",str(ROOT/"roms/Super Mario Bros. (World).nes")))
        if not path.is_file():self.skipTest("set SMB_ROM to verified local ROM")
        return path

    def test_provenance_and_schedule_coverage(self):
        data=json.loads((ROOT/"tests/fixtures/lakitu_cpu.json").read_text())
        self.assertEqual(data["rom_sha256"],ROM_SHA)
        self.assertEqual(data["engine"],"py65 MPU6502")
        self.assertEqual(len(data["motion"]),1800)
        self.assertEqual(len(data["render"]),580)
        self.assertEqual(len(data["schedule"]),1500)
        owners=[[e[10] for e in r[1] if e and e[0]==17] for r in data["schedule"]]
        self.assertEqual(owners[0],[1])
        self.assertTrue(any(not row for row in owners))
        self.assertTrue(any(row==[4] for row in owners))
        self.assertEqual(max(r[2][2] for r in data["schedule"]),6)

    def test_rom_asset_reproduction(self):
        rom=self.rom()
        with tempfile.TemporaryDirectory() as temp:
            output=Path(temp);extract(rom,output)
            for path in output.iterdir():
                self.assertEqual(path.read_bytes(),(ROOT/"assets/lakitu"/path.name).read_bytes(),path.name)

    def test_rom_fixture_reproduction(self):
        rom=self.rom()
        with tempfile.TemporaryDirectory() as temp:
            output=Path(temp)/"lakitu_cpu.json";extract_fixtures(rom,output)
            for suffix in (".json",".nut"):
                self.assertEqual(output.with_suffix(suffix).read_bytes(),
                                 (ROOT/"tests/fixtures"/output.with_suffix(suffix).name).read_bytes())

    def test_native_component_vectors(self):
        eve=tool_path("eve")
        if not eve.is_file():self.skipTest("set EVE_EXE for native regression")
        run=subprocess.run([str(eve),"run","--no-window","-r","tools/regression/lakitu.nut"],
                           cwd=ROOT,capture_output=True,text=True,timeout=60)
        self.assertEqual(run.returncode,0,run.stdout+run.stderr)
        for label in ("MOTION","BACKGROUND","OFFSCREEN","SPAWN","DEFEAT","CONTACT","OAM","SCHEDULE","FIREBALL"):
            self.assertIn("LAKITU_ROM_"+label+"_OK",run.stdout)

    def test_native_normal_entry_and_lifecycle(self):
        eve=tool_path("eve")
        if not eve.is_file():self.skipTest("set EVE_EXE for native regression")
        for name,markers in (("lakitu_route",["LAKITU_NORMAL_ENTRY_RAM_OK frames=240",
                                             "LAKITU_NORMAL_ENTRY_OAM_OK frames=240"]),
                             ("lakitu_main_prefix",["LAKITU_NORMAL_ENTRY_RAM_OK frames=1500",
                                                    "LAKITU_NORMAL_ENTRY_OAM_OK frames=1500"]),
                             ("lakitu_integration",["LAKITU_INTEGRATION_OK"])):
            run=subprocess.run([str(eve),"run","--no-window","-r",f"tools/regression/{name}.nut"],
                               cwd=ROOT,capture_output=True,text=True,timeout=60)
            self.assertEqual(run.returncode,0,run.stdout+run.stderr)
            for marker in markers:self.assertIn(marker,run.stdout)


if __name__=="__main__":unittest.main()
