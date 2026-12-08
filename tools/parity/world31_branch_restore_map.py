"""Restore the complete World 3-1 sky map from the verified existing ROM capture."""
import argparse
import json
from pathlib import Path
import re
from common import sha256_file
ROOT=Path(__file__).resolve().parents[2]

def main():
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument('--columns',type=Path,required=True)
    a=p.parse_args()
    manifest_path=ROOT/'assets/world31/branch-maps-manifest.json'
    manifest=json.loads(manifest_path.read_text())
    capture=next(x for x in manifest['captures'] if x['name']=='sky')
    if sha256_file(a.columns)!=capture['columns_sha256']:
        raise ValueError('Column capture hash does not match the recorded original evidence')
    columns={x['x']:x for x in map(json.loads,a.columns.read_text().splitlines())}
    if sorted(columns)!=list(range(102)):
        raise ValueError('Expected every captured column through the scroll-lock parser tail')
    target=ROOT/'scripts/generated/world31_branch_maps.nut'
    source=target.read_text()
    for key,suffix in [('tiles','METATILES'),('blocks','BLOCKS')]:
        pattern=r'(ROM_WORLD_3_1_SKY_'+suffix+r' <- )(.*?)(;)'
        match=re.search(pattern,source,re.S)
        old=json.loads(match[2])
        if any(columns[i][key]!=c for i,c in enumerate(old)):
            raise ValueError('Existing sky map differs from captured prefix')
        expanded='[\n'+',\n'.join(json.dumps(columns[i][key],separators=(',',':')) for i in range(102))+'\n]'
        source=source[:match.start(2)]+expanded+source[match.end(2):]
    target.write_text(source,encoding='utf-8',newline='\n')
    capture['width']=102
    capture['scope']='complete original sky parser window, including all three tail coins and scroll-lock tail'
    manifest['output_sha256']=sha256_file(target)
    manifest_path.write_text(json.dumps(manifest,indent=2)+'\n',encoding='utf-8',newline='\n')
    print('Restored sky columns 86-101; all existing columns and underground data preserved')

if __name__=='__main__':main()
