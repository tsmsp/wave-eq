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
    private var cachedGain: Float = 1
    private var cachedBiquads: [Double] = []
    private var cachedVolume: Float?
    private var lastFrames: UInt32 = 0
    private var lastProgress = ProcessInfo.processInfo.systemUptime
    let key: String

    init(key: String, description: CATapDescription, output: AudioObjectID, settings: EQSettings, volume: Float, balance: Float = 0, spectrumEnabled: Bool = true, limiter: LimiterSettings = LimiterSettings(), stereo: StereoSettings = StereoSettings(), compressor: CompressorSettings = CompressorSettings(), exciter: ExciterSettings = ExciterSettings()) throws {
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
            configure(settings, volume: volume)
            setBalance(balance)
            setSpectrumEnabled(spectrumEnabled)
            setLimiter(limiter)
            setStereo(stereo)
            setCompressor(compressor,makeupAllowed: false)
            setExciter(exciter)
            try HAL.check(WaveEQInstallIO(aggregate, context, &io), "Install audio callback")
            try HAL.check(AudioDeviceStart(aggregate, io), "Start audio routing")
            started = true
        } catch {
            stop()
            throw AudioFailure.unsupported("Route \(key): \(error.localizedDescription)")
        }
    }
    func configure(_ settings: EQSettings, volume: Float) {
        guard let dsp else { return }
        let changed = cachedGainSettings != settings
        let safeVolume = min(1,max(0,volume))
        guard changed || cachedVolume != safeVolume else { return }
        if changed {
            cachedGain = SmartGain.processingGain(settings: settings,sampleRate: sampleRate)
            cachedBiquads = settings.expertBands?.flatMap { settings.enabled ? ExpertEQ.coefficients($0,sampleRate: sampleRate).values : ExpertBiquad.identity.values } ?? []
            cachedGainSettings = settings
        }
        cachedVolume = safeVolume
        if settings.expertBands != nil {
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
