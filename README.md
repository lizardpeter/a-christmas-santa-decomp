# A Christmas Santa decomp

Reverse engineering and reconstruction of **A Christmas Santa** 1.1.1 (iPhone OS, 2009): launch Santa, fly him with wings
and rockets, and upgrade between flights.

The original ships with its full symbol table and Objective-C metadata, so every function, class and instance variable
has its real name. The game itself is 143 functions in 10 files, all reconstructed and tested; the rest of the executable is cocos2d, CocosDenshion
and the discontinued OpenFeint service.

- **[STATUS.md](STATUS.md)**: progress, generated from the records and tests
- **[AGENTS.md](AGENTS.md)**: structure and rules; read it before changing anything
- `analysis/iOS_1_1_1/pseudocode/Classes/`: Ghidra's output for the game code, with real names and types
- **[enhanced/](enhanced/README.md)**: the game in Rust and wgpu, for Windows, Linux and browsers
  ([play](https://lizardpeter.github.io/a-christmas-santa-decomp/) with your own copy of the original)
- `src/`: the faithful reconstruction, each function tested against the original's machine code

```sh
pip install unicorn==2.1.4 capstone==5.0.9     # also needs clang and binutils (c++filt)
python3 tools/fetch_originals.py iOS_1_1_1 .work/originals
python3 tools/build_recon.py
python3 tests/differential/run.py
```

The original game is not in this repository. The structure follows
[black-ops-2-decomp](https://github.com/lizardpeter/black-ops-2-decomp) and
[black-ops-3-decomp](https://github.com/lizardpeter/black-ops-3-decomp).
