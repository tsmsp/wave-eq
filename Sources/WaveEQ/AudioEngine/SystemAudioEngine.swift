import Foundation
import CoreAudio
import WaveEQCore

@MainActor
final class SystemAudioEngine {
    private var routes: [AudioRoute] = []
    private var signature: Signature?
    private var balance: Float = 0
    private struct Signature: Equatable {
        let output: AudioObjectID
        let rate: Double
        let own: [AudioObjectID]
        let selected: [String: [AudioObjectID]]
    }
    func reconcile(apps: [AudioApplication], settings: EQSettings, volumes: [String: Float], master: Float) throws {
        let output = try HAL.output()
        let rate = try HAL.rate(output)
        let own = try HAL.ownObjects().sorted()
        let selected = Dictionary(uniqueKeysWithValues: apps.filter {
            (volumes[$0.id] ?? 1) < 0.999 && !$0.objects.isEmpty
        }.map { ($0.id,$0.objects) })
        let next = Signature(output: output, rate: rate, own: own, selected: selected)
        if next == signature {
            for route in routes { try route.checkHealth() }
            apply(settings, volumes: volumes, master: master)
            return
        }
        stop()
        try HAL.validateOutput(output)
        do {
            // Each app appears in exactly one channel. Other apps and system sounds use the global route.
            let excluded = Array(Set(own + selected.values.flatMap { $0 })).sorted()
            let global = CATapDescription(stereoGlobalTapButExcludeProcesses: excluded)
            routes.append(try AudioRoute(key: "__global", description: global, output: output,
                                         settings: settings, volume: master))
            for (key, objects) in selected.sorted(by: { $0.key < $1.key }) {
                let description = CATapDescription(stereoMixdownOfProcesses: objects)
                routes.append(try AudioRoute(key: key, description: description, output: output,
                                             settings: settings, volume: master*(volumes[key] ?? 1)))
            }
            for route in routes { route.setBalance(balance) }
            signature = next
        } catch {
            stop()
            throw error
        }
    }
    func apply(_ settings: EQSettings, volumes: [String: Float], master: Float) {
        for route in routes {
            route.configure(settings, volume: master*(route.key == "__global" ? 1 : (volumes[route.key] ?? 1)))
        }
    }
    func setBalance(_ value: Float) {
        balance = value
        for route in routes { route.setBalance(value) }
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
    }
}
