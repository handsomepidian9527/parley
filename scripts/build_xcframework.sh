#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
source scripts/env.sh
sim=aarch64-apple-ios-sim
targets=("$sim")
if [[ "${PARLEY_DEVICE:-0}" == 1 ]]; then targets+=(aarch64-apple-ios); fi
args=()
for arch in "${targets[@]}"; do
  cargo build --offline --locked --release --target "$arch" -p parley-ffi
  args+=(-library "$CARGO_TARGET_DIR/$arch/release/libparley_ffi.a" -headers "$PWD/include")
done
temp=$(mktemp -d "$TMPDIR/xc.XXXXXXXX")
out=ParleyCore.xcframework
xcodebuild -create-xcframework "${args[@]}" -output "$temp/$out"
plutil -lint "$temp/$out/Info.plist"
if [[ -e "ios/$out" ]]; then mv "ios/$out" "$temp/previous"; fi
mv "$temp/$out" ios/
