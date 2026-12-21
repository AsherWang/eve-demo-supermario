"""Freeze World 7-2 runtime/tools before run_case acquires the shared GPU lock.

Each invocation needs a fresh directory. No checkpoint injection or gate changes.
"""
import argparse
import hashlib
import json
import os
from pathlib import Path
import shutil
import subprocess
import sys
import time

ROOT = Path(__file__).resolve().parents[2]


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("--movie", type=Path, required=True)
    p.add_argument("--rom", type=Path, required=True)
    p.add_argument("--output", type=Path, required=True)
    a = p.parse_args()
    movie = json.loads(a.movie.read_text(encoding="utf-8"))
    if (movie.get("world"), movie.get("level")) != (7, 2):
        p.error("World 7-2 movie required")
    if movie.get("origin") != "normal-entrance":
        p.error("World 7-2 whole-route captures must use origin=normal-entrance")
    if movie.get("checkpoint_page", 0) != 0:
        p.error("whole-route captures must begin at the normal entrance")
    movie["capture_frames"] = list(range(movie["frames"]))
    out = a.output.resolve()
    out.mkdir(parents=True, exist_ok=False)
    frozen = out / "f"
    frozen.mkdir()
    for name in ("main.nut", "config.nut"):
        shutil.copy2(ROOT / name, frozen / name)
    for name in ("scripts", "assets", "tools", "native/bin"):
        shutil.copytree(
            ROOT / name, frozen / name, ignore=shutil.ignore_patterns("__pycache__")
        )
    movie_path = out / "movie.json"
    movie_path.write_text(
        json.dumps(movie, indent=2) + "\n", encoding="utf-8", newline="\n"
    )
    manifest = {
        str(f.relative_to(frozen)).replace(chr(92), "/"): hashlib.sha256(
            f.read_bytes()
        ).hexdigest()
        for f in frozen.rglob("*")
        if f.is_file()
    }
    (out / "frozen-manifest.json").write_text(
        json.dumps(manifest, indent=2) + "\n", encoding="utf-8", newline="\n"
    )
    print("Frozen runtime and tool snapshot: " + str(frozen), flush=True)
    command = [
        sys.executable,
        str(frozen / "tools/parity/world72_run_locked.py"),
        "--rom",
        str(a.rom.resolve()),
        "--movie",
        str(movie_path),
        "--artifacts",
        str(out / "c"),
        "--actual-timeout",
        "600",
    ]
    from common import tool_path

    env = os.environ.copy()
    env["EVE_EXE"] = str(tool_path("eve"))
    env["MESEN_AGENT"] = str(tool_path("mesen"))
    from world23_capture_lock import lock_directory

    env["SMB_GPU_CAPTURE_LOCK"] = str(lock_directory())
    rc = 1
    for attempt in range(3):
        rc = subprocess.call(command, cwd=frozen, env=env)
        if rc == 0:
            return 0
        stderr_logs = list((out / "c").rglob("process-stderr.log"))
        if any("VK_INCOMPLETE" in path.read_text(encoding="utf-8", errors="ignore") for path in stderr_logs):
            print(f"Transient VK_INCOMPLETE on attempt {attempt+1}, retrying...", flush=True)
            shutil.rmtree(out / "c", ignore_errors=True)
            time.sleep(3)
            continue
        return rc
    return rc


if __name__ == "__main__":
    raise SystemExit(main())
