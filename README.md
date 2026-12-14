# WaveEQ

Native macOS system audio equalizer and per-application volume mixer. SwiftUI, Core Audio and a C real-time DSP path. No drivers, third-party dependencies, backend or telemetry.

## 0.9.3 — Echo & Delay

- Six presets: Slapback, Tape Echo, Digital Delay, Ping Pong, Long Echo, Dub Echo. Delay 20–1000 ms, feedback 0–80%, wet mix and damping 0–100%, stereo ping-pong option. Global persisted settings, off by default; reset restores selected preset.
- Two preallocated delay rings, bounded feedback, feedback low-pass and compensated wet level. Delay time or ping-pong changes fade wet to dry before discarding old tails. Bypass and mute invalidate history in O(1); dry path has no added buffer latency.
- Independent of Acoustic Spaces, after reverb and before balance/compressor/booster/limiter. Ping-pong injects a centered wet signal into alternating stereo repeats; mono output uses ordinary delay. Tape preset is a filtered delay, not physical tape modeling.
- Per-route processing, not final-mix protection. Added offline tests; macOS build and listening verification pending.

## 0.9.2 — Acoustic Spaces

- Ten algorithmic room presets: Small Room, Empty Room, Living Room, Studio, Concert Hall, Cathedral, Arena, Underground, Tunnel, Vintage Plate. Room size 0–100%, decay 0.2–10 s, wet mix and damping 0–100%, pre-delay 0–100 ms. Global persisted settings; off by default. Reset restores the selected preset.
- Four-line damped feedback delay network, stereo pre-delay, bounded feedback, preallocated rings, O(1) tail invalidation and wet ramp. Size/pre-delay changes fade to dry before restarting the network; bypass and mute discard the tail. Dry signal has no added buffering latency.
- After EQ/stereo/exciter, before balance, compressor, booster and limiter. Per-route processing, not a final mix or measured room impulse response. Decay display is a nominal estimate.
- Headphone Correction validation deferred at user's request. macOS build and listening tests pending.

## 0.9.1 — Headphone Correction

- Import user-supplied AutoEq-style parametric text by model/measurement name; one correction per resolved hardware UID. PK and explicit-Q LSC/HSC (LS/HS aliases), up to ten enabled filters; preamp -60…0 dB, gain ±12 dB, frequency 20–20000 Hz, Q 0.2–10. Unsupported or malformed entries are rejected, not silently clamped.
- Local storage of original text, independent enable/bypass and delete; imports disabled by default. No bundled measurements or automatic model matching. Obtain the correct model/measurement from https://autoeq.app or another trusted source.
- Twenty biquad slots allow ten correction filters plus ten tone filters (or six Expert filters). Existing tone modes and presets remain independent. Imported preamp and independent estimated headroom attenuation protect the correction cascade; no transient/final-mix guarantee.
- Correction automatically follows its exact output UID even if Device Profiles auto recall is disabled. Switching between corrected outputs can briefly interrupt playback. No changes to macOS default output.
- Tests added; macOS build/listening verification pending.

## 0.9.0 — Device Profiles

- Explicit save/update/recall/delete per stable Core Audio output UID. Auto recall on resolved output change (including system default and fallback), enabled by default. No writes to macOS device defaults.
- Saves both EQ banks and mode, balance, stereo, compressor and exciter. Master, per-app volumes, limiter and spectrum stay global; booster resets and compressor makeup is zero on recall. Profile edits never overwrite snapshots automatically.
- With auto recall and at least one saved profile, unsaved outputs receive neutral sound settings. Disabling auto recall keeps current sound. If a device UID is unavailable, do not guess or recall. Deleting a profile leaves current working settings unchanged.
- Stops old routes before automatic recall on output change; manual recall updates current routes without a routing rebuild. Profile changes persist locally. No changes to DSP or supported hardware formats.
- Offline tests added; macOS build and physical switching verification pending.

## 0.8.1 — Audio Exciter

