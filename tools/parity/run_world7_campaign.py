"""Build candidates, then independently replay a fixed World 7 campaign movie.

The builder observes stage transitions only to select controller input. Its log
is diagnostic; acceptance here is a separate fixed-input host gameplay replay.
"""
from pathlib import Path
import argparse
import hashlib
import json
import subprocess
import sys

import run_gameplay_route
from common import NES_BUTTON_BITS, expand_input_masks, load_movie, tool_path

ROOT = Path(__file__).resolve().parents[2]
SOURCES = ['world-7-1-main-complete.json', 'world-7-2-main-complete.json',
           'world-7-3-main-complete.json', 'world-7-4-correct-clear.json']


def validate_campaign(rows, movie):
    reasons = []
    if (movie.get('world'), movie.get('level')) != (7, 1):
        reasons.append('campaign must start at normal 7-1 entrance')
    if len(rows) != movie['frames'] + 1 or [r['frame'] for r in rows] != list(range(len(rows))):
        reasons.append('missing, extra or non-contiguous frames')
    stages = []
    for row in rows:
        stage = (row['world'], row['level'])
        if not stages or stages[-1] != stage:
            stages.append(stage)
    if stages != [(7, 1), (7, 2), (7, 3), (7, 4), (8, 1)]:
        reasons.append(f'incorrect stage sequence: {stages}')
    deaths = [r['frame'] for r in rows if r['dead'] or r['state'] in ('deathReload', 'gameOver')]
    if deaths or (rows and min(r['lives'] for r in rows) < rows[0]['lives']):
        reasons.append('death or life loss')
    for stage in range(1, 5):
        if not any((r['world'], r['level'], r['state']) == (7, stage, 'playing') for r in rows):
            reasons.append(f'no normal gameplay in 7-{stage}')
    tail = [r for r in rows if (r['world'], r['level'], r['state']) == (8, 1, 'playing')]
    if not tail or rows[-1] != tail[-1] or tail[-1]['x'] <= tail[0]['x'] + 16:
        reasons.append('8-1 control and subsequent rightward movement not demonstrated')
    transitions = []
    for row in rows:
        key = (row['world'], row['level'])
        if row['state'] == 'playing' and key not in [(r['world'], r['level']) for r in transitions]:
            transitions.append(row)
    return dict(passed=not reasons, reasons=reasons, frames=max(0, len(rows) - 1),
                start=rows[0] if rows else None, end=rows[-1] if rows else None,
                stages=stages, first_control=transitions, death_frames=deaths,
                scope='continuous fixed-controller normal-entry host gameplay only; not original-ROM strict gates',
                campaign_validator_sha256=hashlib.sha256(Path(__file__).read_bytes()).hexdigest())


def encode_masks(masks):
    inputs = []
    start = 0
    for end in range(1, len(masks) + 1):
        if end == len(masks) or masks[end] != masks[start]:
            if masks[start]:
                inputs.append(dict(start=start, end=end - 1,
                    buttons=[name for name, bit in NES_BUTTON_BITS.items() if masks[start] & bit]))
            start = end
    return inputs


