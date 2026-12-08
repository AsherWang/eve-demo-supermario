import importlib.util,json,shutil,subprocess,sys
from pathlib import Path
spec=importlib.util.spec_from_file_location('r','tools/parity/run_world2_main4f50b19_regression.py');r=importlib.util.module_from_spec(spec);spec.loader.exec_module(r)
audit=r.OUT/'sharedsimulation-condition-audit';audit.mkdir()
project=audit/'runtime';shutil.copytree(r.FROZEN,project,ignore=shutil.ignore_patterns('__pycache__'))
src=r.MAIN/'scripts/simulation.nut';source=src.read_text(encoding='utf-8')
assert source.count('landedGroundWalker=usesGroundObjectRuntime(g);')==1
source=source.replace('landedGroundWalker=usesGroundObjectRuntime(g);','landedGroundWalker=usesGroundObjectRuntime(g); if(landedGroundWalker) print("REG_LANDING "+g.parity.frame+" "+g.world+"-"+g.level+"\\n");')
assert source.count('if(isWorld32(g)) {')==2
source=source.replace('if(isWorld32(g)) {','if(isWorld32(g)) { print("REG_LOADER "+g.parity.frame+"\\n");')
(project/'scripts/simulation.nut').write_text(source,encoding='utf-8')
result={'main_simulation_sha256':r.digest(src),'instrumented_simulation_sha256':r.digest(project/'scripts/simulation.nut'),'scope':'Frozen baseline plus current main simulation only; logging conditional branch hits; CPU diagnostic','cases':{}}
for case in r.CASES:
 out=audit/case
 subprocess.run([sys.executable,str(project/'tools/parity/run_strict_simulation.py'),'--movie',str(project/f'tests/parity/movies/{case}.json'),'--output',str(out)],check=True)
 checks={}
 for tool,refname,actname in [('compare_states.py','state.jsonl','state.jsonl'),('compare_events.py','events-semantic.jsonl','events.jsonl')]:
  c=subprocess.run([sys.executable,str(project/'tools/parity'/tool),'--reference',str(r.OUT/'reference'/case/refname),'--actual',str(out/actname),'--output',str(out/'reports')]);checks[tool]=c.returncode
 log=(out/'engine.log').read_text();hits=[line for line in log.splitlines() if line.startswith('REG_')]
 rows=[json.loads(line) for line in (out/'state.jsonl').read_text().splitlines()];stages={}
 for row in rows:
  key=f"{row['world']}-{row['level']}"
  if key not in stages: stages[key]=[row['frame'],row['frame']]
  stages[key][1]=row['frame']
 result['cases'][case]={'checks':checks,'conditional_hits':hits,'stages':stages}
r.save(audit/'summary.json',result);print(json.dumps(result),flush=True)
