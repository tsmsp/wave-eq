import AppKit
import CoreAudio
import SwiftUI
import WaveEQCore

@MainActor
final class WaveEQModel: ObservableObject {
    @Published private(set) var settings: EQSettings
    @Published private(set) var apps: [AudioApplication] = []
    @Published private(set) var volumes: [String: Float] = [:]
    @Published private(set) var master: Float = 1
    @Published private(set) var isActive = false
    @Published private(set) var outputName = "Default output"
    @Published private(set) var message = "Enable system audio to begin. No files needed."
    private let engine = SystemAudioEngine()
    private let storageKey = "waveeq.settings.v1"
    private var timer: Timer?
    init() {
        if let data = UserDefaults.standard.data(forKey: storageKey),
           let restored = try? JSONDecoder().decode(EQSettings.self, from: data) { settings = restored }
        else { settings = EQSettings() }
        if let data = UserDefaults.standard.data(forKey: "waveeq.volumes.v1"),
           let saved = try? JSONDecoder().decode([String: Float].self, from: data) {
            volumes = saved.filter { $0.value.isFinite && $0.value >= 0 && $0.value <= 1 }
        }
        refresh()
        timer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.refresh() }
        }
    }
    func refresh() {
        do {
            apps = try HAL.processes()
            let device = try HAL.output()
            outputName = (try? HAL.string(device, kAudioObjectPropertyName)) ?? "Default output"
            if isActive { try engine.reconcile(apps: apps, settings: settings, volumes: volumes, master: master) }
        } catch {
            engine.stop()
            isActive = false
            message = error.localizedDescription
        }
    }
    func start() {
        guard !isActive else { return }
        isActive = true
        message = "System audio enabled — experimental routing. Disable to restore original audio."
        refresh()
    }
    func stop() {
        engine.stop()
        isActive = false
        message = "System audio disabled. Original output restored."
    }
    private func update(_ next: EQSettings) {
        settings = next
        engine.apply(next, volumes: volumes, master: master)
        if let data = try? JSONEncoder().encode(next) { UserDefaults.standard.set(data, forKey: storageKey) }
    }
    func setGain(_ value: Float, index: Int) {
        var next = settings; next.setGain(value, at: index); update(next)
    }
    func setPreamp(_ value: Float) {
        var next = settings; next.setPreamp(value); update(next)
    }
    func setEnabled(_ enabled: Bool) {
        var next = settings; next.enabled = enabled; update(next)
    }
    func selectPreset(_ preset: EQPreset) {
        update(EQSettings(gains: preset.gains, preamp: 0, enabled: settings.enabled))
    }
    func setMaster(_ level: Float) {
        master = min(1,max(0,level))
        engine.apply(settings, volumes: volumes, master: master)
    }
    func setVolume(_ level: Float, for key: String) {
        volumes[key] = min(1,max(0,level))
        engine.apply(settings, volumes: volumes, master: master)
        // Reconcile at the next timer tick; avoid rebuilding taps for every slider event.
        if let data = try? JSONEncoder().encode(volumes) { UserDefaults.standard.set(data, forKey: "waveeq.volumes.v1") }
    }
}
