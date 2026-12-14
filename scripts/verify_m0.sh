#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
source scripts/env.sh
mkdir -p .build/logs
python3 -B scripts/test_audit.py
cargo test --offline --locked --workspace -- --nocapture
scripts/check_budget.sh
cargo build --offline --locked -p parley-ffi
cargo build --offline --locked --bins -p parley-cli
xcrun swiftc -module-cache-path "$CLANG_MODULE_CACHE_PATH" -warnings-as-errors -I include ios/App/Bridge.swift tests/BridgeSmoke.swift \
  target/debug/libparley_ffi.a -o .build/bridge-smoke
.build/bridge-smoke
xcrun swiftc -module-cache-path "$CLANG_MODULE_CACHE_PATH" -warnings-as-errors -I include ios/App/{Bridge,Records}.swift tests/PhoneFlow.swift target/debug/libparley_ffi.a -o .build/phone-flow
.build/phone-flow
xcrun swiftc -module-cache-path "$CLANG_MODULE_CACHE_PATH" -warnings-as-errors -I include ios/App/{Bridge,Records,Gateway}.swift tests/GatewayFlow.swift target/debug/libparley_ffi.a -o .build/gateway-flow
.build/gateway-flow
xcrun swiftc -module-cache-path "$CLANG_MODULE_CACHE_PATH" -warnings-as-errors -I include ios/App/*.swift tests/DeskFlow.swift \
  target/debug/libparley_ffi.a -o .build/desk-flow
.build/desk-flow
xcrun swiftc -module-cache-path "$CLANG_MODULE_CACHE_PATH" -warnings-as-errors -I include ios/App/*.swift tests/{GroupFlow,ReflectFlow}.swift \
  target/debug/libparley_ffi.a -o .build/group-flow
.build/group-flow
# Isolate generated simulator project: preserve the user's signing choices and device slice.
build=$(mktemp -d "$PWD/.build/simulator.XXXXXX")
echo "Verification project: $build"
cp -R ios/{App,App.plist,Share,Share.plist,Shared.entitlements,project.yml} "$build/"
cargo build --offline --locked --release --target aarch64-apple-ios-sim -p parley-ffi
xcodebuild -create-xcframework -library "$PWD/target/aarch64-apple-ios-sim/release/libparley_ffi.a" \
  -headers "$PWD/include" -output "$build/ParleyCore.xcframework" >"$build/xcframework.log" 2>&1
(cd "$build" && xcodegen generate)
log=".build/logs/simulator-$(date -u +%Y%m%dT%H%M%S)-$$.log"
echo "Xcode log: $log"
xcodebuild -project "$build/Parley.xcodeproj" -scheme Parley -configuration Debug \
  -destination 'generic/platform=iOS Simulator' -derivedDataPath "$build/DerivedData" \
  -disableAutomaticPackageResolution -skipPackageUpdates CODE_SIGNING_ALLOWED=NO ARCHS=arm64 \
  -jobs 2 build >"$log" 2>&1 || { tail -60 "$log"; exit 1; }
grep -E 'warning:|error:|BUILD SUCCEEDED' "$log"
app="$build"/DerivedData/Build/Products/Debug-iphonesimulator/Parley.app
test -x "$app/Parley"
test -x "$app/PlugIns/ParleyShare.appex/ParleyShare"
share="$app/PlugIns/ParleyShare.appex"
test "$(plutil -extract CFBundleDisplayName raw "$share/Info.plist")" = Parley
test "$(plutil -extract UIApplicationSceneManifest.UIApplicationSupportsMultipleScenes raw "$app/Info.plist")" = false
plutil -lint "$app/PrivacyInfo.xcprivacy" "$share/PrivacyInfo.xcprivacy"
test -s "$app/Assets.car"
! grep -Eq '(^| )warning:|(^| )error:' "$log" || exit 1
bash scripts/check_mac.sh
