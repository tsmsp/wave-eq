#!/bin/sh
set -eu
cd "$(dirname "$0")/.."
if [ "$(uname -s)" != Darwin ]; then echo "macOS is required." >&2; exit 1; fi
identity=${WAVEEQ_SIGN_IDENTITY:--}
case "$identity" in -|"Developer ID Application:"*) ;; *) echo "Use a Developer ID Application identity or '-'." >&2; exit 1;; esac
swift build -c release
bin_dir=$(swift build -c release --show-bin-path)
mkdir -p dist
work=$(mktemp -d "$PWD/dist/.waveeq-build.XXXXXX")
trap 'rm -rf "$work"' EXIT
app="$work/WaveEQ.app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources" "$work/art"
swift scripts/generate-brand.swift "$work/art"
iconutil -c icns "$work/art/WaveEQ.iconset" -o "$app/Contents/Resources/WaveEQ.icns"
cp "$work/art/WaveEQMenu.png" "$app/Contents/Resources/WaveEQMenu.png"
cp "$bin_dir/WaveEQ" "$app/Contents/MacOS/WaveEQ"
cp Resources/Info.plist "$app/Contents/Info.plist"
plutil -lint "$app/Contents/Info.plist"
if [ "$identity" = "-" ]; then
    codesign --force --sign - "$app"
else
    codesign --force --options runtime --timestamp --sign "$identity" "$app"
fi
codesign --verify --deep --strict --verbose=2 "$app"
# Publish only a successfully built and verified bundle; avoid stale files.
if [ -e dist/WaveEQ.app ]; then mv dist/WaveEQ.app "$work/previous.app"; fi
if ! mv "$app" dist/WaveEQ.app; then
    if [ -e "$work/previous.app" ]; then mv "$work/previous.app" dist/WaveEQ.app; fi
    exit 1
fi
echo "Built dist/WaveEQ.app (identity: $identity)"
