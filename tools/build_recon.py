#!/usr/bin/env python3
"""Compile the reconstruction to ARMv6 objects: build/faithful/, or build/enhanced/ with --enhanced.

    python3 tools/build_recon.py [--enhanced]

A file in enhanced/ is compiled after, and overrides the methods of, the file with the same path in src/. Plain clang,
no Apple SDK: include/platform/ declares what the code needs. Floating point must follow the original exactly, so
contraction and fast-math stay off.
"""
import shutil
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
FLAGS = ["-target", "armv6-apple-ios3.0", "-marm", "-mdynamic-no-pic", "-O1", "-ffp-contract=off", "-fno-builtin",
         "-fno-stack-protector", "-fno-exceptions", "-nostdinc", "-Wall", "-Werror", "-Wno-incomplete-implementation",
         "-fcommon", "-Wno-objc-method-access"]


def main():
    enhanced = "--enhanced" in sys.argv
    out = ROOT / "build" / ("enhanced" if enhanced else "faithful")
    shutil.rmtree(out, ignore_errors=True)
    n = 0
    for tree in ["src"] + (["enhanced"] if enhanced else []):
        for f in sorted((ROOT / tree).rglob("*")):
            if f.suffix not in (".mm", ".m", ".c", ".cpp"):
                continue
            obj = out / f.relative_to(ROOT).with_suffix(f.suffix + ".o")
            obj.parent.mkdir(parents=True, exist_ok=True)
            subprocess.run(["clang", *FLAGS, "-I", str(ROOT / "include"), "-c", str(f), "-o", str(obj)], check=True)
            n += 1
    print(f"{n} files compiled to {out.relative_to(ROOT)}/")


if __name__ == "__main__":
    main()
