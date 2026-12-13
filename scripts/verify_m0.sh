#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
source scripts/env.sh
mkdir -p .build/logs
python3 -B scripts/test_audit.py
cargo test --offline --locked --workspace -- --nocapture
scripts/check_budget.sh
cargo build --offline --locked -p parley-ffi
xcrun swiftc -module-cache-path "$CLANG_MODULE_CACHE_PATH" -warnings-as-errors -I include ios/App/Bridge.swift tests/BridgeSmoke.swift \
  target/debug/libparley_ffi.a -o .build/bridge-smoke
.build/bridge-smoke
xcrun swiftc -module-cache-path "$CLANG_MODULE_CACHE_PATH" -warnings-as-errors -I include ios/App/{Bridge,Records}.swift tests/PhoneFlow.swift target/debug/libparley_ffi.a -o .build/phone-flow
.build/phone-flow
scripts/build_xcframework.sh
(cd ios && xcodegen generate)
log=".build/logs/simulator-$(date -u +%Y%m%dT%H%M%S)-$$.log"
echo "Xcode log: $log"
xcodebuild -project ios/Parley.xcodeproj -scheme Parley -configuration Debug \
  -destination 'generic/platform=iOS Simulator' -derivedDataPath "$PWD/.build/DerivedData" \
  -disableAutomaticPackageResolution -skipPackageUpdates CODE_SIGNING_ALLOWED=NO ARCHS=arm64 \
  -jobs 2 build >"$log" 2>&1 || { tail -60 "$log"; exit 1; }
if [[ -x "$PARLEY_XC_FILTER" ]]; then "$PARLEY_XC_FILTER" < "$log"; fi
grep -E 'warning:|error:|BUILD SUCCEEDED' "$log"
app=.build/DerivedData/Build/Products/Debug-iphonesimulator/Parley.app
test -x "$app/Parley"
test -x "$app/PlugIns/ParleyShare.appex/ParleyShare"
