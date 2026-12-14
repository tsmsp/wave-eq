import CoreAudio
import Foundation
import WaveEQCore
import WaveEQRealtime

/// Each private aggregate contains one tap and the physical output, sharing its clock.
final class AudioRoute {
    private var tap = AudioObjectID(0)
    private var aggregate = AudioObjectID(0)
    private var io: AudioDeviceIOProcID?
    private var dsp: OpaquePointer?
    private var started = false
    private var sampleRate = 48000.0
    private var cachedGainSettings: EQSettings?
    private var cachedCorrection: HeadphoneCorrection?
    private var cachedEnhancement = ToneEnhancement()
    private var cachedGain: Float = 1
    private var cachedBiquads: [Double] = []
    private var cachedVolume: Float?
    private var lastFrames: UInt32 = 0
    private var lastProgress = ProcessInfo.processInfo.systemUptime
    let key: String

    init(key: String, description: CATapDescription, output: AudioObjectID, settings: EQSettings, volume: Float, balance: Float = 0, spectrumEnabled: Bool = true, limiter: LimiterSettings = LimiterSettings(), stereo: StereoSettings = StereoSettings(), compressor: CompressorSettings = CompressorSettings(), exciter: ExciterSettings = ExciterSettings(), correction: HeadphoneCorrection? = nil, space: AcousticSpaceSettings = AcousticSpaceSettings(), echo: EchoDelaySettings = EchoDelaySettings(), loudness: LoudnessSettings = LoudnessSettings(), enhancement: ToneEnhancement = ToneEnhancement()) throws {
        self.key = key
        do {
            description.name = "WaveEQ " + key
            description.isPrivate = true
            description.muteBehavior = .mutedWhenTapped
            try HAL.check(AudioHardwareCreateProcessTap(description, &tap), "Create audio tap")
            let format = try HAL.read(tap, kAudioTapPropertyFormat, AudioStreamBasicDescription())
            guard HAL.floatPCM(format) else { throw AudioFailure.unsupported("Unsupported tap format.") }
            let uid = try HAL.string(output, kAudioDevicePropertyDeviceUID)
            let composition: [String: Any] = [
                kAudioAggregateDeviceNameKey: "WaveEQ " + key,
                kAudioAggregateDeviceUIDKey: UUID().uuidString,
                kAudioAggregateDeviceIsPrivateKey: true,
                kAudioAggregateDeviceIsStackedKey: false,
                kAudioAggregateDeviceMainSubDeviceKey: uid,
                kAudioAggregateDeviceSubDeviceListKey: [[kAudioSubDeviceUIDKey: uid]],
                kAudioAggregateDeviceTapListKey: [[kAudioSubTapUIDKey: description.uuid.uuidString,
                                                   kAudioSubTapDriftCompensationKey: true]],
                kAudioAggregateDeviceTapAutoStartKey: true
            ]
            try HAL.check(AudioHardwareCreateAggregateDevice(composition as CFDictionary, &aggregate), "Create private audio device")
            try HAL.validateOutput(aggregate)
            let rate = try HAL.rate(aggregate)
            guard abs(rate - (try HAL.rate(output))) < 1 else {
                throw AudioFailure.unsupported("Audio clocks do not match.")
            }
            guard let context = WaveEQDSPCreate(rate) else { throw AudioFailure.unsupported("Could not initialize audio processing.") }
            dsp = context
            sampleRate = rate
            configure(settings, volume: volume, correction: correction, enhancement: enhancement)
            setBalance(balance)
            setSpectrumEnabled(spectrumEnabled)
            setLimiter(limiter)
            setStereo(stereo)
            setCompressor(compressor,makeupAllowed: false)
            setExciter(exciter)
            setSpace(space)
            setEcho(echo)
            setLoudness(loudness)
            try HAL.check(WaveEQInstallIO(aggregate, context, &io), "Install audio callback")
            try HAL.check(AudioDeviceStart(aggregate, io), "Start audio routing")
            started = true
        } catch {
            stop()
            throw AudioFailure.unsupported("Route \(key): \(error.localizedDescription)")
        }
    }
    func configure(_ settings: EQSettings, volume: Float, correction: HeadphoneCorrection? = nil, enhancement: ToneEnhancement = ToneEnhancement()) {
        guard let dsp else { return }
        let changed = cachedGainSettings != settings || cachedCorrection != correction || cachedEnhancement != enhancement
        let safeVolume = min(1,max(0,volume))
        guard changed || cachedVolume != safeVolume else { return }
        if changed {
            cachedGain = SmartGain.processingGain(settings: settings,sampleRate: sampleRate)
            let toneBands = settings.expertBands ?? zip(EQSettings.frequencies,settings.gains).map {
                ExpertBand(frequency: Double($0.0),gain: Double($0.1))
            }
            if let correction,correction.enabled {
                let correctionFilters=correction.filters(sampleRate: sampleRate)
                let toneFilters=toneBands.map { settings.enabled ? ExpertEQ.coefficients($0,sampleRate: sampleRate) : .identity }
                // Fixed slots preserve the tone/correction ordering and support both EQ banks.
                cachedBiquads=(correctionFilters + Array(repeating: ExpertBiquad.identity,count: 10-correctionFilters.count) + toneFilters).flatMap { $0.values }
                cachedGain *= correction.processingGain(sampleRate: sampleRate)
            } else {
                cachedBiquads = settings.expertBands?.flatMap { settings.enabled ? ExpertEQ.coefficients($0,sampleRate: sampleRate).values : ExpertBiquad.identity.values } ?? []
            }
            if enhancement.active {
                // Reserve the first twenty slots for existing correction and EQ.
                if cachedBiquads.isEmpty {
                    cachedBiquads = toneBands.flatMap { settings.enabled ? ExpertEQ.coefficients($0,sampleRate: sampleRate).values : ExpertBiquad.identity.values }
                }
                while cachedBiquads.count < 100 { cachedBiquads += ExpertBiquad.identity.values }
                cachedBiquads += enhancement.bands.flatMap { ExpertEQ.coefficients($0,sampleRate: sampleRate).values }
                cachedGain *= enhancement.headroomScalar
            }
            cachedEnhancement = enhancement
            cachedGainSettings = settings
            cachedCorrection = correction
        }
        cachedVolume = safeVolume
        if settings.expertBands != nil || correction?.enabled == true || enhancement.active {
            let count = UInt32(cachedBiquads.count/5)
            cachedBiquads.withUnsafeBufferPointer {
                WaveEQDSPConfigureBiquads(dsp,$0.baseAddress,count,safeVolume*cachedGain)
            }
        } else {
            let gains = settings.enabled ? settings.gains : Array(repeating: Float(0), count: 10)
            gains.withUnsafeBufferPointer {
                WaveEQDSPConfigure(dsp,$0.baseAddress!,safeVolume*cachedGain)
            }
        }
    }
    func setLoudness(_ settings: LoudnessSettings) {
        if let dsp { WaveEQDSPSetLoudness(dsp,settings.enabled ? 1 : 0,settings.targetDB) }
    }
    func setEcho(_ settings: EchoDelaySettings) {
        let p=settings.parameters
        if let dsp { WaveEQDSPSetEcho(dsp,settings.enabled ? 1 : 0,p.time,p.feedback,p.mix,p.damping,p.pingPong ? 1 : 0) }
    }
    func setSpace(_ settings: AcousticSpaceSettings) {
        let p=settings.parameters
        if let dsp { WaveEQDSPSetSpace(dsp,settings.enabled ? 1 : 0,p.size,p.decay,p.mix,p.damping,p.preDelay) }
    }
    func setExciter(_ settings: ExciterSettings) {
        if let dsp { WaveEQDSPSetExciter(dsp,settings.enabled ? 1 : 0,settings.bass,settings.air,settings.drive) }
    }
    func setCompressor(_ settings: CompressorSettings,makeupAllowed: Bool) {
        if let dsp {
            WaveEQDSPSetCompressor(dsp,settings.enabled ? 1 : 0,settings.threshold,settings.ratio,
                                   settings.attack,settings.release,settings.effectiveMakeup(allowed: makeupAllowed))
        }
    }
    func setStereo(_ settings: StereoSettings) {
        if let dsp { WaveEQDSPSetStereo(dsp,settings.effectiveWidth,settings.effectiveCrossfeed) }
    }
    func setBoosterDB(_ db: Float) {
        if let dsp { WaveEQDSPSetBoosterDB(dsp,db) }
    }
    func setLimiter(_ settings: LimiterSettings) {
        if let dsp { WaveEQDSPSetLimiter(dsp,settings.enabled ? 1 : 0,settings.linearCeiling) }
    }
    func setSpectrumEnabled(_ enabled: Bool) {
        if let dsp { WaveEQDSPSetSpectrumEnabled(dsp, enabled ? 1 : 0) }
    }
    func setBalance(_ value: Float) {
        if let dsp { WaveEQDSPSetBalance(dsp, value) }
    }
    func meter() -> AudioMeter? {
        guard let dsp else { return nil }
        var peak: Float = 0, rms: Float = 0
        var bands = [Float](repeating: 0, count: AudioMeter.bandCount)
        let available = bands.withUnsafeMutableBufferPointer {
            WaveEQDSPReadMeter(dsp, &peak, &rms, $0.baseAddress!)
        }
        return available != 0 ? AudioMeter(peak: peak, rms: rms, bands: bands, gainReductionDB: WaveEQDSPGainReductionDB(dsp), compressorReductionDB: WaveEQDSPCompressorReductionDB(dsp)) : nil
    }
    func checkHealth(expectingAudio: Bool) throws {
        guard let dsp else { return }
        if WaveEQDSPFault(dsp) != 0 { throw AudioFailure.unsupported("Route \(key): unexpected audio buffer layout. Processing stopped to restore original audio.") }
        let frames = WaveEQDSPFrames(dsp)
        if frames != lastFrames || !expectingAudio {
            lastFrames = frames
            lastProgress = ProcessInfo.processInfo.systemUptime
        } else if ProcessInfo.processInfo.systemUptime - lastProgress > 4 {
            throw AudioFailure.unsupported("Route \(key): no audio callback while playback is active. Check System Audio Recording permission and output device.")
        }
    }
    func stop() {
        if started { _ = AudioDeviceStop(aggregate, io); started = false }
        if let io {
            _ = AudioDeviceDestroyIOProcID(aggregate, io)
            self.io = nil
        }
        if aggregate != 0 { _ = AudioHardwareDestroyAggregateDevice(aggregate); aggregate = 0 }
        if tap != 0 { _ = AudioHardwareDestroyProcessTap(tap); tap = 0 }
        if let dsp { WaveEQDSPDestroy(dsp); self.dsp = nil }
    }
    deinit { stop() }
}
