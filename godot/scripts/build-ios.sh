#!/usr/bin/env bash
# Builds the Godot frontend's extension for iPhone and iPad (arm64, iOS 17
# and later, SwiftGodot's floor) as godot/project/bin/ios/CarrierGodot.framework,
# which the iOS export embeds, and copies the content JSON into the
# project. It needs a Mac with Xcode and Swift 6.4: the Swift toolchain
# compiles against Xcode's iPhoneOS SDK, as the Mac build compiles against
# its macOS SDK.
#
# Usage: godot/scripts/build-ios.sh
set -euo pipefail

here="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
repo="$(cd "$here/.." && pwd)"

"$here/scripts/fetch-swiftgodot.sh"

sdk="$(xcrun --sdk iphoneos --show-sdk-path)"
args=(
    -c release
    --triple arm64-apple-ios17.0
    --sdk "$sdk"
    --scratch-path .build/ios
    -Xlinker -install_name -Xlinker @rpath/CarrierGodot.framework/CarrierGodot
)

cd "$here/extension"
swift build "${args[@]}"
products="$(swift build "${args[@]}" --show-bin-path)"

framework="$here/project/bin/ios/CarrierGodot.framework"
rm -rf "$framework"
mkdir -p "$framework"
cp "$products/libCarrierGodot.dylib" "$framework/CarrierGodot"
cat > "$framework/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleDevelopmentRegion</key>
    <string>en</string>
    <key>CFBundleExecutable</key>
    <string>CarrierGodot</string>
    <key>CFBundleIdentifier</key>
    <string>games.nocarrier.CarrierGodot</string>
    <key>CFBundleInfoDictionaryVersion</key>
    <string>6.0</string>
    <key>CFBundleName</key>
    <string>CarrierGodot</string>
    <key>CFBundlePackageType</key>
    <string>FMWK</string>
    <key>CFBundleShortVersionString</key>
    <string>1.0</string>
    <key>CFBundleSupportedPlatforms</key>
    <array>
        <string>iPhoneOS</string>
    </array>
    <key>CFBundleVersion</key>
    <string>1</string>
    <key>MinimumOSVersion</key>
    <string>17.0</string>
</dict>
</plist>
PLIST

mkdir -p "$here/project/content"
cp "$repo"/Sources/CarrierContent/Content/*.json "$here/project/content/"
echo "build-ios: $framework and the content are in place"
