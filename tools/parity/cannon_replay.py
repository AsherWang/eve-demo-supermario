"""Controller-only CPU replay with cannon RAM diagnostics; not six-gate acceptance."""
import argparse
import json
import subprocess
import shutil
from pathlib import Path
from common import load_movie, tool_path
from run_actual import squirrel_source
from search_world51_route import PRELUDE, prepare


def run(movie_path, output, project=None):
    movie = load_movie(movie_path)
    stage = movie['level']
    if (movie['world'], stage) not in ((5, 1), (5, 2)):
        raise ValueError('World 5-1/5-2 only')
    output.mkdir(parents=True, exist_ok=True)
    runtime = prepare(output/'runtime')
    if project is not None:
        shutil.copy2(project/'main.nut',runtime/'main.nut')
        shutil.copytree(project/'scripts',runtime/'scripts',dirs_exist_ok=True)
        # A read-only integration snapshot; never edit the parent's worktree.
        shutil.copy2(Path(__file__).resolve().parents[2]/'scripts/cannons.nut',runtime/'scripts/cannons.nut')
    source = PRELUDE + squirrel_source(movie, output) + f'''
local g=createGame();startLevel(g,5,{stage});initializeWorld5{stage}Parity(g);
local random={"[200,173,60,102,30,210,239]" if stage == 1 else "g.world52Random"};
initializeCannons(g,random,ROM_WORLD_5_{stage}_METATILES);
parityInitialize(g);
function ints(a) {{local s="[";foreach(i,n in a) s+=(i?",":"")+n;return s+"]";}}
for(local f=0;f<PARITY_FRAME_MASKS.len();f+=1) {{
 g.parity.frame=f;parityAdvanceOneFrame(g);
 print("STATE "+parityStateJson(g,f)+"\\n");
 local s=g.cannons,actors=[];
 foreach(e in g.goombas) if(e.alive && e.awake && isCannonBullet(e))
  actors.append(ints([e.slot,e.rawState,e.x.tointeger(),e.y.tointeger(),e.xSpeed&255,
    e.xForce,e.nesYSpeed&255,e.nesYMoveForce,e.nesYDummy,e.facing,e.frameTimer]));
 local a="[";foreach(i,row in actors) a+=(i?",":"")+row;a+="]";
 print("CANNON {{\\"frame\\":"+f+",\\"rng\\":"+ints(s.random)+",\\"offset\\":"+s.offset+
  ",\\"pages\\":"+ints(s.pages)+",\\"xs\\":"+ints(s.xs)+",\\"ys\\":"+ints(s.ys)+
  ",\\"timers\\":"+ints(s.timers)+",\\"actors\\":"+a+"}}\\n");
 g.parity.awaitingCapture=false;g.soundEvents.clear();
}}
print("CANNON_REPLAY_COMPLETE\\n");
'''
    script=output/'replay.nut';script.write_text(source,encoding='utf-8')
    r=subprocess.run([str(tool_path('eve')),'run','--no-window','-r',str(script)],cwd=runtime,
                     capture_output=True,text=True,timeout=180)
    (output/'engine.log').write_text(r.stdout+'\n'+r.stderr,encoding='utf-8')
    for prefix,name in [('STATE ','state'),('CANNON ','cannon'),('PARITY_EVENT ','events')]:
        rows=[json.loads(s[len(prefix):]) for s in r.stdout.splitlines() if s.startswith(prefix)]
        (output/(name+'.jsonl')).write_text(''.join(json.dumps(s)+'\n' for s in rows))
    if r.returncode or 'CANNON_REPLAY_COMPLETE' not in r.stdout:
        raise RuntimeError(str(output/'engine.log'))
    return output

if __name__=='__main__':
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument('--movie',type=Path,required=True);p.add_argument('--output',type=Path,required=True)
    p.add_argument('--project',type=Path)
    args=p.parse_args();run(args.movie.resolve(),args.output.resolve(),args.project)
