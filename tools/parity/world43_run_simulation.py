"""Replay fixed inputs through the real simulation; no route-time state patches.

This CPU diagnostic proves playability only, never frame/APU/audio acceptance.
"""
from pathlib import Path
import argparse
import json
import subprocess
from common import load_movie, expand_input_masks, sha256_file, tool_path

ROOT = Path(__file__).resolve().parents[2]

def run(movie_path, output):
    movie = load_movie(movie_path)
    if (movie.get('world'), movie.get('level')) != (4, 3):
        raise ValueError('World 4-3 movie required')
    if movie.get('checkpoint_page', 0) != 0:
        raise ValueError('Normal entrance required')
    output.mkdir(parents=True, exist_ok=True)
    source = output / 'replay.nut'
    source.write_text('''eve_init <- function() {};eve_update <- function(dt) {};eve_render <- function() {};eve_quit <- function() {};
dofile("main.nut");loadTexture=function(path) {return path;};loadAssets();PARITY_MOVIE_ENABLED=false;
loadWorld43Assets();
local g=createGame();startLevel(g,4,3);parityInitialize(g);
local collectedCoins={},firstPower=-1;
local masks='''+json.dumps(expand_input_masks(movie))+''';
for(local f=0;f<masks.len();f+=1) {
    g.parity.frame=f;g.parity.inputMask=masks[f];parityApplyMask(g,masks[f]);
    simulateFixed(g,FIXED_DT);
    g.input.jumpQueued=false;g.input.fireQueued=false;g.input.resetQueued=false;
    if(isWorld43(g)) {
        if(g.player.big && firstPower<0) firstPower=f;
        foreach(c in g.levelCoins) if(!c.active)
            collectedCoins[c.x.tointeger()+":"+c.y.tointeger()] <- true;
    }
    print("STATE "+parityStateJson(g,f)+"\\n");


    print("ROUTE "+f+" "+g.player.x+" "+g.player.y+" "+g.state+" "+g.lives+"\\n");
}
local coverage="COVERAGE ";foreach(key,value in collectedCoins) coverage+=key+" ";print(coverage+"\\n");
print("POWERUP "+firstPower+"\\n");
print("SIMULATION_COMPLETE\\n");
''', encoding='utf-8', newline='\n')
    result = subprocess.run([str(tool_path('eve')), 'run', '--no-window', '-r', str(source.resolve())],
                            cwd=ROOT, capture_output=True, text=True, timeout=120)
    (output/'engine.log').write_text(result.stdout+'\n'+result.stderr, encoding='utf-8', newline='\n')
    states = [json.loads(line[6:]) for line in result.stdout.splitlines() if line.startswith('STATE ')]
    routes = [line.split()[1:] for line in result.stdout.splitlines() if line.startswith('ROUTE ')]
    if result.returncode or len(states)!=movie['frames'] or 'SIMULATION_COMPLETE' not in result.stdout:
        raise RuntimeError('Replay failed: '+str(output/'engine.log'))
    (output/'state.jsonl').write_text(''.join(json.dumps(s)+'\n' for s in states), encoding='utf-8', newline='\n')
    coverage=next((line.split()[1:] for line in result.stdout.splitlines() if line.startswith('COVERAGE ')),[])
    power=next((int(line.split()[1]) for line in result.stdout.splitlines() if line.startswith('POWERUP ')), -1)
    complete = next((int(r[0]) for r in routes if r[3]=='levelComplete'), None)
    flag = next((int(r[0]) for r in routes if r[3] in ('flagSlide','endLevel')), None)
    lives = min(int(r[4]) for r in routes)
    controls = [s for s in states if s['world']==4 and s['level']==4 and
                s['state']=='playing' and s['rom_state']['game_engine_subroutine']==8]
    driven = [s for s in controls if s['input_mask'] & 0xc0]
    tail_passed = bool(driven) and len(driven)>=30 and controls[-1]['frame']==len(states)-1 and \
        controls[-1]['player']['x']>driven[0]['player']['x']
    report = dict(movie_sha256=sha256_file(movie_path),frames=len(states),collected_map_coins=sorted(coverage),powerup_collection_frame=power,entrance_x=float(routes[0][1]),
                  flag_frame=flag,settlement_frame=complete,minimum_lives=lives,
                  next_stage_control_frame=controls[0]['frame'] if controls else None,
                  next_stage_directional_frames=len(driven),next_stage_control_tail=tail_passed,
                  final_world=states[-1]['world'],final_level=states[-1]['level'],
                  final_x=states[-1]['player']['x'],
                  successful_normal_route=complete is not None and lives==3 and float(routes[0][1])==40,
                  strict_parity_accepted=False,
                  limitation='CPU gameplay diagnostic. Shared next-stage loader and all six strict parity gates require separate evidence.')
    (output/'summary.json').write_text(json.dumps(report,indent=2)+'\n',encoding='utf-8', newline='\n')
    print(json.dumps(report,indent=2))
    return report

if __name__=='__main__':
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--movie',type=Path,required=True)
    parser.add_argument('--output',type=Path,required=True)
    parser.add_argument('--require-clear',action='store_true')
    args=parser.parse_args();report=run(args.movie,args.output.resolve())
    if args.require_clear and not report['successful_normal_route']: raise SystemExit(1)
