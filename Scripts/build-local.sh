#!/bin/bash
set -euo pipefail

root="$(cd "$(dirname "$0")/.." && pwd)"
core="$root/Packages/TopReaderCore"
output="$root/build"
resources="$root/TopReader/Resources"
target="$(uname -m)-apple-macos14.0"
mkdir -p "$output/module-cache"
export CLANG_MODULE_CACHE_PATH="$output/module-cache"

package_options=(--package-path "$core" --configuration release --only-use-versions-from-resolved-file)
if [[ "${TOPREADER_DISABLE_SWIFTPM_SANDBOX:-0}" == 1 ]]; then
    package_options+=(--disable-sandbox --manifest-cache none)
fi
swift build "${package_options[@]}" --product TopReaderCore
products="$(swift build "${package_options[@]}" --show-bin-path)"
checkouts="$core/.build/checkouts"

stage="$(mktemp -d "$output/.app-stage.XXXXXXXX")"
trap 'rm -rf "$stage"' EXIT
app="$stage/TopReader.app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
cp "$resources/Info.plist" "$app/Contents/"
cp "$resources/TopReader.icns" "$app/Contents/Resources/"
if [[ -f "$root/LICENSE" ]]; then
    cp "$root/LICENSE" "$app/Contents/Resources/LICENSE"
fi

xcrun swiftc -sdk "$(xcrun --sdk macosx --show-sdk-path)" -target "$target" -swift-version 6 -O     -module-cache-path "$CLANG_MODULE_CACHE_PATH"     -I "$products" -I "$products/Modules"     -I "$checkouts/swift-cmark/src/include"     -I "$checkouts/swift-cmark/extensions/include"     -I "$checkouts/swift-markdown/Sources/CAtomic/include"     "$root"/TopReader/{App,Readers,Session,Window}/*.swift     "$products/libTopReaderCore.a" -o "$app/Contents/MacOS/TopReader"

codesign --force --sign - --entitlements "$resources/TopReader.entitlements" "$app"
codesign --verify --strict "$app"

if [[ -e "$output/TopReader.app" ]]; then
    mv "$output/TopReader.app" "$stage/previous"
fi
if ! mv "$app" "$output/TopReader.app"; then
    if [[ -d "$stage/previous" ]]; then mv "$stage/previous" "$output/TopReader.app"; fi
    exit 1
fi
printf '%s\n' "$output/TopReader.app"
