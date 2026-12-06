#!/bin/bash
# Builds pdf-readaloud into PREFIX/bin and PREFIX/libexec. Used by install.sh and the Homebrew formula.
set -euo pipefail
cd "$(dirname "$0")"
prefix="${1:?usage: build.sh PREFIX}"
version=$(cat VERSION)
libexec="$prefix/libexec"
app="$libexec/PDF Read Aloud.app"

mkdir -p "$prefix/bin" "$libexec" "$app/Contents/MacOS"
swiftc -O helper/pdf-lines.swift -o "$libexec/pdf-lines"
swiftc -O -parse-as-library menu/Hotkey.swift menu/Settings.swift menu/ReadAloudMenu.swift -o "$app/Contents/MacOS/ReadAloudMenu"
cp menu/Info.plist "$app/Contents/Info.plist"
# The icon is drawn by a script, so the repo holds no binary images.
iconset=$(mktemp -d)/AppIcon.iconset
mkdir -p "$iconset" "$app/Contents/Resources"
swift menu/make-icon.swift "$iconset/icon_512x512@2x.png"
for px in 16 32 128 256 512; do
  sips -z "$px" "$px" "$iconset/icon_512x512@2x.png" --out "$iconset/icon_${px}x${px}.png" >/dev/null
  sips -z $((px * 2)) $((px * 2)) "$iconset/icon_512x512@2x.png" --out "$iconset/icon_${px}x${px}@2x.png" >/dev/null
done
iconutil -c icns "$iconset" -o "$app/Contents/Resources/AppIcon.icns"
rm -rf "$(dirname "$iconset")"
plutil -replace CFBundleShortVersionString -string "$version" "$app/Contents/Info.plist"
plutil -replace CFBundleVersion -string "$version" "$app/Contents/Info.plist"
codesign --force --sign - "$app"
cp reader/pdf-readaloud-reader.js reader/toggle.sh reader/speed.sh VERSION "$libexec/"
cp bin/pdf-readaloud "$prefix/bin/pdf-readaloud"
chmod +x "$libexec/toggle.sh" "$libexec/speed.sh" "$prefix/bin/pdf-readaloud"
echo "built pdf-readaloud $version into $prefix"
