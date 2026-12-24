#!/usr/bin/env python3
"""Download one build's original .ipa, verify it, and extract the executable (and optionally the app's files).

    python3 tools/fetch_originals.py <build-id> <dest-dir> [--assets]

Writes <dest>/<build-id>.ipa and <dest>/<build-id>.macho, both checked against the sha256 in target.toml. With
--assets, also the app bundle's contents to <dest>/<build-id>.app/. An already downloaded, valid .ipa is reused.
"""
import hashlib
import sys
import time
import tomllib
import urllib.parse
import urllib.request
import zipfile
from pathlib import Path, PurePosixPath

ROOT = Path(__file__).resolve().parents[1]


def sha(b):
    return hashlib.sha256(b).hexdigest()


def main():
    build_id, dest = sys.argv[1], Path(sys.argv[2])
    cfg = tomllib.loads((ROOT / "target.toml").read_text())
    build = next(b for b in cfg["build"] if b["id"] == build_id)
    dest.mkdir(parents=True, exist_ok=True)
    ipa = dest / f"{build_id}.ipa"
    if not (ipa.exists() and sha(ipa.read_bytes()) == build["ipa"]["sha256"]):
        base = cfg["originals_url"]
        req = urllib.request.Request(base + urllib.parse.quote(build["ipa"]["key"], safe=""),
                                     headers={"User-Agent": "a-christmas-santa-decomp/fetch"})
        for attempt in range(4):  # archive.org is sometimes briefly unavailable
            try:
                with urllib.request.urlopen(req, timeout=300) as r:
                    data = r.read()
                break
            except OSError as e:
                if attempt == 3:
                    raise
                print(f"retrying after {e}")
                time.sleep(15 * (attempt + 1))
        if sha(data) != build["ipa"]["sha256"]:
            sys.exit(f"sha256 mismatch for {build['ipa']['key']}: {sha(data)}")
        ipa.write_bytes(data)
    with zipfile.ZipFile(ipa) as z:
        exe = z.read(build["exe"]["member"])
        if sha(exe) != build["exe"]["sha256"]:
            sys.exit(f"sha256 mismatch for {build['exe']['member']}: {sha(exe)}")
        (dest / f"{build_id}.macho").write_bytes(exe)
        if "--assets" in sys.argv:
            top = str(PurePosixPath(build["exe"]["member"]).parent) + "/"
            for n in z.namelist():
                if not n.startswith(top) or n.endswith("/") or ".." in PurePosixPath(n).parts:
                    continue
                p = dest / f"{build_id}.app" / n[len(top):]
                p.parent.mkdir(parents=True, exist_ok=True)
                p.write_bytes(z.read(n))
    print(f"{build_id}: ipa and executable ok")


if __name__ == "__main__":
    main()
