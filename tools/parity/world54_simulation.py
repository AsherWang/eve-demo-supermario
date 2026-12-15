"""Replay fixed World 5-4 inputs in the real host simulation. No visual/audio gate claim."""
from pathlib import Path
import argparse, json, subprocess
from common import load_movie, expand_input_masks, tool_path, sha256_file
ROOT=Path(__file__).resolve().parents[2]
from world54_harness import PRELUDE,prepare

def main():
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument('--movie',type=Path,required=True);p.add_argument('--output',type=Path,required=True)
    p.add_argument('--require-clear',action='store_true')
    p.add_argument('--normal-start',action='store_true',help='Advance frame zero as normal gameplay, without parity origin initialization')
    args=p.parse_args();movie=load_movie(args.movie)
    if (movie.get('world'),movie.get('level'))!=(5,4):p.error('requires world=5 level=4')
    if any(key in movie for key in ('checkpoint_page','test_state','invulnerable','teleport')):p.error('normal entrance only')
    out=args.output.resolve();out.mkdir(parents=True,exist_ok=True)
    masks=expand_input_masks(movie)
    source=PRELUDE+'''local g=createGame();startLevel(g,5,4);parityInitialize(g);
g.player.parityOriginFriction=true;
PARITY_MOVIE_ENABLED=true;PARITY_FRAME_MASKS=[0];
local masks='''+json.dumps(masks)+r''';
local reportedLoops=0;
for(local f=0;f<masks.len();f+=1) {

    g.parity.frame=f;g.parity.eventSequence=0;g.parity.inputMask=masks[f];parityApplyMask(g,masks[f]);
    if(f==0) g.nesFrameCounter=(g.nesFrameCounter+1)&255;
    else simulateFixed(g,FIXED_DT);
    foreach(i,decision in g.world54.loopDecisions) if(i>=reportedLoops) {
        print("LOOP {\"frame\":"+f+",\"page\":"+decision.page+",\"y\":"+decision.y+",\"grounded\":"+parityBool(decision.grounded)+",\"correct\":"+parityBool(decision.correct)+"}\n");
    }
    reportedLoops=g.world54.loopDecisions.len();
    g.input.jumpQueued=false;g.input.fireQueued=false;g.input.resetQueued=false;
    print("STATE "+parityStateJson(g,f)+"\n");
    local actorJson="ACTORS {\"frame\":"+f+",\"parser_column\":"+g.world54.currentColumn+",\"bars\":[";
    foreach(i,bar in g.world54.firebars) actorJson+=(i?",":"")+"["+bar.slot+","+bar.x+","+bar.spinLow+","+bar.spinHigh+","+bar.drawSpinHigh+","+(bar.awake?1:0)+","+(bar.retired?1:0)+"]";
    actorJson+="],\"pods\":[";
    foreach(i,pod in g.world54.podoboos) actorJson+=(i?",":"")+"["+pod.slot+","+pod.x+","+pod.y+","+pod.verticalSpeed+","+pod.verticalForce+","+pod.verticalDummy+","+pod.timer+","+(pod.awake?1:0)+","+(pod.retired?1:0)+"]";
    actorJson+="],\"platforms\":[";
    foreach(i,lift in g.platforms) actorJson+=(i?",":"")+"["+lift.slot+","+lift.x+","+lift.y+","+lift.previousY+","+lift.fraction+","+(lift.awake?1:0)+","+(lift.retired?1:0)+"]";
    actorJson+="],\"plants\":[";
    foreach(i,plant in g.plants) actorJson+=(i?",":"")+"["+plant.slot+","+plant.x+","+plant.y+","+(plant.active?1:0)+","+plant.timer+"]";
    actorJson+="],\"projectiles\":[";
    foreach(i,shot in g.world54.projectiles) actorJson+=(i?",":"")+"["+shot.slot+","+shot.x+","+shot.y+"]";
    print(actorJson+"]}\n");

    print("CASTLE {\"frame\":"+f+",\"world\":"+g.world+",\"stage\":"+g.level+
        ",\"state\":\""+g.state+"\",\"bridge_offset\":"+g.world54.bridgeOffset+
        ",\"rescued\":"+parityBool(g.world54.rescued)+",\"message\":"+g.world54.primaryMsgCounter+
        ",\"bowser_hidden\":"+parityBool(g.world54.bowser.hidden)+
        ",\"bowser_x\":"+g.world54.bowser.x+",\"bowser_y\":"+g.world54.bowser.y+
        ",\"bowser_slot\":"+g.world54.bowser.slot+",\"feet_timer\":"+g.world54.bowser.feetTimer+
        ",\"body_controls\":"+g.world54.bowser.bodyControls+",\"interval\":"+g.world54.interval+
        ",\"victory_task\":"+("victoryTask" in g.world54?g.world54.victoryTask:-1)+
        ",\"pod0_y\":"+g.world54.podoboos[0].y+",\"pod0_speed\":"+g.world54.podoboos[0].verticalSpeed+
        ",\"pod0_force\":"+g.world54.podoboos[0].verticalForce+",\"pod0_dummy\":"+g.world54.podoboos[0].verticalDummy+
        ",\"bar0_high\":"+g.world54.firebars[0].spinHigh+",\"bar0_low\":"+g.world54.firebars[0].spinLow+"}\n");
}
print("SIMULATION_COMPLETE\n");
'''
    if args.normal_start:
        source=source.replace('g.player.parityOriginFriction=true;','').replace('if(f==0) g.nesFrameCounter=(g.nesFrameCounter+1)&255;\n    else simulateFixed(g,FIXED_DT);','simulateFixed(g,FIXED_DT);')
    script=out/'replay.nut';script.write_text(source,newline='\n')
    r=subprocess.run([str(tool_path('eve')),'run','--no-window','-r',str(script)],cwd=prepare(out/'runtime'),capture_output=True,text=True,timeout=120)
    (out/'engine.log').write_text(r.stdout+'\n'+r.stderr, newline="\n")
    groups={prefix:[json.loads(line[len(prefix):]) for line in r.stdout.splitlines() if line.startswith(prefix)] for prefix in ('STATE ','CASTLE ','PARITY_EVENT ','LOOP ','ACTORS ')}
    for prefix,name in [('ACTORS ','actors'),('LOOP ','loops'),('STATE ','state'),('CASTLE ','castle'),('PARITY_EVENT ','events')]:
        (out/(name+'.jsonl')).write_text(''.join(json.dumps(row)+'\n' for row in groups[prefix]), newline="\n")
    states=groups['STATE '];castle=groups['CASTLE ']
    if r.returncode or len(states)!=movie['frames'] or 'SIMULATION_COMPLETE' not in r.stdout:raise RuntimeError('replay failed: '+str(out/'engine.log'))
    deaths=[s['frame'] for s in states if s['player'].get('dead') or s.get('lives')!=3 or s.get('rom_state',{}).get('game_engine_subroutine')==11]
    final=castle[-1]
    passed=not deaths and final['state']=='playing' and final['rescued'] and final['bridge_offset']==15 and final['message']==4 and final['world']==6 and final['stage']==1
    report=dict(schema='world54-host-route-v1',movie_sha256=sha256_file(args.movie),frames=len(states),passed=passed,
        scope='host fixed-input normal entrance through 6-1 control; strict six gates not checked',
        death_or_life_loss_frames=deaths,final=final,
        first_states={name:next((r['frame'] for r in castle if r['state']==name),None) for name in ['world54Axe','world54VictoryWalk','world54Rescue','nextStageLoad']})
    (out/'verification.json').write_text(json.dumps(report,indent=2)+'\n', newline="\n");print(json.dumps(report,indent=2))
    if args.require_clear and not passed:raise SystemExit(1)
if __name__=='__main__':main()
