# Faithful and enhanced builds

| | **faithful** | **enhanced** |
|---|---|---|
| Purpose | reproduces the original exactly, bugs included | the same game for today's computers, with deliberate, documented changes |
| Source | `src/`, `include/` (Objective-C++) | `enhanced/` (Rust, wgpu), ported from `src/` |
| Runs on | nothing by itself: it is compiled for the original's CPU and tested | Windows, Linux and browsers; macOS should work but is untested |
| Tests | identical behaviour to the original machine code | the physics give the original's results bit for bit; each change does what it should |

1. `src/` contains only original behaviour. A bug is part of the original: record it and fix it in `enhanced/`.
2. `records/patches.tsv` lists every change: id, functions, kind (`bugfix`, `security`, `modernize`, `feature`,
   `robustness`), description, tests.
3. Port from `src/`, not from the pseudocode, so a change can't be confused with a decompilation error.
4. What decides a flight stays the original's: `enhanced/src/sim.rs` with a step of one tick must reproduce the vectors that
   `tests/differential/vectors.py` records from the original's machine code.
