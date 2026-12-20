"""Offline input search for World 6-4 (main and powerup routes)."""
import argparse
import json
import subprocess
from pathlib import Path
from world64_harness import PRELUDE, prepare
from common import tool_path


def main():
    p = argparse.ArgumentParser()
    p.add_argument('--output', type=Path, required=True)
    p.add_argument('--beam', type=int, default=40)
    p.add_argument('--steps', type=int, default=200)
    p.add_argument('--route', choices=['main', 'powerup'], default='main')
    p.add_argument('--name', type=str, default='world-6-4-main-complete')
    args = p.parse_args()
    out = args.output.resolve()
    out.mkdir(parents=True, exist_ok=True)
    code = PRELUDE + r'''
function copyState(value) {
    local t=typeof value;
    if(t=="table") {local out={};foreach(k,v in value) {
        if(k=="baseMetatiles") out[k]<-v;
        else out[k]<-copyState(v);
    }return out;}
    if(t=="array") {local out=[];foreach(v in value) out.append(copyState(v));return out;}
    return value;
}
function advance(g,mask) {
    parityApplyMask(g,mask);simulateFixed(g,FIXED_DT);
    g.input.jumpQueued=false;g.input.fireQueued=false;g.input.resetQueued=false;
}
local origin=createGame();startLevel(origin,6,4);origin.player.parityOriginFriction=true;
origin.nesFrameCounter=(origin.nesFrameCounter+1)&255;
local beam=[{g=origin,path=[],score=origin.player.x}];
local found=null;
for(local step=0;step<STEPS;step+=1) {
    local candidates=[],seen={};
    foreach(node in beam) foreach(mask in (ROUTE=="powerup"?[130,131,2,3,66,67,0]:[130,131,2,3,66,67])) {
        local g=copyState(node.g),path=clone node.path;
        for(local f=0;f<8;f+=1) {advance(g,mask);path.append(mask);if(g.player.dead) break;}
        if(g.player.dead || g.lives!=3 || g.player.y>240.0) continue;
        local p=g.player;
        if(ROUTE=="powerup") {
            // Once past col 34 (x=544), require big Mario!
            if(p.x>560 && !p.big) continue;
            // Require staying big all the way to the axe!
            if(node.g.player.big && !p.big) continue;
            // Collect mushroom while grounded (avoids mid-air growth edge case)
            if(!node.g.player.big && p.big && p.nesYSpeed != 0) continue;
        }
        if(g.state!="playing") {
            if(ROUTE=="powerup" && !p.big) continue;
            found={g=g,path=path};break;
        }
        local key=(floor(p.x/4.0))+":"+(floor(p.y/4.0))+":"+(p.grounded?1:0)+":"+(p.big?1:0)+":"+p.transformFrames+":"+
            (g.input.jumpDown?1:0)+":"+floor(p.nesYSpeed)+":"+floor(p.nesXSpeed/8.0);
        if(key in seen) continue;seen[key]<-true;
        local score=p.x-(p.y>208.0?(p.y-208.0)*2.0:0.0);
        if(ROUTE=="powerup") {
            if(p.big) {
                score=4000.0+p.x-(p.y>208.0?(p.y-208.0)*2.0:0.0)-(p.transformFrames>0 && p.x>504?200.0:0.0);
            } else if(g.tiles[6*TILE_STRIDE+30]==TILE_USED) {
                score=2000.0;
                if(g.powerups.len()>0) score-=abs(p.x-g.powerups[0].x)*2.0+abs(p.y-g.powerups[0].y);
            } else {
                score=(p.x<480.0?p.x:480.0-(p.x-480.0)*2.0)-(p.y>208.0?(p.y-208.0)*2.0:0.0);
                if(p.x>=464 && p.x<=496) score+=(160.0-p.y)*1.5;
            }
        }
        candidates.append({g=g,path=path,score=score});
    }
    if(found!=null) break;
    candidates.sort(function(a,b){return a.score>b.score?-1:(a.score<b.score?1:0);});
    beam=[];
    if(ROUTE=="powerup") {
        local bigCands=[], smallCands=[];
        foreach(c in candidates) { if(c.g.player.big) bigCands.append(c); else smallCands.append(c); }
        local maxBig = (bigCands.len()>0 && bigCands[0].g.player.x>560) ? BEAM : (BEAM/2);
        for(local i=0;i<bigCands.len() && beam.len()<maxBig;i+=1) beam.append(bigCands[i]);
        for(local i=0;i<smallCands.len() && beam.len()<BEAM;i+=1) beam.append(smallCands[i]);
        for(local i=maxBig;i<bigCands.len() && beam.len()<BEAM;i+=1) beam.append(bigCands[i]);
    } else {
        for(local i=0;i<candidates.len() && i<BEAM;i+=1) beam.append(candidates[i]);
    }
    if(beam.len()==0) {print("NO_CANDIDATES\n");break;}
    if((step%10)==0) print("PROGRESS "+step+" x="+beam[0].g.player.x+" y="+beam[0].g.player.y+" big="+(beam[0].g.player.big?1:0)+"\n");
}
local best=found!=null?found:(beam.len()>0?beam[0]:null);
if(best!=null) {
    // Advance through victory & 7-1 load until 7-1 normal control, then add 40 moving frames (right+b)
    local g=copyState(best.g), path=clone best.path;
    local controlCount=0;
    for(local f=0;f<1000;f+=1) {
        local mask=0;
        if(g.world==7 && g.level==1 && g.state=="playing" && !g.player.dead) {
            mask=130; // b + right
            controlCount+=1;
        }
        advance(g,mask);path.append(mask);
        if(controlCount>=40) break;
    }
    local csv="";foreach(i,mask in path) csv+=(i?",":"")+mask;
    print("MASKS [0,"+csv+"]\n");
    print("RESULT state="+g.state+" world="+g.world+" level="+g.level+" x="+g.player.x+" big="+(g.player.big?1:0)+" control="+controlCount+" frames="+(path.len()+1)+"\n");
}
'''
    code = code.replace('ROUTE', json.dumps(args.route))
    code = code.replace('STEPS', str(args.steps)).replace('BEAM', str(args.beam))
    script = out / 'search.nut'
    script.write_text(code, encoding='utf-8', newline='\n')
    r = subprocess.run(
        [str(tool_path('eve')), 'run', '--no-window', '-r', str(script)],
        cwd=prepare(out / 'runtime'),
        capture_output=True,
        text=True,
        timeout=600,
    )
    (out / 'engine.log').write_text(r.stdout + '\n' + r.stderr, encoding='utf-8', newline='\n')
    print('\n'.join(line for line in r.stdout.splitlines() if not line.startswith('MASKS ')))
    rows = [json.loads(line[6:]) for line in r.stdout.splitlines() if line.startswith('MASKS ')]
    if not rows:
        raise RuntimeError('No route; inspect engine.log')
    masks = rows[-1]
    sections = []
    start = 0
    for end in range(1, len(masks) + 1):
        if end < len(masks) and masks[end] == masks[start]:
            continue
        if masks[start]:
            sections.append(dict(
                start=start,
                end=end - 1,
                buttons=[button for bit, button in [(1, 'a'), (2, 'b'), (64, 'left'), (128, 'right')] if masks[start] & bit],
            ))
        start = end
    movie = dict(
        schema='smb-parity-movie-v1',
        name=args.name,
        level_id='6-4',
        origin='normal-entrance',
        world=6,
        level=4,
        frames=len(masks),
        description=f'World 6-4 {args.route} route from normal entrance through castle clear and 40 controlled movement frames in 7-1.',
        reference_bootstrap=dict(frames=800, inputs=[dict(start=40, end=46, buttons=['start'])]),
        inputs=sections,
        capture_frames=list(range(len(masks))),
    )
    (out / 'movie.json').write_text(json.dumps(movie, indent=2) + '\n', encoding='utf-8', newline='\n')


if __name__ == '__main__':
    main()
