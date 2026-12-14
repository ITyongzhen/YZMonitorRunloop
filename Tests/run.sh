#!/bin/bash
# Run with an already booted iOS 15.5+ simulator. Pass its UDID if more than one is booted.
set -euo pipefail
cd "$(dirname "$0")/.."
root="$PWD"
work=$(mktemp -d /private/tmp/YZMonitorTests.XXXXXXXX)
trap 'rm -rf "$work"' EXIT
cp -R Sources LICENSE YZMonitorRunloop.podspec "$work/"
mkdir "$work/Demo"
cd YZMonitorRunLoopDemo
cp -R Podfile Podfile.lock YZMonitorRunLoopDemo.xcodeproj YZMonitorRunLoopDemo "$work/Demo/"
cd "$work/Demo"
# CocoaPods 1.17 also compares the generator version in deployment mode.
# Match only that metadata in the disposable copy. Keep all pins and checksums.
version=$(pod --version)
sed -i '' "s/^COCOAPODS: .*/COCOAPODS: $version/" Podfile.lock
pod install --deployment
arch=$(uname -m)
bundle="com.ityongzhen.YZMonitorRunloop.tests.$(uuidgen)"
xcodebuild -quiet -workspace YZMonitorRunLoopDemo.xcworkspace -scheme YZMonitorRunLoopDemo \
    -configuration Debug -destination 'generic/platform=iOS Simulator' -derivedDataPath "$work/build" \
    ARCHS="$arch" PRODUCT_BUNDLE_IDENTIFIER="$bundle" CODE_SIGNING_ALLOWED=NO build

products="$work/build/Build/Products/Debug-iphonesimulator"
src=../Sources/YZMonitorRunloop
xcrun --sdk iphonesimulator clang -target "$arch-apple-ios15.5-simulator" -fobjc-arc -fmodules \
    -I"$src" -I"$src/include" -IPods/Headers/Public "$root/Tests/MonitorTests.m" \
    "$products/YZMonitorRunloop/libYZMonitorRunloop.a" "$products/SSZipArchive/libSSZipArchive.a" \
    -framework Foundation -framework Security -lz -liconv -o MonitorTests
xcrun simctl spawn "${1:-booted}" "$PWD/MonitorTests"

if [[ "${2:-}" == "--demo" ]]; then
    device=${1:-booted}
    xcrun simctl install "$device" "$products/YZMonitorRunLoopDemo.app"
    trap 'xcrun simctl uninstall "$device" "$bundle" || true; rm -rf "$work"' EXIT
    xcrun simctl launch "$device" "$bundle" --simulate-stall
    data=$(xcrun simctl get_app_container "$device" "$bundle" data)
    log="$data/Library/Caches/Caton.log"
    for attempt in {1..60}; do
        if [[ -f "$log" ]] && grep -q 'sleepForTimeInterval' "$log"; then
            echo 'PASS demo launched and recorded the simulated stall'
            exit 0
        fi
        sleep 1
    done
    echo 'Demo failed to record the simulated stall within 60 seconds' >&2
    exit 1
fi
