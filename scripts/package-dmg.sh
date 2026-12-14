#!/bin/sh
set -eu
cd "$(dirname "$0")/.."
if [ "$(uname -s)" != Darwin ]; then echo "macOS is required." >&2; exit 1; fi
mode=${1:-local}
case "$mode" in local|release) ;; *) echo "Usage: sh scripts/package-dmg.sh [local|release]" >&2; exit 2;; esac
if [ "$mode" = release ]; then
    case "${WAVEEQ_SIGN_IDENTITY:-}" in "Developer ID Application:"*) ;; *) echo "Set WAVEEQ_SIGN_IDENTITY to a Developer ID Application certificate." >&2; exit 1;; esac
    : "${WAVEEQ_NOTARY_PROFILE:?Set the notarytool keychain profile name}"
else
    export WAVEEQ_SIGN_IDENTITY=-
fi
swift test
sh scripts/build-app.sh
version=$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' Resources/Info.plist)
build=$(/usr/libexec/PlistBuddy -c 'Print :CFBundleVersion' Resources/Info.plist)
arch=$(uname -m)
case "$arch" in arm64|x86_64) ;; *) echo "Unsupported architecture: $arch" >&2; exit 1;; esac
work=$(mktemp -d "$PWD/dist/.waveeq-dmg.XXXXXX")
trap 'rm -rf "$work"' EXIT
mkdir "$work/stage"
ditto dist/WaveEQ.app "$work/stage/WaveEQ.app"
ln -s /Applications "$work/stage/Applications"
if [ "$mode" = release ]; then
    # Notarize and staple the application itself for offline Gatekeeper validation.
    ditto -c -k --keepParent "$work/stage/WaveEQ.app" "$work/WaveEQ.zip"
    xcrun notarytool submit "$work/WaveEQ.zip" --keychain-profile "$WAVEEQ_NOTARY_PROFILE" --wait
    xcrun stapler staple "$work/stage/WaveEQ.app"
    xcrun stapler validate "$work/stage/WaveEQ.app"
    spctl --assess --type execute --verbose=2 "$work/stage/WaveEQ.app"
fi
name="WaveEQ-$version-$build-$arch-$mode.dmg"
image="$work/$name"
hdiutil create -volname WaveEQ -srcfolder "$work/stage" -format UDZO -ov "$image"
if [ "$mode" = release ]; then
    codesign --force --timestamp --sign "$WAVEEQ_SIGN_IDENTITY" "$image"
    xcrun notarytool submit "$image" --keychain-profile "$WAVEEQ_NOTARY_PROFILE" --wait
    xcrun stapler staple "$image"
    xcrun stapler validate "$image"
fi
hdiutil verify "$image"
# Confirm the image actually contains the signed app and Applications link.
mkdir "$work/mount"
hdiutil attach -readonly -nobrowse -mountpoint "$work/mount" "$image" >/dev/null
trap 'hdiutil detach "$work/mount" >/dev/null 2>&1 || true; rm -rf "$work"' EXIT
test -x "$work/mount/WaveEQ.app/Contents/MacOS/WaveEQ"
test "$(readlink "$work/mount/Applications")" = /Applications
codesign --verify --deep --strict "$work/mount/WaveEQ.app"
hdiutil detach "$work/mount" >/dev/null
trap 'rm -rf "$work"' EXIT
mv -f "$image" "dist/$name"
(cd dist && shasum -a 256 "$name" > "$name.sha256")
echo "Installer: dist/$name"
echo "Checksum: dist/$name.sha256"
if [ "$mode" = local ]; then echo "Local ad-hoc build; not notarized or intended for public distribution."; fi
