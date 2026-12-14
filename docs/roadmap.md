# WaveEQ product roadmap

0.3: usability and presets; system audio engine unchanged.
Next: validate persistence, manual edits, preset recall, mute restoration, simultaneous apps, routing recovery, actual latency and audio level.
0.4: hardware output selection and switching, improve conservative gain compensation, measured peak/RMS and spectrum, stable app channel lifetimes.
0.5: parametric EQ with adjustable Q/frequency/filter type, stereo balance, peak limiter and per-device profiles.
Later: headphone correction profiles, Audio Unit hosting, launch at login, keyboard shortcuts and compact menu-bar mixer.

No live spectrum, parametric EQ, hardware selector, true peak limiter or volume boost in 0.3.0. Keep capture manual until routing is stable. Basic controls group existing graphic bands; no new DSP filters.

## 0.4.0 first increment
Real post-DSP monitoring and stereo balance implemented; output device selection, gain compensation and limiter pending. Validate FFT with known tones, L/R balance, silence, mixer, CPU and routing regression on macOS. Overview is a max-of-routes envelope; individual meters only on dedicated routes. No final mix limiter claim.

## 0.4.3 output selector
Implemented compatible output discovery and session-local selection, fallback to system default, main window and menu bar controls. macOS defaults remain untouched. Validate built-in speakers, Bluetooth/USB devices, hot-unplug, switching while playing, disabled state, simultaneous Chrome/Music. No hardware verification yet.

## 0.5.0 Studio Console UI milestone
Reprioritized the visual console before additional DSP work. No engine changes. Smart Gain, Booster, Limiter and Expert EQ remain pending. Verify window fit, all controls, panel collapse, preset persistence, mixer, spectrum and output on macOS.

## 0.5.1 Smart Gain
Sample actual cascaded filter response at the route rate with conservative margin, cache per settings, show current output-rate headroom in the UI. Validate presets and steady sine against DSP; compare playback consistency on hardware. Booster and limiter still pending.

## 0.5.3 Volume Booster
Limiter-gated shared-route gain, 0 to +12 dB, smoothed, zero on topology change or stop. Independent routes cannot boost until final mix architecture is available. Expert EQ remains next. Physical validation pending.

## 0.6.0 Expert EQ
Six parametric bands, independent bank and preset storage, six filter types, computed response and Smart Gain integration. Double-precision biquads and short coefficient-transition crossfade. Validate DSP, mode switching, presets and audio regression on macOS before further features.

## 0.7.0 Stereo Enhancement
Optional width, low-frequency crossfeed and mono check with parameter smoothing, persistent settings and headroom normalization. Stereo only, no true 3D audio claim. Validate DSP and listening before subsequent effects.

## 0.8.0 Dynamics Compressor
Optional linked peak compression, hard knee, adjustable timing, gain reduction meter and conditional makeup. First Extra Effects milestone. Validate before other effects. No macOS verification yet.

## 0.8.1 Audio Exciter
Dynamics Compressor validated by user. Optional bass/air parallel harmonic synthesis, independent amounts, drive, headroom normalization and smoothing. No oversampling or true-peak guarantee. Validate harmonic generation, bypass, mute, persistence and regression on macOS. Next: device profiles and product usability review.

## 0.9.0 Device Profiles
Audio Exciter validated by user. Stable UID-keyed snapshots, explicit save/recall/update/delete and optional auto recall on actual output change. Both EQ banks and sound effects stored; global volumes and limiter unchanged; positive makeup and booster excluded. Unprofiled outputs use neutral sound when auto recall is active and the bank is nonempty. Validate same-name devices, fallback and persistence on macOS. Next: headphone correction.

## 0.9.1 Headphone Correction
Device Profiles validated by user. User-imported parametric corrections, exact UID association, separate bypass, strict input validation, 20 biquad capacity and independent headroom compensation. No measurement database bundled. Validate import, device switching and DSP regression on macOS. Next: native macOS integration and UX review.

## 0.9.2 Acoustic Spaces
Headphone Correction validation deferred. Ten algorithmic reverb presets, editable controls, global persistence, damped FDN and bounded realtime buffers. Validate listening, mute/bypass, limiter, device switching. Next: Echo & Delay, custom sound effects presets, native macOS integration, UI/UX review, release.

