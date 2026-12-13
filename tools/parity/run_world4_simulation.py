"""CPU replay against the integrated runtime; never substitutes stage dispatch.
This diagnoses fixed controller routes, not image or audio parity.
"""
from pathlib import Path
import argparse,json,subprocess,shutil
from common import load_movie,expand_input_masks,sha256_file,tool_path
ROOT=Path(__file__).resolve().parents[2]
def main():
 p=argparse.ArgumentParser(description=__doc__)
 p.add_argument('--movie',type=Path,required=True);p.add_argument('--output',type=Path,required=True)
 p.add_argument('--normal-start',action='store_true');p.add_argument('--require-clear',action='store_true')
 args=p.parse_args();movie=load_movie(args.movie)
 if movie.get('world')!=4 or movie.get('level') not in (1,2,3,4):p.error('World 4 movie required')
 out=args.output.resolve();out.mkdir(parents=True,exist_ok=False)
 runtime=out/'runtime';runtime.mkdir()
 shutil.copy2(ROOT/'main.nut',runtime/'main.nut');shutil.copytree(ROOT/'scripts',runtime/'scripts')
 stage=movie['level'];setup=f'local g=createGame();startLevel(g,4,{stage});\n'
 if not args.normal_start:
  if stage==1:setup+='initializeWorld41Parity(g);\n'
  if stage==2:
   if movie.get('origin')!='normal-entrance':raise ValueError('4-2 requires normal entrance')
   setup+='initializeWorld42Parity(g);\n'
  setup+='g.player.parityOriginFriction=true;\n'
 source="""eve_init <- function() {};eve_update <- function(dt) {};eve_render <- function() {};eve_quit <- function() {};
dofile("main.nut");loadTexture=function(path){return path;};loadAssets();PARITY_MOVIE_ENABLED=false;
"""+setup+'parityInitialize(g);local masks='+json.dumps(expand_input_masks(movie))+';\n'+"""
for(local f=0;f<masks.len();f+=1) {
 g.parity.frame=f;g.parity.eventSequence=0;g.parity.inputMask=masks[f];parityApplyMask(g,masks[f]);
 ADVANCE
 g.input.jumpQueued=false;g.input.fireQueued=false;g.input.resetQueued=false;
 print("STATE "+parityStateJson(g,f)+"\\n");
 print("ROUTE "+f+" "+g.state+" "+g.world+" "+g.level+" "+g.lives+" "+(g.player.dead?1:0)+"\\n");
}
print("SIMULATION_COMPLETE\\n");
"""
 source=source.replace('ADVANCE','simulateFixed(g,FIXED_DT);' if args.normal_start else 'if(f==0) g.nesFrameCounter=(g.nesFrameCounter+1)&255;else simulateFixed(g,FIXED_DT);')
 script=out/'replay.nut';script.write_text(source,encoding='utf-8',newline='\n')
 r=subprocess.run([str(tool_path('eve')),'run','--no-window','-r',str(script)],cwd=runtime,capture_output=True,text=True,timeout=120)
 (out/'engine.log').write_text(r.stdout+'\n'+r.stderr,encoding='utf-8')
 states=[json.loads(line[6:]) for line in r.stdout.splitlines() if line.startswith('STATE ')]
 routes=[line.split()[1:] for line in r.stdout.splitlines() if line.startswith('ROUTE ')]
 if r.returncode or len(states)!=movie['frames'] or 'SIMULATION_COMPLETE' not in r.stdout:raise RuntimeError('Replay failed: '+str(out/'engine.log'))
 (out/'state.jsonl').write_text(''.join(json.dumps(s)+'\n' for s in states),encoding='utf-8')
 restored=next((int(x[0]) for x in routes if x[1]=='playing' and (int(x[2]),int(x[3]))!=(4,stage)),None)
 clear=next((int(x[0]) for x in routes if x[1] in ('endLevel','flagSlide','world44Axe')),None)
 result=dict(movie_sha256=sha256_file(args.movie),frames=len(states),clear_trigger_frame=clear,next_stage_control_frame=restored,
 minimum_lives=min(int(x[4]) for x in routes),death_frames=sum(int(x[5]) for x in routes),strict_parity_accepted=False)
 result['successful_normal_route']=clear is not None and restored is not None and result['minimum_lives']==3 and result['death_frames']==0
 (out/'summary.json').write_text(json.dumps(result,indent=2)+'\n',encoding='utf-8');print(json.dumps(result,indent=2))
 if args.require_clear and not result['successful_normal_route']:raise SystemExit(1)
if __name__=='__main__':main()
