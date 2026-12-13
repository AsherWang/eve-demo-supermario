"""Run a frozen 4-2 CPU probe; not a six-gate acceptance runner."""
import argparse
import hashlib
import json
from pathlib import Path
import shutil
import subprocess
from common import tool_path
from world42_harness import PRELUDE

ROOT=Path(__file__).resolve().parents[2]


def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--output',type=Path,required=True)
    parser.add_argument('--frames',type=int,default=420)
    args=parser.parse_args()
    out=args.output.resolve();out.mkdir(parents=True,exist_ok=False)
    frozen=out/'runtime';frozen.mkdir()
    for name in ('scripts','assets'):
        shutil.copytree(ROOT/name,frozen/name)
    shutil.copy2(ROOT/'main.nut',frozen/'main.nut')
    files={str(p.relative_to(frozen)):hashlib.sha256(p.read_bytes()).hexdigest()
           for p in frozen.rglob('*') if p.is_file()}
    (out/'freeze.json').write_text(json.dumps(files,indent=2)+'\n',encoding='utf-8')
    source=PRELUDE+'''
local g=createGame();startWorld42(g);parityInitialize(g);
foreach(stage in ["intro","underground","bonus","vineWarp","exit"]) {
    buildWorld42Area(g,stage);
    print("MAP "+stage+" width="+g.areaWidth+" side="+g.sidePipeX+" walkers="+g.goombas.len()+" lifts="+g.platforms.len()+"\\n");
}
buildWorld42Area(g,"bonus");g.state="playing";updateCamera(g);
requireSelfTest(g.cameraX==2048,"4-2 bonus retains page-eight camera");
foreach(sample in [[2243,176,true],[2274,176,false],[2243,144,false]]) {
    buildWorld42Area(g,"bonus");g.state="playing";
    resetPlayerForArea(g,sample[0],sample[1]);g.player.grounded=true;g.player.facing=1;
    parityApplyMask(g,128);
    requireSelfTest(tryWorld42Pipe(g)==sample[2],"4-2 side probe must touch pipe-bottom metatile");
}
print("PIPE_CONTACT_REGRESSIONS_PASS\\n");
startWorld42(g);
for(local frame=0;frame<'''+str(args.frames)+''';frame+=1) {
    parityApplyMask(g,0);simulateFixed(g,FIXED_DT);
    print("STATE "+parityStateJson(g,frame)+"\\n");
}
print("WORLD42_CPU_COMPLETE\\n");
'''
    script=out/'probe.nut';script.write_text(source,encoding='utf-8')
    result=subprocess.run([str(tool_path('eve')),'run','--no-window','-r',str(script)],
        cwd=frozen,capture_output=True,text=True,timeout=120)
    (out/'engine.log').write_text(result.stdout+'\n'+result.stderr,encoding='utf-8')
    rows=[json.loads(line[6:]) for line in result.stdout.splitlines() if line.startswith('STATE ')]
    print('\n'.join(line for line in result.stdout.splitlines() if line.startswith('MAP ')))
    if result.returncode or len(rows)!=args.frames or 'WORLD42_CPU_COMPLETE' not in result.stdout:
        print(result.stdout[-3000:]);raise RuntimeError('CPU probe failed; see '+str(out/'engine.log'))
    (out/'state.jsonl').write_text(''.join(json.dumps(r)+'\n' for r in rows),encoding='utf-8')
    print(json.dumps(dict(frames=len(rows),state=rows[-1]['state'],world=rows[-1]['world'],
                         level=rows[-1]['level'],area=rows[-1]['area'],player=rows[-1]['player']),indent=2))


if __name__=='__main__':main()
