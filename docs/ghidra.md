# Ghidra pipeline

`tools/ghidra/run.sh <build>` does everything for one build in a few minutes on one machine; `.github/workflows/ghidra.yml`
runs the same script and commits the result.

1. `tools/macho/extract.py` reads symbols, STABS records and Objective-C metadata into `analysis/<build>/macho/`.
2. Ghidra imports and analyses the executable.
3. `ApplyObjC.java` applies the extracted tables: missing functions, one structure per class, real method prototypes, and
   constant instance-variable offsets. Without it the output reads `*(float *)(self + *DAT_001a5bcc)`; with it,
   `self->fGameSpeed`.
4. `ExportAll.java` and `Decompile.java` export, and `publish.py` groups the output by original source file.

Notes:

- This compiler puts non-lazy pointers to a file's own symbols in `__data`, not `__nl_symbol_ptr`.
- `CGPoint` arguments are shown as two floats (`a1_0`, `a1_1`): this ABI passes structures in consecutive words, which
  Ghidra otherwise misplaces.
- `coprocessor_store`/`coprocessor_load` at the start and end of a function save and restore floating-point registers.
- Ghidra refuses project folders under a path with a leading dot, so its scratch files are in `build/`, not `.work/`.

## Drafts

`python3 tools/recon/draft.py Classes/<file> [selector ...]` turns the pseudocode into draft Objective-C: messages in
brackets, string constants, instance variable names. It is a starting point to rewrite by hand, not something to commit.