- Optional parallel even-harmonic synthesis: Bass (nominal 40–180 Hz source), Air (1.8 kHz to min(5.5 kHz, 0.12 × sample rate) source), independent 0–100% amounts, drive 1–4×. Off by default. Air bypassed below 24 kHz.
- Band-limited source, bounded asymmetric waveshaping, DC removal and harmonic low-pass filtering. No oversampling, so aliasing is reduced rather than eliminated.
- Dry/wet headroom normalization, 20 ms parameter ramps, exact bypass at zero mix after ramp. Stereo channel independence. Applied after stereo enhancement and before balance, compressor, booster and limiter. No added buffer latency or routing changes.
- Settings persisted separately; Studio Console controls, reset and offline tests added. macOS build/listening validation pending.

## 0.8.0 — Dynamics Compressor

- Optional stereo-linked peak compressor, hard knee, threshold -60 to 0 dBFS, ratio 1:1–20:1, attack 1–100 ms, release 20–1000 ms, makeup 0–6 dB. Defaults off, -18 dBFS, 3:1, 10/150 ms, 0 dB makeup.
- Independent persisted settings, transfer curve before makeup, measured maximum-route gain reduction, 20 ms bypass ramp. After EQ/stereo/balance, before booster/limiter.
- Positive makeup only with a single shared route and enabled limiter. Saved makeup resumes when eligible; no guarantee of final-mix or hearing safety.
- No added lookahead buffering or routing changes. Offline tests added; macOS build and listening verification pending.

## 0.7.0 — Stereo Enhancement

- Optional stereo-only mid/side width (0–150%), low-frequency crossfeed (0–35%, 700 Hz one-pole difference filter), mono check, neutral reset and persistent independent settings. Off by default.
- Processing after EQ and before balance, booster and limiter; bounded parameter ramps of up to 20 ms. Widening above 100% uses 1/width headroom normalization, reducing center level. Neutral bypass is transparent after the ramp.
- Mono check is before balance; stereo effects bypass mono input/output. No additional buffering or route changes.
- This is stereo processing, not HRTF, head tracking, Dolby Atmos or multichannel spatial audio. Existing per-route limiter is not a final-mix limiter.
- Studio Console module and offline tests added; macOS build and listening verification pending.

## 0.6.0 — Expert EQ

- Six independently enabled parametric bands with Bell, Low/High Shelf, High/Low Pass and Notch. Frequency 20 Hz–20 kHz, gain ±12 dB and Q 0.2–10 where applicable. Shelves use fixed slope S=1; bands beyond 45% of the output sample rate are bypassed.
- Separate persisted graphic and expert settings/preset selections; custom presets work in both modes. Factory presets remain graphic.
- Calculated response curve uses the same double-precision coefficients supplied to DSP. Expert Smart Gain estimates cascaded response including resonant filters. Control-thread coefficient generation, bounded atomic snapshot and 10 ms filter crossfade; no routing rebuild or audio buffer allocation.
- No change to limiter/booster policy. macOS build, listening and hardware verification pending.

## 0.5.3 — Volume Booster

- Independent 0 to +12 dB digital amplification after EQ and balance, before the limiter. Bounded 20 ms gain ramp; limiter remains required.
- Starts at 0 dB, session-only; resets on route topology changes, system audio stop, or limiter bypass.
- Shared route only until the engine has a common final mix. Independent mixer routes disable boost rather than amplify separately. Existing route-level limiter does not guarantee final-mix, speaker or hearing safety.
- Studio Console knob, reset, availability message; offline tests added, macOS validation pending.

## 0.5.2 — Audio Limiter

- Stereo-linked sample-peak limiter after EQ/balance, instantaneous attack and 80 ms exponential recovery, no lookahead buffering.
- Enabled by default, adjustable -12 to 0 dBFS ceiling (default -1), persistent controls and live maximum-route gain reduction.
- Bypass keeps the original safety clamp. Per-route processing only, not a true-peak or final-mix limiter. Booster remains pending. Hardware validation pending.

## 0.5.1 — Smart Gain

