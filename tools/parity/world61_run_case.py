"""Freeze World 6-1 runtime/tools before run_case acquires the shared GPU lock.

Each invocation needs a fresh directory. No checkpoint injection or gate changes.
"""
from __future__ import annotations

import argparse
import hashlib
import json
import os
import shutil
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]


def main() -> int:
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("--movie", type=Path, required=True)
    p.add_argument("--rom", type=Path, required=True)
    p.add_argument("--output", type=Path, required=True)
    a = p.parse_args()
    movie = json.loads(a.movie.read_text(encoding="utf-8"))
    if (movie.get("world"), movie.get("level")) != (6, 1):
        p.error("World 6-1 movie required")
    if movie.get("checkpoint_page", 0) != 0:
        p.error("whole-route captures must begin at the normal entrance")
    movie["capture_frames"] = list(range(movie["frames"]))
    out = a.output.resolve()
    out.mkdir(parents=True, exist_ok=False)
    frozen = out / "frozen-project"
    frozen.mkdir()
    for name in ("main.nut", "config.nut"):
        shutil.copy2(ROOT / name, frozen / name)
    for name in ("scripts", "assets", "tools", "native/bin"):
        shutil.copytree(ROOT / name, frozen / name, ignore=shutil.ignore_patterns("__pycache__"))
    movie_path = out / "movie.json"
    movie_path.write_text(json.dumps(movie, indent=2) + "\n", encoding="utf-8", newline="\n")
    manifest = {
        str(f.relative_to(frozen)).replace("\\", "/"): hashlib.sha256(f.read_bytes()).hexdigest()
        for f in frozen.rglob("*")
        if f.is_file()
    }
    (out / "frozen-manifest.json").write_text(
        json.dumps(manifest, indent=2) + "\n", encoding="utf-8", newline="\n"
    )
    print("Frozen runtime and tool snapshot: " + str(frozen), flush=True)
    command = [
        sys.executable,
        str(frozen / "tools/parity/world61_run_locked.py"),
        "--rom",
        str(a.rom.resolve()),
        "--movie",
        str(movie_path),
        "--artifacts",
        str(out / "capture"),
        "--actual-timeout",
        "600",
    ]
    from common import tool_path
    from world23_capture_lock import lock_directory

    env = os.environ.copy()
    env["EVE_EXE"] = str(tool_path("eve"))
    env["MESEN_AGENT"] = str(tool_path("mesen"))
    env["SMB_GPU_CAPTURE_LOCK"] = str(lock_directory())
    return subprocess.call(command, cwd=frozen, env=env)


if __name__ == "__main__":
    raise SystemExit(main())
