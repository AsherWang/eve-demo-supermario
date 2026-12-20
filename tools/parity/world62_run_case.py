"""Freeze World 6-2 runtime/tools before run_case acquires the shared GPU lock.

Each invocation needs a fresh directory. No checkpoint injection or gate changes.
"""
import argparse
import hashlib
import json
from pathlib import Path
import shutil
import subprocess
import sys

ROOT = Path(__file__).resolve().parents[2]


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("--movie", type=Path, required=True)
    p.add_argument("--rom", type=Path, required=True)
    p.add_argument("--output", type=Path, required=True)
    p.add_argument(
        "--reference",
        type=Path,
        help="Reuse a complete original capture of the identical movie",
    )
    a = p.parse_args()
    movie = json.loads(a.movie.read_text(encoding="utf-8"))
    if (
        movie.get("world") != 6
        or movie.get("level") != 2
        or movie.get("origin") != "normal-entrance"
    ):
        p.error("World 6-2 normal-entrance movie required")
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
        shutil.copytree(
            ROOT / name,
            frozen / name,
            ignore=shutil.ignore_patterns("__pycache__"),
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
    reference = a.reference.resolve() if a.reference else None
    if reference:
        metadata = json.loads((reference / "manifest.json").read_text(encoding="utf-8"))
        if metadata["movie_sha256"] != hashlib.sha256(movie_path.read_bytes()).hexdigest():
            raise ValueError("Reference movie hash differs; capture the original again")
        shutil.copytree(reference, out / "capture/reference" / movie["name"])
    runner = (
        "import sys,subprocess;sys.path.insert(0,'tools/parity');import run_case;"
        "from world23_capture_lock import capture_lock\n"
        "with capture_lock('world62-strict-six-gate',wait_seconds=1800):\n"
    )
    if reference:
        actual = [
            sys.executable,
            str(frozen / "tools/parity/run_actual.py"),
            "--movie",
            str(movie_path),
            "--output",
            str(out / "capture/actual" / movie["name"]),
            "--project",
            str(frozen),
            "--timeout",
            "600",
        ]
        runner += (
            " import shutil,time\n"
            " for _attempt in range(3):\n"
            "  _r=subprocess.run(" + repr(actual) + ")\n"
            "  if _r.returncode==0: break\n"
            "  if _attempt==2: raise SystemExit(_r.returncode)\n"
            "  shutil.rmtree(" + repr(str(out / "capture/actual" / movie["name"])) + ",ignore_errors=True)\n"
            "  time.sleep(2)\n"
        )
    runner += " raise SystemExit(run_case.main())"
    command = [
        sys.executable,
        "-c",
        runner,
        "--rom",
        str(a.rom.resolve()),
        "--movie",
        str(movie_path),
        "--artifacts",
        str(out / "capture"),
        "--actual-timeout",
        "600",
    ]
    if reference:
        command.append("--skip-runs")
    return subprocess.call(command, cwd=frozen)


if __name__ == "__main__":
    raise SystemExit(main())
