"""Search all 5 controller-only World 1-2 normal-entrance routes and write canonical movies."""
from __future__ import annotations
import argparse
import json
import subprocess
from pathlib import Path
from common import tool_path

ROOT = Path(__file__).resolve().parents[2]
ROUTE_META = {
    "main": (
        "world-1-2-main-complete",
        "Controller-only World 1-2 main route: 0x29 intro -> 0xc0 underground -> side-pipe col=166 -> 0x25 page 11 surface flagpole -> 1-3 restored control + 40 controlled frames.",
    ),
    "coin-room": (
        "world-1-2-branch-coin-room",
        "Controller-only World 1-2 coin-room branch: 0x29 intro -> 0xc0 underground -> down-pipe col=103 -> 0xc2 page 2 coin room -> return page 7 -> side-pipe col=166 -> 0x25 page 11 surface flagpole -> 1-3 restored control + 40 controlled frames.",
    ),
    "warp-4": (
        "world-1-2-warp-4",
        "Controller-only World 1-2 Warp Zone route to World 4-1: 0x29 intro -> 0xc0 underground -> roof -> Warp Zone pipe col=178 -> 4-1 restored control + 40 controlled frames.",
    ),
    "warp-3": (
        "world-1-2-warp-3",
        "Controller-only World 1-2 Warp Zone route to World 3-1: 0x29 intro -> 0xc0 underground -> roof -> Warp Zone pipe col=182 -> 3-1 restored control + 40 controlled frames.",
    ),
    "warp-2": (
        "world-1-2-warp-2",
        "Controller-only World 1-2 Warp Zone route to World 2-1: 0x29 intro -> 0xc0 underground -> roof -> Warp Zone pipe col=186 -> 2-1 restored control + 40 controlled frames.",
    ),
}

BUTTON_BITS = [(1, "a"), (2, "b"), (16, "up"), (32, "down"), (64, "left"), (128, "right")]


def masks_to_inputs(masks: list[int]) -> list[dict]:
    inputs = []
    start = 0
    for i in range(1, len(masks) + 1):
        if i == len(masks) or masks[i] != masks[start]:
            if masks[start]:
                inputs.append(dict(
                    port=0,
                    start=start,
                    end=i - 1,
                    buttons=[name for bit, name in BUTTON_BITS if masks[start] & bit],
                ))
            start = i
    return inputs


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--output-dir", type=Path, default=ROOT / "tests/parity/movies")
    parser.add_argument("--log-dir", type=Path, default=ROOT / "local-parity/world12-search")
    args = parser.parse_args()
    args.log_dir.mkdir(parents=True, exist_ok=True)
    args.output_dir.mkdir(parents=True, exist_ok=True)
    result = subprocess.run(
        [str(tool_path("eve")), "run", "--no-window", "-r", str(ROOT / "tools/parity/world12_search.nut")],
        cwd=ROOT,
        capture_output=True,
        text=True,
        timeout=600,
    )
    log = result.stdout + "\n" + result.stderr
    (args.log_dir / "engine.log").write_text(log, encoding="utf-8", newline="\n")
    if result.returncode or "WORLD12_ALL_SEARCH_OK" not in log:
        print(log[-4000:])
        raise RuntimeError(f"Search failed; inspect {args.log_dir / 'engine.log'}")
    for key, (movie_name, desc) in ROUTE_META.items():
        marker = f"MASKS_{key} "
        if marker not in log:
            raise RuntimeError(f"Missing {marker} in search output")
        masks = json.loads(log.split(marker, 1)[1].split("]", 1)[0] + "]")
        movie = dict(
            schema="smb-parity-movie-v1",
            name=movie_name,
            level_id="1-2",
            world=1,
            level=2,
            origin="normal-entrance",
            description=desc,
            frames=len(masks),
            reference_bootstrap=dict(
                frames=700,
                inputs=[dict(port=0, start=40, end=46, buttons=["start"])],
            ),
            inputs=masks_to_inputs(masks),
            capture_frames=list(range(len(masks))),
        )
        path = args.output_dir / f"{movie_name}.json"
        path.write_text(json.dumps(movie, indent=2) + "\n", encoding="utf-8", newline="\n")
        print(f"Wrote {path} ({len(masks)} frames)")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
