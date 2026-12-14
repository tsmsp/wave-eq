import SwiftUI
import AppKit

@main
@MainActor
struct WaveEQApp: App {
    @StateObject private var model = WaveEQModel()
    var body: some Scene {
        WindowGroup("WaveEQ", id: "equalizer") {
            EqualizerView(model: model).frame(minWidth: 720, minHeight: 540)
        }.defaultSize(width: 820, height: 720)
        MenuBarExtra("WaveEQ", systemImage: "waveform") {
            MenuControls(model: model)
        }
    }
}
struct MenuControls: View {
    @ObservedObject var model: WaveEQModel
    @Environment(\.openWindow) private var openWindow
    var body: some View {
        Button("Open WaveEQ") {
            openWindow(id: "equalizer")
            NSApp.activate(ignoringOtherApps: true)
        }
        Button(model.isActive ? "Disable System Audio" : "Enable System Audio") {
            if model.isActive { model.stop() } else { model.start() }
        }
        Toggle("Equalizer Enabled", isOn: Binding(get: { model.settings.enabled }, set: { model.setEnabled($0) }))
        Divider()
        Button("Quit WaveEQ") { model.stop(); NSApp.terminate(nil) }
    }
}
