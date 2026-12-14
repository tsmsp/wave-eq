# WaveEQ

Native macOS system audio equalizer and per-application volume mixer. SwiftUI, Core Audio and a C real-time DSP path. No drivers, third-party dependencies, backend or telemetry.

## 0.2.0 — Experimental system audio

- Global ten-band EQ, preamp, bypass, master gain and presets.
- Automatic Core Audio process discovery, per-app volume and mute.
- Private process taps and aggregate devices on the default output. Apps with custom volumes use separate channels, excluded from the global tap; every channel receives the same EQ.
- Manual enable/disable; no system default changes; attempts to tear down taps on errors.
- No file picker or local playback mode.

**Not yet verified on physical macOS audio hardware.** Supports only mono/stereo float PCM, assumes playback on the default output, and does not promise protected media, every helper-process mapping, multi-output, Bluetooth transitions or glitch-free reconfiguration. Per-app settings can rebuild routes at the next one-second refresh. No true peak limiter. Test at low volume. Do not run another system-wide audio processor simultaneously.

## Run

macOS 14.4+; Xcode / Swift 5.9 or newer compatible SDK. Use the bundled app for capture permission:

```sh
swift test
sh scripts/build-app.sh
open dist/WaveEQ.app
```

Play audio in Chrome or Music. Click Enable System Audio and grant System Audio Recording permission. If macOS asks you to relaunch, quit and reopen the app. First verify normal sound, then master gain, EQ and individual app volume. Disable System Audio or quit to restore normal playback. If audio is interrupted, disable immediately.

See docs/architecture.md. No recorded audio is stored or transmitted.
