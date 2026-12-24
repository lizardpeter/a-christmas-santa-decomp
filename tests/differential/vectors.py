#!/usr/bin/env python3
"""Write test vectors for the physics of the enhanced build, from the original's machine code.

    python3 tests/differential/vectors.py

Runs methods of the original on generated inputs, as run.py does, and writes the variables the flight uses before and
after each call to enhanced/tests/physics.tsv. enhanced/tests/physics.rs requires the Rust simulation to turn each
"before" into the same "after", bit for bit. The vectors hold numbers only, nothing of the original's code or data.
"""
import csv
import random
import struct

from harness import HEAP, ROOT, Machine, f32, split_types, words
from run import BUILD, cases, clean, read_tsv, value

FIELDS = {
    "speed_limit": "fGameSpeedLimit", "acceleration": "fGameAcceleration", "air": "fGameAir", "rocket_power": "fRoketPower",
    "basis": "fGameAcceleratedBasis", "gravity": "fGameGravity", "speed": "fGameSpeed", "best_speed": "fGameBestSpeed",
    "angle": "fGameAngle", "height": "fGameHeight", "best_height": "fGameBestHeight", "distance": "fGameDistance",
    "time": "fGameFlyTime", "fuel": "fRoketRemainingOil", "crash": "fCrashAcceleration", "control_power": "fControlPower",
    "view": "pSantaView", "world": "pWorldXY", "old": "pSantaWorld", "left": "bControlLeft", "right": "bControlRight",
    "rocket": "bControlRoket", "flying": "bSantaFly", "mode": "nGameMode", "drop": "nGameDropType",
}
# method -> what it is called in the vectors, number of inputs, fixed or steered variables
METHODS = {
    "SantaFlyLoop": ("fly", 600, {"bSantaFly": (1,), "fGameHeight": cases.near(0, 0, 0, 5, 50), "fGameBestHeight": cases.near(5, 50)}),
    "GameTimer:": ("steer", 300, {"fGameAngle": lambda rng: max(-90.0, min(90.0, cases.near(-90, 0, 90)(rng))), "fControlPower": lambda rng: max(0.0, cases.near(0, 2, 10)(rng)),
                                  "fGameSpeed": cases.near(90, 300), "fGameSpeedLimit": (90.0, 170.0, 300.0),
                                  "fRoketRemainingOil": (0.0, 0.5, 1.0, 40.0), "fRoketPower": (0.0, 5.0, 10.0)}),
    "ControlAcceleration": ("power", 60, {"bSantaFly": (1,), "fControlPower": cases.near(0, 2, 10)}),
    "GameMainLoop": ("follow", 500, {"nGameMode": (3, 4), "nGameDropType": (0,), "bSantaFlyImg": (0,),
                                     "fGameHeight": cases.near(0, 1, 2, 3, 50, spread=0.5), "pSantaView": cases.near(100, 150, 200),
                                     "pSantaWorld": cases.near(100, 200, 300, 5000), "pWorldXY": cases.near(0, 100, 4800),
                                     "fGameSpeed": cases.near(0, 100, 300), "fGameAngle": cases.near(-90, 0, 90)}),
}


def main():
    m = Machine(BUILD, [], cases.REPLIES)
    base = ROOT / "analysis" / BUILD / "macho"
    parents = {r["class"]: (r["superclass"], int(r["instance_size"])) for r in read_tsv(base / "classes.tsv")}
    own = {}
    for r in read_tsv(base / "ivars.tsv"):
        own.setdefault(r["class"], []).append((int(r["offset"]), int(r["size"]), r["name"], clean(r["type"])))
    chain, k = [], "GameLoop"
    while k in parents:
        chain, k = own.get(k, []) + chain, parents[k][0]
    where = {name: (off, size) for off, size, name, _t in chain}
    size = parents["GameLoop"][1]

    def pick(obj):
        return ["".join(f"{b:02x}" for b in reversed(obj[o:o + n])) if n <= 4 else
                ",".join(f"{v:08x}" for v in struct.unpack(f"<{n // 4}I", obj[o:o + n]))
                for o, n in (where[v] for v in FIELDS.values())]

    rows = []
    for va, meth in m.methods.items():
        if meth["class"] != "GameLoop" or meth["selector"] not in METHODS:
            continue
        name, count, steer = METHODS[meth["selector"]]
        types = split_types(meth["encoding"])
        spec = cases.COMMON | cases.VARIABLES.get(meth["selector"], {}) | steer
        for n in range(count):
            rng = random.Random(f"vectors {name} {n}")
            obj = bytearray(size)
            for off, _sz, var, t in chain:
                b = value(t, rng, spec.get(var))
                obj[off:off + len(b)] = b
            args = [HEAP, 0x30000000]
            for t in types[3:]:
                args += struct.unpack(f"<{words(t)}I", value(t, rng).ljust(4 * words(t), b"\0"))
            glob = []
            for g, fields in cases.SAVED.items():
                for i, f in enumerate(fields):
                    v = f(rng) if callable(f) else rng.choice(f)
                    glob.append((m.img.addr[g] + 4 * i, f32(v) if isinstance(v, float) else v))
            after = m.call(int(va, 16), args, bytes(obj), glob, n, words(types[0]), types[0][0] == "{")[1]
            rows.append([name, *pick(obj), *pick(after)])
    out = ROOT / "enhanced" / "tests" / "physics.tsv"
    with open(out, "w", newline="") as f:
        w = csv.writer(f, delimiter="\t", lineterminator="\n")
        w.writerow(["step", *FIELDS, *(f"{k}'" for k in FIELDS)])
        w.writerows(sorted(rows))
    print(f"{len(rows)} vectors written to {out.relative_to(ROOT)}")


if __name__ == "__main__":
    main()
