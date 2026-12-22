#!/usr/bin/env bash
# Build Quarto's browser renderer from its source archive, with one patch: it
# also reports which source range each piece of the page's text came from.
# Runs in the container of this folder's Dockerfile, through the Makefile:
#   build.sh SOURCE.tar.gz OUTPUT_DIRECTORY
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
archive=$1 output=$2
scratch=$(mktemp -d)
trap 'rm -rf -- "$scratch"' EXIT
tar -xzf "$archive" -C "$scratch" --strip-components=1

cd "$scratch"
git apply "$here/q2-text-provenance.patch"
cd crates/wasm-quarto-hub-client
# Rustup installs the toolchain Quarto names in its rust-toolchain.toml.
export CARGO_TARGET_DIR="$scratch/target"
export CC_wasm32_unknown_unknown=clang AR_wasm32_unknown_unknown=llvm-ar
export CFLAGS_wasm32_unknown_unknown="-isystem $PWD/wasm-sysroot -fno-builtin"
cargo build --locked --release --features text-provenance --target wasm32-unknown-unknown
wasm-bindgen --target web --out-dir pkg \
  "$CARGO_TARGET_DIR/wasm32-unknown-unknown/release/wasm_quarto_hub_client.wasm"

mkdir -p "$output"
install -m644 pkg/wasm_quarto_hub_client_bg.wasm "$output/quarto.wasm"
install -m644 pkg/wasm_quarto_hub_client.js "$output/quarto.js"
