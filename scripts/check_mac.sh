#!/bin/bash
# Local-development arm64 executable with a private, opt-in foreground helper.
set -euo pipefail
cd "$(dirname "$0")/.."
source scripts/env.sh
mkdir -p target/debug
xcrun swiftc -parse-as-library -warnings-as-errors mac/MCP.swift -o target/debug/parley-mcp
cargo build --offline --locked -p parley-ffi
cargo build --offline --locked -p parley-cli --bin parley-group
if [ ! -e mac/ParleyMac.xcodeproj ]; then (cd mac && xcodegen generate); fi
b=$(mktemp -d "$PWD/.build/mac-target.XXXXXX")
log="$b/build.log"
echo "Mac log: $log"
xcodebuild -project mac/ParleyMac.xcodeproj -scheme ParleyMac -destination 'platform=macOS,arch=arm64' \
  -configuration Debug -derivedDataPath "$b" -disableAutomaticPackageResolution -skipPackageUpdates \
  CODE_SIGNING_ALLOWED=NO ARCHS=arm64 -jobs 2 build >"$log" 2>&1 || { tail -40 "$log"; exit 1; }
grep -E 'warning:|error:|BUILD SUCCEEDED' "$log"
! grep -Eq '(^| )warning:|(^| )error:' "$log" || exit 1
contents="$b/Build/Products/Debug/ParleyMac.app/Contents"
test -x "$contents/Helpers/parley-group"
test -x "$contents/MacOS/ParleyMac"
plutil -lint "$contents/Resources/PrivacyInfo.xcprivacy"

test ! -e "$contents/Helpers/fixture-group"
test ! -e "$contents/Helpers/fixture-review"
cmp "$contents/Helpers/parley-group" target/debug/parley-group
cargo build --offline --locked -p parley-cli --bin fake-claude --bin fake-agy --bin fixture-group
xcrun swiftc -module-cache-path "$CLANG_MODULE_CACHE_PATH" -warnings-as-errors -D PARLEY_MCP_LIBRARY -I include ios/App/*.swift mac/MCP.swift tests/{MacTools,R2Flow,MCPFlow,MCPHTTP}.swift target/debug/libparley_ffi.a -o .build/mac-review-check
.build/mac-review-check "$contents/Helpers/parley-group"