- Estimate the cascaded RBJ filter response at the current output sample rate instead of summing positive band gains. Dense logarithmic sampling and a 0.5 dB margin capped by the old conservative bound.
- Cache the calculation per route/settings; never evaluate the response inside the realtime callback.
- Preamp and automatic attenuation still respect the estimated steady-state ceiling; a positive preamp may be compensated. This is not loudness normalization or a transient/final-mix limiter. Existing hard clipping protection is unchanged.
- No routing or Studio Console layout changes. Booster and limiter remain pending. Hardware validation pending.

## 0.5.0 — Studio Console

- Graphite / mineral-blue hardware-inspired SwiftUI interface, reusable rotary knobs, faders, meters, digital displays and panels.
- Persisted collapsible Mixer, Spectrum and EQ modules, replacing separate tabs. Output fixed at bottom.
- Volume, balance, preamp and Basic EQ rotary controls; drag to adjust, click value to reset. Advanced EQ and application mixer use vertical faders.
- All existing audio settings, preset controls and output routing remain connected to the original model. Preamp is not a volume booster. No fake Expert EQ, spatial audio or effects controls.
- UI-only milestone; Smart Gain, Booster, Limiter, Expert EQ and effects remain pending. Physical and visual validation pending.

## 0.4.3 — Output device selection

- Select a compatible connected output in the main window or menu bar. System default follows macOS; explicit selection changes WaveEQ's processed audio destination only, never the macOS default.
- Device discovery uses live HAL identifiers and excludes aggregate/virtual devices. Mono/stereo float PCM only; actual hardware compatibility still requires testing.
- A disconnected or failed explicit output falls back to the system default when possible, with a visible warning. Selection is session-only; launch follows system default. When processing is off, original system audio remains unchanged.
- Switching outputs rebuilds routes and may briefly interrupt playback. Smart Gain, Booster and Limiter remain pending.

## 0.4.2 — Activation regression mitigation

- Restore shared-first routing. Allocate separate routes only for custom volumes, then retain them while the process exists.
- Idle routes do not trigger the no-progress watchdog; active routes and all layout faults still fail open.
- Route-specific Core Audio errors in the footer and system log. No audio samples logged.
- Physical validation pending. Use Mixer Reset all while disabled to start with only the shared route.

## 0.4.1 — Balance, spectrum and mixer stability

- Balance has a visible center mark, clickable center reset and a ±6% center detent.
- Persistent spectrum switch pauses sample capture and FFT; peak/RMS remain available in the mixer.
- Active apps are assigned independent routes up to eight, with custom-volume apps prioritized. Keep existing routes while their audio processes exist; retain unchanged dedicated routes during topology changes. Ordinary volume edits do not rebuild already allocated channels.
- Remaining apps share the global channel. Concurrent aggregate-device behavior on physical hardware still requires validation; this is a mitigation for route churn, not proof of a fix for every mixer conflict.

## 0.4.0 — Audio monitoring and balance

- Real post-DSP peak/RMS and 16-band mono FFT spectrum; analysis runs outside the device callback.
- Stereo balance with smoothed transitions and persisted setting. Mono outputs ignore balance.
- Per-route meters; apps at default volume use the shared channel, not fabricated individual readings. Overview displays maximum measured channel values, not final hardware mix.
- No audio is recorded to disk or transmitted. Two bounded in-memory analysis blocks per route.
- Output selection, improved gain compensation, booster and limiter remain follow-up work. Routing topology and current gain/clamp policy unchanged.

## 0.3.1 — Portrait layout

- Default window content size 432 × 768 points (9:16), adjustable width 420–500 points and height.
- Master volume and Equalizer/Mixer tabs remain visible while the selected panel scrolls.
- Compact controls and ten-band EQ preserved. No audio engine changes.

## 0.3.0 — Product experience (experimental audio routing)

- Separate equalizer and mixer panels, Basic grouped controls and Advanced ten-band EQ.
- Thirteen factory presets, selected preset indicator, save/delete personal presets, persisted selection.
- Master volume persistence, mute/unmute restores previous level, app icons and reset controls.
- Graph displays band settings, not a measured response or live spectrum.
- Audio routing and DSP unchanged from 0.2.0. New UI and persistence require macOS validation.

### System audio foundation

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
