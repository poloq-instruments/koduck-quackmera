#!/bin/bash
# Builds build/KODUCK Quackmera.app for Apple silicon and Intel, and with --dmg also the disk image to share.
#
# Every build is a new app to macOS, so it asks for the camera and folder permissions again. To avoid that while
# working on the app, set SIGN_ID to one of your certificates (security find-identity -v -p codesigning).
# The certificate holds your name or email, so the disk image never gets it.
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
app="${APP:-$here/build/KODUCK Quackmera.app}"
id="${BUNDLE_ID:-io.github.poloq-instruments.koduck-quackmera}"
version="${VERSION:-1.0.0}"
main="${MAIN:-$here/Sources/main.swift}"
source "$here/scripts/swift-flags.sh"

pids=()
for arch in arm64 x86_64; do
  swiftc "${flags[@]}" -O -target $arch-apple-macos12.0 \
    "$here/Sources/Engine.swift" "$here/Sources/Logo.swift" "$here/Sources/Styles.swift" "$here/Sources/App.swift" "$main" -o "$work/$arch" &
  pids+=($!)
done
for pid in "${pids[@]}"; do wait "$pid"; done

mkdir "$work/icon.iconset"
icon() { # pixels, name; the letters are unreadable below 128 pixels
  local source="$here/logo/icon.png"
  [ "$1" -lt 128 ] && source="$here/logo/icon-small.png"
  sips -z "$1" "$1" "$source" --out "$work/icon.iconset/icon_$2.png" >/dev/null
}
for n in 16 32 128 256 512; do
  icon $n ${n}x${n}
  icon $((n * 2)) ${n}x${n}@2x
done

rm -rf "$app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
lipo -create "$work/arm64" "$work/x86_64" -output "$app/Contents/MacOS/KODUCK Quackmera"
strip -x "$app/Contents/MacOS/KODUCK Quackmera"
iconutil -c icns "$work/icon.iconset" -o "$app/Contents/Resources/icon.icns"
cat > "$app/Contents/Info.plist" <<PL
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleIdentifier</key><string>$id</string>
  <key>CFBundleName</key><string>KODUCK Quackmera</string>
  <key>CFBundleExecutable</key><string>KODUCK Quackmera</string>
  <key>CFBundleIconFile</key><string>icon</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleShortVersionString</key><string>$version</string>
  <key>CFBundleVersion</key><string>$version</string>
  <key>LSMinimumSystemVersion</key><string>12.0</string>
  <key>LSUIElement</key><true/>
  <key>NSHighResolutionCapable</key><true/>
  <key>NSRemovableVolumesUsageDescription</key><string>Reads new photos from the camera.</string>
  <key>NSNetworkVolumesUsageDescription</key><string>Copies photos to the folder you chose.</string>
  <key>NSDesktopFolderUsageDescription</key><string>Copies photos to the folder you chose.</string>
  <key>NSDocumentsFolderUsageDescription</key><string>Copies photos to the folder you chose.</string>
  <key>NSDownloadsFolderUsageDescription</key><string>Copies photos to the folder you chose.</string>
</dict>
</plist>
PL
codesign --force -s - "$app"

if [ "${1:-}" = "--dmg" ]; then
  mkdir "$work/dmg"
  cp -R "$app" "$work/dmg/"
  cp "$here/Read me first.txt" "$work/dmg/"
  ln -s /Applications "$work/dmg/Applications"
  hdiutil create -quiet -ov -volname "KODUCK Quackmera" -srcfolder "$work/dmg" -format UDZO "$here/build/KODUCK Quackmera.dmg"
fi

if [ -n "${SIGN_ID:-}" ]; then codesign --force -s "$SIGN_ID" "$app"; fi
