"""Single place that turns analysis/ + records/ into the function table everything else reads.

Status ladder (see AGENTS.md):
    located -> named -> typed -> decompiled -> compiles -> matches -> integrated

The first three come from analysis/ automatically: the originals ship with their symbols. The rest come only from
records/functions.tsv.
"""
import csv
import re
import tomllib
from dataclasses import dataclass, field
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
LADDER = ["located", "named", "typed", "decompiled", "compiles", "matches", "integrated"]
csv.field_size_limit(1 << 30)


def read_tsv(path: Path):
    if not path.exists():
        return []
    with open(path, newline="") as f:
        return list(csv.DictReader(f, delimiter="\t", quoting=csv.QUOTE_NONE))


@dataclass
class Fn:
    build: str
    va: str
    size: int = 0
    name: str = ""          # demangled
    symbol: str = ""        # linker symbol: the cross-build identity
    source: str = ""        # original source file, e.g. Classes/GameLoopScene.mm
    type: str = ""
    status: str = "located"
    src: str = ""           # authored reconstruction file, once one exists
    note: str = ""
    extra: dict = field(default_factory=dict)

    @property
    def key(self) -> str:
        """Build-independent identity. The source path is needed: static C functions can share a symbol."""
        return f"{self.source}::{self.symbol}" if self.symbol else f"{self.build}:{self.va}"

    @property
    def subsystem(self) -> str:
        return self.source.split("/")[0] if "/" in self.source else (self.source and "Classes") or "_stubs"

    @property
    def is_game(self) -> bool:
        return self.subsystem == "Classes"


def config():
    return tomllib.loads((ROOT / "target.toml").read_text())


def repo_path(path: str) -> str:
    """Original absolute source path -> path inside the original project (target.toml source_roots)."""
    for root in sorted(config()["source_roots"], key=len, reverse=True):
        pat = "[^/]+".join(re.escape(x) for x in root.split("*"))
        if m := re.match(pat, path):
            return path[m.end():]
    return path


def scrub(text: str) -> str:
    """Remove the original source roots (a developer's home folder) from any text."""
    for root in sorted(config()["source_roots"], key=len, reverse=True):
        text = re.sub("[^/]+".join(re.escape(x) for x in root.split("*")), "", text)
        # the same folder inside compiler-made names of anonymous namespaces and static initialisers
        mangled = "[A-Za-z0-9]+?".join(re.escape(re.sub(r"[^A-Za-z0-9]", "_", x)) for x in root.split("*"))
        text = re.sub(mangled, "_", text)
    # Ghidra's shortened string labels
    return re.sub(r"/Users/[^/\s\"]+/|_?Users_[a-z]+_(?:De[A-Za-z0-9]*|(?=[0-9a-f]{8}\b))", "", text)


def load(build: str) -> dict[str, Fn]:
    a = ROOT / "analysis" / build
    fns: dict[str, Fn] = {}

    def get(va):
        return fns.setdefault(va, Fn(build=build, va=va))

    for r in read_tsv(a / "macho" / "functions.tsv"):
        f = get(r["va"])
        f.size = int(r["size"])
        f.name, f.symbol, f.source, f.type = r["name"], r["symbol"], r["source"], r["type"]
        f.status = "typed" if r["type"] else "named"
    for r in read_tsv(a / "functions.tsv"):  # joined Ghidra table, once the pipeline has run
        f = get(r["va"])
        f.size = f.size or int(r["size"] or 0)
        f.name = f.name or r["ghidra_name"]
        f.extra["bytes_sha256"] = r["bytes_sha256"]
        f.extra["decompile"] = r["decompile"]
    for r in read_tsv(ROOT / "records" / "functions.tsv"):
        if r["build"] != build or r["va"] not in fns:
            continue
        f = fns[r["va"]]
        if LADDER.index(r["status"]) > LADDER.index(f.status):
            f.status = r["status"]
        f.src, f.note = r.get("src", ""), r.get("note", "")
    return fns


if __name__ == "__main__":
    import sys
    # python3 tools/model.py retail-ids   -> the ids of the kind = "retail" builds, one per line (used by CI)
    if sys.argv[1:] == ["retail-ids"]:
        for b in config().get("build", []):
            if b.get("kind") == "retail":
                print(b["id"])
    else:
        sys.exit("usage: tools/model.py retail-ids")
