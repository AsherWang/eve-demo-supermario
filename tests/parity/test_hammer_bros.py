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
                # Legacy combined previews are not used by the OAM renderer.
                # Validate their corrected geometry below; cells stay byte-exact.
                if path.name in {f"hammer-{f}.png" for f in range(4)}: continue
                self.assertEqual(path.read_bytes(),(ROOT/"assets/hammer-bros"/path.name).read_bytes(),path.name)
            for frame in range(4):
                expected=Image.new("RGBA",(16,16))
                positions=([(4,0),(4,8)] if frame%2==0 else [(0,4),(8,4)])
                for cell,position in enumerate(positions):
                    with Image.open(output/f"hammer-{frame}-sprite-{cell}.png") as image:
                        expected.alpha_composite(image,position)
                with Image.open(output/f"hammer-{frame}.png") as image:
                    self.assertEqual(image.tobytes(),expected.tobytes())

    def test_throw_mask_against_executed_rom(self):
        rom=Path(os.environ.get("SMB_ROM",str(ROOT/"roms/Super Mario Bros. (World).nes")))
        if not rom.exists(): self.skipTest("set SMB_ROM to verified local ROM")
        from hashlib import sha256
        from py65.devices.mpu6502 import MPU
        data=rom.read_bytes();self.assertEqual(sha256(data).hexdigest(),ROM_SHA)
        prg=data[16:32784]
        signature=bytes.fromhex("7f3f1f0f0703010080c0e0f0f8fcfeff070f07")
        self.assertEqual(prg.count(signature),1)
        address=0x8000+prg.index(signature)+len(signature)
        cpu=MPU();cpu.memory[0x8000:0x10000]=prg
        for camera in (512,767,768,1007):
            for relative in range(-256,513):
                x=camera+relative
                cpu.memory[0x6e]=x>>8;cpu.memory[0x87]=x&255
                for side,edge in enumerate((camera,camera+255)):
                    cpu.memory[0x71a+side]=edge>>8;cpu.memory[0x71c+side]=edge&255
                cpu.x=1;cpu.sp=0xfd;cpu.pc=address
                cpu.memory[0x1fe]=0xff;cpu.memory[0x1ff]=0x6f
                for _ in range(150):
                    cpu.step()
                    if cpu.pc==0x7000: break
                else: self.fail("ROM horizontal offscreen routine did not return")
                self.assertEqual(((cpu.a>>4)&12)==0,0<relative<=247,(camera,relative,cpu.a))

    def test_native_scenarios(self):
        eve=tool_path("eve")
        if not eve.is_file(): self.skipTest("set EVE_EXE for native Squirrel regression")
        result=subprocess.run([str(eve),"run","--no-window","-r","tools/regression/hammer_bros.nut"],
                              cwd=ROOT,capture_output=True,text=True,timeout=60)
        self.assertEqual(result.returncode,0,result.stdout+result.stderr)
        self.assertIn("HAMMER_BROS_REGRESSION_OK cpu_frames=384",result.stdout)
        self.assertIn("HAMMER_BROS_INTEGRATION_OK",result.stdout)
        self.assertIn("HAMMER_BROS_OAM_EDGE_OK",result.stdout)

    def test_original_throw_route_ram(self):
        eve=tool_path("eve")
        if not eve.is_file(): self.skipTest("set EVE_EXE for native Squirrel regression")
        result=subprocess.run([str(eve),"run","--no-window","-r",
                               "tools/regression/hammer_bros_throw.nut"],
                              cwd=ROOT,capture_output=True,text=True,timeout=60)
        self.assertEqual(result.returncode,0,result.stdout+result.stderr)
        self.assertIn("HAMMER_THROW_ROUTE_OK frames=1100 spawn=682,698",result.stdout)

    def test_original_route_slot_reuse_and_lethal_contact(self):
        eve=tool_path("eve")
        if not eve.is_file(): self.skipTest("set EVE_EXE for native Squirrel regression")
        result=subprocess.run([str(eve),"run","--no-window","-r",
                               "tools/regression/hammer_bros_contact.nut"],
                              cwd=ROOT,capture_output=True,text=True,timeout=60)
        self.assertEqual(result.returncode,0,result.stdout+result.stderr)
        self.assertIn("HAMMER_BROS_CONTACT_OK frames=1199 death=1198",result.stdout)


if __name__=="__main__": unittest.main()
