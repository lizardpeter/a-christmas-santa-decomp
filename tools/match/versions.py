#!/usr/bin/env python3
"""Compare another version of the game with the target, function by function, by original symbol name.

    python3 tools/match/versions.py <other-build> <target-build>

Both executables carry their symbols, so functions pair by source file and name; addresses are never used. Code is
compared after replacing everything that moves when a program is relinked (branch targets, literal addresses) with
the name of what it refers to. Writes analysis/<other-build>/match/functions.tsv:
  same      identical code, references included
  changed   same function, different code
  removed   only in the other build         added   only in the target
"""
import re
import sys
from collections import Counter
from pathlib import Path

from capstone import CS_ARCH_ARM, CS_MODE_ARM, Cs

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from macho.image import Image  # noqa: E402
from model import ROOT, repo_path, scrub  # noqa: E402

PCREL = re.compile(r"\[pc, #(-?)(0x[0-9a-f]+|\d+)\]")


def describe(img, v, depth=0):
    """A literal or address as something that doesn't depend on where the linker put it."""
    f = img.function_at(v)
    if f:  # only a function's start is a reference; a small number can happen to fall inside one
        return f.symbol if v == f.va and "GLOBAL__I" not in f.symbol else hex(v)
    s = img.section_at(v)
    if not s or s.segment == "__TEXT" and s.name == "__text":
        return hex(v)
    if s.name == "__cstring":
        return repr(img.cstr(v))
    if s.name == "__cfstring":
        return "@" + repr(img.cstr(img.u32(v + 8)))
    if v in img.imports:
        return "import " + img.imports[v]
    if v in img.symbols:
        return img.symbols[v]
    return s.name + ("->" + describe(img, img.u32(v), depth + 1) if depth < 2 else "")


def literals(code, va, md):
    """Addresses of the literal-pool words a function loads. A pool can lie before the code that uses it."""
    pools = set()
    for i in range(0, len(code), 4):
        ins = next(md.disasm(code[i:i + 4], va + i), None)
        if ins and ins.mnemonic.startswith(("ldr", "vldr")) and (m := PCREL.search(ins.op_str)):
            t = va + i + 8 + (-1 if m[1] else 1) * int(m[2], 0)
            pools |= {t, t + 4} if ins.op_str[0] == "d" else {t}
    return pools


def normal(img, f, md):
    code, end, out = img.read(f.va, f.size), f.va + f.size, []
    pools = literals(code, f.va, md)
    at = f.va
    while at < end:
        if at in pools:
            at += 4
            continue
        word = img.u32(at)
        if f.va <= word < end and not word & 3:  # switch table entry
            out.append(f"case {word - f.va:#x}")
            at += 4
            continue
        if word >> 24 == 0 and img.section_at(word):  # an address the load scan missed; code never looks like this
            out.append(describe(img, word))
            at += 4
            continue
        ins = next(md.disasm(code[at - f.va:at - f.va + 4], at), None)
        if ins is None:
            out.append(code[at - f.va:at - f.va + 4].hex())
            at += 4
            continue
        ops, m = ins.op_str, PCREL.search(ins.op_str)
        if m:
            t = at + 8 + (-1 if m[1] else 1) * int(m[2], 0)
            wide = ins.mnemonic.startswith("vldr") and ops[0] == "d"
            ops = PCREL.sub("", ops) + (hex(img.u32(t)) + hex(img.u32(t + 4)) if wide else
                                         f"self+{img.u32(t) - f.va:#x}" if f.va <= img.u32(t) <= end else
                                         describe(img, img.u32(t)))
        elif ins.mnemonic[0] == "b" and ops.startswith("#"):
            t = int(ops[1:], 0)
            ops = hex(t - f.va) if f.va <= t < end else describe(img, t)
        out.append(ins.mnemonic + " " + ops)
        at += 4
    return scrub("\n".join(out))


def main():
    a, b = (Image(ROOT / ".work" / "originals" / f"{x}.macho") for x in sys.argv[1:3])
    md = Cs(CS_ARCH_ARM, CS_MODE_ARM)
    pair = []
    for img in (a, b):
        d, seen = {}, Counter()
        for f in img.functions:
            k = (repo_path(f.source), scrub(f.symbol))
            seen[k] += 1
            d[(*k, seen[k])] = f
        pair.append(d)
    rows, count = [], Counter()
    for k in sorted(pair[0].keys() | pair[1].keys()):
        x, y = pair[0].get(k), pair[1].get(k)
        r = "added" if not x else "removed" if not y else \
            "same" if normal(a, x, md) == normal(b, y, md) else "changed"
        count[("game" if k[0].startswith("Classes/") or k[0] == "main.m" else "libraries", r)] += 1
        rows.append((k[0], k[1], f"{x.va:08X}" if x else "", f"{y.va:08X}" if y else "", x.size if x else "",
                     y.size if y else "", r))
    out = ROOT / "analysis" / sys.argv[1] / "match" / "functions.tsv"
    out.parent.mkdir(parents=True, exist_ok=True)
    with open(out, "w", newline="\n") as f:
        f.write(f"source\tsymbol\tva\ttarget_va\tsize\ttarget_size\tresult\n")
        f.writelines("\t".join(map(str, r)) + "\n" for r in rows)
    for k, n in sorted(count.items()):
        print(f"{k[0]:10} {k[1]:8} {n}")


if __name__ == "__main__":
    main()
