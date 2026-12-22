#!/bin/bash
set -euo pipefail

root="$(cd "$(dirname "$0")/.." && pwd)"
core="$root/Packages/TopReaderCore"
output="$root/build"
mkdir -p "$output/module-cache"
export CLANG_MODULE_CACHE_PATH="$output/module-cache"

package_options=(--package-path "$core" --configuration release --only-use-versions-from-resolved-file)
if [[ "${TOPREADER_DISABLE_SWIFTPM_SANDBOX:-0}" == 1 ]]; then
    package_options+=(--disable-sandbox --manifest-cache none)
fi
products="$(swift build "${package_options[@]}" --show-bin-path)"
checkouts="$core/.build/checkouts"
if [[ ! -f "$products/libTopReaderCore.a" ]]; then
    swift build "${package_options[@]}" --product TopReaderCore
fi

xcrun swiftc -parse-as-library -target "$(uname -m)-apple-macos14.0" -swift-version 6 \
    -module-cache-path "$CLANG_MODULE_CACHE_PATH" \
    -I "$products" -I "$products/Modules" \
    -I "$checkouts/swift-cmark/src/include" -I "$checkouts/swift-cmark/extensions/include" \
    -I "$checkouts/swift-markdown/Sources/CAtomic/include" \
    "$root"/TopReader/Session/*.swift "$root/TopReader/Readers/NativeMarkdownPreview.swift" \
    "$root/TopReader/Readers/DocumentReaderViewController.swift" "$root/TopReader/Readers/ImageReaderViewController.swift" \
    "$root/Scripts/DocumentSmoke.swift" "$products/libTopReaderCore.a" -o "$output/document-smoke"
"$output/document-smoke" "$output/Samples"
