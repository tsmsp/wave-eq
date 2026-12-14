import SwiftUI
import AppKit

@main
@MainActor
struct WaveEQApp: App {
    @StateObject private var model = WaveEQModel()
    @StateObject private var preferences = NativePreferences()
    var body: some Scene {
        Window("WaveEQ", id: "equalizer") {
            AdaptiveConsole(model: model)
                .onAppear { preferences.applyDockPolicy() }
        }
        .defaultSize(width: 1280, height: 820)
        .windowResizability(.automatic)
        .commands {
            CommandGroup(replacing: .appInfo) {
                Button("About WaveEQ") { WaveEQBrand.showAbout() }
            }
            CommandMenu("Audio") {
                Button("Toggle System Audio") { if model.isActive { model.stop() } else { model.start() } }
                    .keyboardShortcut("e",modifiers: [.command,.option])
                Button("Toggle Mute") { model.toggleMasterMute() }
                    .keyboardShortcut("m",modifiers: [.command,.option])
                Button("Toggle FX Bypass") { model.setEffectsBypassed(!model.effectsBypassed) }
                    .keyboardShortcut("b",modifiers: [.command,.option])
            }
        }
        Settings {
            WaveEQPreferencesView(model: model,preferences: preferences)
        }
        MenuBarExtra {
            MenuControls(model: model)
                .onAppear { preferences.applyDockPolicy() }
        } label: {
            Image(nsImage: WaveEQBrand.menuImage)
                .accessibilityLabel("WaveEQ")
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
        Toggle("FX Bypass",isOn: Binding(get: { model.effectsBypassed },set: { model.setEffectsBypassed($0) }))
        Divider()
        SettingsLink { Text("Settings…") }
        Button("About WaveEQ") { WaveEQBrand.showAbout() }
        Button("Quit WaveEQ") { model.stop(); NSApp.terminate(nil) }
    }
}
