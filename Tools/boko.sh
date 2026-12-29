#!/bin/zsh
set -eu
cd "${0:A:h:h}"
rev=0ca66cb7152c398244e992f947f63c35a373d695
repo="${BOKO_CHECKOUT:?Set BOKO_CHECKOUT to a checkout of zacharydenton/boko with PR 43 fetched}"
out="$PWD/.build/engine"
mkdir -p "$out"
git -C "$repo" archive --format=tar.gz --prefix="boko-$rev/" "$rev" > "$out/source.tar.gz"
tar xzf "$out/source.tar.gz" -C "$out"
cd "$out/boko-$rev"
cargo build --offline --locked --release --bin boko
cp target/release/boko "$out/"
cp LICENSE tests/fixtures/math-fonts/STIX-LICENSE.txt "$out/"
