# Builds

| | iOS_1_1_1 (target) | iOS_1_1_0 (comparison) |
|---|---|---|
| Executable | 3,424,064 bytes, ARMv6 | 2,781,840 bytes, ARMv6 |
| App Store encryption | already removed (cryptid 0) | already removed (cryptid 0) |
| Functions with names and source files | 6,750 | 5,386 |
| Game functions | 143 | 143 |
| Classes / instance variables | 466 / 1,669 | 387 / 1,334 |
| OpenFeint | 2.4 | older |

Both are the App Store builds as archived on archive.org, with the symbol table, the compiler's STABS function records
and the Objective-C metadata intact. There are no line numbers and no local variable names. Both were built against the
iPhone OS 2.2.1 SDK, which means Apple's GCC; the exact compiler version is not recorded in the file.

## What changed between them

`tools/match/versions.py` pairs functions by source file and name and compares their code with relocated references
resolved. Of the game's 143 functions, 141 are identical:

- `-[SantaAppDelegate applicationDidFinishLaunching:]`: start-up for the newer OpenFeint.
- `-[Mainmenu init]`: now also switches background music off every time the menu opens (`records/bugs.tsv` B0001).

Everything else that differs is in the libraries, nearly all of it the OpenFeint upgrade.

## Exact byte matching

Not a goal. It would need the original compiler, and the reconstruction is meant to be built with a current one.
`matches` means identical behaviour (docs/verification.md).
