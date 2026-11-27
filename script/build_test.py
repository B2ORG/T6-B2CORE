"""Compile the core and its standalone test suite with gsc-tool.

The core (``core/``) is compiled as its own script (not inlined into a patch), using
the stub ``core/b2.gsh`` as its configuration, and ``test.gsc`` is compiled next to
it. The test reaches the core through ``getfunction("b2core", ...)``: Plutonium looks
compiled scripts up by the name gsc-tool embeds (the bare file name), not by their
folder, so both files just need to be in the same game scripts folder.

Outputs:
    build/b2core.gsc       compiled core
    build/b2core_test.gsc  compiled test suite

Usage:
    python script/build_test.py [--gsc-tool PATH] [--install DIR]

``--install`` copies both files into DIR (for example the game's ``scripts\\zm``
folder); environment variables and ``~`` in DIR are expanded.
gsc-tool in the repository root (``gsc-tool.exe`` or ``gsc-tool``) always wins when
present; otherwise it is taken from ``--gsc-tool``, then the ``GSC_TOOL`` environment
variable, then PATH.
"""

from __future__ import annotations

import argparse
import os
import shutil
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent  # repo root (this file lives in script/)
BUILD = ROOT / "build"
STAGE = BUILD / "stage"
CORE_SUBDIR = "core"
CORE_FILES = ("b2core.gsc", "b2core.gsh", "b2.gsh")
TEST_FILE = "test.gsc"
OUTPUTS = {  # staged source (relative to STAGE) -> published name
    f"{CORE_SUBDIR}/b2core.gsc": "b2core.gsc",
    TEST_FILE: "b2core_test.gsc",
}


def fail(message: str) -> None:
    sys.exit(f"build_test: {message}")


def find_gsc_tool(explicit: str | None) -> Path:
    candidates = [str(ROOT / "gsc-tool.exe"), str(ROOT / "gsc-tool")]
    candidates += [explicit, os.environ.get("GSC_TOOL"), shutil.which("gsc-tool"), shutil.which("gsc-tool.exe")]
    for candidate in candidates:
        if candidate and Path(candidate).is_file():
            return Path(candidate).resolve()
    fail("gsc-tool not found; pass --gsc-tool PATH or set GSC_TOOL")
    raise AssertionError  # unreachable


def stage_sources() -> None:
    if STAGE.exists():
        shutil.rmtree(STAGE)
    (STAGE / CORE_SUBDIR).mkdir(parents=True)
    for name in CORE_FILES:
        src = ROOT / CORE_SUBDIR / name
        if not src.is_file():
            fail(f"missing {CORE_SUBDIR}/{name}")
        shutil.copy2(src, STAGE / CORE_SUBDIR / name)
    if not (ROOT / TEST_FILE).is_file():
        fail(f"missing {TEST_FILE}")
    shutil.copy2(ROOT / TEST_FILE, STAGE / TEST_FILE)


def compile_file(tool: Path, rel: str) -> Path:
    proc = subprocess.run(
        [str(tool), "-m", "comp", "-g", "t6", "-s", "pc", "-w", ".", rel],
        cwd=STAGE,
        capture_output=True,
        text=True,
    )
    output = (proc.stdout + proc.stderr).strip()
    compiled = STAGE / "compiled" / "t6" / Path(rel).name
    if proc.returncode != 0 or "[ERROR]" in output or not compiled.is_file():
        fail(f"compiling {rel} failed:\n{output}")
    print(f"compiled {rel}")
    return compiled


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--gsc-tool", help="path to gsc-tool")
    parser.add_argument("--install", metavar="DIR", help="copy the compiled files into DIR")
    args = parser.parse_args()

    tool = find_gsc_tool(args.gsc_tool)
    stage_sources()
    published = []
    for rel, name in OUTPUTS.items():
        out = BUILD / name
        shutil.copy2(compile_file(tool, rel), out)
        published.append(out)

    if args.install:
        target = Path(os.path.expandvars(os.path.expanduser(args.install)))
        if not target.is_dir():
            fail(f"install directory does not exist: {target}")
        for out in published:
            shutil.copy2(out, target / out.name)
            print(f"installed {target / out.name}")
    else:
        for out in published:
            print(f"wrote {out.relative_to(ROOT)}")


if __name__ == "__main__":
    main()
