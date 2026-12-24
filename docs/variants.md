# Faithful and enhanced builds

| | **faithful** | **enhanced** |
|---|---|---|
| Purpose | reproduces the original exactly, bugs included | the faithful code plus deliberate, documented changes |
| Source | `src/`, `include/` | those plus `enhanced/` |
| Tests | identical behaviour to the original machine code | each change does what it should, and nothing else changed |

1. `src/` contains only original behaviour. A bug is part of the original: record it and fix it in `enhanced/`.
2. `records/patches.tsv` lists every change: id, functions, kind (`bugfix`, `security`, `modernize`, `feature`),
   description, test.
3. Change verified faithful code wherever possible, so a fix can't be confused with a decompilation error.
4. The enhanced build target, its tests and its CI step are added with the first change.
