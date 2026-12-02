"""Replay controller-only 3-2 route in a standalone CPU integration harness."""
import argparse
import json
import subprocess
from pathlib import Path
from common import load_movie, expand_input_masks, tool_path, sha256_file
from world32_harness import PRELUDE

ROOT = Path(__file__).resolve().parents[2]

def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--movie', type=Path, required=True)
    parser.add_argument('--output', type=Path, required=True)
    parser.add_argument('--require-clear', action='store_true')
    args = parser.parse_args()
    movie = load_movie(args.movie)
    if (movie.get('world'), movie.get('level')) != (3, 2):
        parser.error('requires World 3-2')
    if any(k in movie for k in ('checkpoint_page','test_state','invulnerable','teleport')):
        parser.error('normal entrance only')
    out = args.output.resolve()
    out.mkdir(parents=True, exist_ok=False)
    source = PRELUDE + '''
local g=createGame();startLevel(g,3,2);parityInitialize(g);
local masks=''' + json.dumps(expand_input_masks(movie)) + ''';
for(local f=0;f<masks.len();f+=1) {
    g.parity.frame=f;g.parity.eventSequence=0;g.parity.inputMask=masks[f];
    parityApplyMask(g,masks[f]);simulateFixed(g,FIXED_DT);
    g.input.jumpQueued=false;g.input.fireQueued=false;g.input.resetQueued=false;
    print("STATE "+parityStateJson(g,f)+"\\n");
    print("ROUTE "+f+" "+g.world+" "+g.level+" "+g.state+" "+g.lives+" "+g.player.x+" "+g.player.y+"\\n");
}
print("SIMULATION_COMPLETE\\n");
'''
    script=out/'replay.nut';script.write_text(source,encoding='utf-8')
    result=subprocess.run([str(tool_path('eve')),'run','--no-window','-r',str(script)],
        cwd=ROOT,capture_output=True,text=True,timeout=120)
    (out/'engine.log').write_text(result.stdout+'\n'+result.stderr,encoding='utf-8')
    rows=[json.loads(line[6:]) for line in result.stdout.splitlines() if line.startswith('STATE ')]
    route=[line.split()[1:] for line in result.stdout.splitlines() if line.startswith('ROUTE ')]
    if result.returncode or len(rows)!=movie['frames'] or 'SIMULATION_COMPLETE' not in result.stdout:
        raise RuntimeError('simulation failed: '+str(out/'engine.log'))
    (out/'state.jsonl').write_text(''.join(json.dumps(r)+'\n' for r in rows),encoding='utf-8')
    loss=[int(r[0]) for r in route if r[4]!='3' or r[3] in ('dying','deathReload','gameOver')]
    final=route[-1]
    report=dict(frames=len(rows),passed=not loss and final[1:4]==['3','2','levelComplete'],
        scope='standalone host CPU entrance-to-settlement; NOT six-gate strict acceptance',
        movie_sha256=sha256_file(args.movie),death_or_life_loss_frames=loss,
        final=final,first_states={name:next((int(r[0]) for r in route if r[3]==name),None)
            for name in ('flagSlide','flagWalk','timeBonus','raiseFlag','fireworks','levelComplete')})
    (out/'verification.json').write_text(json.dumps(report,indent=2)+'\n',encoding='utf-8')
    print(json.dumps(report,indent=2))
    if args.require_clear and not report['passed']:raise SystemExit(1)

if __name__=='__main__':main()
