# Working in a-christmas-santa-decomp

Decompilation of A Christmas Santa (iPhone OS, ARMv6, Objective-C++). Read this before changing anything.

The structure and method come from `lizardpeter/black-ops-3-decomp` and the repos before it. This repo owns its own copy
of the tools and adapts them; there is no shared toolkit.

## The one rule: generated vs authored

| Kind | Where | Who writes it |
|---|---|---|
| **Generated** | `analysis/`, `STATUS.md` | Only the scripts in `tools/`. Never hand-edit. |
| **Authored** | `src/`, `include/`, `enhanced/`, `tests/`, `docs/`, `records/` | People and agents. |

If a generated file is wrong, fix the script that wrote it and re-run. Don't patch the output.

## Layout

```
target.toml          builds (sha256 and source of each original), project id
analysis/<build>/    GENERATED per build
  macho/               functions, classes, instance variables, methods and globals from the executable's own records
  functions.tsv        every function: address, size, names, source file, bytes hash, decompile status
  ghidra/              Ghidra exports (functions, call graph, symbols, strings, types.h) + saved project (split tar)
  pseudocode/<file>.c  Ghidra decompiler output, one file per original source file
  disasm/<file>.asm    disassembly, same grouping
  match/               comparison with the target build
  logs/                pipeline logs
analysis/graph/      GENERATED graph import set
records/             AUTHORED small facts
  functions.tsv        status of each reconstructed function
  bugs.tsv             everything worth fixing, for the enhanced build
  patches.tsv          every change in enhanced/
  unreachable.tsv      original instructions no input can run, with the reason (docs/verification.md)
src/ include/        AUTHORED faithful reconstruction, mirroring the original source tree
enhanced/            AUTHORED enhanced build: a Rust port of src/ drawn with wgpu (enhanced/README.md)
tests/differential/  runs original and reconstruction side by side (docs/verification.md)
docs/<topic>.md      method notes and findings. Topic names, never dates.
tools/               macho/ (read the originals), ghidra/, match/, graph/, build_recon.py, fetch_originals.py, ...
```

Folder and file names describe *what*, never *when*. Dates belong in commit messages.

## What to reconstruct

`Classes/` and `main.m`: the game. cocos2d and CocosDenshion are published libraries and OpenFeint is a dead online
service; they are analysed but not reconstructed (docs/libraries.md).

## Faithful and enhanced

`src/` is the **faithful** decomp: original behaviour, bugs included. Never fix a bug there: record it in
`records/bugs.tsv` and fix it in `enhanced/`, with a row in `records/patches.tsv`. The enhanced build is written in Rust; its
physics are checked against the original's machine code. See docs/variants.md.

`records/bugs.tsv` holds anything in the original that should be fixed or improved, not only outright bugs. Columns: id
(`B` + 4 digits), build, va, function, source, kind (`security`, `crash`, `hang`, `logic`, `ub`, `robustness`, `limit`,
`precision`, `performance`, `quality`), priority (`high`, `medium`, `low`), description, evidence, enhanced (`planned`,
`fixed <patch id>`, or `keep`).

## Addresses

Virtual addresses as in the executable, 8 upper-case hex digits without `0x` (`00004A90`). Every tool uses that form.
Each reconstructed function has its address in a comment above it.

## Function status ladder

`located -> named -> typed -> decompiled -> compiles -> matches -> integrated`

The originals have symbols, so every function starts at `named` or `typed`. `matches` needs a passing differential
test; CI fails if a record claims more than the tests show. `integrated` means linked into a runnable game.
`STATUS.md` and the graph are computed from `records/functions.tsv`. Don't track progress anywhere else.

## Reconstructing a function

1. Read `analysis/iOS_1_1_1/pseudocode/Classes/<file>.c`, and the disassembly for float/double order and widths.
   `tools/recon/draft.py` gives a rough Objective-C draft to start from.
2. Write it in `src/Classes/<file>` in address order. Code the original repeats may go in a `static` helper or
   `src/Classes/Drawing.h`; the test still covers the whole method. Declare what it calls in `include/` with the original's types
   (`analysis/iOS_1_1_1/macho/classes.h`).
3. `python3 tools/build_recon.py && python3 tests/differential/run.py -k <name>`. If coverage stays below 100%, add
   ranges for the variables that steer the missing branches to `tests/differential/cases.py`.
4. Add the row to `records/functions.tsv`, file anything worth fixing in `records/bugs.tsv`, then run
   `python3 tools/status.py && python3 tools/graph/sync.py` and commit the result.

## Graph

Graph `re_santa` is **derived**. `tools/graph/sync.py` writes an import set to `analysis/graph/`, loaded with the Graph DB
`bulk_import_file` tool (import folder `santa/`). Never write ad-hoc Cypher to it. It holds no code text.

## Originals

The .ipa files are never committed. `tools/fetch_originals.py` downloads them from the address in `target.toml` and checks
their sha256. Developer home-folder paths in the originals are stripped from everything generated.
