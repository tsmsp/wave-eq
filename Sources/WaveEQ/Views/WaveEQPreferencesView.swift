import AppKit
import SwiftUI
import ServiceManagement

struct WaveEQPreferencesView: View {
    @ObservedObject var model: WaveEQModel
    @ObservedObject var preferences: NativePreferences
    @AppStorage("waveeq.window.mode.v1") private var mode: ConsoleWindowMode = .full
    @AppStorage("waveeq.window.floating.v1") private var floating = false
    @AppStorage("waveeq.window.rememberFrame.v1") private var rememberFrame = true
    @AppStorage("waveeq.console.spectrumMode.v1") private var spectrumMode = "LED"
    @AppStorage("waveeq.console.spectrumPeakHold.v1") private var peakHold = true
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        TabView {
            general.tabItem { Label("General",systemImage: "gearshape") }
            audio.tabItem { Label("Audio",systemImage: "waveform") }
            appearance.tabItem { Label("Appearance",systemImage: "macwindow") }
            shortcuts.tabItem { Label("Shortcuts",systemImage: "keyboard") }
        }
        .padding(18).frame(width: 520,height: 360)
        .onAppear { preferences.refreshLogin() }
        .onChange(of: scenePhase) { _,phase in
            if phase == .active { preferences.refreshLogin() }
        }
    }
    private var general: some View {
        Form {
            Section("Startup") {
                Toggle("Launch at login",isOn: Binding(get: { preferences.loginEnabled },set: { preferences.setLogin($0) }))
                LabeledContent("Login item",value: preferences.loginStatusText)
                Button("Open Login Items in System Settings") { SMAppService.openSystemSettingsLoginItems() }
                if let error = preferences.loginError { Text(error).foregroundStyle(.red).font(.caption) }
                Text("WaveEQ launches without enabling system audio. Turn audio processing on explicitly.")
                    .foregroundStyle(.secondary).font(.caption)
            }
            Section("Application") {
                Toggle("Show icon in Dock",isOn: Binding(get: { preferences.showDock },set: { preferences.setShowDock($0) }))
                if let error = preferences.dockError { Text(error).foregroundStyle(.red).font(.caption) }
                Text("The menu bar icon remains available when the Dock icon is hidden.")
                    .foregroundStyle(.secondary).font(.caption)
            }
        }.formStyle(.grouped)
    }
    private var audio: some View {
        Form {
            Section("System audio") {
                Toggle("Enable system audio",isOn: Binding(get: { model.isActive },set: { if $0 { model.start() } else { model.stop() } }))
                Picker("Output device",selection: Binding(get: { model.selectedOutputUID },set: { model.selectOutput($0) })) {
                    Text("System default — " + model.defaultOutputName).tag("")
                    ForEach(model.outputDevices) { device in Text(device.name).tag(device.id) }
                }
                if let warning = model.outputWarning { Text(warning).font(.caption).foregroundStyle(.orange) }
                LabeledContent("Sample rate",value: String(format: "%.1f kHz",model.outputSampleRate/1000))
            }
            Section("Analyzer") {
                Toggle("Spectrum analysis",isOn: Binding(get: { model.spectrumEnabled },set: { model.setSpectrumEnabled($0) }))
            }
        }.formStyle(.grouped)
    }
    private var appearance: some View {
        Form {
            Section("Window") {
                Picker("Layout",selection: $mode) {
                    ForEach(ConsoleWindowMode.allCases,id: \.self) { item in Text(item.rawValue).tag(item) }
                }
                Toggle("Keep Compact and Mini above other windows",isOn: $floating)
                Toggle("Remember window size and position",isOn: $rememberFrame)
                Button("Clear saved window positions") {
                    for item in ConsoleWindowMode.allCases {
                        UserDefaults.standard.removeObject(forKey: "waveeq.window.frame.v1." + item.rawValue)
                    }
                }
                Text("Clearing positions applies when a layout is opened again.")
                    .font(.caption).foregroundStyle(.secondary)
            }
            Section("Spectrum") {
                Picker("Visualization",selection: $spectrumMode) {
                    ForEach(["Bars","Curve","LED","Waterfall"],id: \.self) { Text($0).tag($0) }
                }
                Toggle("Peak hold",isOn: $peakHold).disabled(spectrumMode == "Waterfall")
            }
        }.formStyle(.grouped)
    }
    private var shortcuts: some View {
        Form {
            Section("Application shortcuts") {
                LabeledContent("Settings",value: "⌘ ,")
                LabeledContent("Toggle System Audio",value: "⌥ ⌘ E")
                LabeledContent("Toggle Master Mute",value: "⌥ ⌘ M")
                LabeledContent("Toggle FX Bypass",value: "⌥ ⌘ B")
                LabeledContent("Close window",value: "⌘ W")
                LabeledContent("Quit",value: "⌘ Q")
                Text("Shortcuts are fixed and operate while WaveEQ is focused. No global keyboard monitoring.")
                    .font(.caption).foregroundStyle(.secondary)
            }
        }.formStyle(.grouped)
    }
}
