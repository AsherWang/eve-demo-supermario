"""Frozen original-OAM unit and optional GPU component evidence (not a route)."""
import argparse
import json
from pathlib import Path
import shutil
import subprocess
import sys
import time
from common import tool_path, sha256_file
from warp_entry_case import ROOT, prepare, freeze
from world23_capture_lock import capture_lock


def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--output',type=Path,required=True)
    parser.add_argument('--rom',type=Path,help='Also compare GPU sprite sheet to executed original OAM')
    args=parser.parse_args();out=args.output.resolve();frozen=prepare(out,bool(args.rom))
    (frozen/'tests/fixtures').mkdir(parents=True)
    shutil.copy2(ROOT/'tests/fixtures/warp_entry_beetle_oam.nut',frozen/'tests/fixtures/warp_entry_beetle_oam.nut')
    if args.rom:
        sys.path.insert(0,str(ROOT/'tools'))
        from extract_warp_entry_beetle_oam import original_oam, Original
        from extract_smb_assets import tile_image
        from PIL import Image, ImageChops
        original=Original(args.rom)
        palettes=json.loads((frozen/'assets/warp_entries/beetle-oam/provenance.json').read_text())['palette']
        cases=[(0,1,8),(0,1,0),(0,2,8),(0,2,0),(4,1,8),
               (4,2,0),(0x84,1,0),(0x22,1,8),(0x23,2,0),(0,2,0)]
        expected=Image.new('RGBA',(256,240),(0,0,0,255));actors=[]
        for area_index,area in enumerate(('ground','underground')):
            for index,(state,direction,frame) in enumerate(cases):
                x=24+40*(index%5);y=32+40*(index//5)+104*area_index
                for cy,tile,attr,cx in original_oam(original,state,direction,frame,x=x,y=y):
                    cell=tile_image(original.chr,tile,palettes[area],0,True,bool(attr&64),bool(attr&128))
                    expected.alpha_composite(cell,(cx,cy+1))
                shell=(state&31)==4
                display='shellMoving' if state==0x84 else 'shell' if shell else 'flipped' if state&31>=2 else 'walking'
                actors.append(dict(x=x,y=y+10 if shell else y,height=14 if shell else 24,
                    area='underground' if area_index else 'main',state=display,facing=1 if direction==1 else -1,
                    phase=1 if frame==0 else 0))
        expected.convert('RGB').resize((768,720),Image.Resampling.NEAREST).save(out/'expected.png')
        source='\nbeetleSheetActors <- [];\n'
        for a in actors:
            source+='beetleSheetActors.append({'+','.join(f'{k}={json.dumps(v)}' for k,v in a.items())+'});\n'
        source+='''
beetleSheetFrames <- 0;
beetleSheetSaved <- false;
eve_init=function(){game=createGame();assets={};loadBuzzyBeetleAssets();};
eve_update=function(dt){};
eve_quit=function(){};
eve_render=function(){
    if(beetleSheetFrames>=3 && !beetleSheetSaved) beetleSheetSaved=gfx.saveFramePng("beetle-sheet.png");
    beetleSheetFrames+=1;gfx.clear();screenRect(0,0,256,240,0,0,0);
    foreach(a in beetleSheetActors){
        local e=makeEnemyAt(a.x,0,"koopa");e.beetle <- true;
        e.awake=true;e.slot=0;e.displayGraphicsVisible=true;
        e.displayX=a.x;e.displayY=a.y;e.displayHeight=a.height;
        e.displayState=a.state;e.displayFacing=a.facing;e.displayGfxFrame=a.phase;
        game.area=a.area;game.cameraX=0;game.displayCameraX=0;drawEnemy(game,e);
    }
};
'''
        source=source.replace('"beetle-sheet.png"',json.dumps((frozen/'beetle-sheet.png').as_posix()))
        with (frozen/'main.nut').open('a',encoding='utf-8') as handle:handle.write(source)
        with (frozen/'config.nut').open('a',encoding='utf-8') as handle:
            handle.write('\nconfig.hotReload=false;config.startupSelfTests=false;\n')
    freeze(out,frozen)
    result=subprocess.run([str(tool_path('eve')),'run','--no-window','-r',
        'tools/parity/warp_entry_beetle_test.nut'],cwd=frozen,capture_output=True,text=True,timeout=120)
    log=result.stdout+'\n'+result.stderr;(out/'log.txt').write_text(log,encoding='utf-8')
    passed=result.returncode==0 and 'WARP_BEETLE_OAM_OK vectors=704 draw-states=10 fire-immunity=2' in log
    report=dict(passed=passed,original_oam_vectors=704,draw_states=10,fire_immunity_cases=2,
        freeze_sha256=sha256_file(out/'freeze.json'),log_sha256=sha256_file(out/'log.txt'))
    if args.rom and passed:
        # The project, original expected image and manifest exist before waiting.
        with capture_lock('warp-entry-beetle-oam-sheet',wait_seconds=1800):
            with (out/'gpu.log').open('w',encoding='utf-8') as handle:
                process=subprocess.Popen([str(tool_path('eve')),'run',str(frozen)],cwd=frozen,stdout=handle,stderr=subprocess.STDOUT)
                try:
                    deadline=time.monotonic()+120
                    while time.monotonic()<deadline and process.poll() is None:
                        if (frozen/'beetle-sheet.png').exists():time.sleep(.3);break
                        handle.flush()
                        runtime_log=(out/'gpu.log').read_text(encoding='utf-8',errors='replace').lower()
                        if any(marker in runtime_log for marker in ('frame error:','eve_init failed:','run failed:')):break
                        time.sleep(.1)
                finally:
                    if process.poll() is None:process.terminate();process.wait(timeout=10)
        if not (frozen/'beetle-sheet.png').exists():
            report.update(passed=False,gpu_error='No screenshot produced; inspect preserved gpu.log')
        else:
            actual=Image.open(frozen/'beetle-sheet.png').convert('RGB')
            expected=Image.open(out/'expected.png').convert('RGB')
            diff=ImageChops.difference(actual,expected);diff.save(out/'diff.png')
            count=sum(pixel!=(0,0,0) for pixel in diff.getdata())
            report.update(gpu_mismatched_pixels=count,gpu_poses=20,passed=count==0,
                expected_sha256=sha256_file(out/'expected.png'),actual_sha256=sha256_file(frozen/'beetle-sheet.png'))
    (out/'summary.json').write_text(json.dumps(report,indent=2)+'\n',encoding='utf-8')
    print(json.dumps(report));return 0 if report['passed'] else 1


if __name__=='__main__':raise SystemExit(main())
