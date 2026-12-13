"""Offline verified ROM extraction for 6/7/8-1 entrances only (48 columns)."""
from pathlib import Path
import argparse
import hashlib
import json
from extract_smb_assets import METATILE_COUNTS, compose_metatile, compose_sprite, compose_koopa_shell, find_once
from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
SHA256 = 'f61548fdf1670cffefcc4f0b7bdcdd9eaba0c226e3b74f8666071496988248de'
POINTERS = {6: 0x2e, 7: 0x33, 8: 0x30}

def read_rom(path):
    raw = Path(path).read_bytes()
    if hashlib.sha256(raw).hexdigest() != SHA256:
        raise ValueError('Unverified ROM')
    return raw[16:32784], raw[32784:40976]

def streams(prg, world):
    pointer = POINTERS[world]
    result = {}
    for name, signature, terminator in [('AREA', '0003191c', 253), ('ENEMIES', '1f061c00', 255)]:
        table = find_once(prg, bytes.fromhex(signature), name + ' pointer table')
        index = prg[table + (pointer >> 5)] + (pointer & 31)
        address = prg[table + 4 + index] + 256 * prg[table + 38 + index]
        start = address - 0x8000
        cursor = start + (2 if name == 'AREA' else 0)
        while prg[cursor] != terminator:
            cursor += 3 if name == 'ENEMIES' and prg[cursor] & 15 == 14 else 2
        result[name] = dict(address=address, data=list(prg[start:cursor + 1]))
    return result

def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--rom', type=Path, required=True)
    args = parser.parse_args()
    prg, chr_data = read_rom(args.rom)
    ground = find_once(prg, bytes.fromhex('3f00200f291a0f0f36170f0f30210f0f27170f'), 'ground palette')
    graphics = find_once(prg, bytes.fromhex('242424242727272724242435'), 'MetatileGraphics')
    for world in POINTERS:
        data = streams(prg, world)
        palette = list(prg[ground + 3:ground + 35])
        # AreaStyle 2 requests the snow scenery palette (7-1). This is
        # independent of the day/night universal backdrop, as in the ROM.
        style = data['AREA']['data'][1] >> 6
        if style == 2:
            snow = find_once(prg, bytes.fromhex('3f00042230001000'), 'day snow palette')
            palette[:4] = prg[snow+3:snow+7]
        out = ROOT / f'assets/warp_entries/{world}1'
        out.mkdir(parents=True, exist_ok=True)
        enemy_graphics = find_once(prg, bytes.fromhex('fcfcaaabacadfcfcaeafb0b1'), 'EnemyGraphicsTable')
        for phase in range(2):
            sprite = compose_sprite(chr_data, prg[enemy_graphics+phase*6:enemy_graphics+phase*6+6], palette[28:32], 3)
            sprite.save(out / f'beetle-left-{phase}.png')
            sprite.transpose(Image.Transpose.FLIP_LEFT_RIGHT).save(out / f'beetle-right-{phase}.png')
        compose_koopa_shell(chr_data,prg[enemy_graphics+0x72:enemy_graphics+0x78],palette[28:32],True).save(out/'beetle-shell.png')
        cursor = graphics
        for group, count in enumerate(METATILE_COUNTS):
            for i in range(count):
                compose_metatile(chr_data, prg[cursor+i*4:cursor+i*4+4], palette[group*4:group*4+4]).save(out / f'metatile-{group*64+i}.png')
            cursor += count * 4
        lines = ['// Verified original streams; entrance dependency only, NOT whole-course acceptance.']
        for name, stream in data.items():
            lines.append(f'ROM_WARP_ENTRY_{world}1_{name} <- ' + json.dumps(stream['data']) + ';')
        (ROOT / f'scripts/generated/warp_entry{world}1_data.nut').write_text('\n'.join(lines)+'\n', encoding='utf-8', newline='\n')
        manifest = dict(rom_sha256=SHA256, world=world, level=1, area_pointer=POINTERS[world],
                        scope='First 48 columns / entrance dependency only; not a complete course',
                        palette=palette, area_style=style,
                        backdrop=0x0f if world==6 else 0x22, streams=data)
        (out / 'manifest.json').write_text(json.dumps(manifest, indent=2)+'\n', encoding='utf-8')
        print(world, {k: (hex(v['address']), len(v['data'])) for k,v in data.items()})

if __name__ == '__main__':
    main()
