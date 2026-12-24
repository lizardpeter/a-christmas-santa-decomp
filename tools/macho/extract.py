#!/usr/bin/env python3
"""Extract every symbol, source path, class and type an original executable carries.

    python3 tools/macho/extract.py <build-id> <executable>

The executables ship with their full symbol table, the compiler's STABS function records and Objective-C metadata.
Writes analysis/<build>/macho/:
  functions.tsv   va, size, name, symbol, source, type      one row per compiled function (STABS N_FUN)
  globals.tsv     va, name, source, section                 file- and global-scope variables
  classes.tsv     class, superclass, instance_size
  methods.tsv     va, class, kind, selector, encoding       kind "+" or "-"; class is the category name for categories
  ivars.tsv       class, offset, size, name, type           Objective-C type encoding
  classes.h       the same as Objective-C @interface declarations (reference only)
Generated output only.
"""
import re
import subprocess
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from macho.image import Image  # noqa: E402
from model import ROOT, repo_path, scrub  # noqa: E402

BASE = {"v": "void", "c": "char", "C": "unsigned char", "s": "short", "S": "unsigned short", "i": "int",
        "I": "unsigned int", "l": "long", "L": "unsigned long", "q": "long long", "Q": "unsigned long long",
        "f": "float", "d": "double", "B": "bool", "@": "id", "#": "Class", ":": "SEL", "*": "char *", "?": "void /*?*/"}


def decode(t):
    """One Objective-C type encoding -> (C type, array suffix, rest)."""
    q = ""
    while t and t[0] in "rnNoORV":
        q, t = q + ("const " if t[0] == "r" else ""), t[1:]
    if not t:
        return "void", "", ""
    c = t[0]
    if c == "^":
        ty, arr, rest = decode(t[1:])
        return q + ty + " *" + ("/*%s*/" % arr if arr else ""), "", rest
    if c == "@" and t[1:2] == '"':
        e = t.index('"', 2)
        n = t[2:e]
        return q + ("id " + n if n.startswith("<") else n + " *"), "", t[e + 1:]
    if c == "[":
        m = re.match(r"\[(\d+)", t)
        ty, arr, rest = decode(t[m.end():])
        return q + ty, f"[{m[1]}]" + arr, rest[1:]
    if c in "{(":
        depth = 0
        for i, ch in enumerate(t):
            depth += (ch in "{(") - (ch in "})")
            if not depth:
                break
        n = re.match(r"[^=})]*", t[1:])[0]
        return q + ("struct " if c == "{" and n[:2] != "CG" else "") + (n if n != "?" else "/*anonymous*/"), "", t[i + 1:]
    if c == "b":
        m = re.match(r"b(\d+)", t)
        return q + "int", f" : {m[1]}", t[m.end():]
    return q + BASE.get(c, "void /*%s*/" % c), "", t[1:]


def prototype(kind, sel, types):
    parts, t = [], types
    while t:
        ty, arr, t = decode(t)
        parts.append(ty + (" *" if arr else ""))
        t = re.sub(r"^\d+", "", t)
    ret, args = parts[0] if parts else "void", parts[3:]
    if ":" not in sel:
        return f"{kind} ({ret}){sel}"
    names = sel.split(":")[:-1]
    return f"{kind} ({ret})" + " ".join(f"{n}:({args[i] if i < len(args) else 'id'})a{i + 1}" for i, n in enumerate(names))


def demangle(names):
    out = subprocess.run(["c++filt", "-_"], input="\n".join(names), capture_output=True, text=True, check=True).stdout
    return dict(zip(names, out.split("\n")))


def main():
    build, img = sys.argv[1], Image(sys.argv[2])
    out = ROOT / "analysis" / build / "macho"
    out.mkdir(parents=True, exist_ok=True)

    def write(name, head, rows):
        with open(out / name, "w", newline="\n") as f:
            f.write("\t".join(head) + "\n")
            f.write(scrub("".join("\t".join(str(x) for x in r) + "\n" for r in rows)))

    types, classes = {}, img.classes()
    for _c, _s, _n, _iv, ms in classes:
        types.update({imp: prototype(k, s, t) for k, s, t, imp in ms})
    for _c, ms in img.categories():
        types.update({imp: prototype(k, s, t) for k, s, t, imp in ms})
    dem = demangle([f.symbol for f in img.functions if f.symbol.startswith("__Z")])
    rows = []
    for f in img.functions:
        name = dem.get(f.symbol) or (f.symbol[1:] if f.symbol.startswith("_") else f.symbol)
        # a C++ symbol encodes its parameter types; a plain C function's prototype isn't recorded anywhere
        rows.append((f"{f.va:08X}", f.size, name, f.symbol, repo_path(f.source),
                     types.get(f.va, name if f.symbol in dem else "")))
    write("functions.tsv", ("va", "size", "name", "symbol", "source", "type"), rows)

    def sect(va):
        s = img.section_at(va)
        return f"{s.segment},{s.name}" if s else ""
    write("globals.tsv", ("va", "name", "source", "section"),
          sorted({(f"{v:08X}", n, repo_path(s), sect(v)) for n, v, s in img.globals if v}))
    write("classes.tsv", ("class", "superclass", "instance_size"), sorted((c, s, n) for c, s, n, _i, _m in classes))
    write("methods.tsv", ("va", "class", "kind", "selector", "encoding"),
          sorted((f"{imp:08X}", c, k, s, t) for c, ms in [(c[0], c[4]) for c in classes] + img.categories()
                 for k, s, t, imp in ms))
    write("ivars.tsv", ("class", "offset", "size", "name", "type"),
          [(c, o, sz, n, t) for c, _s, _n, iv, _m in sorted(classes) for o, sz, n, t in iv])
    with open(out / "classes.h", "w", newline="\n") as f:
        f.write(f"// GENERATED by tools/macho/extract.py from build {build}. Do not edit.\n")
        for c, sup, size, iv, ms in sorted(classes):
            f.write(f"\n// instance size {size}\n@interface {c}" + (f" : {sup}" if sup else "") + "\n{\n")
            for o, _sz, n, t in iv:
                ty, arr, _ = decode(t)
                f.write(f"    {ty}{'' if ty.endswith('*') else ' '}{n}{arr};  // +{o:#x}\n")
            f.write("}\n" + "".join(prototype(k, s, t) + f";  // {imp:08X}\n" for k, s, t, imp in ms) + "@end\n")
    print(f"{build}: {len(rows)} functions ({sum(1 for r in rows if r[5])} typed), {len(classes)} classes, "
          f"{sum(len(c[3]) for c in classes)} ivars, cryptid {img.cryptid}")


if __name__ == "__main__":
    main()
