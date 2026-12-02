"""Produce continuous 3-2 movie video in a fresh copy of reference evidence."""
import argparse
import json
import shutil
import sys
from pathlib import Path
from common import load_movie, sha256_file, tool_path
from world23_capture_lock import capture_lock
import continuous_reference_video

def main():
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument('--rom',type=Path,required=True);p.add_argument('--movie',type=Path,required=True)
    p.add_argument('--reference',type=Path,required=True);p.add_argument('--output',type=Path,required=True)
    args=p.parse_args();movie=load_movie(args.movie)
    if (movie.get('world'),movie.get('level'))!=(3,2):p.error('World 3-2 only')
    source=args.reference.resolve();out=args.output.resolve()
    identity=json.loads((source/'verification.json').read_text())
    if identity['movie_sha256']!=sha256_file(args.movie):p.error('reference movie identity mismatch')
    out.mkdir(parents=True,exist_ok=False)
    for path in source.iterdir():
        if path.is_file():shutil.copy2(path,out/path.name)
    shutil.copytree(source/'frames',out/'frames')
    sys.argv=['continuous_reference_video','--rom',str(args.rom.resolve()),'--movie',str(args.movie.resolve()),
        '--reference',str(out),'--origin-frame',str(identity['origin_frame']),
        '--mesen-agent',str(tool_path('mesen'))]
    # The restored origin is comparison frame zero, before its first input.
    # Mesen's continuous controller schedule otherwise consumes input zero
    # while producing that origin. Leave that single boundary input empty;
    # all later input boundaries and trace/image rows keep their movie index.
    original_inputs=continuous_reference_video.mesen_section_input_arguments
    def origin_inputs(sections, offset=0):
        if offset:
            sections=[dict(section,start=max(1,section['start']))
                      for section in sections if section['end']>=1]
        return original_inputs(sections, offset=offset)
    continuous_reference_video.mesen_section_input_arguments=origin_inputs
    try:
        with capture_lock('world32-continuous-video',wait_seconds=1800):
            return continuous_reference_video.main()
    finally:
        continuous_reference_video.mesen_section_input_arguments=original_inputs

if __name__=='__main__':raise SystemExit(main())
