#!/usr/bin/env python3
"""Run the differential tests and check records/functions.tsv against the results.

    python3 tests/differential/run.py [--check-records] [-k substring] [-n inputs]

Every method in the reconstruction is tested against the method of the same name in the original (harness.py). For
each input both sides start from the same object, arguments and saved data. These must be identical: the return value, every
byte of the object, every global, and the sequence of messages and library calls with their arguments. NaN results
count as equal whatever their payload.

Inputs are generated from the original's types (argument encodings, instance variables); tests/differential/cases.py
adds ranges for variables that steer branches. A function passes only if no input differs AND the inputs together ran every
instruction of the original (MIN_COVERAGE), so an untested branch cannot count as verified. Input generation
continues past -n until that is reached, up to MAX_INPUTS.

Writes build/test-results.tsv. With --check-records, fails if records/ claims `matches` (or better) for a function
without a passing test.
"""
import csv
import math
import multiprocessing
import random
import struct
import sys

from harness import HEAP, ROOT, Machine, as_f32, f32, split_types, words

sys.path.insert(0, str(ROOT / "tools"))
from model import read_tsv  # noqa: E402
import cases  # noqa: E402

BUILD = "iOS_1_1_1"
MIN_COVERAGE = 1.0
MAX_INPUTS = 30000
STALLED = 4000  # give up on coverage after this many inputs without a new instruction


def opt(flag, default):
    return sys.argv[sys.argv.index(flag) + 1] if flag in sys.argv else default


def value(t, rng, spec=None):
    """Random argument or variable of a type -> its bytes."""
    if spec is not None and t[0] in "[{":
        if t[0] == "{":
            return b"".join(value(x, rng, spec) for x in split_types(t[t.index("=") + 1:-1]))
        n = int("".join(c for c in t[1:4] if c.isdigit()))
        return b"".join(value(t[1 + len(str(n)):-1], rng, spec) for _ in range(n))
    if spec is not None:
        v = spec(rng) if callable(spec) else rng.choice(spec)
        return struct.pack({"f": "<f", "d": "<d", "c": "<b"}.get(t[0], "<i"), v)
    k = t[0]
    if k == "f":
        return struct.pack("<f", rng.choice((0.0, rng.uniform(-2, 2), rng.uniform(-100, 100), rng.uniform(-900, 900))))
    if k == "d":
        return struct.pack("<d", rng.uniform(-500, 500))
    if k in "cCB":
        return bytes([rng.randint(0, 1)])
    if k in "sS":
        return struct.pack("<h", rng.randint(-50, 50))
    if k in "@#:*^?":
        return struct.pack("<I", 0x30000010 + 0x100 * rng.randint(0, 200))
    if k == "{":
        return b"".join(value(x, rng) for x in split_types(t[t.index("=") + 1:-1]))
    if k == "[":
        n = int("".join(c for c in t[1:4] if c.isdigit()))
        inner = t[1 + len(str(n)):-1]
        return b"".join(value(inner, rng) for _ in range(n))
    return struct.pack("<i", rng.choice((rng.randint(0, 6), rng.randint(-200, 300), cases.digits(rng))))


def clean(t):
    """Drop the quoted field and class names from an instance-variable encoding."""
    out, q = "", False
    for c in t:
        if c == '"':
            q = not q
        elif not q:
            out += c
    return out


def same(a, b, t):
    if a == b:
        return True
    if t[0] == "f":
        return math.isnan(as_f32(a[0])) and math.isnan(as_f32(b[0]))
    if t[0] == "d":
        return all(math.isnan(struct.unpack("<d", struct.pack("<2I", *x))[0]) for x in (a, b))
    if t[0] == "{":
        return all(x == y or (math.isnan(as_f32(x)) and math.isnan(as_f32(y))) for x, y in zip(a, b))
    return False


