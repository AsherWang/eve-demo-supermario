"""Audit six normal 4-2 routes without replacing any strict comparison gate."""
import argparse, hashlib, json
from pathlib import Path
from common import expand_input_masks
from run_reference import EXPECTED_ROM_SHA256
ROOT=Path(__file__).resolve().parents[2]
CASES={'main':('world-4-2-main-complete',(4,3),[0xa834,0xacda,0xa690]),
 'coin-room':('world-4-2-branch-coin-room',(4,3),[0xa834,0xacda,0xad7b,0xacda,0xa690]),
 'vine-8':('world-4-2-warp-8',(8,1),[0xa834,0xacda,0xa9d0]),
 'vine-7':('world-4-2-warp-7',(7,1),[0xa834,0xacda,0xa9d0]),
 'vine-6':('world-4-2-warp-6',(6,1),[0xa834,0xacda,0xa9d0]),
 'underground-5':('world-4-2-warp-5',(5,1),[0xa834,0xacda])}
def read(path):return json.loads(path.read_text(encoding='utf8'))
def digest(path):return hashlib.sha256(path.read_bytes()).hexdigest()
def audit(route,folder):
 case,destination,expected_areas=CASES[route];movie_path=folder/'movie.json';movie=read(movie_path)
 normal=(movie.get('world'),movie.get('level'),movie.get('origin'))==(4,2,'normal-entrance') and not any(k in movie for k in ['checkpoint_page','test_state','teleport','invulnerable'])
 canonical=ROOT/'tests/parity/movies'/(case+'.json')
 identity=movie['name']==case and canonical.exists() and digest(canonical)==digest(movie_path)
 root=folder/'capture';ref=root/'reference'/movie['name'];act=root/'actual'/movie['name'];reports=root/'reports'/movie['name']
 identity=identity and all(read(p/'manifest.json')['movie_sha256']==digest(movie_path) for p in [ref,act]) and read(ref/'manifest.json')['rom_sha256']==EXPECTED_ROM_SHA256
 original=[]
 for line in (ref/'ram-trace.jsonl').read_text().splitlines():
  row=json.loads(line);r=bytes.fromhex(row['ram_hex']);original.append(dict(frame=row['frame'],world=r[0x75f]+1,level=r[0x75c]+1,area=r[0xe7]+r[0xe8]*256,engine=r[0xe],task=r[0x772],lives=r[0x75a]+1,x=r[0x6d]*256+r[0x86]))
 host=[]
 for line in (act/'state.jsonl').read_text().splitlines():
  s=json.loads(line);host.append(dict(frame=s['frame'],world=s['world'],level=s['level'],engine=s['rom_state']['game_engine_subroutine'],task=s['rom_state']['oper_mode_task'],lives=s['lives'],x=s['player']['x']))
 # AreaPointer can select the next pipe before it is used. The loaded area
 # data address ($e7/$e8), not that selection byte, proves actual traversal.
 areas=[]
 for s in original:
  if not areas or areas[-1]!=s['area']:areas.append(s['area'])
 topology=areas[:len(expected_areas)]==expected_areas
 masks=expand_input_masks(movie);trace_reports={}
 for name,trace in [('reference',original),('actual',host)]:
  tail=trace[-40:];death=[s['frame'] for s in trace if s['lives']!=3 or s['engine']==11]
  controlled=len(tail)==40 and all((s['world'],s['level'])==destination and s['engine']==8 and s['task']==3 for s in tail)
  moving=controlled and tail[-1]['x']>tail[0]['x'] and any(masks[s['frame']]&0xc0 for s in tail)
  trace_reports[name]=dict(passed=len(trace)==movie['frames'] and [s['frame'] for s in trace]==list(range(movie['frames'])) and not death and bool(moving),control_tail_frames=len(tail),death_or_life_loss_frames=death)
 summary=read(reports/'summary.json');frames=read(reports/'report.json')
 six=set(summary['checks'])=={'artifacts','frames','states','events','apu','audio'} and summary['passed'] and all(v['passed'] for v in summary['checks'].values())
 exact=frames['compared_frames']==movie['frames'] and frames['missing_frames']==frames['failed_frames']==frames['channel_tolerance']==frames['max_mismatched_pixels']==0 and movie.get('capture_frames')==list(range(movie['frames']))
 return dict(passed=bool(normal and identity and topology and six and exact and all(t['passed'] for t in trace_reports.values())),normal_origin=normal,canonical_identity=identity,loaded_area_sequence=[hex(x) for x in areas],route_topology=topology,traces=trace_reports,six_gates=summary['checks'],evidence_directory=str(folder.resolve()),movie_sha256=digest(movie_path),frozen_manifest_sha256=digest(folder/'frozen-manifest.json'),report_sha256={p.name:digest(p) for p in reports.glob('*.json')})
def main():
 p=argparse.ArgumentParser(description=__doc__);p.add_argument('--case',action='append',required=True,help='route=evidence-directory');p.add_argument('--output',type=Path,required=True);a=p.parse_args();results={}
 for spec in a.case:
  route,path=spec.split('=',1)
  if route not in CASES or route in results:p.error('Unknown or repeated route: '+route)
  results[route]=audit(route,Path(path))
 result=dict(schema='world42-whole-route-evidence-v1',whole_level_accepted=set(results)==set(CASES) and all(r['passed'] for r in results.values()),routes=results)
 a.output.parent.mkdir(parents=True,exist_ok=True);a.output.write_text(json.dumps(result,indent=2)+'\n',encoding='utf8');print({k:v['passed'] for k,v in results.items()});return 0 if result['whole_level_accepted'] else 1
if __name__=='__main__':raise SystemExit(main())
