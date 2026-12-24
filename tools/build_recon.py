#!/usr/bin/env python3
"""Compile the reconstruction to ARMv6 objects in build/faithful/.

    python3 tools/build_recon.py

Plain clang, no Apple SDK: include/platform/ declares what the code needs. The enhanced build is separate, in Rust
(enhanced/README.md). Floating point must follow the original exactly, so
contraction and fast-math stay off.
"""
import shutil
import subprocess
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
FLAGS = ["-target", "armv6-apple-ios3.0", "-marm", "-mdynamic-no-pic", "-O1", "-ffp-contract=off", "-fno-builtin",
         "-fno-stack-protector", "-fno-exceptions", "-nostdinc", "-Wall", "-Werror", "-Wno-incomplete-implementation",
         "-fcommon", "-Wno-objc-method-access"]


def main():
    out = ROOT / "build" / "faithful"
    shutil.rmtree(out, ignore_errors=True)
    n = 0
    for f in sorted((ROOT / "src").rglob("*")):
        if f.suffix not in (".mm", ".m", ".c", ".cpp"):
            continue
        obj = out / f.relative_to(ROOT).with_suffix(f.suffix + ".o")
        obj.parent.mkdir(parents=True, exist_ok=True)
        subprocess.run(["clang", *FLAGS, "-I", str(ROOT / "include"), "-c", str(f), "-o", str(obj)], check=True)
        n += 1
    print(f"{n} files compiled to {out.relative_to(ROOT)}/")


if __name__ == "__main__":
    main()
