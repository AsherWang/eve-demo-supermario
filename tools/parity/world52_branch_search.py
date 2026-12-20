"""Search branch approach inputs; candidates are always replayed afresh afterwards."""
import argparse,json,subprocess
from pathlib import Path
from common import load_movie,expand_input_masks,NES_BUTTON_BITS,tool_path
from world52_search import PRELUDE,prepare

def movie_from_masks(masks,target):
    inputs=[];start=0
    for end in range(1,len(masks)+1):
        if end<len(masks) and masks[end]==masks[start]:continue
        if masks[start]:inputs.append(dict(start=start,end=end-1,buttons=[b for b,bit in NES_BUTTON_BITS.items() if masks[start]&bit]))
        start=end
    return dict(schema='smb-parity-movie-v1',name='world-5-2-branch-'+target,level_id='5-2',world=5,level=2,origin='normal-entrance',
        frames=len(masks),branch_target=target,description='Controller-only branch candidate from normal entrance; fresh replay and original verification required.',
        reference_bootstrap=dict(frames=800,inputs=[dict(start=40,end=46,buttons=['start'])]),inputs=inputs)

def main():
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument('--target',choices=['water','sky'],required=True)
    p.add_argument('--output',type=Path,required=True)
    p.add_argument('--goal',choices=['entry','waypoint','hidden','swim','vine','climb','air','exit'],default='entry');p.add_argument('--prefix',type=Path);p.add_argument('--prefix-frames',type=int)
    p.add_argument('--steps',type=int,default=140);p.add_argument('--beam',type=int,default=60)
    p.add_argument('--y-weight',type=float,default=0.4);p.add_argument('--stride',type=int,default=4)
    p.add_argument('--x-tolerance',type=int,default=12)
    p.add_argument('--save-best',action='store_true')
    p.add_argument('--target-x',type=int);p.add_argument('--target-y',type=int)
    args=p.parse_args();out=args.output.resolve();out.mkdir(parents=True,exist_ok=False)
    prefix=expand_input_masks(load_movie(args.prefix))[1:args.prefix_frames] if args.prefix else []
    code=PRELUDE+r'''
function copyState(value,memo=null) {
 local t=typeof value;if(t!="table" && t!="array") return value;
 if(memo==null) memo={};if(value in memo) return memo[value];
 local out=t=="table"?{}:[];memo[value]<-out;
 if(t=="table") foreach(k,v in value) {
  if(k=="descriptor" || k=="metatiles") out[k]<-v;else out[k]<-copyState(v,memo);
 } else foreach(v in value) out.append(copyState(v,memo));return out;
}
function pipeSafe(g) {
 foreach(plant in g.plants) if(plant.x==888 && plant.active && plant.y<plant.baseY) return false;
 return true;
}
function advance(g,mask) {
 parityApplyMask(g,mask);simulateFixed(g,FIXED_DT);
 g.input.jumpQueued=false;g.input.fireQueued=false;g.input.resetQueued=false;g.soundEvents.clear();
}
local origin=createGame();startLevel(origin,5,2);initializeWorld52Parity(origin);
origin.player.parityOriginFriction=true;origin.nesFrameCounter=(origin.nesFrameCounter+1)&255;
local initial=PREFIX;foreach(mask in initial) advance(origin,mask);
local beam=[{g=origin,path=initial,score=0}],found=null;
for(local step=0;step<STEPS && found==null;step+=1) {
 collectgarbage();
 local candidates=[],seen={};
 foreach(node in beam) {
  foreach(mask in [130,131,128,129,66,67,64,65,0,1,32,160,16,144,145]) {
   local g=copyState(node.g),path=clone node.path;
   for(local f=0;f<STRIDE;f+=1) {
    advance(g,mask);path.append(mask);
    if(g.player.dead || GOAL) break;
   }
   local p=g.player;
   if(p.dead || g.lives!=3 || p.y>240 || p.x>TARGET_X+80) continue;
   if(g.state=="pipeDown" && !pipeSafe(g)) continue;
   if(GOAL) {found={g=g,path=path};break;}
   local key=floor(p.x/2)+":"+floor(p.y/4)+":"+(p.grounded?1:0)+":"+
    (g.input.jumpDown?1:0)+":"+p.nesYSpeed+":"+floor(p.nesXSpeed/8);
   if(key in seen) continue;seen[key]<-true;
   local score=-abs(p.x-TARGET_X)-abs(p.y-TARGET_Y)*Y_WEIGHT;
   candidates.append({g=g,path=path,score=score});
  }
  if(found!=null) break;
 }
 if(found!=null) break;
 candidates.sort(function(a,b){return a.score>b.score?-1:(a.score<b.score?1:0);});beam=[];
 for(local i=0;i<candidates.len() && i<BEAM;i+=1) beam.append(candidates[i]);
 if(beam.len()==0) {print("NO_CANDIDATES\n");break;}
 if(step%10==0) print("PROGRESS "+step+" x="+beam[0].g.player.x+" y="+beam[0].g.player.y+"\n");
}
if(found==null && SAVE_BEST && beam.len()>0) {found=beam[0];print("WAYPOINT_ONLY\n");}
if(found!=null) {
 local g=found.g,path=found.path,entered=false,returned=false;
 for(local f=0;f<FOLLOWUP;f+=1) {
  local mask=0;
  if(TARGET_SKY) {
   if(g.area=="main") mask=16;
   else if(g.state=="playing") mask=130;
  } else if(g.area=="water" && g.state=="playing") mask=130;
  advance(g,mask);path.append(mask);
  if(g.area==TARGET_AREA && g.state=="playing") {entered=true;break;}
  if(entered && g.area=="main" && g.state=="playing") {returned=true;break;}
  if(g.player.dead) break;
 }
 local csv="0";foreach(mask in path) csv+=","+mask;
 print("MASKS ["+csv+"]\n");
 print("RESULT "+g.area+" "+g.state+" x="+g.player.x+" returned="+returned+"\n");
} else print("SEARCH_FAILED\n");
'''
    replacements={'Y_WEIGHT':str(args.y_weight),'SAVE_BEST':'true' if args.save_best else 'false','STRIDE':str(args.stride),'PREFIX':json.dumps(prefix),'STEPS':str(args.steps),'BEAM':str(args.beam),
        'TARGET_X':'890' if args.target=='water' else '1360','TARGET_Y':'144' if args.target=='water' else '96',
        'GOAL':'g.state=="pipeDown"' if args.target=='water' else 'g.world52.vines.len()>0',
        'TARGET_SKY':'true' if args.target=='sky' else 'false','TARGET_AREA':json.dumps(args.target)}
    replacements['FOLLOWUP']='1600' if args.goal=='entry' else '0'
    if args.target_x is not None:replacements['TARGET_X']=str(args.target_x)
    if args.target_y is not None:replacements['TARGET_Y']=str(args.target_y)
    if args.goal=='waypoint':replacements['GOAL']='abs(p.x-'+replacements['TARGET_X']+')<'+str(args.x_tolerance)+' && abs(p.y-'+replacements['TARGET_Y']+')<2 && p.grounded'
    if args.goal=='exit':
        replacements['GOAL']='g.state=="pipeSide"'
        replacements['FOLLOWUP']='1600'
        code=code.replace('if(g.area==TARGET_AREA && g.state=="playing")','if(g.area=="main" && g.state=="playing")')
    if args.goal=='air':replacements['GOAL']='abs(p.x-'+replacements['TARGET_X']+')<'+str(args.x_tolerance)+' && abs(p.y-'+replacements['TARGET_Y']+')<4'
    if args.goal=='hidden':replacements['GOAL']='getTile(g,84,9)==TILE_USED'
    if args.goal=='climb':
        replacements['GOAL']='"vineClimbing" in p && p.vineClimbing'
        replacements['FOLLOWUP']='1600'
    if args.goal=='swim':
        replacements['GOAL']='abs(p.x-'+replacements['TARGET_X']+')<10 && abs(p.y-'+replacements['TARGET_Y']+')<16'
        code=code.replace('[130,131,128,129,66,67,64,65,0,1,32,160,16,144,145]','[128,129,0,1,64,65]')
    # The inner stepping loop also needs the player's local name.
    code=code.replace('advance(g,mask);path.append(mask);\n    if', 'advance(g,mask);path.append(mask);local p=g.player;\n    if')
    for key,value in replacements.items():code=code.replace(key,value)
    script=out/'search.nut';script.write_text(code,encoding='utf-8',newline='\n')
    # Write directly to disk so a timeout retains partial search evidence.
    runtime=prepare(out/'runtime')
    with (out/'engine.log').open('w',encoding='utf-8') as log:
        r=subprocess.run([str(tool_path('eve')),'run','--no-window','-r',str(script)],
            cwd=runtime,stdout=log,stderr=subprocess.STDOUT,text=True,timeout=600)
    stdout=(out/'engine.log').read_text(encoding='utf-8')
    print('\n'.join(l for l in stdout.splitlines() if not l.startswith('MASKS ')))
    rows=[json.loads(l[6:]) for l in stdout.splitlines() if l.startswith('MASKS ')]
    if r.returncode or not rows:raise RuntimeError('No candidate; inspect engine.log')
    (out/'movie.json').write_text(json.dumps(movie_from_masks(rows[-1],args.target),indent=2)+'\n',encoding='utf-8',newline='\n')

if __name__=='__main__':main()
