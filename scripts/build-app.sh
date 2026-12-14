#!/bin/sh
set -eu
cd "$(dirname "$0")/.."
swift build -c release
bin_dir=$(swift build -c release --show-bin-path)
app=dist/WaveEQ.app
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
art_dir=$(mktemp -d)
trap 'rm -rf "$art_dir"' EXIT
swift scripts/generate-brand.swift "$art_dir"
iconutil -c icns "$art_dir/WaveEQ.iconset" -o "$app/Contents/Resources/WaveEQ.icns"
cp "$art_dir/WaveEQMenu.png" "$app/Contents/Resources/WaveEQMenu.png"
cp "$bin_dir/WaveEQ" "$app/Contents/MacOS/WaveEQ"
cp Resources/Info.plist "$app/Contents/Info.plist"
codesign --force --sign - "$app"
echo "Built $app (local ad-hoc signature)"
