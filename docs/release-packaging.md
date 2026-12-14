# WaveEQ packaging

Run on macOS 14.4+ with Xcode command-line tools.

## Personal installation

```sh
sh scripts/package-dmg.sh local
```

The script runs the Swift tests, builds and ad-hoc signs the app, creates a compressed DMG and verifies its contents. Open the DMG in dist and drag WaveEQ into Applications. Quit a running instance before replacing it. The bundle identifier stays com.tsmsp.waveeq. Settings are retained; macOS may ask for audio-capture permission again.

Local mode is not notarized and is not a public distribution package. No Gatekeeper bypass is included.

## Developer ID distribution

Use a valid Developer ID Application certificate and a notarytool keychain profile created using your Apple Developer credentials. Never commit credentials. List installed identities with:

```sh
security find-identity -v -p codesigning
```

Then set the actual identity and existing profile:

```sh
export WAVEEQ_SIGN_IDENTITY="Developer ID Application: YOUR NAME (TEAMID)"
export WAVEEQ_NOTARY_PROFILE="YOUR_KEYCHAIN_PROFILE"
sh scripts/package-dmg.sh release
```

The script signs with hardened runtime, notarizes and staples the app, signs and notarizes the DMG, verifies mounted contents and produces a SHA-256 checksum. It fails if any required step fails. Test installation on a separate Mac before distribution. This build targets the current Mac architecture; universal packaging and auto-updates are not included.

## Verification

```sh
cd dist
shasum -a 256 -c WaveEQ-0.9.7-31-arm64-local.dmg.sha256
```

Use the actual filename produced by the script (x86_64 on Intel Macs). Build and hardware validation must be completed on macOS.
