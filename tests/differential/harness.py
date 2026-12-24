"""Run one method of the original and its reconstruction side by side in an ARM1176 emulator (the first iPhones' CPU).

The original executable is mapped at its own addresses. Reconstructed objects are linked in memory next to it, with
undefined symbols bound to the original's functions, classes and globals, so both sides share one set of globals.
Nothing outside the method runs: every Objective-C message and every imported function is caught, logged with its
arguments and answered with values that depend only on the position in the log. Two sides that behave the same
therefore produce the same log.
"""
import csv
import math
import random
import re
import struct
import sys
from pathlib import Path

from unicorn import (UC_ARCH_ARM, UC_HOOK_CODE, UC_HOOK_MEM_INVALID, UC_HOOK_MEM_WRITE, UC_MODE_ARM, Uc, UcError)
from unicorn.arm_const import (UC_ARM_REG_C1_C0_2, UC_ARM_REG_FPEXC, UC_ARM_REG_FPSCR, UC_ARM_REG_LR, UC_ARM_REG_PC,
                               UC_ARM_REG_R0, UC_ARM_REG_R1, UC_ARM_REG_R7, UC_ARM_REG_SP, UC_CPU_ARM_1176)

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools"))
from macho.image import Image  # noqa: E402
from messages import ENCODINGS, FORMAT, UNTIL_NIL  # noqa: E402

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


def size_of(t):
    if t[0] == "{":
        return sum(size_of(x) for x in split_types(t[t.index("=") + 1:-1])) if "=" in t else 0
    return {"v": 0, "c": 1, "C": 1, "B": 1, "s": 2, "S": 2, "d": 8, "q": 8, "Q": 8}.get(t[0], 4)


def words(t):
    """32-bit argument words of a type (this ABI packs arguments without alignment)."""
    return (size_of(t) + 3) // 4


