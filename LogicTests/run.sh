#!/usr/bin/env bash
# tests the pure logic on Linux or Mac, then looks for syntax errors in the rest of the app

set -e -o pipefail
cd "$(dirname "$0")/.."
out=$(mktemp -d)
trap 'rm -rf "$out"' EXIT

for name in PadTracker PointerTracker ScrollTracker MouseQueue ScreenSpot HIDReports; do
    sed '/^import CoreGraphics$/d' "BTRemote/$name.swift" > "$out/$name.swift"
done
cat > "$out/HIDInput.swift" <<'EOF'
import Foundation

enum HIDInput {
    static func clamp(_ value: CGFloat) -> Int8 {
        Int8(max(-127, min(127, Int(value))))
    }
}
EOF
cp LogicTests/main.swift "$out/"

find BTRemote BTHIDKit/Sources -name '*.swift' -print0 | xargs -0 -P 4 -n 8 swiftc -frontend -parse &
syntax=$!
swiftc -swift-version 6 "$out"/*.swift -o "$out/tests"
"$out/tests"
wait $syntax
echo "syntax ok"
