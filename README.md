# WaveEQ

Native macOS audio equalizer, built with Swift, SwiftUI and Apple audio frameworks. No third-party packages, drivers, backend or telemetry.

## Current milestone — 0.1.0 audio laboratory

- Ten-band graphic equalizer, preamp, bypass, presets and local persistence.
- Real AVAudioEngine playback and EQ processing for a user-selected local audio file.
- Conservative automatic gain headroom; this is not a peak limiter.
- Window and menu-bar controls.
- **System-wide capture and processing are not implemented yet.** This build does not intercept Spotify, browsers or other applications, change the default output, or mute system audio.

## Run on macOS

Requires macOS 14.2+ and Xcode 15.2+ (or a newer compatible Swift toolchain).

```sh
swift test
swift run WaveEQ
```

Alternatively open Package.swift in Xcode, select the WaveEQ scheme and run on My Mac. For a local app bundle:

```sh
sh scripts/build-app.sh
open dist/WaveEQ.app
```

Use a local audio file you own, start at a low system volume, select a preset, and compare bypass on/off. No audio is recorded or uploaded.

## Next milestone

Validate Core Audio Process Taps with explicit user permission and no muting first. Then implement format-aware output routing, self-exclusion, bounded real-time buffering and fail-open restoration. See [architecture](docs/architecture.md).

No macOS build or physical audio test has yet been confirmed for this initial commit.
