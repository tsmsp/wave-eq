import SwiftUI
import AppKit

@main
@MainActor
struct WaveEQApp: App {
    @StateObject private var model = WaveEQModel()
    var body: some Scene {
        Window("WaveEQ", id: "equalizer") {
            AdaptiveConsole(model: model)
        }
        .defaultSize(width: 1280, height: 820)
        .windowResizability(.automatic)
        MenuBarExtra("WaveEQ", systemImage: "waveform") {
            MenuControls(model: model)
        }
    }
}
struct MenuControls: View {
    @ObservedObject var model: WaveEQModel
    @Environment(\.openWindow) private var openWindow
    @AppStorage("waveeq.window.mode.v1") private var mode: ConsoleWindowMode = .full
    var body: some View {
        Text(model.isActive ? "System audio active" : "System audio off")
        Button("Open WaveEQ") {
            openWindow(id: "equalizer")
            NSApp.activate(ignoringOtherApps: true)
        }
        Menu("Window layout") {
            ForEach(ConsoleWindowMode.allCases,id: \.self) { item in
                Button((mode == item ? "✓ " : "") + item.rawValue) {
                    mode = item
                    openWindow(id: "equalizer")
                    NSApp.activate(ignoringOtherApps: true)
                }
            }
        }
        Button(model.isActive ? "Disable System Audio" : "Enable System Audio") {
            if model.isActive { model.stop() } else { model.start() }
        }
        Menu("Output Device") {
            Button((model.selectedOutputUID.isEmpty ? "✓ " : "") + "System default — " + model.defaultOutputName) {
                model.selectOutput("")
            }
            ForEach(model.outputDevices) { device in
                Button((model.selectedOutputUID == device.id ? "✓ " : "") + device.name) {
                    model.selectOutput(device.id)
                }
            }
        }
        Toggle("Equalizer Enabled", isOn: Binding(get: { model.settings.enabled }, set: { model.setEnabled($0) }))
        Button(model.master == 0 ? "Unmute Master" : "Mute Master") { model.toggleMasterMute() }
        Divider()
        Button("Quit WaveEQ") { model.stop(); NSApp.terminate(nil) }
    }
}
