"""Build/replay controller-only 4-2 CPU candidates; never acceptance evidence."""
import argparse
import json
from pathlib import Path
import subprocess
from common import expand_input_masks, load_movie, NES_BUTTON_BITS, tool_path
from world42_run_case import freeze
from world42_harness import PRELUDE


def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--output',type=Path,required=True)
    parser.add_argument('--movie',type=Path)
    parser.add_argument('--prefix',type=Path,help='Replay controller prefix, then continue the policy')
    parser.add_argument('--controller',type=Path,help='Controller-only Squirrel policy exposing world42RouteControl(g)')
    parser.add_argument('--frames',type=int,default=5000)
    parser.add_argument('--lookahead',type=int,default=36)
    parser.add_argument('--jump-hold',type=int,default=24)
    args=parser.parse_args();out=args.output.resolve();out.mkdir(parents=True,exist_ok=False)
    project=freeze(out)
    movie=load_movie(args.movie or args.prefix) if args.movie or args.prefix else None
    masks=expand_input_masks(movie) if movie else []
    frames=len(masks) if args.movie else args.frames
    controller=args.controller.read_text(encoding='utf-8') if args.controller else 'function world42RouteControl(g) {return -1;}'
    (out/'controller.nut').write_text(controller,encoding='utf-8')
    event_setup=('PARITY_MOVIE_ENABLED=true;PARITY_FRAME_MASKS='+json.dumps(masks)+';\n') if args.movie else ''
    source=PRELUDE+event_setup+controller+'''
local g=createGame();initializeWorld42Parity(g);parityInitialize(g);
local supplied='''+json.dumps(masks)+''';
local jumpLeft=0,destinationControlFrames=0;
for(local frame=0;frame<'''+str(frames)+''';frame+=1) {
    local mask=0,p=g.player;
    local custom=frame<supplied.len()?-1:world42RouteControl(g);
    if(frame<supplied.len()) mask=supplied[frame];
    else if(custom>=0) mask=custom;
    else if(g.state=="playing") {
        mask=130;
        if(jumpLeft>0) {mask=131;jumpLeft-=1;}
        else if(p.grounded && !g.input.jumpDown) {
            local row=floor((p.y+p.height+1)/16).tointeger();
            local danger=false;
            for(local step=16;step<='''+str(args.lookahead)+''';step+=4) {
                local x=floor((p.x+step)/16).tointeger();
                if(!isSolidAt(g,x,row) || isSolidAt(g,x,row-1)) danger=true;
            }
            foreach(e in g.goombas) if(e.alive && e.awake && e.x-p.x>0 && e.x-p.x<48) danger=true;
            foreach(plant in g.plants) if(!plant.retired && plant.x-p.x>0 && plant.x-p.x<80) danger=true;
            if(danger && !((g.stage=="underground" || g.stage=="bonus") && p.x>g.sidePipeX*16-64)) {
                mask=131;jumpLeft='''+str(args.jump_hold)+''';
            }
        }
    }
    g.parity.frame=frame;g.parity.inputMask=mask;
    if(frame>0) {parityApplyMask(g,mask);simulateFixed(g,FIXED_DT);}
    g.input.jumpQueued=false;g.input.fireQueued=false;g.input.resetQueued=false;
    print("STATE "+parityStateJson(g,frame)+"\\n");
    foreach(q in g.platforms) if(q.awake && !q.retired) print("PLATFORM "+frame+" "+q.slot+" "+q.x+" "+q.y+" "+q.previousY+" "+q.verticalDummy+"\\n");
    foreach(plant in g.plants) if(plant.active) print("PLANT "+frame+" "+plant.x+" "+plant.y+" "+plant.slot+" "+plant.timer+" "+(plant.moving?1:0)+"\\n");
    foreach(plant in g.plants) if(plant.active) print("PLANT_OAM "+frame+" "+plant.slot+" "+plant.x+" "+plant.y+" "+("previousY" in plant?plant.previousY:plant.y)+" "+("displayY" in plant?plant.displayY:plant.y)+"\\n");
    if(g.coinEffect.active && g.coinEffect.phase=="score" && g.coinEffect.scoreFrame==1) print("COIN_PHASE "+frame+" "+g.nesFrameCounter+" "+g.coinEffect.scorePhaseOffset+" "+g.coinEffect.spawnCarryYOffset+"\\n");
    print("ROUTE "+frame+" "+mask+" "+g.world+" "+g.level+" "+g.stage+" "+g.state+" "+g.lives+" "+g.player.x+" "+g.player.y+" "+(g.player.grounded?1:0)+"\\n");
    if((g.level!=2 || g.world!=4) && g.state=="playing") destinationControlFrames+=1;
    if(STOP_ON_POLICY_COMPLETION && (g.player.dead || destinationControlFrames>=40)) break;
}
print("WORLD42_ROUTE_COMPLETE\\n");
'''
    source=source.replace('STOP_ON_POLICY_COMPLETION','false' if args.movie else 'true')
    script=out/'probe.nut';script.write_text(source,encoding='utf-8')
    result=subprocess.run([str(tool_path('eve')),'run','--no-window','-r',str(script)],
        cwd=project,capture_output=True,text=True,timeout=120)
    (out/'engine.log').write_text(result.stdout+'\n'+result.stderr,encoding='utf-8')
    (out/'state.jsonl').write_text(''.join(line[6:]+'\n' for line in result.stdout.splitlines() if line.startswith('STATE ')),encoding='utf-8')
    (out/'events.jsonl').write_text(''.join(line[13:]+'\n' for line in result.stdout.splitlines() if line.startswith('PARITY_EVENT ')),encoding='utf-8')
    rows=[]
    for line in result.stdout.splitlines():
        if not line.startswith('ROUTE '):continue
        f,mask,world,level,stage,state,lives,x,y,grounded=line.split()[1:]
        rows.append(dict(frame=int(f),mask=int(mask),world=int(world),level=int(level),
            stage=stage,state=state,lives=int(lives),x=float(x),y=float(y),grounded=bool(int(grounded))))
    if result.returncode or not rows or 'WORLD42_ROUTE_COMPLETE' not in result.stdout:
        print(result.stdout[-2000:]);raise RuntimeError('CPU route failed')
    inputs=[]
    for row in rows:
        buttons=[name for name,bit in NES_BUTTON_BITS.items() if row['mask']&bit]
        if not buttons:continue
        if inputs and inputs[-1]['end']==row['frame']-1 and inputs[-1]['buttons']==buttons:inputs[-1]['end']=row['frame']
        else:inputs.append(dict(port=0,start=row['frame'],end=row['frame'],buttons=buttons))
    candidate=dict(schema='smb-parity-movie-v1',name='world42-main-candidate',world=4,level=2,
        level_id='4-2',origin='normal-entrance',frames=len(rows),
        description='Controller-only CPU candidate; not verified against ROM or whole-route gates',
        reference_bootstrap=dict(frames=180,inputs=[dict(port=0,start=40,end=46,buttons=['start'])]),inputs=inputs)
    (out/'movie.json').write_text(json.dumps(candidate,indent=2)+'\n',encoding='utf-8')
    (out/'route.jsonl').write_text(''.join(json.dumps(row)+'\n' for row in rows),encoding='utf-8')
    print(json.dumps(dict(frames=len(rows),final=rows[-1],max_x=max(r['x'] for r in rows),
        scope='CPU diagnostic only'),indent=2))


if __name__=='__main__':main()
