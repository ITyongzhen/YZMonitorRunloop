#!/bin/bash
# 启动 iOS 15+ 模拟器后执行 bash Tests/run.sh [模拟器 UDID]，依赖 Xcode 和 CocoaPods。
set -euo pipefail
cd "$(dirname "$0")/.."
root="$PWD"
work=$(mktemp -d /private/tmp/YZMonitorTests.XXXXXXXX)
trap 'rm -rf "$work"' EXIT

# 在副本中安装依赖，避免 CocoaPods 改动原工程。
cd YZMonitorRunLoopDemo
cp -R Podfile YZMonitorRunLoopDemo.xcodeproj YZMonitorRunLoopDemo "$work/"
if [[ -f Podfile.lock ]]; then cp Podfile.lock "$work/"; fi
cd "$work"
pod install --no-repo-update
arch=$(uname -m)
xcodebuild -quiet -workspace YZMonitorRunLoopDemo.xcworkspace -scheme YZMonitorRunLoopDemo \
    -configuration Debug -destination 'generic/platform=iOS Simulator' -derivedDataPath "$work/build" \
    ARCHS="$arch" IPHONEOS_DEPLOYMENT_TARGET=15.0 CODE_SIGNING_ALLOWED=NO build

src=YZMonitorRunLoopDemo/MonitorRunLoop
xcrun --sdk iphonesimulator clang -target "$arch-apple-ios15.0-simulator" -fobjc-arc -fmodules \
    -I"$src" -IPods/Headers/Public/SSZipArchive \
    "$root/Tests/MonitorTests.m" "$src"/{YZLogFile,YZAppInfoUtil,YZCallStack}.m \
    build/Build/Products/Debug-iphonesimulator/SSZipArchive/libSSZipArchive.a \
    -framework Foundation -framework UIKit -framework Security -lz -liconv -o MonitorTests
xcrun simctl spawn "${1:-booted}" "$work/MonitorTests"
