"""Fresh controller-only CPU branch replay; never an image/audio acceptance claim."""
import argparse
import json
import subprocess
from pathlib import Path
from common import load_movie, sha256_file, tool_path
from run_actual import squirrel_source
from search_world51_route import PRELUDE, prepare

def main():
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument('--movie',type=Path,required=True)
    p.add_argument('--output',type=Path,required=True)
    args=p.parse_args();movie=load_movie(args.movie)
    if (movie.get('world'),movie.get('level'))!=(5,1):p.error('World 5-1 required')
    if movie.get('checkpoint_page',0):p.error('This replay currently requires normal entrance')
    out=args.output.resolve();out.mkdir(parents=True,exist_ok=False)
    runtime=prepare(out/'runtime')
    code=PRELUDE+squirrel_source(movie,out)+'''
local g=createGame();startLevel(g,5,1);initializeWorld51Parity(g);parityInitialize(g);
for(local frame=0;frame<PARITY_FRAME_MASKS.len();frame+=1) {
 g.parity.frame=frame;parityAdvanceOneFrame(g);
 print("STATE "+parityStateJson(g,frame)+"\\n");
 foreach(plant in g.plants) if(plant.active) print("PLANT "+frame+","+plant.slot+","+plant.x+","+plant.y+","+plant.timer+"\\n");
 print("BRANCH {\\"frame\\":"+frame+",\\"area\\":\\""+g.area+"\\",\\"state\\":\\""+g.state+
 "\\",\\"x\\":"+g.player.x+",\\"y\\":"+g.player.y+",\\"dead\\":"+(g.player.dead?"true":"false")+
 ",\\"lives\\":"+g.lives+",\\"vines\\":"+g.world51.vines.len()+"}\\n");
 g.parity.awaitingCapture=false;g.soundEvents.clear();
}
print("BRANCH_REPLAY_COMPLETE\\n");
'''
    script=out/'replay.nut';script.write_text(code,encoding='utf-8',newline='\n')
    r=subprocess.run([str(tool_path('eve')),'run','--no-window','-r',str(script)],cwd=runtime,capture_output=True,text=True,timeout=120)
    (out/'engine.log').write_text(r.stdout+'\n'+r.stderr,encoding='utf-8')
    streams={}
    for prefix,name in [('STATE ','state'),('BRANCH ','branch'),('PARITY_EVENT ','events')]:
        rows=[json.loads(line[len(prefix):]) for line in r.stdout.splitlines() if line.startswith(prefix)]
        streams[name]=rows
        (out/(name+'.jsonl')).write_text(''.join(json.dumps(row)+'\n' for row in rows),encoding='utf-8')
    if r.returncode or len(streams['state'])!=movie['frames'] or 'BRANCH_REPLAY_COMPLETE' not in r.stdout:
        raise RuntimeError('Replay failed: '+str(out/'engine.log'))
    rows=streams['branch'];target=movie.get('branch_target','underground')
    entered=next((x['frame'] for x in rows if x['area']==target and x['state']=='playing'),None)
    returned=next((x['frame'] for x in rows if entered is not None and x['frame']>entered and x['area']=='main' and x['state']=='playing'),None)
    # Underground exit contact uses X+13 >= 13*16 (local X195),
    # 171 pixels beyond entrance X24. Include the side-pipe transition.
    branch_rows=[x for x in rows if entered is not None and x['frame']>=entered and x['area']==target and (x['state']=='playing' or target=='underground' and x['state']=='pipeSide')]
    maximum_x=max((x['x'] for x in branch_rows),default=None)
    traversed=maximum_x is not None and maximum_x >= (branch_rows[0]['x']+171 if target=='underground' else 1328)
    report=dict(traversed=traversed,maximum_branch_x=maximum_x,movie_sha256=sha256_file(args.movie),frames=len(rows),target=target,entered_control=entered,returned_control=returned,
                minimum_lives=min(x['lives'] for x in rows),death_frames=sum(x['dead'] for x in rows),final=rows[-1],six_gates_passed=False)
    report['post_return_frames']=len(rows)-1-returned if returned is not None else 0
    report['post_return_displacement']=rows[-1]['x']-rows[returned]['x'] if returned is not None else None
    report['controller_roundtrip_passed']=returned is not None and report['minimum_lives']==3 and report['death_frames']==0 and traversed
    (out/'summary.json').write_text(json.dumps(report,indent=2)+'\n')
    print(json.dumps(report,indent=2))

if __name__=='__main__':main()
