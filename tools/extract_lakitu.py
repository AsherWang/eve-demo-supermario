"""Extract Lakitu/Spiny assets by executing the verified NTSC ROM renderer.

Offline only; no reference code, ROM, or emulator is loaded by the runtime.
"""
from __future__ import annotations
import argparse
import hashlib
import json
from pathlib import Path
from PIL import Image
from py65.devices.mpu6502 import MPU
from extract_smb_assets import find_once, tile_image

ROOT = Path(__file__).resolve().parents[1]
ROM_SHA = "f61548fdf1670cffefcc4f0b7bdcdd9eaba0c226e3b74f8666071496988248de"


class Original:
    def __init__(self, path):
        self.rom = Path(path).read_bytes()
        if hashlib.sha256(self.rom).hexdigest() != ROM_SHA:
            raise ValueError("Expected verified NTSC Super Mario Bros. (World) ROM")
        self.prg = self.rom[16:32784]
        self.chr = self.rom[32784:]
        self.addresses = {
            "move_lakitu": self.find("153040b51e2920") + 3,
            "spawn": self.find("a9808d8f07a004") - 9,
            "render": self.find("b5cf8502adae038505bce50684eb"),
            "normal_move": self.find("a000b51e2940"),
            "background": self.find("01010202020510f0") + 8,
            "offscreen": self.find("b516c914f0"),
        }
        start = self.find("a9009dc50320")
        # RunNormalEnemies: six consecutive JSRs after clearing attributes.
        for i, name in enumerate(("offscreen_bits", "relative", "render", "bbox", "background", "enemies_collision", "player_collision")):
            p = start + 5 + 3*i
            assert self.prg[p-0x8000] == 0x20
            self.addresses[name] = int.from_bytes(self.prg[p-0x8000+1:p-0x8000+3], "little")

    def find(self, signature):
        return find_once(self.prg, bytes.fromhex(signature), signature) + 0x8000

    def cpu(self):
        cpu = MPU()
        cpu.memory[0x8000:0x10000] = self.prg
        return cpu

    def call(self, cpu, name, slot=0, a=0, y=0):
        cpu.x=slot;cpu.y=y;cpu.a=a;cpu.sp=0xfd;cpu.p=0x30
        cpu.memory[8]=slot
        cpu.memory[0x1fe]=0xff;cpu.memory[0x1ff]=0x6f
        cpu.pc=self.addresses[name] if isinstance(name,str) else name
        for _ in range(10000):
            cpu.step()
            if cpu.pc==0x7000: return
        raise RuntimeError(f"ROM routine {name} did not return at {cpu.pc:04x}")

    def oam(self, kind, state=0, direction=1, frame=8, timer=32, stopped=0):
        cpu=self.cpu();m=cpu.memory
        m[0x16]=kind;m[0x1e]=state;m[0x46]=direction;m[9]=frame
        m[0xcf]=80;m[0xb6]=1;m[0x3ae]=64;m[0x6e5]=0x30
        m[0x78f]=timer;m[0x747]=stopped
        self.call(cpu,"render")
        return [m[0x230+i:0x234+i] for i in range(0,24,4)]


def extract(rom_path, output):
    original=Original(rom_path);prg=original.prg
    palette=find_once(prg,bytes.fromhex("3f00200f291a0f0f36170f0f30210f0f27170f"),"ground palette")
    palettes=[list(prg[palette+3+i:palette+7+i]) for i in range(0,32,4)]
    output=Path(output);output.mkdir(parents=True,exist_ok=True)
    records={}
    for kind, ident in (("lakitu",17),("spiny",18),("egg",18)):
        for direction in (1,2):
            for phase in range(3):
                state=0x22 if phase==2 else (5 if kind=="egg" else 0)
                cells=original.oam(ident,state,direction,8 if phase!=1 else 0,8 if phase==1 else 32)
                name=f"{kind}-{direction}-{phase}"
                records[name]=cells
                preview=Image.new("RGBA",(16,24))
                for index,(y,tile,attr,x) in enumerate(cells):
                    cell=tile_image(original.chr,tile,palettes[4+(attr&3)],0,True,bool(attr&64),bool(attr&128))
                    cell.save(output/f"{name}-cell-{index}.png")
                    if y!=0xf8: preview.alpha_composite(cell,(x-64,y-80))
                preview.save(output/f"{name}.png")
    evidence={"rom_sha256":ROM_SHA,"engine":"py65 MPU6502", "routines":original.addresses,
        "sources":["game/enemies/stream_and_initialization.asm:handler_spawn_lakitu_or_spiny",
                   "game/enemies/special_behaviors.asm:handler_move_lakitu",
                   "game/enemies/runtime.asm:sub_move_normal_enemy",
                   "game/collisions/enemy_background.asm", "game/collisions/actors.asm",
                   "game/collisions/projectiles.asm", "rendering/actors/enemies.asm"],
        "palettes":palettes[4:],"oam_origin":[64,80],"oam":records}
    (output/"provenance.json").write_text(json.dumps(evidence,indent=2)+"\n",newline="\n")
    return evidence


if __name__=="__main__":
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--rom",type=Path,default=ROOT/"roms/Super Mario Bros. (World).nes")
    parser.add_argument("--output",type=Path,default=ROOT/"assets/lakitu")
    args=parser.parse_args()
    result=extract(args.rom,args.output)
    print(json.dumps({"rom_sha256":result["rom_sha256"],"routines":result["routines"],"variants":len(result["oam"])}))
