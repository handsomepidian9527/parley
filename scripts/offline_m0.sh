#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
source scripts/env.sh
python3 -B scripts/test_audit.py -v
python3 -B -c 'import sys; sys.path.insert(0,"scripts"); import audit; audit.lines()'
plutil -lint ios/Shared.entitlements ios/Share.plist
ruby -ryaml -e 's=YAML.safe_load(File.read("ios/project.yml")); abort unless s["targets"].keys.sort == %w[Parley ParleyShare]'
xcrun swift-format lint --strict --recursive ios tests
xcrun clang-format --dry-run --Werror include/parley_ffi.h tests/bridge_double.c
sdk=$(xcrun --sdk iphonesimulator --show-sdk-path)
opts=(-module-cache-path "$CLANG_MODULE_CACHE_PATH" -sdk "$sdk" -target arm64-apple-ios17.0-simulator -parse-as-library -warnings-as-errors -whole-module-optimization -emit-object)
xcrun swiftc "${opts[@]}" -module-name Parley -I include ios/App/*.swift -o .build/Parley.o
xcrun swiftc "${opts[@]}" -module-name ParleyShare -application-extension ios/Share/*.swift -o .build/ParleyShare.o
for obj in .build/Parley{,Share}.o; do xcrun vtool -show-build "$obj" | grep 'platform IOSSIMULATOR'; done
xcrun nm -u .build/Parley.o | grep 'parley_'
xcrun clang -I include -Wall -Wextra -Werror -c tests/bridge_double.c -o .build/bridge-double.o
xcrun swiftc -warnings-as-errors -I include ios/App/Bridge.swift tests/BridgeSmoke.swift .build/bridge-double.o -o .build/swift-with-double
.build/swift-with-double
echo "Partial M0 only. Host C double and unlinked simulator objects. Rust and Xcode project not tested."
