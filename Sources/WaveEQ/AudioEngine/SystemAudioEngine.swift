import Foundation
import CoreAudio
import WaveEQCore

@MainActor
final class SystemAudioEngine {
    private var routes: [AudioRoute] = []
    private var signature: Signature?
    private var balance: Float = 0
    private var spectrumEnabled = true
    private var limiter = LimiterSettings()
    private var stereo = StereoSettings()
    private var compressor = CompressorSettings()
    private var exciter = ExciterSettings()
    private var space = AcousticSpaceSettings()
    private var echo = EchoDelaySettings()
    private var correction: HeadphoneCorrection?
    private(set) var boosterDB: Float = 0
    var canBoost: Bool {
        BoosterPolicy.available(limiterEnabled: limiter.enabled,routeCount: routes.count,
                                sharedOnly: routes.first?.key == "__global")
    }
    private struct Signature: Equatable {
        let output: AudioObjectID
        let rate: Double
        let own: [AudioObjectID]
        let selected: [String: [AudioObjectID]]
    }
    func reconcile(apps: [AudioApplication], settings: EQSettings, volumes: [String: Float], master: Float, output: AudioObjectID) throws {
        let rate = try HAL.rate(output)
        let own = try HAL.ownObjects().sorted()
        let previous = signature?.selected ?? [:]
        let candidates = Dictionary(uniqueKeysWithValues: apps.map { ($0.id,$0.objects) })
        let selected = MixerRouting.selected(candidates: candidates, active: Set(apps.filter { $0.active }.map(\.id)),
                                             previous: previous, volumes: volumes, own: Set(own))
        let next = Signature(output: output, rate: rate, own: own, selected: selected)
        if next == signature {
            let active = Set(apps.filter { $0.active }.map(\.id))
            let globalExpected = !active.subtracting(Set(selected.keys)).isEmpty
            for route in routes {
                try route.checkHealth(expectingAudio: route.key == "__global" ? globalExpected : active.contains(route.key))
            }
            apply(settings, volumes: volumes, master: master)
            return
        }
        do {
            try HAL.validateOutput(output)
            // A topology change requires explicit re-enabling of amplification.
            setBoosterDB(0)
            for route in routes { route.setCompressor(compressor,makeupAllowed: false) }
            let sameOutput = signature?.output == output && signature?.rate == rate
            if !sameOutput { stop() }
            // Remove the old global tap before changing exclusions; never overlap taps.
            // Keep unchanged dedicated routes alive so another app's volume/topology cannot restart them.
            let kept = routes.filter { $0.key != "__global" && previous[$0.key] != nil && previous[$0.key] == selected[$0.key] }
            let keptKeys = Set(kept.map(\.key))
            for route in routes.reversed() where !keptKeys.contains(route.key) { route.stop() }
            routes = kept
            let excluded = Array(Set(own + selected.values.flatMap { $0 })).sorted()
            NSLog("[WaveEQ] Routing output=%u dedicated=%d retained=%d", output, selected.count, kept.count)
            // Start the shared channel first, as in the previously validated engine.
            let global = CATapDescription(stereoGlobalTapButExcludeProcesses: excluded)
            routes.append(try AudioRoute(key: "__global", description: global, output: output,
                                         settings: settings, volume: master, balance: balance, spectrumEnabled: spectrumEnabled, limiter: limiter, stereo: stereo, compressor: compressor, exciter: exciter, correction: correction, space: space, echo: echo))
            for (key, objects) in selected.sorted(by: { $0.key < $1.key }) where !keptKeys.contains(key) {
                let description = CATapDescription(stereoMixdownOfProcesses: objects)
                routes.append(try AudioRoute(key: key, description: description, output: output,
                                             settings: settings, volume: master*(volumes[key] ?? 1),
                                             balance: balance, spectrumEnabled: spectrumEnabled, limiter: limiter, stereo: stereo, compressor: compressor, exciter: exciter, correction: correction, space: space, echo: echo))
            }
            signature = next
            applyCompressor()
            apply(settings, volumes: volumes, master: master)
        } catch {
            stop()
            throw error
        }
    }
    func apply(_ settings: EQSettings, volumes: [String: Float], master: Float) {
        for route in routes {
            route.configure(settings, volume: master*(route.key == "__global" ? 1 : (volumes[route.key] ?? 1)), correction: correction)
        }
    }
    func setCorrection(_ value: HeadphoneCorrection?) { correction = value }
    private func applyCompressor() {
        for route in routes { route.setCompressor(compressor,makeupAllowed: canBoost) }
    }
    func setEcho(_ settings: EchoDelaySettings) {
        echo=settings
        for route in routes { route.setEcho(settings) }
    }
    func setSpace(_ settings: AcousticSpaceSettings) {
        space=settings
        for route in routes { route.setSpace(settings) }
    }
    func setExciter(_ settings: ExciterSettings) {
        exciter = settings
        for route in routes { route.setExciter(settings) }
    }
    func setCompressor(_ settings: CompressorSettings) {
        compressor = settings
        applyCompressor()
    }
    func setStereo(_ settings: StereoSettings) {
        stereo = settings
        for route in routes { route.setStereo(settings) }
    }
    func setBalance(_ value: Float) {
        balance = value
        for route in routes { route.setBalance(value) }
    }
    func setBoosterDB(_ value: Float) {
        boosterDB = BoosterPolicy.effectiveDB(value,limiterEnabled: limiter.enabled,routeCount: routes.count,
                                             sharedOnly: routes.first?.key == "__global")
        for route in routes { route.setBoosterDB(boosterDB) }
    }
    func setLimiter(_ settings: LimiterSettings) {
        if !settings.enabled { setBoosterDB(0) }
        limiter = settings
        if !settings.enabled { applyCompressor() }
        for route in routes { route.setLimiter(settings) }
        if settings.enabled { applyCompressor() }
    }
    func setSpectrumEnabled(_ enabled: Bool) {
        spectrumEnabled = enabled
        for route in routes { route.setSpectrumEnabled(enabled) }
    }
    func meters() -> [String: AudioMeter] {
        Dictionary(uniqueKeysWithValues: routes.compactMap { route in
            route.meter().map { (route.key, $0) }
        })
    }
    func stop() {
        for route in routes.reversed() { route.stop() }
        routes.removeAll()
        signature = nil
        boosterDB = 0
    }
}
