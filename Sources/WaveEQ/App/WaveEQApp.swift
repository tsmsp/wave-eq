import SwiftUI
import AppKit

@main
@MainActor
struct WaveEQApp: App {
    @StateObject private var model = WaveEQModel()

    var body: some Scene {
        WindowGroup("WaveEQ", id: "equalizer") {
            EqualizerView(model: model)
                .frame(minWidth: 680, minHeight: 420)
        }
        .defaultSize(width: 780, height: 500)

        MenuBarExtra("WaveEQ", systemImage: "waveform") {
            MenuControls(model: model)
        }
    }
}

struct MenuControls: View {
    @ObservedObject var model: WaveEQModel
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        Button("Open Equalizer") {
            openWindow(id: "equalizer")
            NSApp.activate(ignoringOtherApps: true)
        }
        Toggle("Equalizer Enabled", isOn: Binding(
            get: { model.settings.enabled }, set: { model.setEnabled($0) }
        ))
        Button("Stop Preview") { model.stop() }.disabled(!model.isPlaying)
        Divider()
        Button("Quit WaveEQ") {
            model.stop()
            NSApp.terminate(nil)
        }
    }
}