def build(output, movie_path, skips, source_paths=None):
    output.mkdir(parents=True, exist_ok=True)
    sources = [p.resolve() for p in source_paths] if source_paths else [ROOT / 'tests/parity/movies' / name for name in SOURCES]
    source_movies = [load_movie(p) for p in sources]
    if [(m.get('world'), m.get('level')) for m in source_movies] != [(7, i) for i in range(1, 5)]:
        raise ValueError('Sources must be 7-1, 7-2, 7-3, 7-4 in that order')
    masks = [expand_input_masks(m) for m in source_movies]
    script = output / 'builder.nut'
    script.write_text('''eve_init<-function(){};eve_update<-function(dt){};eve_render<-function(){};eve_quit<-function(){};
dofile("main.nut");loadTexture=function(path){return path;};loadAssets();PARITY_MOVIE_ENABLED=false;
local g=createGame();startLevel(g,7,1);
local sources=''' + json.dumps(masks) + ';local skips=' + json.dumps(skips) + ''';
local active=0,index=skips[0],tail=0;
for(local f=0;f<24000;f+=1) {
    local mask=0;
    if(g.world==7) {
        if(g.level-1!=active && g.state=="playing") {
            active=g.level-1;index=skips[active];
            print("ENTRY "+f+" "+g.world+" "+g.level+"\\n");
        }
        if(g.level-1==active) {if(index>=0 && index<sources[active].len()) mask=sources[active][index];index+=1;}
    } else if(g.world==8 && g.level==1 && g.state=="playing") {mask=130;tail+=1;}
    print("INPUT "+mask+"\\n");
    parityApplyMask(g,mask);simulateFixed(g,FIXED_DT);
    g.input.jumpQueued=false;g.input.fireQueued=false;g.input.startQueued=false;
    print("POSITION "+f+" "+g.world+" "+g.level+" "+g.state+" "+g.player.x+" "+g.player.y+" "+g.lives+"\\n");
    if(g.player.dead || g.lives<3 || g.state=="gameOver") {print("BUILD_FAILED\\n");break;}
    if(tail>=40) {print("BUILD_COMPLETE\\n");break;}
}
''', encoding='utf-8', newline='\n')
    result = subprocess.run([str(tool_path('eve')), 'run', '--no-window', '-r', str(script)],
                            cwd=ROOT, capture_output=True, text=True, timeout=180)
    (output / 'builder.log').write_text(result.stdout + '\n' + result.stderr, encoding='utf-8')
    recorded = [int(line[6:]) for line in result.stdout.splitlines() if line.startswith('INPUT ')]
    candidate = dict(schema='smb-parity-movie-v1', name='world-7-campaign-gameplay',
                     world=7, level=1, level_id='7-1', frames=len(recorded),
                     description='Fixed controller-only continuous normal host gameplay from 7-1 through 8-1 movement. Gameplay supplement, not strict original parity.',
                     inputs=encode_masks(recorded), capture_frames=[0, len(recorded) - 1])
    (output / 'candidate.json').write_text(json.dumps(candidate, indent=2) + '\n', encoding='utf-8', newline='\n')
    provenance = dict(source_movies=[dict(path=p.relative_to(ROOT).as_posix(), sha256=hashlib.sha256(p.read_bytes()).hexdigest()) for p in sources],
                      source_skip_frames=skips, complete='BUILD_COMPLETE' in result.stdout,
                      exit_code=result.returncode, generated_frames=len(recorded),
                      scope='adaptive construction diagnostic only; independent fixed-input replay required')
    (output / 'build-summary.json').write_text(json.dumps(provenance, indent=2) + '\n', encoding='utf-8')
    print(json.dumps(provenance))
    if result.returncode or not provenance['complete']:
        return 1
    movie_path.parent.mkdir(parents=True, exist_ok=True)
    movie_path.write_text(json.dumps(candidate, indent=2) + '\n', encoding='utf-8', newline='\n')
    return 0


if __name__ == '__main__':
    if '--build' in sys.argv:
        parser = argparse.ArgumentParser(description=__doc__)
        parser.add_argument('--build', action='store_true')
        parser.add_argument('--movie', type=Path, required=True)
        parser.add_argument('--output', type=Path, required=True)
        parser.add_argument('--source-skips', type=int, nargs=4, default=[0, 0, 0, 0])
        parser.add_argument('--sources', type=Path, nargs=4, help='Stage 7-1 through 7-4 source movies; skips may be negative to insert neutral waits')
        args = parser.parse_args()
        raise SystemExit(build(args.output.resolve(), args.movie.resolve(), args.source_skips, args.sources))
    run_gameplay_route.validate_route = validate_campaign
    raise SystemExit(run_gameplay_route.main())
