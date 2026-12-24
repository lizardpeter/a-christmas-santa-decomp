#!/usr/bin/env bash
# Analyse, export and decompile one build, then publish analysis/<build>/. The CI workflow and a local run both use
# this script; the program is small enough (1.2 MB of code) that one machine does everything.
#
#   GHIDRA=/path/to/ghidra tools/ghidra/run.sh <build-id> [work-dir]
set -euo pipefail
cd "$(dirname "$0")/../.."
build=$1 work=${2:-build/ghidra/$1} heap=${HEAP:-5G}
: "${GHIDRA:?set GHIDRA to the unpacked Ghidra folder}"
[ -f ".work/originals/$build.macho" ] || python3 tools/fetch_originals.py "$build" .work/originals
rm -rf "$work"; mkdir -p "$work/proj" "$work/raw"
# Ghidra 12 names the default MAXMEM_DEFAULT; PrepAnalysis.java aborts if the heap is still small
sed -i -E "s/^#?MAXMEM(_DEFAULT)?=.*/MAXMEM\1=$heap/" "$GHIDRA/support/analyzeHeadless"
python3 tools/macho/extract.py "$build" ".work/originals/$build.macho"
"$GHIDRA/support/analyzeHeadless" "$work/proj" santa -import ".work/originals/$build.macho" \
  -scriptPath tools/ghidra -preScript PrepAnalysis.java -postScript ApplyObjC.java "analysis/$build/macho" \
  -postScript ExportAll.java "$work/raw" \
  -analysisTimeoutPerFile 3000 -log "$work/raw/analyze.log" -scriptlog "$work/raw/analyze-scripts.log" >"$work/analyze.out" 2>&1
test -s "$work/raw/functions.tsv" || { tail -50 "$work/analyze.out"; echo "Ghidra produced no export"; exit 1; }
"$GHIDRA/support/analyzeHeadless" "$work/proj" santa -process "$build.macho" -noanalysis -readOnly \
  -scriptPath tools/ghidra -postScript Decompile.java "$work/raw/decomp-0.jsonl" 0 1 90 \
  -log "$work/raw/decompile.log" -scriptlog "$work/raw/decompile-scripts.log" >"$work/decompile.out" 2>&1
test -s "$work/raw/decomp-0.jsonl" || { tail -50 "$work/decompile.out"; echo "no decompiler output"; exit 1; }
python3 tools/ghidra/publish.py "$build" "$work/raw"
# The saved project, split under GitHub's 100 MB file limit. Restore: cat project.tar.gz.part-* | tar -xz
out=analysis/$build/ghidra
rm -f "$out"/project.*
tar -C "$work/proj" -cf - . | gzip -n > "$work/project.tar.gz"
split -b 95m -d -a 2 "$work/project.tar.gz" "$out/project.tar.gz.part-"
sha256sum "$work/project.tar.gz" | cut -d' ' -f1 > "$out/project.tar.gz.sha256"
