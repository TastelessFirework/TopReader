#!/bin/bash
set -euo pipefail

root="$(cd "$(dirname "$0")/.." && pwd)"
cd "$root"

mode="${1:-all}"
case "$mode" in
    all) ./Scripts/build-local.sh ;;
    dmg-only) [[ -d build/TopReader.app ]] ;;
    *) echo "Usage: $0 [all|dmg-only]" >&2; exit 2 ;;
esac

version="$(/usr/libexec/PlistBuddy -c 'Print CFBundleShortVersionString' TopReader/Resources/Info.plist)"
architecture="$(lipo -archs build/TopReader.app/Contents/MacOS/TopReader)"
if [[ "$architecture" != "arm64" ]]; then
    echo "Release packaging requires arm64; found $architecture" >&2
    exit 1
fi

name="TopReader-${version}-${architecture}"
mkdir -p dist

if [[ "$mode" == "dmg-only" && ! -f "dist/${name}.zip" ]]; then
    echo "Existing ZIP required to preserve release checksums" >&2
    exit 1
fi

codesign --verify --deep --strict build/TopReader.app
if [[ ! -f build/TopReader.app/Contents/Resources/LICENSE ]]; then
    echo "Missing bundled LICENSE inside build/TopReader.app/Contents/Resources/" >&2
    exit 1
fi

staging="$(mktemp -d "$root/build/.dmg-stage.XXXXXXXX")"
trap 'rm -rf "$staging"' EXIT
ditto build/TopReader.app "$staging/TopReader.app"
ln -s /Applications "$staging/Applications"

hdiutil create -ov -volname "TopReader ${version}" -srcfolder "$staging" -format UDZO "dist/${name}.dmg"
hdiutil verify "dist/${name}.dmg"

if [[ "$mode" == "all" ]]; then
    ditto -c -k --sequesterRsrc --keepParent build/TopReader.app "dist/${name}.zip"
fi

(cd dist && shasum -a 256 "${name}.dmg" "${name}.zip" > SHA256SUMS)
echo "Packaged ${mode}: dist/${name}.dmg, dist/${name}.zip, and dist/SHA256SUMS"