def test(m, fn, layout, inputs):
    """-> (result, detail, coverage)"""
    meth = m.methods.get(fn["va"]) or cases.FUNCTIONS[fn["symbol"]]
    types = split_types(meth["encoding"])
    sel = "_cmd"
    va, recon = int(fn["va"], 16), m.recon_symbols[fn["symbol"]]
    size, ivars = layout.get(meth["class"], (4, []))
    code = {i for i in range(va, va + int(fn["size"]), 4)}
    covered, usable, grew = set(), 0, 0
    listed = {int(x.split()[0], 16) for x in LISTING.get(fn["va"], ())} or code
    dead = listed & UNREACHABLE
    total = len(listed - dead)
    for n in range(MAX_INPUTS):
        if n >= inputs and (len(covered) >= total * MIN_COVERAGE or n - grew > STALLED):
            break
        rng = random.Random(f"{fn['symbol']}:{n}")
        spec = cases.COMMON | cases.VARIABLES.get(meth["selector"], {})
        obj = bytearray(size)
        for off, _sz, name, t in ivars:
            b = value(t, rng, spec.get(name))
            obj[off:off + len(b)] = b
        args = [HEAP, 0x30000000]
        for t in types[3:]:
            args += struct.unpack(f"<{words(t)}I", value(t, rng).ljust(4 * words(t), b"\0"))
        glob = []
        for g, fields in cases.SAVED.items():
            for i, f in enumerate(fields):
                v = f(rng) if callable(f) else rng.choice(f)
                glob.append((m.img.addr[g] + 4 * i, f32(v) if isinstance(v, float) else v))
        call = (args, bytes(obj), glob, n, words(types[0]), types[0][0] == "{")
        try:
            a = m.call(va, *call)
        except RuntimeError as e:
            return "untestable", f"original, input {n}: {e}", 0.0
        if m.covered & code - covered:
            covered |= m.covered & code
            grew = n
        usable += 1
        try:
            b = m.call(recon, *call)
        except RuntimeError as e:
            return "FAIL", f"input {n}: reconstruction: {e}", 0.0
        ra, rb = a[0], b[0]
        if types[0][0] in "cCB":
            ra, rb = (ra[0] & 0xFF,), (rb[0] & 0xFF,)
        if not same(ra, rb, types[0]):
            return "FAIL", f"input {n}: returned {ra} vs {rb}", 0.0
        if a[1] != b[1]:
            d = [name for off, sz, name, t in ivars if a[1][off:off + sz] != b[1][off:off + sz]
                 and not (t == "f" and same((struct.unpack_from("<I", a[1], off)[0],),
                                            (struct.unpack_from("<I", b[1], off)[0],), "f"))]
            if d:
                return "FAIL", f"input {n}: variables differ: {', '.join(d)}", 0.0
        if a[2] != b[2]:
            return "FAIL", f"input {n}: globals differ at " + ", ".join(
                f"{k:08X}" for k in sorted(a[2].keys() | b[2].keys()) if a[2].get(k) != b[2].get(k)), 0.0
        if a[3] != b[3]:
            i = next((i for i, (x, y) in enumerate(zip(a[3], b[3])) if x != y), min(len(a[3]), len(b[3])))
            return "FAIL", f"input {n}: call {i} differs: {a[3][i:i + 1]} vs {b[3][i:i + 1]}", 0.0
    if covered & dead:
        return "FAIL", "ran instructions records/unreachable.tsv lists: " + " ".join(f"{a:X}" for a in sorted(covered & dead)[:12]), 0.0
    cov = len(covered) / total
    if cov < MIN_COVERAGE:
        missed = sorted(listed - dead - covered)
        return "low-coverage", f"{usable} inputs ran {cov:.1%} of the original; not run: " + \
            " ".join(f"{a:X}" for a in (missed if "--missed" in sys.argv else missed[:12])), cov
    return "pass", f"{usable} inputs", cov


def listing():
    """Instruction lines of the target's functions, from the generated disassembly."""
    out = {}
    for f in (ROOT / "analysis" / BUILD / "disasm").rglob("*.asm"):
        va = None
        for line in f.read_text().split("\n"):
            if line.startswith("; "):
                va = line.split()[1]
                out[va] = []
            elif line.startswith("  ") and va:
                out[va].append(line)
    return out


LISTING = listing()
# instructions no input can reach; a test fails when one of them runs after all
UNREACHABLE = {i for r in read_tsv(ROOT / "records" / "unreachable.tsv") if r["build"] == BUILD
               for i in range(int(r["first"], 16), int(r["last"], 16) + 1, 4)}


def machine():
    return Machine(BUILD, sorted((ROOT / "build" / "faithful").rglob("*.o")), cases.REPLIES)


def start():
    """Each worker process has its own emulated machine."""
    global WORKER
    WORKER = machine()


def job(work):
    return test(WORKER, *work)


def main():
    m = machine()
    base = ROOT / "analysis" / BUILD / "macho"
    parents = {r["class"]: (r["superclass"], int(r["instance_size"])) for r in read_tsv(base / "classes.tsv")}
    own = {}
    for r in read_tsv(base / "ivars.tsv"):
        own.setdefault(r["class"], []).append((int(r["offset"]), int(r["size"]), r["name"], clean(r["type"])))
    layout = {}
    for c, (_p, size) in parents.items():
        chain, k = [], c
        while k in parents:
            chain = own.get(k, []) + chain
            k = parents[k][0]
        layout[c] = (size, chain)
    fns = [r for r in read_tsv(base / "functions.tsv") if r["symbol"] in m.recon_symbols and (r["va"] in m.methods or r["symbol"] in cases.FUNCTIONS)]
    want, inputs = opt("-k", ""), int(opt("-n", 1000))
    results, bad = [], 0
    fns = [fn for fn in fns if want in fn["symbol"]]
    pool = multiprocessing.Pool(initializer=start)
    for fn, (res, detail, cov) in zip(fns, pool.imap(job, [(fn, layout, inputs) for fn in fns])):
        results.append((BUILD, fn["va"], fn["symbol"], res, f"{cov:.3f}", detail))
        bad += res != "pass"
        print(f"{res:13} {fn['va']} {fn['symbol']}  {cov:.1%}  {detail}")
    if not want:
        (ROOT / "build").mkdir(exist_ok=True)
        with open(ROOT / "build" / "test-results.tsv", "w", newline="") as f:
            w = csv.writer(f, delimiter="\t", lineterminator="\n")
            w.writerows([("build", "va", "symbol", "result", "coverage", "detail"), *results])
    if "--check-records" in sys.argv:
        passed = {r[1] for r in results if r[3] == "pass"}
        for r in read_tsv(ROOT / "records" / "functions.tsv"):
            if r["status"] in ("matches", "integrated") and r["va"] not in passed:
                print(f"records claim {r['status']} for {r['va']} without a passing test")
                bad += 1
    print(f"{len(results)} functions tested, {sum(r[3] == 'pass' for r in results)} pass")
    sys.exit(bad > 0)


if __name__ == "__main__":
    main()
