"""Run one method of the original and its reconstruction side by side in an ARM1176 emulator (the first iPhones' CPU).

The original executable is mapped at its own addresses. Reconstructed objects are linked in memory next to it, with
undefined symbols bound to the original's functions, classes and globals, so both sides share one set of globals.
Nothing outside the method runs: every Objective-C message and every imported function is caught, logged with its
arguments and answered with values that depend only on the position in the log. Two sides that behave the same
therefore produce the same log.
"""
import csv
import math
import struct
import sys
from pathlib import Path

from unicorn import (UC_ARCH_ARM, UC_HOOK_CODE, UC_HOOK_MEM_INVALID, UC_MODE_ARM, Uc, UcError)
from unicorn.arm_const import (UC_ARM_REG_C1_C0_2, UC_ARM_REG_FPEXC, UC_ARM_REG_FPSCR, UC_ARM_REG_LR, UC_ARM_REG_PC,
                               UC_ARM_REG_R0, UC_ARM_REG_R1, UC_ARM_REG_R7, UC_ARM_REG_SP, UC_CPU_ARM_1176)

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools"))
from macho.image import Image  # noqa: E402

RECON, TRAMP, FAKE, HEAP, STACK = 0x10000000, 0x20000000, 0x30000000, 0x40000000, 0x50000000
STACK_SIZE, RETURN = 0x40000, 0x2FFF0000
MAX_STEPS = 2_000_000


def f32(x):
    return struct.unpack("<I", struct.pack("<f", x))[0]


def as_f32(v):
    return struct.unpack("<f", struct.pack("<I", v & 0xFFFFFFFF))[0]


def split_types(enc):
    """Objective-C method encoding -> [type, ...] without stack offsets."""
    out, i = [], 0
    while i < len(enc):
        j = i
        while enc[j] in "rnNoORV^":
            j += 1
        if enc[j] in "{([":
            depth = 0
            while True:
                depth += (enc[j] in "{([") - (enc[j] in "})]")
                j += 1
                if not depth:
                    break
        elif enc[j] == "@" and enc[j + 1:j + 2] == '"':
            j = enc.index('"', j + 2) + 1
        else:
            j += 1
        out.append(enc[i:j].lstrip("rnNoORV"))
        i = j
        while i < len(enc) and (enc[i].isdigit() or enc[i] == "-"):
            i += 1
    return out


def words(t):
    """32-bit argument words of a type (this ABI packs arguments without alignment)."""
    if t[0] in "dqQ":
        return 2
    if t[0] == "{":
        body, n, i = t[t.index("=") + 1:-1] if "=" in t else "", 0, 0
        while i < len(body):
            sub = split_types(body[i:])
            return sum(words(x) for x in sub)
        return n
    return 0 if t == "v" else 1


