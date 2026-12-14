import AppKit
import SwiftUI
import UniformTypeIdentifiers
import WaveEQCore

@MainActor
final class WaveEQModel: ObservableObject {
    @Published private(set) var settings: EQSettings
    @Published private(set) var isPlaying = false
    @Published private(set) var fileName = "No audio file selected"
    @Published private(set) var message = "Local audio preview — global audio not connected."
    private let preview = FilePreviewEngine()
    private var selectedURL: URL?
    private let storageKey = "waveeq.settings.v1"

    init() {
        if let data = UserDefaults.standard.data(forKey: "waveeq.settings.v1"),
           let restored = try? JSONDecoder().decode(EQSettings.self, from: data) {
            settings = restored
        } else {
            settings = EQSettings()
        }
    }

    private func update(_ next: EQSettings) {
        settings = next
        preview.apply(next)
        if let data = try? JSONEncoder().encode(next) {
            UserDefaults.standard.set(data, forKey: storageKey)
        }
    }

    func setGain(_ value: Float, index: Int) {
        var next = settings
        next.setGain(value, at: index)
        update(next)
    }

    func setPreamp(_ value: Float) {
        var next = settings
        next.setPreamp(value)
        update(next)
    }

    func setEnabled(_ enabled: Bool) {
        var next = settings
        next.enabled = enabled
        update(next)
    }

    func selectPreset(_ preset: EQPreset) {
        update(EQSettings(gains: preset.gains, preamp: 0, enabled: settings.enabled))
    }

    func chooseFile() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.audio]
        panel.allowsMultipleSelection = false
        panel.canChooseDirectories = false
        guard panel.runModal() == .OK, let url = panel.url else { return }
        stop()
        selectedURL = url
        fileName = url.lastPathComponent
        message = "Ready. Start at low system volume."
    }

    func play() {
        guard let selectedURL else {
            message = "Choose an audio file first."
            return
        }
        do {
            try preview.play(url: selectedURL, settings: settings) { [weak self] in
                self?.isPlaying = false
                self?.message = "Playback finished."
            }
            isPlaying = true
            message = "Playing local file through WaveEQ."
        } catch {
            isPlaying = false
            message = "Playback failed: " + error.localizedDescription
        }
    }

    func stop() {
        preview.stop()
        isPlaying = false
        message = "Playback stopped."
    }
}
