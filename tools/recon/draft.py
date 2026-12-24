#!/usr/bin/env python3
"""Draft Objective-C source for a method from Ghidra's pseudocode, as a starting point for the reconstruction.

    python3 tools/recon/draft.py Classes/ReadyScene.m [selector ...]

Prints source for every method of that file (or the named ones). It decodes message sends and their arguments by type,
names saved-data fields and strings, inlines single-use temporaries, and types the remaining locals. A draft is not a
reconstruction: read it, name things, simplify the control flow, then prove it with tests/differential/run.py.
"""
import collections
import copy
import re
import struct
import sys
from pathlib import Path

from capstone import CS_ARCH_ARM, CS_MODE_ARM, Cs

ROOT = Path(__file__).resolve().parents[2]
sys.path[:0] = [str(ROOT / "tools"), str(ROOT / "tests" / "differential")]
from macho.image import Image  # noqa: E402
from messages import ENCODINGS  # noqa: E402
from model import read_tsv  # noqa: E402

BUILD = "iOS_1_1_1"
A = ROOT / "analysis" / BUILD
# saved data and other globals: address -> (expression, C type)
GLOBALS = {0x1C7A74: ("_appState", "int"), 0x1C7A78: ("am", "id"), 0x1C7AF0: ("soundEngine", "id"),
           0x1C7AE4: ("gOptionSave.bBGM", "int"), 0x1C7AE8: ("gOptionSave.bSFX", "int"),
           0x1C7AEC: ("gbBestScore", "int")}
SAVE = (["nMoney", "nDay", "bEnding"] + [f"nMission[{i}]" for i in range(5)] + [f"nUpgrade[{i}]" for i in range(7)] +
        ["fBestSpeed", "fBestTime", "fBestDistance", "fBestHeight", "fBestSkid", "nSentDistance", "nBestDays"])
for i, f in enumerate(SAVE):
    GLOBALS[0x1C7A7C + 4 * i] = ("gGameSaveData." + f, "float" if f[0] == "f" else "int")
for i, f in enumerate(("nDistance", "nHeight", "nTime", "nAchievement")):
    GLOBALS[0x1C7AD4 + 4 * i] = ("gNewGameSaveData." + f, "int")
PARAMS = {"ccTouchesBegan:withEvent:": ["touches", "event"], "ccTouchesMoved:withEvent:": ["touches", "event"],
          "ccTouchesEnded:withEvent:": ["touches", "event"], "PrintMoney:PosY:z:": ["money", "y", "z"],
          "InsertSonicboom:Angle:": ["pos", "angle"], "alertView:clickedButtonAtIndex:": ["alertView", "index"],
          "transitionWithDuration:scene:": ["duration", "scene"], "OptionBGM:": ["sender"], "OptionSFX:": ["sender"],
          "OptionClose:": ["sender"], "NewgameYes:": ["sender"], "NewgameNo:": ["sender"],
          "loadSoundBuffers:": ["object"], "setUpAudioManager:": ["object"]}
TYPES = {"ID", "SEL", "void", "int", "uint", "float", "double", "char", "byte", "bool", "ulonglong", "longlong", "short",
         "ushort", "undefined", "undefined1", "undefined2", "undefined4", "undefined8", "undefined3", "FILE", "size_t",
         "code", "time_t", "cfstringStruct", "OFDelegate", "uint3", "int3", "CGPoint", "CGSize", "CGRect", "Class", "uchar", "objc_super", "class_t"}
TOK = re.compile(r'\s*(?:(?P<num>0x[0-9a-fA-F]+|\d+\.\d+(?:e[-+]?\d+)?|\d+)[Uu]?(?![\w.])|(?P<str>"(?:\\.|[^"\\])*")|(?P<chr>\'(?:\\.|[^\'\\])+\')'
                 r'|(?P<id>~?[A-Za-z_$][\w$]*(?:::~?[\w$]+)*)|(?P<op>->|<<=|>>=|<<|>>|<=|>=|==|!=|&&|\|\||\+\+|--|[-+*/%&|^]=|'
                 r'[-+*/%&|^~!<>=?:;,.(){}\[\]]))')
PREC = {"||": 1, "&&": 2, "|": 3, "^": 4, "&": 5, "==": 6, "!=": 6, "<": 7, ">": 7, "<=": 7, ">=": 7, "<<": 8, ">>": 8,
        "+": 9, "-": 9, "*": 10, "/": 10, "%": 10}


def split_types(enc):
    from harness import split_types as st
    return st(enc)


class N:
    """Expression or statement node."""
    __slots__ = ("k", "a", "v", "t")

    def __init__(self, k, *a, v=None, t=None):
        self.k, self.a, self.v, self.t = k, list(a), v, t


