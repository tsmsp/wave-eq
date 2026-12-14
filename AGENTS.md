# WaveEQ engineering rules

- Native macOS 14.2+ only; Swift/SwiftUI, Core Audio, AVFAudio and Accelerate.
- No dependencies, telemetry, privileged helpers or drivers without explicit approval.
- Do not change system defaults or mute original audio until an output path is proven.
- Real-time callbacks must not allocate, lock, log, perform I/O or call UI code.
- No audio persistence or network transmission; capture only after explicit user action.
- Prefer small testable modules; validate gain and persistence inputs.
- Run swift test and a macOS build before claiming a milestone is verified.
- Never claim system-wide support until actual audio routing has been tested.
