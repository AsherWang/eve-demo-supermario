"""Probe held controller suffixes from a fully replayed normal-entry prefix."""
import argparse
import json
from pathlib import Path
import subprocess
from common import expand_input_masks, load_movie, tool_path
from search_world31_route import PRELUDE, prepare
from world31_branch_search import movie_from_masks

def main():
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument('--prefix',type=Path,required=True)
    p.add_argument('--prefix-frames',type=int)
    p.add_argument('--output',type=Path,required=True)
    p.add_argument('--goal',choices=['base','vine','top'],default='base')
    a=p.parse_args();out=a.output.resolve();out.mkdir(parents=True,exist_ok=False)
    prefix=expand_input_masks(load_movie(a.prefix))[1:a.prefix_frames]
    code=PRELUDE+r'''
function step(g,mask) {
 parityApplyMask(g,mask);simulateFixed(g,FIXED_DT);
 g.input.jumpQueued=false;g.input.fireQueued=false;g.input.resetQueued=false;g.soundEvents.clear();
}
local prefix=PREFIX,found=null;
for(local run=0;run<=28 && found==null;run+=1) {
 foreach(jumpMask in [67,65]) {
  local g=createGame();startLevel(g,3,1);initializeWorld31Parity(g);
  g.player.parityOriginFriction=true;g.nesFrameCounter=(g.nesFrameCounter+1)&255;
  local path=clone prefix;foreach(mask in prefix) step(g,mask);
  if(!TOP) for(local t=0;t<run;t+=1) {step(g,66);path.append(66);}
  local peak=g.player.y,px=g.player.x;
  for(local t=0;t<80;t+=1) {
   local mask=TOP?(t<run?131:(t<run+50?67:16)):(t<50?jumpMask:16);step(g,mask);path.append(mask);
   local p=g.player;if(p.y<peak) {peak=p.y;px=p.x;}
   if(GOAL) {found=path;print("FOUND run="+run+" x="+p.x+" y="+p.y+" vines="+g.world31.vines.len()+"\n");break;}
   if(p.dead || g.lives!=3) break;
  }
  print("PROBE run="+run+" mask="+jumpMask+" peak="+peak+" peakX="+px+" finalX="+g.player.x+" finalY="+g.player.y+" dead="+g.player.dead+"\n");
  if(found!=null) break;
 }
 collectgarbage();
}
if(found!=null) {local csv="0";foreach(mask in found) csv+=","+mask;print("MASKS ["+csv+"]\n");}
'''.replace('PREFIX',json.dumps(prefix)).replace('TOP','true' if a.goal=='top' else 'false').replace('GOAL', {'base':'p.grounded && p.x>=2064 && p.x<=2111 && p.y+p.height==128','vine':'g.world31.vines.len()>0','top':'(p.grounded && p.x>=2080 && p.x<=2111 && p.y+p.height==80) || ("vineClimbing" in p && p.vineClimbing)'}[a.goal])
    script=out/'probe.nut';script.write_text(code,encoding='utf-8',newline='\n')
    runtime=prepare(out/'runtime')
    with (out/'engine.log').open('w',encoding='utf-8') as log:
        result=subprocess.run([str(tool_path('eve')),'run','--no-window','-r',str(script)],cwd=runtime,stdout=log,stderr=subprocess.STDOUT,timeout=120)
    stdout=(out/'engine.log').read_text();print('\n'.join(l for l in stdout.splitlines() if not l.startswith('MASKS ')))
    rows=[json.loads(l[6:]) for l in stdout.splitlines() if l.startswith('MASKS ')]
    if result.returncode or not rows:return 1
    (out/'movie.json').write_text(json.dumps(movie_from_masks(rows[0],'sky'),indent=2)+'\n')
    return 0

if __name__=='__main__':raise SystemExit(main())
