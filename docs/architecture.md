# System audio architecture — experimental 0.2

The local preview was removed in favor of global Core Audio process taps.

- Global stereo tap excludes WaveEQ's audio processes and all process IDs assigned to custom-volume channels.
- Each custom app channel has a dedicated stereo process tap. Both kinds use private aggregate devices with the physical default output as clock master.
- The C IOProc uses preallocated filter state and atomic controls, with a gain ramp and ten peaking filters. No allocation, locking, logging or UI work in callbacks. A hard sample clamp is not a peak limiter; separate routes mix at the HAL.
- Main actor owns route lifecycles and reconciles process membership/default output/sample rate once per second. Route changes stop and recreate devices (possible short interruptions). Muting is limited to .mutedWhenTapped. A callback/layout watchdog stops routing on failures. Teardown releases IOProc, aggregate and tap.
- Only mono/stereo float PCM accepted. Verify output format and frame layout. Protected audio, non-default routes, aggregate devices, AirPlay/Bluetooth and helper-process attribution require device validation.
- No capture until explicit enable. No audio recording or persistence.

## QA gate
Build and run on macOS. Verify Chrome and Music separately and simultaneously; master at 50%, EQ bypass, per-app 25%, mute and restore, app restart, permission denial, Disable/Quit, default output changes. Observe CPU, latency and interruptions. If audio is lost, disable routing immediately. No production claim before tests pass.

References: https://developer.apple.com/documentation/coreaudio/capturing-system-audio-with-core-audio-taps
