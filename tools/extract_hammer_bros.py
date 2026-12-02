"""Extract ID5 graphics and optional CPU-executed gravity vectors from NTSC ROM.

python tools/extract_hammer_bros.py --rom <ROM> [--fixture]
--fixture requires py65 (only the offline extractor, never the game).
"""
from __future__ import annotations
import argparse
import hashlib
import json
from pathlib import Path
from PIL import Image
from extract_smb_assets import find_once, compose_sprite, tile_image

ROOT = Path(__file__).resolve().parents[1]
ROM_SHA = "f61548fdf1670cffefcc4f0b7bdcdd9eaba0c226e3b74f8666071496988248de"


def extract(rom_path: Path, output: Path, fixture: bool = False):
    rom = rom_path.read_bytes()
    if hashlib.sha256(rom).hexdigest() != ROM_SHA:
        raise ValueError("Expected verified Super Mario Bros. (World) NTSC ROM")
    prg, chr_data = rom[16:32784], rom[32784:]
    gfx = find_once(prg, bytes.fromhex("fcfcaaabacadfcfcaeafb0b1"), "EnemyGraphicsTable")
    pal = find_once(prg, bytes.fromhex("3f00200f291a0f0f36170f0f30210f0f27170f"), "ground palette")
    palettes = [list(prg[pal+3+i:pal+7+i]) for i in range(0,32,4)]
    output.mkdir(parents=True, exist_ok=True)
    frames=[]
    for frame in range(4):
        tiles=prg[gfx+(28+frame)*6:gfx+(29+frame)*6]
        frames.append(list(tiles))
        image=compose_sprite(chr_data,tiles,palettes[5],3)
        for direction in range(2):
            # DrawEnemyObjRow reverses both tiles and pixels for direction 2.
            # Runtime index 0 means left; raw graphics table faces right.
            oriented=image if direction==1 else image.transpose(Image.Transpose.FLIP_LEFT_RIGHT)
            oriented.save(output/f"bro-{direction}-{frame}.png")
            if frame==0:
                oriented.transpose(Image.Transpose.FLIP_TOP_BOTTOM).save(output/f"bro-dead-{direction}.png")
    # Seven adjacent DrawHammer ROM tables, not hand-drawn substitutes.
    signature=bytes.fromhex("0400040000040004000800080800080080828183818380820303c3c3")
    hammer=find_once(prg,signature,"DrawHammer tables")
    tables=[list(prg[hammer+i:hammer+i+4]) for i in range(0,28,4)]
    for frame in range(4):
        image=Image.new("RGBA",(16,16))
        attr=tables[6][frame]
        x=y=0
        for index in range(2):
            tile=tile_image(chr_data,tables[4+index][frame],palettes[4+(attr&3)],0,True,
                            bool(attr&64),bool(attr&128))
            tile.save(output/f"hammer-{frame}-sprite-{index}.png")
            # DrawHammer's second ADC starts from the first sprite coordinate.
            x+=tables[index*2][frame]
            y+=tables[index*2+1][frame]
            image.alpha_composite(tile,(x,y))
        image.save(output/f"hammer-{frame}.png")
    for path in output.glob("bro-*.png"):
        if "-cell-" in path.stem: continue
        image=Image.open(path)
        for cell in range(6):
            x,y=(cell%2)*8,(cell//2)*8
            image.crop((x,y,x+8,y+8)).save(output/f"{path.stem}-cell-{cell}.png")
    evidence={"rom_sha256":ROM_SHA,"enemy_graphics_cpu":gfx+0x8000,
              "hammer_tables_cpu":hammer+0x8000,"bro_tiles":frames,
              "hammer_tables":tables,"bro_palette":palettes[5],"hammer_palette":palettes[7],
              "source_root":"smb1_src/src", "sources":[
                  "game/enemies/runtime.asm:handler_move_hammer_bro",
                  "game/objects/dynamic.asm:sub_process_hammer_object",
                  "game/physics/movement.asm:sub_apply_object_gravity",
                  "game/collisions/enemy_background.asm:loc_handle_hammer_bro_background_collision",
                  "game/collisions/actors.asm:tbl_stomped_enemy_points",
                  "game/collisions/projectiles.asm:sub_player_hammer_collision",
                  "rendering/actors/enemies.asm", "rendering/actors/misc.asm"]}
    (output/"provenance.json").write_text(json.dumps(evidence,indent=2)+"\n",newline="\n")
    if fixture:
        from py65.devices.mpu6502 import MPU
        address=find_once(prg,bytes.fromhex("48bd1604187d33049d1604"),"ImposeGravity")+0x8000
        cases=[]
        for speed,force,maximum in [(-6,0x3d,3),(-3,0x3d,3),(0,0x3d,3),(-2,0x10,4)]:
            cpu=MPU();cpu.memory[0x8000:0x10000]=prg
            cpu.memory[0x9f]=speed&255;cpu.memory[0xce]=120;cpu.memory[0xb5]=1
            rows=[]
            for frame in range(96):
                cpu.memory[0]=force;cpu.memory[2]=maximum
                cpu.a=0;cpu.x=0;cpu.sp=0xfd
                cpu.memory[0x1fe]=0xff;cpu.memory[0x1ff]=0x6f;cpu.pc=address
                for _ in range(300):
                    cpu.step()
                    if cpu.pc==0x7000: break
                else: raise RuntimeError("ROM gravity routine did not return")
                sy=cpu.memory[0x9f];sy=sy-256 if sy&128 else sy
                rows.append([cpu.memory[0xb5]*256+cpu.memory[0xce]-256,sy,
                             cpu.memory[0x433],cpu.memory[0x416]])
            cases.append({"speed":speed,"force":force,"maximum":maximum,"rows":rows})
        data={"rom_sha256":ROM_SHA,"cpu_routine":address,"engine":"py65 MPU6502","cases":cases}
        dest=ROOT/"tests/fixtures/hammer_bros_gravity.json"
        dest.parent.mkdir(parents=True,exist_ok=True)
        dest.write_text(json.dumps(data,indent=2)+"\n",newline="\n")
        nut_cases=["{speed=%d,force=%d,maximum=%d,rows=%s}" %
                   (c["speed"],c["force"],c["maximum"],json.dumps(c["rows"])) for c in cases]
        (dest.with_suffix(".nut")).write_text("// Executed original ROM ImposeGravity via py65.\nHAMMER_BROS_GRAVITY <- ["+",\n".join(nut_cases)+"];\n",newline="\n")
    return evidence


if __name__ == "__main__":
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--rom",type=Path,default=ROOT/"roms/Super Mario Bros. (World).nes")
    parser.add_argument("--output",type=Path,default=ROOT/"assets/hammer-bros")
    parser.add_argument("--fixture",action="store_true")
    args=parser.parse_args()
    print(json.dumps(extract(args.rom,args.output,args.fixture)))
