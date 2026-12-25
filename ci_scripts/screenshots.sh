#!/usr/bin/env bash
# screenshots of the main screens in a simulator, in Spanish

set -ex -o pipefail
app_id=io.github.jqssun.btremote
mkdir -p screenshots
xcodebuild -project BTRemote.xcodeproj -scheme BTRemote -configuration Debug \
    -sdk iphonesimulator -destination "generic/platform=iOS Simulator" \
    -derivedDataPath .build/Sim CODE_SIGNING_ALLOWED=NO ONLY_ACTIVE_ARCH=YES ARCHS="$(uname -m)" build | tail -5

device=$(xcrun simctl list devices available | grep -E '^ +iPhone [0-9]+ ' | tail -1 | grep -oE '[0-9A-F-]{36}')
xcrun simctl boot "$device"
xcrun simctl bootstatus "$device" -b
xcrun simctl install "$device" .build/Sim/Build/Products/Debug-iphonesimulator/BTRemote.app

shot() {
    name=$1
    shift
    xcrun simctl terminate "$device" $app_id || true
    xcrun simctl launch "$device" $app_id -AppleLanguages "(es)" -AppleLocale es_ES "$@"
    sleep 12
    xcrun simctl io "$device" screenshot "screenshots/$name.png"
}

shot warmup
shot connect
shot hints -demoConnected YES
shot remote -demoConnected YES -hasUsedPad YES
shot typing -demoConnected YES -hasUsedPad YES -demoTyping YES
shot settings -demoConnected YES -demoPanel settings
shot teach -demoConnected YES -demoPanel teachWindow