## 0.9.3 Echo & Delay
Acoustic Spaces validated by user. Six delay presets, editable time/feedback/mix/damping, ping-pong, bounded preallocated stereo rings, independent global persistence. Headphone Correction validation remains deferred. Next: custom sound effects presets, native macOS integration, UI/UX review and release. macOS QA pending.

## 0.9.4 Custom Sound Presets
Echo & Delay validated by user. Independent full sound snapshots, factory defaults, save/update/rename/duplicate/delete/favorites and versioned JSON interchange. Master, mixer, output and device profile bank unchanged; booster reset on recall. Existing DSP setters reused without stopping routes. macOS build and listening QA pending.

## 0.9.5 A/B comparison and FX bypass
Session-local A/B snapshots with outgoing edits retained. Global tonal FX bypass preserves routing, master, mixer, balance, limiter and saved settings. Booster resets and is unavailable during bypass. No realtime code changes; physical transition and macOS build QA pending.

## 0.9.6 Loudness Equalization
A/B and FX bypass validated by user. Optional attenuation-only source RMS leveler, -30 to -12 dBFS target, maximum 18 dB attenuation, smooth recovery, per-route processing before manual volume and effects. No automatic boost or LUFS claim. Global persistent setting independent of sound snapshots, respects FX bypass. macOS QA pending.

## 0.9.7 Bass Enhancer and Voice Clarity
Loudness validated by user. Independent 0–6 dB tonal controls, 90 Hz shelf, 300 Hz cut and 2.8 kHz presence bell. Conservative headroom, three additional biquad slots, existing coefficient crossfade, global bypass, sound snapshots and legacy preset compatibility. macOS QA pending.

## Studio Console visual refresh (0.9.7 build 25)
Feature freeze after validated Bass Enhancer and Voice Clarity. Resizable desktop workspace, category sidebar, permanent master rail, output envelope meter and refreshed physical controls. No multiband or DSP changes. Visual and macOS build QA pending.

## Spectrum visual refresh (0.9.7 build 26)
Preserve the industrial Console design system. Bars, Curve, Retro LED and six-second Waterfall render the existing 16 measured logarithmic bands. Peak hold and selected mode persisted; history is bounded and ephemeral, sampled only by a visible active view. No audio processing changes; no raw samples stored. macOS and live audio QA pending.

## Adaptive window layouts (0.9.7 build 27)
Full Studio, Compact and Mini Player share one model and one native window. Layout selection in window and menu bar, optional floating level for compact modes, per-mode frame restoration, compact analyzer using the existing selected visualization. No audio engine changes. Full-screen switching and physical macOS QA pending.

## Native preferences (0.9.7 build 28)
Adaptive layouts validated by user. Native Settings scene with General, Audio, Appearance and Shortcuts; actual SMAppService login-item status with approval/error handling, optional Dock visibility, per-layout frame preference, spectrum preferences and focused-app keyboard commands. No implicit audio startup or DSP changes. Install in Applications before registering login item. macOS compile, login approval, Dock visibility and live audio QA pending. Global shortcuts, update delivery, sleep/wake hardening and release signing remain separate.

## Branding (0.9.7 build 29)
Native preferences validated by user. Original vector-generated graphite and amber app icon, monochrome template menu bar mark, native About panel with live bundle version/build and local privacy statement. Build generates all standard iconset sizes and bundles ICNS and menu image before local signing. No external art dependencies or DSP changes. Visual and packaging QA pending.

## Stability pass (0.9.7 build 30)
Native workspace sleep/wake lifecycle releases routes synchronously before sleep and attempts one delayed resume only if previously explicitly active; manual stop cancels pending resume. Failure remains fail-open. Meter polling is active-only, uses common run-loop modes and tolerances; overview envelope cached once per changed sample. No realtime DSP changes. Branding QA, macOS build, actual sleep/wake, output transitions and CPU/memory measurements pending.

## Release packaging (0.9.7 build 31)
Local and Developer ID DMG pipelines; clean staged app build, signature validation, Applications shortcut, compressed read-only image, mounted content verification and SHA-256 checksum. Release mode requires explicit certificate and notarytool profile, notarizes/staples both app and image. Native architecture only; no universal binary claim. Physical QA, local packaging execution and commercial signing remain pending.
