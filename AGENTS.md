# WaveEQ engineering rules

- Native macOS 14.4+ only. SwiftUI, Core Audio and C DSP, no external packages.
- Global audio and per-app mixing are the product. Do not reintroduce file playback.
- Explicit enable, no recording/persistence of samples, no telemetry.
- Do not change system default devices. Use .mutedWhenTapped, release routes on error and quit.
- Real-time callbacks must not allocate, lock, log, perform I/O or call UI code.
- Do not claim verified audio support until tested on macOS hardware. Keep unsupported output formats fail-open.
- Run swift test and a macOS build before claiming a milestone is verified.
