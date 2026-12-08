"""CPU-only diagnosis of the Koopa entering 3-2 after a continuous 3-1 movie.

Compare live coordinates separately from the buffered draw coordinates and CHR
frame. A live-coordinate mismatch must not be hidden by a drawEnemy offset.
"""
import argparse
import hashlib
import json
from pathlib import Path
import subprocess

from common import expand_input_masks, load_movie, tool_path

ROOT = Path(__file__).resolve().parents[2]


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--reference-ram', required=True, type=Path)
    parser.add_argument('--output', required=True, type=Path)
    parser.add_argument('--movie', type=Path,
                        default=ROOT / 'tests/parity/movies/world-3-1-contact-clear.json')
    parser.add_argument('--eve', type=Path, default=tool_path('eve'))
    parser.add_argument('--start', type=int, default=2157)
    args = parser.parse_args()
    movie = load_movie(args.movie)
    if (movie.get('world'), movie.get('level')) != (3, 1):
        parser.error('requires a continuous World 3-1 movie')
    source = '''
eve_init <- function() {};eve_update <- function(dt) {};eve_render <- function() {};eve_quit <- function() {};
dofile("main.nut");loadTexture=function(path){return path;};loadAssets();PARITY_MOVIE_ENABLED=false;
local g=createGame();startLevel(g,3,1);initializeWorld31Parity(g);
g.player.parityOriginFriction=true;parityInitialize(g);
local masks=MASKS;
for(local f=0;f<masks.len();f+=1) {
    g.parity.frame=f;g.parity.eventSequence=0;g.parity.inputMask=masks[f];parityApplyMask(g,masks[f]);
    if(f==0) g.nesFrameCounter=(g.nesFrameCounter+1)&255;else simulateFixed(g,FIXED_DT);
    g.input.jumpQueued=false;g.input.fireQueued=false;g.input.resetQueued=false;
    if(f>=START && isWorld32(g)) foreach(e in g.goombas)
        if(e.alive && e.awake && e.slot==0 && e.kind=="koopa") {
            print("ENEMY_OAM "+f+" "+e.x+" "+floor(e.displayX-visualCameraX(g))+" "+
                (e.displayY+e.displayHeight-24.0+1.0)+" "+e.displayGfxFrame+" "+e.displayFacing+"\\n");
        }
}
print("ENEMY_OAM_COMPLETE\\n");
'''.replace('MASKS', json.dumps(expand_input_masks(movie))).replace('START', str(args.start))
    args.output.mkdir(parents=True, exist_ok=False)
    (args.output / 'trace.nut').write_text(source)
    result = subprocess.run([str(args.eve.resolve()), 'run', '--no-window', '-r',
                             str((args.output / 'trace.nut').resolve())],
                            cwd=ROOT, capture_output=True, text=True, timeout=90)
    (args.output / 'native.log').write_text(result.stdout + result.stderr)
    if result.returncode or 'ENEMY_OAM_COMPLETE' not in result.stdout:
        raise RuntimeError('native CPU trace failed; see native.log')
    ram = {r['frame']: bytes.fromhex(r['ram_hex'])
           for r in map(json.loads, args.reference_ram.read_text().splitlines())}
    rows = []
    for line in result.stdout.splitlines():
        if not line.startswith('ENEMY_OAM '):
            continue
        f, live_x, draw_x, draw_y, gfx, facing = map(float, line.split()[1:])
        f = int(f)
        current, prepared = ram[f], ram[f-1]
        # Enemy_SprDataOffset is already shuffled for the NEXT engine pass.
        # Select the visible top-left Koopa cell by CHR and attribute instead.
        cells = [(off, prepared[0x200+off:0x204+off]) for off in range(0x28, 256, 4)
                 if prepared[0x201+off] in (0xa0, 0xa5) and prepared[0x202+off] == 0x41
                 and prepared[0x200+off] < 239]
        if len(cells) != 1 or facing != -1:
            raise RuntimeError(f'frame {f}: expected one left-facing Koopa head, got {cells}')
        off, cell = cells[0]
        ref_x = current[0x6e]*256 + current[0x87] + current[0x401]/256
        rows.append({'frame': f, 'native_live_x': live_x, 'reference_live_x': ref_x,
                     'native_draw_x': draw_x, 'reference_oam_x': cell[3],
                     'native_draw_y': draw_y, 'reference_visible_y': cell[0]+1,
                     'native_chr': 0xa0 if gfx else 0xa5, 'reference_chr': cell[1],
                     'reference_oam_offset': off})
    if not rows:
        raise RuntimeError('no tail Koopa rows found')
    summary = {
        'movie_sha256': hashlib.sha256(args.movie.read_bytes()).hexdigest(),
        'reference_ram_sha256': hashlib.sha256(args.reference_ram.read_bytes()).hexdigest(),
        'render_sha256': hashlib.sha256((ROOT / 'scripts/render.nut').read_bytes()).hexdigest(),
        'rows': rows,
        'live_x_deltas': sorted({r['native_live_x']-r['reference_live_x'] for r in rows}),
        'draw_x_deltas': sorted({r['native_draw_x']-r['reference_oam_x'] for r in rows}),
        'chr_mismatches': sum(r['native_chr'] != r['reference_chr'] for r in rows),
        'y_mismatches': sum(r['native_draw_y'] != r['reference_visible_y'] for r in rows),
    }
    (args.output / 'diagnosis.json').write_text(json.dumps(summary, indent=2) + '\n')
    print(json.dumps({k: v for k, v in summary.items() if k != 'rows'}))


if __name__ == '__main__':
    main()