class Parser:
    def __init__(self, text, classes):
        self.toks, i = [], 0
        text = re.sub(r"/\*.*?\*/", " ", text, flags=re.S).rstrip().replace("&::", "&")
        while i < len(text):
            m = TOK.match(text, i)
            if not m or m.end() == i:
                raise SyntaxError(text[i:i + 60])
            self.toks.append((m.lastgroup, m[m.lastgroup]))
            i = m.end()
        self.p, self.classes = 0, classes

    def peek(self, k=0):
        return self.toks[self.p + k][1] if self.p + k < len(self.toks) else None

    def take(self, want=None):
        t = self.toks[self.p]
        if want and t[1] != want:
            raise SyntaxError(f"wanted {want}, got {[x[1] for x in self.toks[self.p - 8:self.p + 6]]}")
        self.p += 1
        return t

    def is_type(self, k=0):
        t = self.toks[self.p + k]
        return t[0] == "id" and (t[1] in TYPES or t[1] in self.classes or t[1].endswith("_conflict"))

    def type_name(self):
        s = self.take()[1]
        while self.peek() == "*":
            self.take()
            s += "*"
        return s

    # expressions
    def expr(self):
        e = self.assign()
        while self.peek() == ",":
            self.take()
            e = N("comma", e, self.assign())
        return e

    def assign(self):
        l = self.tern()
        if self.peek() == "=":
            self.take()
            return N("=", l, self.assign())
        return l

    def tern(self):
        c = self.binary(1)
        if self.peek() == "?":
            self.take()
            a = self.assign()
            self.take(":")
            return N("?", c, a, self.assign())
        return c

    def binary(self, lvl):
        l = self.unary()
        while self.peek() in PREC and PREC[self.peek()] >= lvl:
            op = self.take()[1]
            l = N("bin", l, self.binary(PREC[op] + 1), v=op)
        return l

    def unary(self):
        t = self.peek()
        if t in ("-", "!", "~", "*", "&"):
            self.take()
            return N("un", self.unary(), v=t)
        if t == "(" and self.is_type(1):
            q = self.p
            self.take()
            ty = self.type_name()
            if self.peek() == ")":
                self.take()
                return N("cast", self.unary(), v=ty)
            self.p = q
        return self.postfix()

    def postfix(self):
        k, v = self.take()
        if k == "op" and v != "(":
            raise SyntaxError(f"unexpected {[x[1] for x in self.toks[self.p - 10:self.p + 6]]}")
        if v == "(":
            e = self.expr()
            self.take(")")
        else:
            e = N({"num": "num", "str": "str", "chr": "chr", "id": "id"}[k], v=v)
        while True:
            t = self.peek()
            if t == "(":
                self.take()
                args = []
                while self.peek() != ")":
                    args.append(self.assign())
                    if self.peek() == ",":
                        self.take()
                self.take(")")
                e = N("call", e, *args)
            elif t == "[":
                self.take()
                i = self.expr()
                self.take("]")
                e = N("idx", e, i)
            elif t in ("->", "."):
                self.take()
                e = N("mem", e, v=(t, self.take()[1]))
            else:
                return e

    # statements
    def block(self):
        self.take("{")
        out = []
        while self.peek() != "}":
            out.append(self.stmt())
        self.take("}")
        return N("block", *out)

    def paren(self):
        self.take("(")
        e = self.expr()
        self.take(")")
        return e

    def stmt(self):
        t = self.peek()
        if t == "{":
            return self.block()
        if t == "if":
            self.take()
            c, a = self.paren(), self.stmt()
            if self.peek() == "else":
                self.take()
                return N("if", c, a, self.stmt())
            return N("if", c, a)
        if t == "while":
            self.take()
            return N("while", self.paren(), self.stmt())
        if t == "for":
            self.take()
            self.take("(")
            i = self.expr()
            self.take(";")
            c = self.expr()
            self.take(";")
            u = self.expr()
            self.take(")")
            b = self.stmt()
            return N("block", N("expr", i), N("for", c, N("expr", u), b), v="splice")
        if t == "do":
            self.take()
            b = self.stmt()
            self.take("while")
            c = self.paren()
            self.take(";")
            return N("do", b, c)
        if t == "switch":
            self.take()
            return N("switch", self.paren(), self.block())
        if t == "case":
            self.take()
            e = self.tern_no_colon()
            self.take(":")
            return N("case", e)
        if t == "default":
            self.take()
            self.take(":")
            return N("default")
        if t in ("break", "continue"):
            self.take()
            self.take(";")
            return N(t)
        if t == "goto":
            self.take()
            l = self.take()[1]
            self.take(";")
            return N("goto", v=l)
        if t == "return":
            self.take()
            e = None if self.peek() == ";" else self.expr()
            self.take(";")
            return N("return", *([e] if e else []))
        if self.toks[self.p][0] == "id" and self.peek(1) == ":":
            l = self.take()[1]
            self.take(":")
            return N("label", v=l)
        e = self.expr()
        self.take(";")
        return N("expr", e)

    def tern_no_colon(self):
        return self.binary(1)


ID = {"id", "ID", "void*", "SEL"}


def f32_text(x):
    """Shortest decimal that reads back as the same float."""
    for d in range(1, 10):
        t = float(f"{x:.{d}g}")
        if struct.pack("<f", t) == struct.pack("<f", x):
            return t
    return x


def num(s):
    return int(s, 16) if s.startswith("0x") else float(s) if "." in s else int(s)


def walk(n):
    yield n
    for c in n.a:
        if isinstance(c, N):
            yield from walk(c)


