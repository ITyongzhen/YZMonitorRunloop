#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/SwiftClient"
sdk=$(xcrun --sdk iphonesimulator --show-sdk-path)
args=(--sdk "$sdk" --triple "$(uname -m)-apple-ios15.5-simulator")
swift build "${args[@]}"
bin=$(swift build "${args[@]}" --show-bin-path)
xcrun simctl spawn "${1:-booted}" "$bin/SwiftClient"