class Machine:
    # imported C functions: argument kinds (s string, w word, d double, f float, o output buffer, b data of size*count)
    C = {"NSSearchPathForDirectoriesInDomains": "www", "fopen": "ss", "fclose": "w", "fwrite": "bwww", "sprintf": "oss",
         "rand": "", "srand": "w", "time": "w"}
    MATH = {"sin": math.sin, "cos": math.cos, "sqrt": math.sqrt, "fabs": math.fabs, "tan": math.tan, "atan": math.atan}
    MATHF = {"acosf": math.acos, "sqrtf": math.sqrt, "fabsf": math.fabs, "sinf": math.sin, "cosf": math.cos}

    def __init__(self, build, objects):
        self.img = Image(ROOT / ".work" / "originals" / f"{build}.macho")
        self.mu = mu = Uc(UC_ARCH_ARM, UC_MODE_ARM)
        mu.ctl_set_cpu_model(UC_CPU_ARM_1176)
        self.tramp, self.tramp_name = {}, {}
        top = max(va + vs for n, va, vs, _f, _s in self.img.segments)
        mu.mem_map(0x1000, ((top + 0xFFFF) & ~0xFFF) - 0x1000)  # page zero stays unmapped, as on the device
        for _n, va, _vs, fo, fs in self.img.segments:
            if fs:
                mu.mem_write(va, self.img.data[fo:fo + fs])
        for base, size in ((RECON, 0x400000), (TRAMP, 0x10000), (FAKE, 0x100000), (HEAP, 0x100000),
                           (STACK, STACK_SIZE), (RETURN, 0x1000)):
            mu.mem_map(base, size)
        for a, name in self.img.imports.items():
            if self.img.section_at(a).flags & 0xFF != 8:  # pointer slots; stubs jump through them
                self.put(a, self.import_addr(name))
        self.data_sections = [(s.addr, s.size) for s in self.img.sections
                              if s.segment == "__DATA" and s.name in ("__data", "__common", "__bss")]
        self.cfstrings = []
        s = self.img.section("__cfstring")
        self.cfstrings.append((s.addr, s.size))
        self.recon_symbols, self.recon_end = {}, RECON
        for o in objects:
            self.link(o)
        self.methods, self.encodings = {}, {}
        with open(ROOT / "analysis" / build / "macho" / "methods.tsv", newline="") as fh:
            for r in csv.DictReader(fh, delimiter="\t", quoting=csv.QUOTE_NONE):
                self.methods[r["va"]] = r
                self.encodings.setdefault(r["selector"], r["encoding"])
        mu.reg_write(UC_ARM_REG_C1_C0_2, 0xF << 20)
        mu.reg_write(UC_ARM_REG_FPEXC, 1 << 30)
        mu.hook_add(UC_HOOK_CODE, self._import, begin=TRAMP, end=TRAMP + 0xFFFF)
        mu.hook_add(UC_HOOK_CODE, self._cover)
        mu.hook_add(UC_HOOK_MEM_INVALID, self._invalid)
        self.clean = [(a, bytes(mu.mem_read(a, n))) for a, n in self.data_sections]

    # ---- memory
    def put(self, a, v):
        self.mu.mem_write(a, struct.pack("<I", v & 0xFFFFFFFF))

    def get(self, a):
        return struct.unpack("<I", self.mu.mem_read(a, 4))[0]

    def cstr(self, a):
        out = b""
        while len(out) < 4096:
            c = bytes(self.mu.mem_read(a + len(out), 1))
            if c == b"\0":
                break
            out += c
        return out.decode("latin1")

    # ---- linking
    def import_addr(self, name):
        if name not in self.tramp:
            self.tramp[name] = TRAMP + 4 * len(self.tramp)
            self.tramp_name[self.tramp[name]] = name
        return self.tramp[name]

    def resolve(self, name):
        return self.recon_symbols.get(name) or self.img.addr.get(name) or self.import_addr(name)

    def link(self, path):
        """Load one relocatable object. Relative references inside it survive because its layout is kept."""
        obj, base = Image(path), (self.recon_end + 0xFFF) & ~0xFFF
        for s in obj.sections:
            if s.size and s.flags & 0xFF != 1:
                self.mu.mem_write(base + s.addr, obj.data[s.offset:s.offset + s.size])
            if s.name == "__cfstring":
                self.cfstrings.append((base + s.addr, s.size))
            self.recon_end = max(self.recon_end, base + s.addr + s.size)
        for a, n in obj.symbols.items():
            if n.startswith(("-[", "+[", "_")) and not n.startswith("_OBJC_"):
                self.recon_symbols[n] = base + a
        for a, name in obj.imports.items():  # non-lazy pointers to symbols of other files: no relocation entry
            self.put(base + a, self.resolve(name))
        if any(i >> 31 for i in obj.indirect):
            raise ValueError(f"{path}: local non-lazy pointer")
        d, o = obj.data, 28
        for _ in range(struct.unpack_from("<I", d, 16)[0]):
            cmd, size = struct.unpack_from("<2I", d, o)
            if cmd == 1:
                for i in range(struct.unpack_from("<I", d, o + 48)[0]):
                    saddr = struct.unpack_from("<I", d, o + 56 + 68 * i + 32)[0]
                    reloff, nreloc = struct.unpack_from("<2I", d, o + 56 + 68 * i + 48)
                    for k in range(nreloc):
                        r, info = struct.unpack_from("<2I", d, reloff + 8 * k)
                        if r >> 31:
                            raise ValueError(f"{path}: scattered relocation; build with -mdynamic-no-pic")
                        kind, ext, sym, at = info >> 28, info >> 27 & 1, info & 0xFFFFFF, base + saddr + r
                        if kind == 0:      # ARM_RELOC_VANILLA
                            self.put(at, self.get(at) + (self.resolve(obj.nlist[sym][0]) if ext else base))
                        elif kind == 5:    # ARM_RELOC_BR24
                            if ext:
                                self._branch(at, self.resolve(obj.nlist[sym][0]))
                        else:
                            raise ValueError(f"{path}: relocation type {kind}")
            o += size

    def _branch(self, at, target):
        off = target - at - 8
        if not -(1 << 25) <= off < 1 << 25:  # out of BL range: go through a veneer, ldr pc, [pc, #-4]
            if not hasattr(self, "veneers"):
                self.veneers, self.veneer_end = {}, RECON + 0x3F0000
            if target not in self.veneers:
                self.put(self.veneer_end, 0xE51FF004)
                self.put(self.veneer_end + 4, target)
                self.veneers[target], self.veneer_end = self.veneer_end, self.veneer_end + 8
            off = self.veneers[target] - at - 8
        self.put(at, self.get(at) & 0xFF000000 | off >> 2 & 0xFFFFFF)

    # ---- outside world
    def _args(self, n, first=0):
        sp = self.mu.reg_read(UC_ARM_REG_SP)
        return [self.mu.reg_read(UC_ARM_REG_R0 + i) if i < 4 else self.get(sp + 4 * (i - 4))
                for i in range(first, first + n)]

    def canon(self, v):
        """A pointer that legitimately differs between the two sides, as what it stands for."""
        for a, n in self.cfstrings:
            if a <= v < a + n:
                return "@" + repr(self.cstr(self.get(v + 8)))
        if STACK <= v < STACK + STACK_SIZE:
            return "stack"
        return v

    def _answer(self, kind="@"):
        """Value for the next reply: a fake object, or a number, derived from the position in the log."""
        n = len(self.log)
        if kind in ("f", "d"):
            x = float((n * 37 + self.seed) % 400 - 100) + 0.25
            return f32(x) if kind == "f" else struct.unpack("<2I", struct.pack("<d", x))
        if kind in ("c", "C", "B"):
            return (n + self.seed) & 1
        if kind in "iIsSlL":
            return (n * 7 + self.seed) % 50
        return FAKE + 0x100 * (n % 0x1000) + 0x10

    def _import(self, mu, addr, _size, _):
        name = self.tramp_name.get(addr)
        ret = 0
        if name in ("_objc_msgSend", "_objc_msgSend_stret"):
            st = name.endswith("stret")
            out, recv, sel = (self._args(3) if st else [0] + self._args(2))
            sel = self.cstr(sel)
            enc = self.encodings.get(sel)
            types = split_types(enc) if enc else ["@", "@", ":"] + ["@"] * sel.count(":")
            args = self._args(sum(words(t) for t in types[3:]), 3 if st else 2)
            self.log.append(("msg", self.canon(recv), sel, tuple(self.canon(a) for a in args)))
            if st:
                for i in range(words(types[0])):
                    self.put(out + 4 * i, f32(float((len(self.log) * 31 + i * 7 + self.seed) % 300)))
            else:
                ret = self._answer(types[0][0])
        elif name and name[1:] in self.MATH:
            a, b = self._args(2)
            x = struct.unpack("<d", struct.pack("<2I", a, b))[0]
            ret = struct.unpack("<2I", struct.pack("<d", self._math(self.MATH[name[1:]], x)))
        elif name and name[1:] in self.MATHF:
            ret = f32(self._math(self.MATHF[name[1:]], as_f32(self._args(1)[0])))
        elif name and name[1:] in self.C:
            spec, vals = self.C[name[1:]], []
            raw = self._args(len(spec))
            for k, v in zip(spec, raw):
                vals.append(self.cstr(v) if k == "s" else "out" if k == "o" else
                            bytes(mu.mem_read(v, raw[1] * raw[2])) if k == "b" else self.canon(v))
            self.log.append((name[1:], *vals))
            if name == "_sprintf":
                if vals[1] != "%s":
                    raise NotImplementedError("sprintf format " + vals[1])
                mu.mem_write(raw[0], vals[2].encode("latin1") + b"\0")
                ret = len(vals[2])
            elif name == "_fopen" and self.seed % 5 == 0:
                ret = 0  # the file can't be opened
            elif name in ("_rand", "_time"):
                ret = (len(self.log) * 7919 + self.seed * 104729) & 0x7FFFFFFF
            else:
                ret = self._answer()
        else:
            self.error = f"unhandled import {name or hex(addr)}"
            mu.emu_stop()
            return
        r = ret if isinstance(ret, tuple) else (ret,)
        mu.reg_write(UC_ARM_REG_R0, r[0])
        if len(r) > 1:
            mu.reg_write(UC_ARM_REG_R1, r[1])
        mu.reg_write(UC_ARM_REG_PC, mu.reg_read(UC_ARM_REG_LR))

    @staticmethod
    def _math(fn, x):
        try:
            return fn(x)
        except (ValueError, OverflowError):
            return math.nan

    def _cover(self, _mu, addr, _size, _):
        self.covered.add(addr)

    def _invalid(self, mu, access, addr, size, value, _):
        self.error = f"bad memory access at {addr:#x} from {mu.reg_read(UC_ARM_REG_PC):#x}"
        return False

    # ---- one call
    def call(self, entry, args, obj, globals_, seed, ret_words, sret):
        """Returns (result words, object bytes, changed globals, log), or raises RuntimeError if the code faulted."""
        mu = self.mu
        for a, b in self.clean:
            mu.mem_write(a, b)
        for a, v in globals_:
            self.put(a, v)
        mu.mem_write(FAKE, b"fake\0" * 0x3333)
        mu.mem_write(HEAP, obj)
        out = HEAP + 0x80000
        mu.mem_write(out, b"\xCC" * 64)
        mu.mem_write(STACK, b"\0" * STACK_SIZE)
        sp = STACK + STACK_SIZE - 0x1000
        w = ([out] if sret else []) + args
        for i, v in enumerate(w):
            if i < 4:
                mu.reg_write(UC_ARM_REG_R0 + i, v & 0xFFFFFFFF)
            else:
                self.put(sp + 4 * (i - 4), v)
        mu.reg_write(UC_ARM_REG_SP, sp)
        mu.reg_write(UC_ARM_REG_R7, 0)
        mu.reg_write(UC_ARM_REG_FPSCR, 0)
        mu.reg_write(UC_ARM_REG_LR, RETURN)
        self.log, self.error, self.seed, self.covered = [], None, seed, set()
        try:
            mu.emu_start(entry, RETURN, count=MAX_STEPS)
        except UcError as e:
            raise RuntimeError(self.error or str(e)) from None
        if self.error or mu.reg_read(UC_ARM_REG_PC) != RETURN:
            raise RuntimeError(self.error or "did not return")
        if mu.reg_read(UC_ARM_REG_SP) != sp:
            raise RuntimeError("stack pointer not restored")
        if sret:
            result = tuple(self.get(out + 4 * i) for i in range(ret_words))
        else:
            result = tuple(mu.reg_read(UC_ARM_REG_R0 + i) for i in range(ret_words))
        changed = {}
        for a, before in self.clean:
            now = bytes(mu.mem_read(a, len(before)))
            if now != before:
                changed.update({a + i: now[i:i + 4] for i in range(0, len(now), 4) if now[i:i + 4] != before[i:i + 4]})
        return result, bytes(mu.mem_read(HEAP, len(obj))), changed, self.log
