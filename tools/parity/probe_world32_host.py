"""Fast World 3-2 state diagnostic. Does not validate rendered frames or device audio."""
from __future__ import annotations
import argparse
import json
import subprocess
from pathlib import Path
from common import expand_input_masks, load_movie, tool_path

ROOT=Path(__file__).resolve().parents[2]

def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--movie',type=Path,required=True)
    parser.add_argument('--output',type=Path,required=True)
    parser.add_argument('--integrated',action='store_true',help='Use main runtime hooks without legacy wrapper replacements')
    args=parser.parse_args()
    movie=load_movie(args.movie)
    if (movie.get('world',1),movie.get('level',1))!=(3,2):
        parser.error('only World 3-2 origins are supported')
    if any(k in movie for k in ('checkpoint_page','test_state','invulnerable','teleport')):
        parser.error('only normal course origin is supported')
    out=args.output.resolve();out.mkdir(parents=True,exist_ok=False)
    source=out/'replay.nut'
    from world32_harness import PRELUDE
    if args.integrated:
        PRELUDE='''eve_init <- function() {};eve_update <- function(dt) {};
eve_render <- function() {};eve_quit <- function() {};
dofile("main.nut");loadTexture=function(path){return path;};
loadAssets();loadWorld13Assets();loadWorld14Assets();loadWorld32Assets();
PARITY_MOVIE_ENABLED=false;
'''
    source.write_text(PRELUDE+"local g=createGame();startLevel(g,3,2);initializeWorld32Parity(g);\n"+
        'parityInitialize(g);g.player.parityOriginFriction=true;\nlocal masks='+json.dumps(expand_input_masks(movie))+';\n'+r"""
for(local f=0;f<masks.len();f+=1) {
    g.parity.frame=f;g.parity.inputMask=masks[f];parityApplyMask(g,masks[f]);
    if(f==0) g.nesFrameCounter=(g.nesFrameCounter+1)&255;
    else simulateFixed(g,FIXED_DT);
    g.input.jumpQueued=false;g.input.fireQueued=false;g.input.resetQueued=false;
    print("STATE "+parityStateJson(g,f)+"\n");
    print("WALKERS "+world32WalkerStateJson(g)+"\n");
}
print("SIMULATION_COMPLETE\n");
""",encoding='utf-8')
    result=subprocess.run([str(tool_path('eve')),'run','--no-window','-r',str(source)],cwd=ROOT,capture_output=True,text=True,timeout=90)
    (out/'engine.log').write_text(result.stdout+'\n'+result.stderr,encoding='utf-8')
    rows=[json.loads(line[6:]) for line in result.stdout.splitlines() if line.startswith('STATE ')]
    walkers=[json.loads(line[8:]) for line in result.stdout.splitlines() if line.startswith('WALKERS ')]
    if result.returncode or len(rows)!=movie['frames'] or 'SIMULATION_COMPLETE' not in result.stdout:
        raise RuntimeError('simulation failed; inspect '+str(out/'engine.log'))
    if len(walkers)!=len(rows):raise RuntimeError('missing walker diagnostics')
    for row,actors in zip(rows,walkers):row['world32_walkers']=actors
    (out/'state.jsonl').write_text(''.join(json.dumps(row)+'\n' for row in rows),encoding='utf-8')
    print(f'{len(rows)} simulation states: {out}; image/device-audio acceptance not checked')

if __name__=='__main__':
    main()
