"""Search controller-only World 7-2 main route; export a fixed movie for independent replay."""
import argparse
import json
from pathlib import Path
import subprocess
from common import tool_path

ROOT = Path(__file__).resolve().parents[2]


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--name", type=str, default="world-7-2-main-complete")
    args = parser.parse_args()
    out = args.output.resolve()
    out.mkdir(parents=True, exist_ok=True)
    result = subprocess.run(
        [str(tool_path("eve")), "run", "--no-window", "-r", str(ROOT / "tools/parity/world72_search.nut")],
        cwd=ROOT,
        capture_output=True,
        text=True,
        timeout=600,
    )
    log = result.stdout + "\n" + result.stderr
    (out / "engine.log").write_text(log, encoding="utf-8", newline="\n")
    if result.returncode or "WORLD72_SEARCH_SUCCESS" not in log:
        raise RuntimeError("Search failed; inspect " + str(out / "engine.log"))
    masks = json.loads(log.split("MASKS ", 1)[1].split("]", 1)[0] + "]")
    inputs = []
    start = 0
    for i in range(1, len(masks) + 1):
        if i == len(masks) or masks[i] != masks[start]:
            if masks[start]:
                inputs.append(
                    dict(
                        port=0,
                        start=start,
                        end=i - 1,
                        buttons=[
                            n
                            for b, n in [(1, "a"), (2, "b"), (64, "left"), (128, "right")]
                            if masks[start] & b
                        ],
                    )
                )
            start = i
    movie = dict(
        schema="smb-parity-movie-v1",
        name=args.name,
        level_id="7-2",
        world=7,
        level=2,
        origin="normal-entrance",
        description="Controller-only World 7-2 route: 0x29 intro -> 0x01 SecondaryHardMode water -> 0x25 page 11 surface flagpole/castle -> 7-3 restored control + 40 controlled movement frames.",
        frames=len(masks),
        reference_bootstrap=dict(
            frames=180,
            inputs=[dict(port=0, start=40, end=46, buttons=["start"])],
        ),
        inputs=inputs,
        capture_frames=list(range(len(masks))),
    )
    movie_path = out / "movie.json"
    movie_path.write_text(json.dumps(movie, indent=2) + "\n", encoding="utf-8", newline="\n")
    print(next(l for l in log.splitlines() if l.startswith("WORLD72_SEARCH_SUCCESS")))
    print(movie_path)


if __name__ == "__main__":
    main()
