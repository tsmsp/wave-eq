# Architecture and release gates

## 0.1 — Local playback laboratory
AVAudioFile -> AVAudioPlayerNode -> AVAudioUnitEQ -> mixer -> default hardware output.
The UI and persisted settings are independent of capture. No system-wide processing in this milestone.

## 0.2 — Read-only system capture probe
Use CATapDescription and AudioHardwareCreateProcessTap on macOS 14.2+. Include NSAudioCaptureUsageDescription in the actual app bundle. Private aggregate device with the tap as input. Explicit Start and Stop; never mute or replay captured audio in the probe. Verify permission denied, silence, teardown, device changes and sample format. Do not store samples.

## 0.3 — Global audio routing
Exclude WaveEQ's own process, use bounded preallocated PCM buffers and format-aware DSP, synchronize input/output clocks, manage drift and underrun, validate physical output before switching mute behavior. On errors, disable processing and restore original audio. Measure latency and CPU, test speaker/headphone/Bluetooth changes, sleep/wake and app quit.

## 0.4 — Product UI
Improve controls, add spectrum and peak limiter, profiles per device, login item and distribution signing. No per-app volume promises before separate taps are verified.

## References
- Apple: https://developer.apple.com/documentation/coreaudio/capturing-system-audio-with-core-audio-taps
- Apple: https://developer.apple.com/documentation/avfaudio/avaudiouniteq

Use public APIs only. No audio upload or telemetry.