class Machine:
    # imported C functions: argument kinds (s string, w word, d double, f float, o output buffer, b data of size*count)
    C = {"NSSearchPathForDirectoriesInDomains": "www", "fopen": "ss", "fclose": "w", "fwrite": "bwww", "fread": "owww", "srand": "w", "sprintf": "oss",
         "rand": "", "time": "w", "UIApplicationMain": "wwww", "objc_setProperty": "wswwcc"}
    MATH = {"sin": math.sin, "cos": math.cos, "sqrt": math.sqrt, "fabs": math.fabs, "tan": math.tan, "atan": math.atan}
    MATHF = {"acosf": math.acos, "sqrtf": math.sqrt, "fabsf": math.fabs, "sinf": math.sin, "cosf": math.cos}

    def __init__(self, build, objects, replies=()):
        self.replies = dict(replies)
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
        self.img._extern_ref(0)
        # relocation addresses count from the image's start or from its first writable segment; the slots to fill are 0
        ext = self.img._ext
        bases = [0] + [va for _n, va, *_r in self.img.segments]
        base = max(bases, key=lambda b: sum(self.img.section_at(b + a) is not None and self.img.u32(b + a) == 0 for a in ext))
        for a, name in ext.items():
            sect = self.img.section_at(base + a)
            if sect and sect.name in ("__objc_classrefs", "__objc_superrefs", "__objc_data"):
                self.put(base + a, self.import_addr(name))
        self.class_names = {a: n for a, n in self.img.symbols.items() if n.startswith("_OBJC_CLASS_$_")}
        self.cfstrings = []
        s = self.img.section("__cstring")
        self.cstrings = (s.addr, s.addr + s.size)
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
        self.encodings.update(ENCODINGS)
        mu.reg_write(UC_ARM_REG_C1_C0_2, 0xF << 20)
        mu.reg_write(UC_ARM_REG_FPEXC, 1 << 30)
        mu.hook_add(UC_HOOK_CODE, self._import, begin=TRAMP, end=TRAMP + 0xFFFF)
        mu.hook_add(UC_HOOK_CODE, self._cover)
        mu.hook_add(UC_HOOK_MEM_INVALID, self._invalid)
        mu.hook_add(UC_HOOK_MEM_WRITE, self._written, begin=0, end=RECON - 1)
        self.dirty = {}  # word address in the original's data -> value before the call
        mu.mem_write(FAKE, b"fake\0" * 0x3333)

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
        shared = []  # globals the object defines that the original has too: both sides must use the original's
        for a, n in obj.symbols.items():
            if n.startswith("_OBJC_CLASS_$_"):
                self.class_names[base + a] = n
            sect = obj.section_at(a)
            if sect and sect.segment == "__DATA" and n in self.img.addr and not n.startswith("_OBJC_"):
                later = [x for x in obj.symbols if x > a] + [sect.addr + sect.size]
                shared.append((a, min(later), self.img.addr[n]))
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
                            v = self.get(at)
                            to = self.resolve(obj.nlist[sym][0]) if ext else \
                                next((g - a for a, b, g in shared if a <= v < b), base)
                            self.put(at, v + to)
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
        if v in self.class_names:
            return self.class_names[v]
        if v in self.tramp_name:
            return self.tramp_name[v]
        if self.cstrings[0] <= v < self.cstrings[1]:
            return "'" + self.cstr(v)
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
            return random.Random(n * 1000003 + self.seed).getrandbits(1)
        if kind in "iIsSlL":
            return (n * 7 + self.seed) % 50
        return FAKE + 0x100 * (n % 0x1000) + 0x10

    def _import(self, mu, addr, _size, _):
        name = self.tramp_name.get(addr)
        ret = 0
        if name in ("_objc_msgSend", "_objc_msgSend_stret", "_objc_msgSendSuper2"):
            st = name.endswith("stret")
            out, recv, sel = (self._args(3) if st else [0] + self._args(2))
            sel = self.cstr(sel)
            if name.endswith("Super2"):
                cls = self.canon(self.get(recv + 4))
                self.log.append(("super", self.get(recv), cls))
                recv = self.get(recv)
            enc = self.encodings.get(sel)
            types = split_types(enc) if enc else ["@", "@", ":"] + ["@"] * sel.count(":")
            args = self._args(sum(words(t) for t in types[3:]), 3 if st else 2)
            if sel in UNTIL_NIL:
                while args[-1]:
                    args += self._args(1, 2 + len(args))
            elif sel in FORMAT:
                kinds = re.findall(r"%[-0-9.]*l*([a-zA-Z@])", str(self.canon(args[0])))
                args += self._args(sum(2 if c in "feg" else 1 for c in kinds), 3)
            # callers may leave the upper bits of a small argument undefined
            k = 0
            for t in types[3:]:
                if t == ":":
                    args[k] = "@selector " + self.cstr(args[k])
                elif t[0] in "cCB":
                    args[k] &= 0xFF
                elif t[0] in "sS":
                    args[k] &= 0xFFFF
                k += words(t)
            self.log.append(("msg", self.canon(recv), sel, tuple(a if isinstance(a, str) else self.canon(a) for a in args)))
            if st:
                for i in range(words(types[0])):
                    self.put(out + 4 * i, f32(float((len(self.log) * 31 + i * 7 + self.seed) % 300)))
            else:
                ret = self.replies[sel][(len(self.log) + self.seed) % len(self.replies[sel])] if sel in self.replies else \
                    recv if name.endswith("Super2") and sel == "init" and self.seed % 7 else \
                    0 if name.endswith("Super2") and sel == "init" else self._answer(types[0][0])
        elif name in ("__Unwind_SjLj_Register", "__Unwind_SjLj_Unregister"):
            pass  # exception bookkeeping of the original's compiler; nothing throws here
        elif name == "_NSLog":
            a = self._args(4)
            n = len(re.findall(r"%[^%]", str(self.canon(a[0]))))
            self.log.append(("NSLog", self.canon(a[0]), *a[1:1 + n]))
        elif name == "_CGAffineTransformMakeTranslation":  # returned through a pointer
            out, tx, ty = self._args(3)
            for i, v in enumerate((f32(1.0), 0, 0, f32(1.0), tx, ty)):
                self.put(out + 4 * i, v)
            ret = out
        elif name in ("___divsi3", "___modsi3"):
            a, b = (struct.unpack("<i", struct.pack("<I", v))[0] for v in self._args(2))
            q = abs(a) // abs(b) * (1 if (a < 0) == (b < 0) else -1) if b else 0
            ret = (q if name == "___divsi3" else a - q * b) & 0xFFFFFFFF
        elif name in ("___udivsi3", "___umodsi3"):
            a, b = self._args(2)
            ret = (a // b if name == "___udivsi3" else a % b) if b else 0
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
                            bytes(mu.mem_read(v, raw[1] * raw[2])) if k == "b" else v & 0xFF if k == "c" else self.canon(v))
            self.log.append((name[1:], *vals))
            if name == "_sprintf":
                if vals[1] != "%s":
                    raise NotImplementedError("sprintf format " + vals[1])
                mu.mem_write(raw[0], vals[2].encode("latin1") + b"\0")
                ret = len(vals[2])
            elif name == "_fread":
                self._touch(raw[0], raw[1] * raw[2])
                mu.mem_write(raw[0], bytes((self.seed * 13 + 7 * i) & 0xFF for i in range(raw[1] * raw[2])))
                ret = raw[2]
            elif name == "_fopen" and self.seed % 5 == 0:
                ret = 0  # the file can't be opened
            elif name in ("_rand", "_time"):
                ret = random.Random(len(self.log) * 1000003 + self.seed).getrandbits(31)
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

    def _written(self, _mu, _access, addr, size, _value, _):
        for a in range(addr & ~3, addr + size, 4):
            self.dirty.setdefault(a, self.get(a))

    def _touch(self, addr, size):
        """Data the harness itself writes on the code's behalf (fread)."""
        if addr < RECON:
            self._written(None, None, addr, size, None, None)

    def _invalid(self, mu, access, addr, size, value, _):
        self.error = f"bad memory access at {addr:#x} from {mu.reg_read(UC_ARM_REG_PC):#x}"
        return False

    # ---- one call
    def call(self, entry, args, obj, globals_, seed, ret_words, sret):
        """Returns (result words, object bytes, changed globals, log), or raises RuntimeError if the code faulted."""
        mu = self.mu
        for a, v in globals_:
            self.put(a, v)
        self.dirty = {}
        mu.mem_write(HEAP, obj)
        out = HEAP + 0x80000
        mu.mem_write(out, b"\xCC" * 64)
        sp = STACK + STACK_SIZE - 0x1000
        mu.mem_write(sp - 0x2000, b"\0" * 0x3000)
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
            for a, before in self.dirty.items():
                self.put(a, before)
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
        for a, before in self.dirty.items():
            now = self.get(a)
            if now != before:
                changed[a] = now
            self.put(a, before)
        return result, bytes(mu.mem_read(HEAP, len(obj))), changed, self.log
