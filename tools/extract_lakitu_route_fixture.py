"""Reduce an unmodified normal-entry reference capture to Lakitu diagnostics."""
import argparse
import hashlib
import json
from pathlib import Path
import sys
from extract_lakitu import ROOT,ROM_SHA
sys.path.insert(0,str(ROOT/"tools/parity"))
from common import expand_input_masks


def extract(reference,movie_path,output,frames=None):
    reference=Path(reference);movie_path=Path(movie_path);output=Path(output)
    manifest=json.loads((reference/"manifest.json").read_text())
    sha=lambda path:hashlib.sha256(path.read_bytes()).hexdigest()
    if manifest["rom_sha256"]!=ROM_SHA or manifest["movie_sha256"]!=sha(movie_path):
        raise ValueError("Reference ROM/movie identity mismatch")
    trace=reference/"ram-trace.jsonl";movie=json.loads(movie_path.read_text())
    rows=[]
    for line in trace.read_text().splitlines():
        item=json.loads(line);m=bytes.fromhex(item["ram_hex"]);actors=[];oam=[]
        for s in range(5):
            active=m[0xf+s] and m[0x16+s] in (17,18)
            actors.append([m[0x16+s],m[0x1e+s],m[0x6e+s]*256+m[0x87+s],
                m[0xb6+s]*256+m[0xcf+s]-256,m[0x58+s],m[0xa0+s],m[0x401+s],
                m[0x434+s],m[0x417+s],m[0x46+s],s] if active else None)
            offset=m[0x6e5+s]
            oam.append([offset,list(m[0x200+offset:0x200+offset+24])])
        rows.append([actors,[m[0x6cb],m[0x78f],m[0x6d1]],list(m[0x7a7:0x7ae]),
            [m[0x739],m[0x73a],m[0x73b]],m[0x71a]*256+m[0x71c],m[9],
            [m[0x6d]*256+m[0x86],m[0xb5]*256+m[0xce]-256,m[0x57],m[0x9f],m[0xe]],oam])
    masks=expand_input_masks(movie)
    if frames is not None:
        if not 0<frames<=min(len(rows),len(masks)):raise ValueError("Invalid prefix length")
        rows=rows[:frames];masks=masks[:frames]
    data={"rom_sha256":ROM_SHA,"movie_sha256":sha(movie_path),"ram_trace_sha256":sha(trace),
          "reference_producer":manifest["producer"],"diagnostic_only":True,
          "masks":masks,"rows":rows}
    graphics=json.loads((ROOT/"assets/lakitu/provenance.json").read_text())["oam"]
    output.parent.mkdir(parents=True,exist_ok=True)
    output.write_text(json.dumps(data,separators=(",",":"))+"\n",newline="\n")
    output.with_suffix(".nut").write_text("// Unmodified normal-entry ROM capture; diagnostic, not whole-level acceptance.\nLAKITU_ROUTE <- "+
        "{masks="+json.dumps(data["masks"])+",rows="+json.dumps(rows)+",graphics="+
        json.dumps(list(graphics.items()))+"};\n",newline="\n")
    return {"frames":len(rows),"movie_sha256":data["movie_sha256"],"ram_trace_sha256":data["ram_trace_sha256"]}


if __name__=="__main__":
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument("--reference",type=Path,required=True);p.add_argument("--movie",type=Path,required=True)
    p.add_argument("--output",type=Path,default=ROOT/"tests/fixtures/lakitu_opening.json")
    p.add_argument("--frames",type=int,help="Retain only this many normal-entry prefix frames")
    a=p.parse_args();print(json.dumps(extract(a.reference,a.movie,a.output,a.frames)))
