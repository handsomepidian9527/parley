#!/bin/bash
# Offline visual verification only. No iOS target membership.
set -euo pipefail
cd "$(dirname "$0")/../.."
source scripts/env.sh
export CARGO_BUILD_JOBS=2
cargo build --offline --locked -p parley-ffi
if [[ "$#" != 0 && "$1" == "--tools" ]]; then cargo build --offline --locked --bins -p parley-cli; fi
xcrun swiftc -parse-as-library -module-cache-path "$CLANG_MODULE_CACHE_PATH" -warnings-as-errors \
  -I include ios/App/*.swift tests/MacTools.swift tools/render_previews/Render.swift \
  target/debug/libparley_ffi.a -o .build/parley-render
.build/parley-render "$@"
if [[ "$#" == 0 || "$1" == "--settings" ]]; then
  .build/parley-render --reading
elif [[ "$1" == "--helpers" ]]; then
  .build/parley-render --helpers-large --reading
elif [[ "$1" == "--pair" ]]; then
  .build/parley-render --pair-large --reading
fi
