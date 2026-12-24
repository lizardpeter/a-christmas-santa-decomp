#!/bin/sh
# Builds the browser version into dist/. Needs the wasm32-unknown-unknown target, and wasm-bindgen-cli of the version in
# Cargo.lock. Any web server can serve dist/; it holds nothing of the original game.
set -e
cd "$(dirname "$0")"
cargo build --release --lib --target wasm32-unknown-unknown
rm -rf dist
wasm-bindgen --target web --no-typescript --out-name santa --out-dir dist target/wasm32-unknown-unknown/release/santa.wasm
cp web/index.html assets/VarelaRound-OFL.txt dist/
ls -l dist
