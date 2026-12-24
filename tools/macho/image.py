"""Read one of the original Mach-O executables (32-bit ARM, symbols and STABS present).

Everything that needs bytes, sections, symbols or Objective-C metadata of an original goes through Image.
"""
import struct
from bisect import bisect_right
from dataclasses import dataclass
from pathlib import Path

N_STAB, N_GSYM, N_FUN, N_STSYM, N_LCSYM, N_SO = 0xE0, 0x20, 0x24, 0x26, 0x28, 0x64
LC_SEGMENT, LC_SYMTAB, LC_DYSYMTAB, LC_ENCRYPTION_INFO = 0x1, 0x2, 0xB, 0x21


@dataclass
class Section:
    segment: str
    name: str
    addr: int
    size: int
    offset: int
    flags: int
    reserved1: int
    reserved2: int


@dataclass
class Function:
    va: int
    size: int
    symbol: str    # linker symbol (Mach-O leading underscore kept), e.g. "-[GameLoop init]" or "__Z3foov"
    source: str    # original path as recorded by the compiler


class Image:
    def __init__(self, path):
        self.data = d = Path(path).read_bytes()
        magic, _cpu, self.cpusubtype, _type, ncmds = struct.unpack_from("<5I", d, 0)
        if magic != 0xFEEDFACE:
            raise ValueError("not a thin 32-bit Mach-O")
        self.segments, self.sections, self.nlist, self.cryptid = [], [], [], 0
        self.indirect = []
        o = 28
        for _ in range(ncmds):
            cmd, size = struct.unpack_from("<2I", d, o)
            if cmd == LC_SEGMENT:
                name = d[o + 8:o + 24].rstrip(b"\0").decode()
                va, vs, fo, fs, _, _, ns, _ = struct.unpack_from("<8I", d, o + 24)
                self.segments.append((name, va, vs, fo, fs))
                for i in range(ns):
                    p = o + 56 + 68 * i
                    a, sz, off, _al, _ro, _nr, fl, r1, r2 = struct.unpack_from("<9I", d, p + 32)
                    self.sections.append(Section(d[p + 16:p + 32].rstrip(b"\0").decode(),
                                                 d[p:p + 16].rstrip(b"\0").decode(), a, sz, off, fl, r1, r2))
            elif cmd == LC_SYMTAB:
                symoff, nsyms, stroff, _ = struct.unpack_from("<4I", d, o + 8)
            elif cmd == LC_DYSYMTAB:
                ioff, n = struct.unpack_from("<2I", d, o + 56)
                self.indirect = list(struct.unpack_from(f"<{n}I", d, ioff))
            elif cmd == LC_ENCRYPTION_INFO:
                self.cryptid = struct.unpack_from("<I", d, o + 16)[0]
            o += size
        for i in range(nsyms):
            sx, t, sect, desc, val = struct.unpack_from("<IBBhI", d, symoff + 12 * i)
            s = stroff + sx
            self.nlist.append((d[s:d.index(b"\0", s)].decode("latin1"), t, sect, desc, val))
        self.symbols = {}  # address -> defined symbol
        for n, t, _s, _d, v in self.nlist:
            if not t & N_STAB and t & 0x0E == 0x0E and n:
                self.symbols.setdefault(v, n)
        self.addr = {n: v for v, n in self.symbols.items()}
        self.imports = {}  # address of a stub or pointer slot -> imported symbol
        for s in self.sections:
            kind = s.flags & 0xFF
            if kind not in (6, 7, 8):  # non-lazy pointers, lazy pointers, stubs
                continue
            step = s.reserved2 if kind == 8 else 4
            for k in range(s.size // step):
                idx = self.indirect[s.reserved1 + k]
                if idx < 0x40000000:
                    self.imports[s.addr + k * step] = self.nlist[idx][0]
        self.functions, self.globals = self._stabs()
        self._starts = [f.va for f in self.functions]

    # ---- memory
    def offset(self, va):
        for _n, a, _vs, fo, fs in self.segments:
            if fs and a <= va < a + fs:
                return va - a + fo
        return None

    def read(self, va, n):
        o = self.offset(va)
        return None if o is None else self.data[o:o + n]

    def u32(self, va):
        b = self.read(va, 4)
        return struct.unpack("<I", b)[0] if b and len(b) == 4 else 0

    def cstr(self, va):
        o = self.offset(va)
        return "" if o is None else self.data[o:self.data.index(b"\0", o)].decode("utf8", "replace")

    def section_at(self, va):
        return next((s for s in self.sections if s.addr <= va < s.addr + s.size), None)

    def section(self, name):
        return next((s for s in self.sections if s.name == name), None)

    def function_at(self, va):
        i = bisect_right(self._starts, va) - 1
        if i >= 0 and va < self.functions[i].va + self.functions[i].size:
            return self.functions[i]
        return None

    # ---- STABS
    def _stabs(self):
        funs, glob, folder, src, pend = [], [], "", "", None
        for name, t, _sect, _desc, val in self.nlist:
            if not t & N_STAB:
                continue
            if t == N_SO:
                if not name:
                    folder = src = ""
                elif name.endswith("/"):
                    folder = name
                else:
                    src = name if name.startswith("/") else folder + name
            elif t == N_FUN:
                if name:
                    pend = (name, val)
                elif pend:
                    funs.append(Function(pend[1], val, pend[0], src))
                    pend = None
            elif t in (N_GSYM, N_STSYM, N_LCSYM):
                glob.append((name, val or self.addr.get(name, 0), src))
        return sorted(funs, key=lambda f: f.va), glob

    # ---- Objective-C 2 metadata
    def _methods(self, va):
        if not va:
            return []
        n = self.u32(va + 4)
        return [tuple(self.u32(va + 8 + 12 * i + 4 * k) for k in range(3)) for i in range(n)]

    def classes(self):
        """[(class, superclass, instance_size, ivars[(offset, size, name, type)], methods[(kind, sel, types, imp)])]"""
        out = []
        s = self.section("__objc_classlist")
        for p in range(s.addr, s.addr + s.size, 4):
            c = self.u32(p)
            meta, ro = self.u32(c), self.u32(c + 16) & ~3
            sup = self.symbols.get(self.u32(c + 4), "") or self._extern_ref(c + 4)
            methods = [("-", self.cstr(a), self.cstr(b), i) for a, b, i in self._methods(self.u32(ro + 20))]
            mro = self.u32(meta + 16) & ~3
            methods += [("+", self.cstr(a), self.cstr(b), i) for a, b, i in self._methods(self.u32(mro + 20))]
            ivars, iv = [], self.u32(ro + 28)
            for i in range(self.u32(iv + 4) if iv else 0):
                op, nm, ty, _al, sz = (self.u32(iv + 8 + 20 * i + 4 * k) for k in range(5))
                ivars.append((self.u32(op), sz, self.cstr(nm), self.cstr(ty)))
            out.append((self.cstr(self.u32(ro + 16)), sup.replace("_OBJC_CLASS_$_", ""), self.u32(ro + 8), ivars, methods))
        return out

    def categories(self):
        """[(category, methods)]"""
        out, s = [], self.section("__objc_catlist")
        for p in range(s.addr, s.addr + s.size, 4) if s else ():
            c = self.u32(p)
            ms = [(k, self.cstr(a), self.cstr(b), i) for k, o in (("-", 8), ("+", 12))
                  for a, b, i in self._methods(self.u32(c + o))]
            out.append((self.cstr(self.u32(c)), ms))
        return out

    def _extern_ref(self, va):
        """Name bound to a data slot by an external relocation (e.g. a class's superclass in a framework)."""
        if not hasattr(self, "_ext"):
            self._ext, o, d = {}, 28, self.data
            for _ in range(struct.unpack_from("<I", d, 16)[0]):
                cmd, size = struct.unpack_from("<2I", d, o)
                if cmd == LC_DYSYMTAB:
                    eo, en = struct.unpack_from("<2I", d, o + 64)
                    # relocation addresses are relative to the first segment (split-segment images: first writable one)
                    for i in range(en):
                        a, info = struct.unpack_from("<iI", d, eo + 8 * i)
                        self._ext[a & 0xFFFFFFFF] = self.nlist[info & 0xFFFFFF][0]
                o += size
        base = [v for _n, v, _s, _f, fs in self.segments if fs]
        for b in [0] + base:
            if (va - b) & 0xFFFFFFFF in self._ext:
                return self._ext[(va - b) & 0xFFFFFFFF]
        return ""