class Draft:
    def __init__(self):
        self.img = Image(ROOT / ".work" / "originals" / f"{BUILD}.macho")
        self.methods = {r["va"]: r for r in read_tsv(A / "macho" / "methods.tsv")}
        self.enc = {}
        for r in self.methods.values():
            self.enc.setdefault(r["selector"], r["encoding"])
        self.enc.update(ENCODINGS)
        self.classes = {r["class"] for r in read_tsv(A / "macho" / "classes.tsv")} | {
            "NSString", "NSMutableArray", "NSNumber", "UIAlertView", "UIWindow", "UITextField", "UIColor", "UIView", "UIApplication", "UIScreen", "NSDictionary"}
        self.parent = {r["class"]: r["superclass"] for r in read_tsv(A / "macho" / "classes.tsv")}
        self.ivars = {}
        for r in read_tsv(A / "macho" / "ivars.tsv"):
            self.ivars.setdefault(r["class"], []).append(r)
        self.cf = {}
        for r in read_tsv(A / "ghidra" / "symbols.tsv"):
            if r["name"].startswith("cf_") and r["block"] == "__cfstring":
                at = int(r["va"], 16)
                text, n = self.img.u32(at + 8), self.img.u32(at + 12)
                s = self.img.read(text, 2 * n).decode("utf-16le") if self.img.u32(at + 4) & 0x10 else self.img.cstr(text)
                self.cf.setdefault(re.sub(r"[^A-Za-z0-9_]", "_", r["name"]), set()).add(s)
                self.cf.setdefault("PTR_" + r["va"].lower(), set()).add(s)
        self.md = Cs(CS_ARCH_ARM, CS_MODE_ARM)

    def ivar(self, cls, off):
        while cls in self.ivars or cls in self.parent:
            for r in self.ivars.get(cls, []):
                o, n = int(r["offset"]), int(r["size"])
                if o <= off < o + n:
                    return r, off - o
            cls = self.parent.get(cls)
        return None, 0

    def constants(self, f):
        """(float constants, double constants) in a function's literal pools: Ghidra prints both the same way."""
        fl, db = set(), set()
        code = self.img.read(f.va, f.size)
        for i in range(0, len(code), 4):
            ins = next(self.md.disasm(code[i:i + 4], f.va + i), None)
            m = ins and ins.mnemonic.startswith("vldr") and re.search(r"\[pc, #(-?)(0x[0-9a-f]+|\d+)\]", ins.op_str)
            if m:
                t = f.va + i + 8 + (-1 if m[1] else 1) * int(m[2], 0)
                if ins.op_str[0] == "d":
                    db.add(abs(struct.unpack("<d", self.img.read(t, 8))[0]))
                else:
                    fl.add(abs(struct.unpack("<f", self.img.read(t, 4))[0]))
        return fl, db

    # ---- transform
    def run(self, va, text):
        f = self.img.function_at(int(va, 16))
        self.m = self.methods.get(va)
        self.cls = self.m["class"] if self.m else ""
        self.fl, self.db = self.constants(f)
        head, body = text.split("\n{\n", 1)
        decls, rest = body.split("\n  \n", 1) if "\n  \n" in body else ("", body)
        self.vars = {}
        for d in decls.split("\n"):
            m = re.match(r"\s*([\w:]+)\s*(\**)\s*(\w+)\s*(\[[^;]*\])?;", d)
            if m:
                self.vars[m[3]] = m[1].split("::")[-1] + m[2] + (m[4] or "")
        par = re.search(r"\((.*)\)\s*$", head, re.S)[1]
        for p in par.split(","):
            m = re.match(r"\s*([\w:]+)\s*(\**)\s*(\w+)\s*$", p)
            if m:
                self.vars[m[3]] = m[1] + m[2]
        self.params = [w for w in re.findall(r"(\w+)\s*(?:,|$)", par) if w not in ("self", "_cmd", "void")]
        self.selfs, self.extra = {"self"}, {}
        tree = Parser("{\n" + rest, self.classes).block()
        self.selectors = {m["selector"].replace(":", "_"): m["selector"] for m in self.methods.values()}
        inits = any(x.k == "call" and x.a[0].v == "_objc_msgSendSuper2" and x.a[2].v == '"init"' for x in walk(tree) if x.k == "call" and len(x.a) > 2)
        if not inits and "self_00" in self.vars:
            for x in walk(tree):
                if x.k == "id" and x.v == "self_00":
                    x.v = "object_00"
            self.vars["object_00"] = self.vars.pop("self_00")
        for v in [v for v in self.vars if inits and any(x.k == "=" and x.a[0].v == v and x.a[1].k in ("call", "cast") and
                  any(y.k == "id" and y.v == "_objc_msgSendSuper2" for y in walk(x.a[1])) for x in walk(tree))]:
            for x in walk(tree):  # whatever holds [super init] is self from there on
                if x.k == "id" and x.v == v:
                    x.v = "self_00"
        tree = self.tx(tree)
        self.simplify(tree)
        for _ in range(4):
            self.infer(tree)
        self.extra = {}
        self.halves(tree)
        self.unbreak(tree)
        self.untail(tree)
        self.inline(tree)
        for _ in range(2):
            self.infer(tree)
        self.group_cases(tree)
        self.names(tree)
        self.tree = tree
        sig = self.signature(head)
        for x in walk(tree):  # the 512-byte path buffer of the save functions
            if x.k == "id" and self.vars.get(x.v) == "char[512]":
                self.vars.setdefault("path", "char[512]")
                x.v = "path"
        out = []
        for name, t in self.vars.items():
            if name in ("self", "_cmd", "this", "self_00") or name.startswith("in_") or name in self.params:
                continue
            if any(n.k == "id" and n.v == name for n in walk(tree)):
                out.append("    " + self.decl(t, name) + ";")
        self.emit(tree, 1, out, top=True)
        while out and out[-1].strip() == "return;":
            out.pop()
        return sig + "\n{\n" + "\n".join(out) + "\n}\n"

    def signature(self, head):
        if not self.m:
            return head.strip()
        enc = split_types(self.m["encoding"])
        names = self.m["selector"].split(":")
        ct = {"v": "void", "@": "id", "c": "BOOL", "i": "int", "f": "float", "d": "double", "I": "unsigned int"}
        c = lambda t: "CGPoint" if t.startswith("{CGPoint") else ct.get(t[0], "void *")
        s = f"{self.m['kind']} ({c(enc[0])})"
        if ":" not in self.m["selector"]:
            return s + names[0]
        args = PARAMS.get(self.m["selector"]) or (["dt"] if self.m["selector"].endswith("Timer:") else
                                                  ["sender"] if self.m["selector"].endswith("Btn:") else None)
        if args:
            for x in walk(self.tree):
                if x.k == "id" and re.fullmatch(r"a\d(_\d)?", x.v):
                    i = int(x.v[1]) - 1
                    x.v = args[i] + ("." + "xy"[int(x.v[3])] if "_" in x.v else "")
            return s + " ".join(f"{n}:({c(t)})" + args[i] for i, (n, t) in enumerate(zip(names, enc[3:])))
        return s + " ".join(f"{n}:({c(t)})a{i + 1}" for i, (n, t) in enumerate(zip(names, enc[3:])))

    def decl(self, t, name):
        t = {"undefined4": "int", "ID": "id", "void*": "id", "uint": "unsigned int", "undefined1": "char", "bool": "BOOL",
             "undefined": "char", "byte": "unsigned char"}.get(t, t)
        m = re.match(r"([\w ]+?)(\**)(\[.*\])?$", t)
        base, stars, arr = (m[1], m[2], m[3] or "") if m else (t, "", "")
        base = {"undefined4": "int", "undefined1": "char", "undefined": "char", "CGPoint_conflict": "CGPoint"}.get(base, base)
        return f"{base} {stars}{name}{arr}"

    def tx(self, n):
        n.a = [self.tx(c) if isinstance(c, N) else c for c in n.a]
        k = n.k
        if k == "id":
            v = n.v
            if m := re.fullmatch(r"(?:&)?objc::class_t::(\w+)", v):
                return N("class", v=m[1])
            if m := re.fullmatch(r"_OBJC_CLASS___(\w+)", v):
                return N("class", v=m[1])
            if v.startswith("cf_"):
                s = self.cf.get(v)
                return N("at", v=" /*OR*/ ".join('@"%s"' % x.replace("\n", "\\n") for x in sorted(s))) if s else n
            if m := re.fullmatch(r"DAT_([0-9a-f]{8})", v):
                a = int(m[1], 16)
                if a in GLOBALS:
                    return N("glob", v=GLOBALS[a][0], t=GLOBALS[a][1])
                p = self.img.u32(a)
                if p in self.img.symbols and self.img.section_at(a) and self.img.section_at(a).name == "__data":
                    return N("un", N("glob", v=GLOBALS.get(p, (self.img.symbols[p][1:], ""))[0], t="int"), v="&")
                return N("dat", v=v)
            for a, (e, t) in GLOBALS.items():
                if v == self.img.symbols.get(a):
                    return N("glob", v=e, t=t)
            if v[0] == "_" and v[1:2] != "_" and len(v) > 2:
                return N("id", v=v[1:])
            return n
        if k == "un" and n.v == "&" and (n.a[0].k == "dat" or n.a[0].k == "id" and re.match(r"(UNK|DAT)_", n.a[0].v)):
            if int(n.a[0].v[4:], 16) < 0x4000:  # a small number Ghidra took for an address
                return N("num", v="0x" + n.a[0].v[4:])
        if k == "cast" and n.v == "int" and n.a[0].k == "num" and "." not in n.a[0].v:
            return n.a[0]
        if k == "un" and n.v == "&" and n.a[0].k in ("class", "at"):
            return n.a[0]
        if k == "un" and n.v == "*" and n.a[0].k == "un" and n.a[0].v == "&":
            return n.a[0].a[0]
        if k == "un" and n.v == "*":
            c = n.a[0]
            if c.k == "cast" and c.a[0].k == "bin" and c.a[0].v == "+" and (g := self.field(c.a[0].a[0], c.a[0].a[1], 1)):
                return g
            return self.deref(n)
        if k == "idx" and (g := self.field(n.a[0], n.a[1], 4)):
            return g
        if k == "mem" and n.v[1].startswith("field"):
            n.v = (n.v[0], "x" if n.v[1].startswith("field0") else "y")
        if k == "call":
            return self.call(n)
        if k == "cast" and n.v in ("ID", "void*", "SEL", "undefined*") or \
                k == "cast" and n.v.rstrip("*") in self.classes and n.v.endswith("*"):
            return n.a[0]
        return n

    def field(self, base, index, scale):
        """(&global)[n] -> the field at that offset"""
        if base.k == "cast":
            base = base.a[0]
        if base.k == "un" and base.v == "&" and base.a[0].k == "glob" and index.k == "num":
            a = next((a for a, g in GLOBALS.items() if g[0] == base.a[0].v), None)
            g = a and GLOBALS.get(a + scale * num(index.v))
            if g:
                return N("glob", v=g[0], t=g[1])
        return None

    def base_offset(self, e):
        """(int)self + 0x98 -> ("self", 0x98)"""
        off = 0
        while True:
            if e.k == "cast":
                e = e.a[0]
            elif e.k == "bin" and e.v == "+" and e.a[1].k == "num" and isinstance(num(e.a[1].v), int):
                off += num(e.a[1].v)
                e = e.a[0]
            else:
                break
        if e.k == "un" and e.v == "&" and e.a[0].k == "mem" and e.a[0].v == ("->", "isa"):
            e = e.a[0].a[0]
        return (e.v, off) if e.k == "id" else (None, 0)

    def deref(self, n):
        c = n.a[0]
        if c.k == "cast" and c.v.endswith("*"):
            b, off = self.base_offset(c.a[0])
            if b in self.selfs or b in ("self_00", "this"):
                r, rem = self.ivar(self.cls, off)
                if r:
                    e = N("id", v=r["name"], t={"f": "float", "d": "double", "c": "char", "i": "int"}.get(r["type"][0], "id"))
                    t = r["type"]
                    if t[0] == "[":
                        cnt = int(re.match(r"\[(\d+)", t)[1])
                        el = int(r["size"]) // cnt
                        e = N("idx", e, N("num", v=str(rem // el)))
                        rem %= el
                        t = re.sub(r"^\[\d+", "", t)
                        e.t = {"f": "float", "d": "double", "c": "char", "i": "int"}.get(t[0], "id")
                    if t[0] == "{":
                        w = "SizeWH" in t or "width" in t
                        e = N("mem", e, v=(".", ("width", "height")[rem // 4] if w else "xy"[rem // 4]), t="float")
                    return e
        return n

    def call(self, n):
        fn, args = n.a[0], n.a[1:]
        name = fn.v if fn.k == "id" else ""
        if name == "VectorSignedToFloat":
            return N("cast", args[0], v="float")
        if name == "VectorFloatToSigned":
            return N("cast", args[0], v="int")
        if name.startswith("coprocessor"):
            return N("nop")
        if name == "SQRT":
            return N("call", N("id", v="sqrt"), *args, t="double")
        if name == "ABS":
            return N("call", N("id", v="fabsf"), *args, t="float")
        if name in ("objc_msgSendSuper2",):
            sel = args[1].v.strip('"')
            return self.msg(N("id", v="super"), sel, args[2:])
        strs = [i for i, x in enumerate(args) if (x.a[0] if x.k == "cast" else x).k == "str"]
        own = strs and strs[0] in (1, 2) and args[strs[0]].v.strip('"').replace(":", "_") == name
        if "msgSend" in name or "::" in name or own:
            i = next((i for i in strs), None)
            if i is None:
                return n
            sel = (args[i].a[0] if args[i].k == "cast" else args[i]).v.strip('"')
            m = self.msg(args[i - 1], sel, args[i + 1:])
            if "stret" in name or i == 2:
                return N("=", N("un", args[0], v="*") if not (args[0].k == "un" and args[0].v == "&") else args[0].a[0], m)
            return m
        if name == "stringWithFormat_":
            return n
        return n

    def msg(self, recv, sel, args):
        enc = split_types(self.enc[sel]) if sel in self.enc else None
        n = N("msg", recv, v=sel)
        out, i = [], 0
        for t in (enc[3:] if enc else "@" * sel.count(":")):
            if t[0] == "{" and "CGPoint" in t:
                out.append(N("pt", *[self.want(a, "f") for a in args[i:i + 2]]))
                i += 2
            elif t[0] == "d" and i < len(args) and args[i].k == "num" and i + 1 < len(args) and args[i + 1].k == "num" \
                    and "." not in args[i].v:
                v = struct.unpack("<d", struct.pack("<2I", num(args[i].v), num(args[i + 1].v)))[0]
                out.append(N("num", v=repr(v), t="double"))
                i += 2
            elif i < len(args):
                out.append(self.want(args[i], t[0]))
                i += 1
            else:
                out.append(N("id", v="MISSING"))
        if sel in ("animationWithName:delay:images:", "menuWithItems:", "stringWithFormat:", "dictionaryWithObjectsAndKeys:"):
            while i < len(args):
                last = i == len(args) - 1 and sel != "stringWithFormat:"
                out.append(N("id", v="nil") if args[i].k == "num" and last else args[i])
                i += 1
            if sel == "stringWithFormat:" and out[0].k == "at":
                del out[1 + len(re.findall(r"%[^%]", out[0].v)):]
        n.a += out
        n.t = {"f": "float", "d": "double", "i": "int", "I": "int", "c": "char", "v": "void", "{": "CGPoint"}.get(enc[0][0], "id") if enc else "id"
        if sel in ("displaySize", "winSize"):
            n.t = "CGSize"
        return n

    def want(self, a, t):
        """An argument as its declared type."""
        x = a.a[0] if a.k == "cast" and a.a[0].k in ("num", "str", "id") else a
        if t == "f":
            if x.k == "num" and "." not in x.v:
                return N("num", v=repr(f32_text(struct.unpack("<f", struct.pack("<I", num(x.v) & 0xFFFFFFFF))[0])), t="float")
            if x.k == "un" and x.v == "-" and x.a[0].k == "num" and "." not in x.a[0].v:
                return N("num", v=repr(f32_text(struct.unpack("<f", struct.pack("<i", -num(x.a[0].v)))[0])), t="float")
            if x.k == "id":
                x.t = "wantfloat"
                return x
            if a.k == "cast" and a.v not in ("float", "double"):
                return a.a[0]
        if t in "@#" and x.k == "num" and num(x.v) == 0:
            return N("id", v="nil")
        if t == ":" and x.k == "str":
            return N("raw", v=f"@selector({x.v[1:-1]})")
        if t in "cB" and x.k in ("chr", "num"):
            v = x.v.strip("'").replace("\\x", "").replace("\\", "") if x.k == "chr" else x.v
            return N("raw", v="NO" if num("0x" + v if x.k == "chr" else v) == 0 else "YES")
        return a

    # ---- types
    def typ(self, e):
        if e.k == "id":
            if e.v in self.vars:
                return self.vars[e.v]
            if e.v in self.extra:
                return self.extra[e.v]
            if e.t and e.t != "wantfloat":
                return e.t
            r = next((r for c in self.chain() for r in self.ivars.get(c, []) if r["name"] == e.v), None)
            return {"f": "float", "d": "double", "c": "char", "i": "int", "@": "id"}.get(r["type"][0], r["type"]) if r else ""
        if e.k == "cast":
            return e.v
        if e.k == "num":
            return "lit" if "." in e.v else "int"
        if e.k == "bin":
            if e.v in PREC and PREC[e.v] < 8:
                return "BOOL"
            a, b = self.typ(e.a[0]), self.typ(e.a[1])
            return "double" if "double" in (a, b) else "float" if "float" in (a, b) else a if a != "lit" else b
        if e.k == "un":
            return self.typ(e.a[0]) if e.v in "-~" else "BOOL" if e.v == "!" else ""
        if e.k == "call":
            return e.t or {"sin": "double", "cos": "double", "acosf": "float", "cpvlengthsq": "float", "rand": "int"}.get(e.a[0].v, "")
        if e.k == "mem" and e.v[0] == "->":
            return self.typ(N("id", v=e.v[1]))
        if e.k == "mem":
            return "float" if e.v[1] in ("x", "y", "width", "height") else e.t or ""
        if e.k == "idx":
            t = e.t or self.typ(e.a[0])
            return {"[": {"f": "float", "d": "double", "c": "char", "i": "int"}.get(re.sub(r"^\[\d+", "", t)[:1], "")}.get(t[:1], t)
        if e.k == "?":
            return self.typ(e.a[1])
        return e.t or ""

    def chain(self):
        c = self.cls
        while c:
            yield c
            c = self.parent.get(c)

    def infer(self, tree):
        for n in walk(tree):
            if n.k == "id" and n.t == "wantfloat" and n.v in self.vars and self.vars[n.v] in ("undefined4", "char*", "int", "void*"):
                self.vars[n.v] = "float"
            if n.k == "=" and n.a[0].k == "id" and n.a[0].v in self.vars:
                v, t = n.a[0].v, self.typ(n.a[1])
                if self.vars[v] in ("undefined4", "char*") and t in ("float", "id", "double"):
                    self.vars[v] = t
                if self.vars[v] in ("char*", "undefined*") and n.a[1].k == "num":
                    self.vars[v] = "int"
                if self.vars[v] in ("ID", "void*", "id") and t in ("int", "float", "char"):
                    self.vars[v] = t
            if n.k == "=" and self.typ(n.a[0]) == "float":
                r = n.a[1]
                if r.k == "cast" and r.v in ("char*", "undefined4", "ID", "int") and r.a[0].k == "num":
                    r = r.a[0]
                if r.k == "num" and "." not in r.v and num(r.v) != 0 and num(r.v) > 0xFFFF:
                    n.a[1] = self.want(r, "f")

    # ---- structure
    def simplify(self, n):
        out = []
        for c in n.a:
            if not isinstance(c, N):
                continue
            self.simplify(c)
            if c.k == "expr" and c.a[0].k == "nop":
                continue
            if c.k == "block" and c.v == "splice" and n.k == "block":
                out += c.a
                continue
            if c.k == "expr" and c.a[0].k == "=" and c.a[0].a[0].k == "mem" and c.a[0].a[0].v[1] in ("super_class", "receiver"):
                continue
            out.append(c)
        if n.k == "block":
            n.a = out

    def count(self, n, v):
        return sum(1 for x in walk(n) if x.k == "id" and x.v == v)

    def first_eval(self, stmt, v):
        """Is v read before anything with an effect runs in this statement?"""
        for x in self.order(stmt):
            if x.k == "id" and x.v == v:
                return True
            if x.k in ("msg", "call"):
                return False
        return False

    def order(self, n):
        """Nodes in evaluation order (operands before the operation)."""
        kids = n.a[:1] if n.k in ("if", "switch") else [] if n.k in ("while", "do", "for") else n.a
        if n.k == "=" and n.a[0].k == "id":
            kids = n.a[1:]
        for c in kids:
            if isinstance(c, N):
                yield from self.order(c)
        yield n

    # liveness of locals over the statement tree, gotos included
    def reads(self, n):
        """Locals read by an expression."""
        if n.k == "id":
            return {n.v} if n.v in self.vars else set()
        out = set()
        for i, c in enumerate(n.a):
            if n.k == "=" and i == 0 and c.k == "id":
                continue
            out |= self.reads(c)
        return out

    def analyse(self, tree):
        """Sets self.after[id(stmt)]: locals live after each statement."""
        self.after, self.labels = collections.defaultdict(lambda: set(self.vars)), {}
        self.brk = {}
        for _ in range(40):
            before = dict(self.labels)
            self.live(tree, set(), None, None)
            if self.labels == before:
                break

    def live(self, n, out, brk, cont):
        self.after[id(n)] = set(out)
        k = n.k
        if k in ("block", "body"):
            for c in reversed(n.a):
                out = self.live(c, out, brk, cont)
            return out
        if k == "expr":
            e = n.a[0]
            if e.k == "=" and e.a[0].k == "id":
                return out - {e.a[0].v} | self.reads(e)
            return out | self.reads(e)
        if k == "if":
            r = self.live(n.a[1], out, brk, cont) | (self.live(n.a[2], out, brk, cont) if len(n.a) > 2 else out)
            return r | self.reads(n.a[0])
        if k in ("while", "do"):
            cond, body = (n.a[0], n.a[1]) if k == "while" else (n.a[1], n.a[0])
            head = self.reads(cond) | out
            for _ in range(8):
                b = self.live(body, head, out, head)
                new = head | b
                if new == head:
                    break
                head = new
            return head if k == "while" else self.live(body, head, out, head)
        if k == "for":
            head = self.reads(n.a[0]) | out
            for _ in range(8):
                step = self.live(n.a[1], head, None, None)
                new = head | self.live(n.a[2], step, out, step)
                if new == head:
                    break
                head = new
            return head
        if k == "switch":
            entry, cur, default = set(), set(out), False
            for c in reversed(n.a[1].a):
                if c.k in ("case", "default"):
                    entry |= cur
                    default |= c.k == "default"
                    self.after[id(c)] = set(cur)
                else:
                    cur = self.live(c, cur, out, cont)
            return entry | (set() if default else out) | self.reads(n.a[0])
        if k == "label":
            self.labels[n.v] = set(out)
            return out
        if k == "goto":
            return set(self.labels.get(n.v, ()))
        if k in ("break", "continue"):
            self.brk[id(n)] = set((brk if k == "break" else cont) or ())
        if k == "break":
            return set(brk or ())
        if k == "continue":
            return set(cont or ())
        if k == "return":
            return self.reads(n.a[0]) if n.a else set()
        return out

    def target(self, s):
        """The local a statement assigns, or None."""
        if s.k == "expr" and s.a[0].k == "=" and s.a[0].a[0].k == "id" and s.a[0].a[0].v in self.vars:
            return s.a[0].a[0].v
        return None

    def inline(self, tree):
        """Fold `t = X; use(t)` into use(X), and constants into every use, when t is not needed again."""
        changed = True
        while changed:
            changed = False
            self.analyse(tree)
            for b in [b for b in walk(tree) if b.k == "block"]:
                i = 0
                while i < len(b.a) - 1:
                    s, u = b.a[i], b.a[i + 1]
                    v = self.target(s)
                    if not v or self.vars[v].endswith("]"):
                        i += 1
                        continue
                    x = s.a[0].a[1]
                    if x.k in ("num", "at", "raw") or x.k == "cast" and x.a[0].k == "num" or x.k == "un" and x.v == "&" and x.a[0].k in ("glob", "mem"):
                        # a constant: every use up to the next assignment, if nothing else reads it
                        j, uses = i + 1, []
                        while j < len(b.a):
                            q = b.a[j]
                            uses.append(q)
                            if self.target(q) == v or q.k in ("return", "goto", "break", "continue"):
                                break
                            j += 1
                        else:
                            j -= 1
                        last = b.a[j]
                        plain = not any(self.assigns(q, v) for q in uses if self.target(q) != v) and \
                            not any(y.k in ("label", "case", "default") for q in uses for y in walk(q) if q.k in ("label", "case", "default"))
                        ends = self.target(last) == v or last.k in ("return",) or v not in self.after[id(last)] and last.k not in ("goto", "break", "continue") \
                            or last.k in ("goto", "break", "continue") and v not in self.jump(last)
                        if plain and ends and not any(q.k in ("goto", "break", "continue") and v in self.jump(q) for w in uses for q in walk(w)):
                            for q in uses:
                                while self.replace(q, v, copy.deepcopy(x), self.target(q) == v):
                                    pass
                                if x.k == "un":
                                    self.fields(q)
                            del b.a[i]
                            changed = True
                            break
                    redefined = self.target(u) == v
                    n = self.count(u, v) - redefined
                    if u.k in ("expr", "if", "switch", "return") and n == 1 and (redefined or v not in self.after[id(u)]) \
                            and not (u.k in ("if", "switch") and self.jumps_live(u, v)) and self.first_eval(u, v):
                        self.replace(u, v, x, redefined)
                        del b.a[i]
                        changed = True
                        break
                    if n == 0 and (v not in self.after[id(s)]) and x.k not in ("msg", "call"):
                        del b.a[i]
                        changed = True
                        break
                    i += 1

    def fields(self, n):
        for i, c in enumerate(n.a):
            self.fields(c)
            if c.k == "idx" and (g := self.field(c.a[0], c.a[1], 4)):
                n.a[i] = g
            elif c.k == "un" and c.v == "*" and c.a[0].k == "un" and c.a[0].v == "&":
                n.a[i] = c.a[0].a[0]

    def jump(self, q):
        """Locals live where a jump lands (breaks: approximated by the statement's own result)."""
        if q.k == "goto":
            return self.labels.get(q.v, set())
        return self.brk.get(id(q), set(self.vars))

    def jumps_live(self, u, v):
        return any(q.k == "goto" and v in self.jump(q) for q in walk(u))

    def assigns(self, n, v):
        return any(q.k == "=" and q.a[0].k == "id" and q.a[0].v == v for q in walk(n))

    # control flow: copy short shared tails back to where they came from
    def untail(self, tree, limit=9):
        for _ in range(200):
            places = {}
            for b in walk(tree):
                if b.k == "block":
                    for i, c in enumerate(b.a):
                        if c.k == "label":
                            places[c.v] = (b, i)
            owner = {}
            for b in walk(tree):
                if b.k == "switch":
                    for c in b.a[1].a:
                        for x in walk(c):
                            owner.setdefault(id(x), [])
                            owner[id(x)].append(b)
            done = False
            for b in [b for b in walk(tree) if b.k == "block"]:
                for i, g in enumerate(b.a):
                    if g.k != "goto" or g.v not in places:
                        continue
                    lb, li = places[g.v]
                    tail = []
                    for c in lb.a[li + 1:]:
                        if c.k == "label":
                            continue
                        tail.append(c)
                        if c.k in ("goto", "return", "break", "continue"):
                            break
                    ended = tail and tail[-1].k in ("goto", "return") or \
                        tail and tail[-1].k == "break" and owner.get(id(g)) and owner.get(id(tail[-1])) and owner[id(g)][-1] is owner[id(tail[-1])][-1]
                    if not tail and lb is tree or lb is tree and not ended and tail and tail[-1].k not in ("break", "continue"):
                        tail.append(N("return"))
                        ended = True
                    size = sum(1 for c in tail for x in walk(c) if x.k in ("expr", "if", "switch"))
                    if ended and size <= limit and not any(x.k == "label" for c in tail for x in walk(c)) \
                            and (tail[-1].k != "goto" or tail[-1].v != g.v):
                        b.a[i:i + 1] = [copy.deepcopy(c) for c in tail]
                        done = True
                        break
                if done:
                    break
            if not done:
                break
        used = {g.v for g in walk(tree) if g.k == "goto"}
        for b in walk(tree):
            if b.k == "block":
                b.a = [c for c in b.a if not (c.k == "label" and c.v not in used)]
                for i, c in enumerate(b.a):  # code after a jump that nothing reaches any more
                    if c.k in ("goto", "return", "break", "continue"):
                        j = i + 1
                        while j < len(b.a) and b.a[j].k not in ("label", "case", "default"):
                            j += 1
                        del b.a[i + 1:j]

    def unbreak(self, tree):
        """switch cases that set locals and break into statements using them: copy those statements into the cases."""
        for b in walk(tree):
            if b.k != "block":
                continue
            for i, sw in enumerate(b.a):
                if sw.k != "switch":
                    continue
                j, tail = i + 1, []
                local = {self.target(c) for c in sw.a[1].a} - {None}
                while j < len(b.a) and b.a[j].k == "expr" and len(tail) < 4:
                    tail.append(b.a[j])
                    j += 1
                if not tail or not any(self.reads(c) & local for c in tail) or not (j < len(b.a) and b.a[j].k == "label" or j == len(b.a)):
                    continue
                new, body = [], sw.a[1].a
                for c in body:
                    if c.k == "break":
                        new += [copy.deepcopy(t) for t in tail]
                    new.append(c)
                if body and body[-1].k not in ("break", "goto", "return"):
                    new += [copy.deepcopy(t) for t in tail]
                sw.a[1].a = new
                del b.a[i + 1:j]
                end = b.a[i + 1].v if i + 1 < len(b.a) and b.a[i + 1].k == "label" else None
                for q in new:
                    if q.k == "goto" and q.v == end:
                        q.k, q.v = "break", None

    def group_cases(self, tree):
        for sw in walk(tree):
            if sw.k == "switch":
                out, cur = [], None
                for c in sw.a[1].a:
                    if c.k in ("case", "default"):
                        out.append(c)
                        cur = None
                    else:
                        if cur is None:
                            cur = N("body")
                            out.append(cur)
                        cur.a.append(c)
                sw.a[1].a = out

    KIND = {"Sprite": ("Sprite *", "sprite"), "Scene": ("Scene *", "scene"), "NSString": ("NSString *", "name"),
            "Animation": ("id ", "animation"), "Animate": ("id ", "animate"), "RepeatForever": ("id ", "action"),
            "Repeat": ("id ", "action"), "MenuItemImage": ("MenuItemImage *", "item"), "Menu": ("Menu *", "menu"),
            "Sequence": ("id ", "action"), "MoveTo": ("id ", "action"), "Label": ("Label *", "label"),
            "Director": ("Director *", "director")}

    def names(self, tree):
        """Give each value a local of its own, declared where it is first set, when it never leaves its block."""
        self.analyse(tree)
        fixed = set(self.vars)
        for b in [b for b in walk(tree) if b.k in ("block", "body")]:
            declared = {}
            for i, s in enumerate(b.a):
                v = self.target(s)
                if not v or self.vars[v].endswith("]") or v in self.params or v in ("self_00", "this"):
                    continue
                j = i + 1
                while j < len(b.a) and self.target(b.a[j]) != v:
                    j += 1
                region = b.a[i + 1:j]
                tail = b.a[j] if j < len(b.a) else None
                if tail is None and (region and v in self.after[id(region[-1])] or not region) or \
                        any(self.assigns(q, v) for q in region) or \
                        any(q.k in ("label",) for r in region for q in walk(r)) or \
                        any(q.k in ("goto", "break", "continue") and v in (self.labels.get(q.v, set()) if q.k == "goto" else self.after[id(q)] if False else set())
                            for r in region for q in walk(r)):
                    continue
                x = s.a[0].a[1]
                ty, nm = self.name_for(x, self.vars[v])
                base, k = nm, 2
                while nm in declared and declared[nm] != ty or nm in fixed or nm in self.ivar_names() \
                        or nm in declared and any(self.count(q, nm) for q in b.a[i:]) and False \
                        or any(self.count(q, nm) for q in region + ([tail] if tail is not None else [])):
                    nm, k = f"{base}{k}", k + 1
                for q in region:
                    self.rename(q, v, nm)
                if tail is not None:
                    self.rename(tail.a[0].a[1], v, nm) if tail.a[0].a[1].k != "id" else setattr(tail.a[0].a[1], "v", nm if tail.a[0].a[1].v == v else tail.a[0].a[1].v)
                s.a[0].a[0] = N("id", v=nm, t=ty.strip())
                self.extra[nm] = ty.strip().replace(" ", "")
                if nm not in declared:
                    declared[nm] = ty
                    s.k, s.v = "decl", ty

    def ivar_names(self):
        return {r["name"] for c in self.chain() for r in self.ivars.get(c, [])}

    def rename(self, n, v, nm):
        for q in walk(n):
            if q.k == "id" and q.v == v:
                q.v = nm

    def name_for(self, x, t):
        if x.k == "msg":
            r, sel = x.a[0], x.v
            if r.k == "class" and r.v in self.KIND:
                return self.KIND[r.v]
            if sel == "getChildByTag:":
                return "CocosNode *", "node"
            if x.t == "id":
                return "id ", {"camera": "camera", "UTF8String": "path"}.get(sel, "object")
        t = self.typ(x) if self.typ(x) in ("float", "double", "int") else t
        if t in ("lit",):
            t = "float"
        if t == "float":
            return "float ", "f"
        if t == "double":
            return "double ", "d"
        if t in ("id", "ID", "void*") or t.endswith("*") and t.rstrip("*") in self.classes:
            return "id ", "object"
        if t in ("CGPoint", "CGPoint_conflict"):
            return "CGPoint ", "pos"
        if t in ("int", "uint", "undefined4"):
            return "int ", "n"
        if t == "FILE*":
            return "FILE *", "f"
        return self.decl(t, "").rstrip() + " ", "v"

    def halves(self, tree):
        """`local_34 = [... convertCoordinate:]; ... local_34, fStack_30` -> one CGPoint used as .x and .y"""
        for n in list(walk(tree)):
            if n.k == "=" and n.a[1].k == "msg" and n.a[1].t in ("CGPoint", "CGSize"):
                l = n.a[0]
                l = l.a[0] if l.k == "un" and l.v == "*" else l
                m = re.fullmatch(r"(?:local|auStack|afStack)_([0-9a-f]+)", l.v or "") if l.k == "id" else None
                if not m:
                    continue
                nxt = int(m[1], 16) - 4
                a, b = ("x", "y") if n.a[1].t == "CGPoint" else ("width", "height")
                if not self.vars.get(l.v, "").startswith("CGPoint"):
                    pair = {l.v: a, f"local_{nxt:x}": b, f"fStack_{nxt:x}": b, f"uStack_{nxt:x}": b}
                    nm = "pt_" + m[1]
                    self.vars[nm] = n.a[1].t
                    for q in list(walk(tree)):
                        if q.k == "id" and q.v in pair and q is not l:
                            q.k, q.a, q.v, q.t = "mem", [N("id", v=nm)], (".", pair[q.v]), "float"
                    n.a[0] = N("id", v=nm)

    def replace(self, n, v, x, skip_target):
        for i, c in enumerate(n.a):
            if skip_target and n.k == "=" and i == 0:
                continue
            if c.k == "id" and c.v == v:
                n.a[i] = x
                return True
            if self.replace(c, v, x, skip_target):
                return True
        return False

    # ---- output
    def lit(self, v, double):
        x = float(v)
        s = repr(x) if x != int(x) or abs(x) > 1e9 else f"{x:.1f}"
        if double or (abs(x) in self.db and abs(struct.unpack("<f", struct.pack("<f", x))[0]) not in self.fl):
            return s
        return s + "f"

    def e(self, n, p=0, dbl=False):
        k = n.k
        if k == "num":
            return self.lit(n.v, dbl or n.t == "double") if "." in n.v or "e" in n.v and not n.v.startswith("0x") else str(num(n.v))
        if k in ("id", "glob", "class", "at", "str", "dat", "raw", "chr"):
            v = n.v
            if k == "id" and v in ("self_00", "this"):
                return "self"
            if k == "chr":
                h = n.v.strip("'")
                return str(int(h[2:], 16)) if h.startswith("\\x") else "0" if h == "\\0" else n.v
            return v
        if k == "mem":
            b = n.a[0]
            if b.k == "id" and b.v in self.selfs | {"self_00", "this"} and n.v[0] == "->":
                return n.v[1]
            return self.e(b, 12) + n.v[0] + n.v[1]
        if k == "idx":
            return f"{self.e(n.a[0], 12)}[{self.e(n.a[1])}]"
        if k == "un":
            if n.v == "&" and n.a[0].k == "glob" and n.a[0].v in ("gGameSaveData.nMoney", "gNewGameSaveData.nDistance", "gOptionSave.bBGM"):
                return "&" + n.a[0].v.split(".")[0]
            return self.par(n.v + self.e(n.a[0], 11, dbl), 11, p)
        if k == "cast" and n.a[0].k == "msg" and self.typ(n.a[0]) == n.v or k == "cast" and n.v == "uint" and self.typ(n.a[0]) == "BOOL":
            return self.e(n.a[0], p)
        if k == "cast":
            t = {"uint": "unsigned int", "undefined4": "int", "ID": "id"}.get(n.v, n.v)
            return self.par(f"({t})" + self.e(n.a[0], 11, n.v == "double"), 11, p)
        if k == "bin":
            q = PREC[n.v]
            z = n.a[1]
            if n.v == "&" and z.k == "num" and num(z.v) == 255 and self.typ(n.a[0]) in ("char", "BOOL"):
                return self.e(n.a[0], p)
            if n.v in ("==", "!=") and z.k == "cast" and z.a[0].k == "num" and num(z.a[0].v) == 0 and z.v.endswith("*"):
                return self.par(("!" if n.v == "==" else "") + self.e(n.a[0], 11), 11, p)
            if n.v in ("==", "!=") and (z.k == "num" and z.v in ("0", "0x0") or z.k == "chr" and z.v in ("'\\0'", "'\\x00'")) \
                    and (self.typ(n.a[0]) in ("char", "id", "BOOL") or n.a[0].k == "glob" and ".b" in n.a[0].v or
                         n.a[0].k == "id" and n.a[0].v in ("self_00", "self")):
                return self.par(("!" if n.v == "==" else "") + self.e(n.a[0], 11), 11 if n.v == "==" else 12, p)
            ta, tb = self.typ(n.a[0]), self.typ(n.a[1])
            d = dbl or "double" in (ta, tb)
            return self.par(f"{self.e(n.a[0], q, d)} {n.v} {self.e(n.a[1], q + 1, d)}", q, p)
        if k == "?":
            return self.par(f"{self.e(n.a[0], 1)} ? {self.e(n.a[1])} : {self.e(n.a[2])}", 0, p)
        if k == "=":
            l, r = n.a
            if r.k == "bin" and r.v in "+-*/" and self.e(r.a[0]) == self.e(l):
                d = self.typ(l) == "double" or self.typ(r.a[1]) == "double"
                one = r.a[1].k == "num" and r.a[1].v == "1" and r.v in "+-"
                return f"{self.e(l)}{r.v * 2}" if one else f"{self.e(l)} {r.v}= {self.e(r.a[1], 0, d)}"
            if self.typ(l) == "char" and r.k in ("num", "chr") and self.e(r) in ("0", "1"):
                return f"{self.e(l)} = {('NO', 'YES')[int(self.e(r))]}"
            return f"{self.e(l)} = {self.e(r, 0, self.typ(l) == 'double')}"
        if k == "comma":
            return f"{self.e(n.a[0])}, {self.e(n.a[1])}"
        if k == "pt":
            return f"CGPointMake({', '.join(self.e(x) for x in n.a)})"
        if k == "call":
            return f"{self.e(n.a[0])}({', '.join(self.e(x) for x in n.a[1:])})"
        if k == "msg":
            r, args = self.e(n.a[0]), [self.e(x) for x in n.a[1:]]
            if ":" not in n.v:
                return f"[{r} {n.v}]"
            names = n.v.split(":")[:-1]
            s = " ".join(f"{a}:{b}" for a, b in zip(names, args))
            return f"[{r} {s}" + "".join(", " + x for x in args[len(names):]) + "]"
        return f"<{k}>"

    @staticmethod
    def par(s, q, p):
        return f"({s})" if q < p else s

    def emit(self, n, ind, out, top=False):
        s = "    " * ind
        k = n.k
        if k == "block":
            for c in n.a:
                self.emit(c, ind, out)
        elif k == "body":
            braces = any(c.k == "decl" for c in n.a)
            if braces:
                out[-1] += " {"
            for c in n.a:
                self.emit(c, ind, out)
            if braces:
                out.append("    " * (ind - 1) + "}")
        elif k == "decl":
            l, r = n.a[0].a
            out.append(f"{s}{n.v}{l.v} = {self.e(r, 0, n.v == 'double ')};")
        elif k == "expr":
            out.append(s + self.e(n.a[0]) + ";")
        elif k == "if":
            first = True
            while True:
                out.append(s + ("if (" if first else "} else if (") + self.e(n.a[0]) + ") {")
                self.emit(n.a[1], ind + 1, out)
                first = False
                if len(n.a) < 3:
                    break
                e = n.a[2]
                if e.k == "block" and len(e.a) == 1 and e.a[0].k == "if":
                    e = e.a[0]
                if e.k == "if":
                    n = e
                    continue
                out.append(s + "} else {")
                self.emit(e, ind + 1, out)
                break
            out.append(s + "}")
        elif k == "while":
            out.append(f"{s}while ({self.e(n.a[0])}) {{")
            self.emit(n.a[1], ind + 1, out)
            out.append(s + "}")
        elif k == "for":
            out.append(f"{s}for (; {self.e(n.a[0])}; {self.e(n.a[1].a[0])}) {{")
            self.emit(n.a[2], ind + 1, out)
            out.append(s + "}")
        elif k == "do":
            out.append(s + "do {")
            self.emit(n.a[0], ind + 1, out)
            out.append(f"{s}}} while ({self.e(n.a[1])});")
        elif k == "switch":
            out.append(f"{s}switch ({self.e(n.a[0])}) {{")
            self.emit(n.a[1], ind + 1, out)
            out.append(s + "}")
        elif k in ("case", "default"):
            out.append("    " * (ind - 1) + (f"case {self.e(n.a[0])}:" if k == "case" else "default:"))
        elif k == "label":
            out.append(n.v + ":;")
        elif k == "goto":
            out.append(f"{s}goto {n.v};")
        elif k == "return":
            out.append(s + ("return " + self.e(n.a[0]) if n.a else "return") + ";")
        else:
            out.append(s + k + ";")


def main():
    d = Draft()
    text = (A / "pseudocode" / (sys.argv[1] + ".c")).read_text()
    for m in re.finditer(r"^// ([0-9A-F]{8})  (.*?)\n(.*?)(?=^// [0-9A-F]{8}  |\Z)", text, re.S | re.M):
        if len(sys.argv) > 2 and not any(x in m[2] for x in sys.argv[2:]):
            continue
        print(f"// {m[1]}")
        try:
            print(d.run(m[1], re.sub(r"^\s*/\* Function.*?\*/\s*", "", m[3], flags=re.S).strip()))
        except (SyntaxError, IndexError, KeyError) as e:
            print(f"// draft failed: {m[2]}: {type(e).__name__} {e}\n")


if __name__ == "__main__":
    main()
