#!/bin/bash
# Builds "Tape Buddy.app" on this Mac and opens it. Writes only into this folder.
set -euo pipefail
cd "$(dirname "$0")"
if [ "$(uname -s)" != "Darwin" ]; then echo "Bitte am Mac starten / run on a Mac."; exit 1; fi
if [ "$(sw_vers -productVersion | cut -d. -f1)" -lt 14 ]; then echo "macOS 14+ nötig / required."; exit 1; fi
if ! xcode-select -p >/dev/null 2>&1; then
  echo "Command Line Tools fehlen / missing: xcode-select --install"; xcode-select --install || true; exit 1
fi
PAGE="tape-buddy.html"; [ -f "$PAGE" ] || PAGE="../tape-buddy.html"
APP="Tape Buddy.app"
if pgrep -xq TapeBuddy; then echo "Bitte Tape Buddy zuerst beenden / please quit Tape Buddy first."; exit 1; fi
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$PAGE" "$APP/Contents/Resources/tape-buddy.html"
SET="$(mktemp -d)/icon.iconset"; mkdir -p "$SET"
for n in 16 32 128 256 512; do
  sips -z $n $n icon.png --out "$SET/icon_${n}x${n}.png" >/dev/null
  sips -z $((n*2)) $((n*2)) icon.png --out "$SET/icon_${n}x${n}@2x.png" >/dev/null
done
iconutil -c icns "$SET" -o "$APP/Contents/Resources/icon.icns" || echo "Ohne Symbol / no icon"
cat > "$APP/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleExecutable</key><string>TapeBuddy</string>
<key>CFBundleIdentifier</key><string>local.tapebuddy.app</string>
<key>CFBundleName</key><string>Tape Buddy</string>
<key>CFBundleIconFile</key><string>icon</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleShortVersionString</key><string>1.3</string>
<key>CFBundleVersion</key><string>1</string>
<key>LSMinimumSystemVersion</key><string>14.0</string>
<key>NSAppleMusicUsageDescription</key><string>Tape Buddy spielt deine Bandseiten aus Apple Music ab.</string>
<key>NSAudioCaptureUsageDescription</key><string>Nur für die Pegelanzeige: Tape Buddy misst die Lautstärke, es wird nichts gespeichert.</string>
<key>NSHighResolutionCapable</key><true/>
</dict></plist>
PLIST
echo "Baue Tape Buddy (dauert kurz) ..."
xcrun swiftc -swift-version 5 -parse-as-library -O -target "$(uname -m)-apple-macos14.0" \
  TapeBuddy.swift -o "$APP/Contents/MacOS/TapeBuddy" 2>&1 | tee build.log
codesign --force --sign - "$APP"
echo "Fertig: $(pwd)/$APP"
open "$APP"
