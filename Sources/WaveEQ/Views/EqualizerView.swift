import AppKit
import SwiftUI
import WaveEQCore

struct EqualizerView: View {
    @ObservedObject var model: WaveEQModel
    @State private var section = "Equalizer"
    @AppStorage("waveeq.eqMode.v1") private var mode = "Advanced"
    @State private var showSave = false
    @State private var showDelete = false
    @State private var presetName = ""
    @State private var showInactive = false

    var body: some View {
        VStack(spacing: 0) {
            header
            Divider()
            VStack(spacing: 10) {
                outputCard
                masterCard
                Picker("Section", selection: $section) {
                    Text("Equalizer").tag("Equalizer")
                    Text("Application Mixer").tag("Mixer")
                }.pickerStyle(.segmented).labelsHidden()
            }.padding(.horizontal, 14).padding(.top, 12).padding(.bottom, 8)
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    if section == "Equalizer" {
                        LiveAudioPanel(store: model.meterStore, active: model.isActive, enabled: Binding(get: { model.spectrumEnabled }, set: { model.setSpectrumEnabled($0) }))
                        equalizerCard
                    } else { mixerCard }
                }.padding(.horizontal, 14).padding(.top, 4).padding(.bottom, 12)
            }
            .frame(maxHeight: .infinity)
            Divider()
            HStack(spacing: 8) {
                Circle().fill(model.hasError ? Color.orange : (model.isActive ? Color.green : Color.secondary)).frame(width: 7, height: 7)
                Text(model.message).font(.caption).foregroundStyle(.secondary)
                    .lineLimit(model.hasError ? nil : 2).fixedSize(horizontal: false, vertical: true)
                    .textSelection(.enabled)
                    .help(model.message)
                Spacer()
                Text("0.4.3").font(.caption2.monospacedDigit()).foregroundStyle(.tertiary).fixedSize()
            }.padding(.horizontal, 14).padding(.vertical, 8)
        }
        .background(Color(nsColor: .windowBackgroundColor))
        .sheet(isPresented: $showSave) {
            VStack(alignment: .leading, spacing: 16) {
                Text("Save equalizer preset").font(.headline)
                TextField("Preset name", text: $presetName).textFieldStyle(.roundedBorder)
                HStack {
                    Spacer()
                    Button("Cancel") { showSave = false }.keyboardShortcut(.cancelAction)
                    Button("Save") { model.saveProfile(name: presetName); showSave = false }
                        .keyboardShortcut(.defaultAction)
                        .disabled(presetName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }.padding(24).frame(width: 340)
        }
        .confirmationDialog("Delete this preset?", isPresented: $showDelete) {
            Button("Delete preset", role: .destructive) { model.deleteSelectedProfile() }
        }
    }
    private var header: some View {
        HStack(spacing: 12) {
            Image(systemName: "waveform").font(.system(size: 20, weight: .medium))
                .foregroundStyle(Color.accentColor).frame(width: 36, height: 36)
                .background(Color.accentColor.opacity(0.12), in: RoundedRectangle(cornerRadius: 12))
            VStack(alignment: .leading, spacing: 4) {
                Text("WaveEQ").font(.headline)
                Label(model.outputName, systemImage: "speaker.wave.2").font(.caption).foregroundStyle(.secondary)
                    .lineLimit(1).truncationMode(.tail).help(model.outputName)
            }
            Spacer()
            Toggle("System audio", isOn: Binding(get: { model.isActive }, set: { if $0 { model.start() } else { model.stop() } }))
                .toggleStyle(.switch).controlSize(.small).fixedSize()
        }.padding(14)
    }
    private var outputCard: some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack(spacing: 8) {
                Image(systemName: "speaker.wave.2").foregroundStyle(.secondary)
                Picker("Output device", selection: Binding(get: { model.selectedOutputUID }, set: { model.selectOutput($0) })) {
                    Text("System default — " + model.defaultOutputName).tag("")
                    ForEach(model.outputDevices) { device in
                        Text(device.name).tag(device.id)
                    }
                }.labelsHidden().accessibilityLabel("Output device")
            }
            if let warning = model.outputWarning {
                Text(warning).font(.caption2).foregroundStyle(.orange)
                    .fixedSize(horizontal: false, vertical: true)
                    .textSelection(.enabled)
            }
        }.padding(10).modifier(PanelStyle())
    }
    private var masterCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Master volume").font(.headline)
                Spacer()
                Text("\(Int((model.master*100).rounded()))%").font(.system(.title3, design: .rounded).weight(.semibold)).monospacedDigit()
            }
            HStack {
                Button { model.toggleMasterMute() } label: {
                    Image(systemName: model.master == 0 ? "speaker.slash.fill" : "speaker.wave.2.fill").frame(width: 24)
                }.buttonStyle(.borderless).help(model.master == 0 ? "Unmute master" : "Mute master")
                Slider(value: Binding(get: { Double(model.master) }, set: { model.setMaster(Float($0)) }), in: 0...1)
                    .accessibilityLabel("Master volume")
                Button("100%") { model.setMaster(1) }.buttonStyle(.borderless)
            }
            StereoBalanceControl(value: Binding(get: { Double(model.balance) }, set: { model.setBalance(Float($0)) }))
            if !model.isActive {
                Text("Controls are saved. Enable system audio to apply them.").font(.caption).foregroundStyle(.secondary)
            }
        }.padding(12).modifier(PanelStyle())
    }
    private var equalizerCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Global equalizer").font(.headline)
                Spacer()
                Toggle("EQ enabled", isOn: Binding(get: { model.settings.enabled }, set: { model.setEnabled($0) })).toggleStyle(.switch)
            }
            HStack {
                Picker("Mode", selection: $mode) {
                    Text("Basic").tag("Basic")
                    Text("Advanced").tag("Advanced")
                }.pickerStyle(.segmented).labelsHidden().frame(maxWidth: 210)
                Spacer()
                Button("Reset") { model.selectPreset(.flat) }.buttonStyle(.borderless)
            }
            HStack {
                Text("Preset").font(.subheadline).foregroundStyle(.secondary)
                Picker("Preset", selection: Binding(get: { model.selectedPresetID }, set: { model.selectPresetID($0) })) {
                    if model.selectedPresetID == PresetSelection.custom { Text("Custom").tag(PresetSelection.custom) }
                    Section("Factory presets") {
                        ForEach(EQPreset.allCases) { preset in
                            Text(preset.rawValue).tag(PresetSelection.builtinID(preset))
                        }
                    }
                    if !model.profiles.isEmpty {
                        Section("My presets") {
                            ForEach(model.profiles) { profile in Text(profile.name).tag(profile.selectionID) }
                        }
                    }
                }.labelsHidden().frame(maxWidth: .infinity)
                Button { presetName = ""; showSave = true } label: { Image(systemName: "plus") }.help("Save as preset")
                Button { showDelete = true } label: { Image(systemName: "trash") }.help("Delete selected preset").disabled(model.selectedProfile == nil)
            }
            BandGraph(gains: model.settings.gains).frame(height: 90)
                .opacity(model.settings.enabled ? 1 : 0.4)
                .accessibilityLabel("Equalizer band settings, not a live spectrum")
            if mode == "Basic" {
                HStack(spacing: 20) {
                    ForEach(ToneGroup.allCases) { group in
                        Fader(title: group.rawValue, value: Binding(get: { Double(group.value(in: model.settings)) },
                                    set: { model.setTone(group, value: Float($0)) }))
                    }
                }.disabled(!model.settings.enabled)
                Text("Basic controls adjust groups of the ten existing frequency bands.").font(.caption).foregroundStyle(.secondary)
            } else {
                HStack(spacing: 2) {
                    ForEach(EQSettings.frequencies.indices, id: \.self) { index in
                        Fader(title: frequencyLabel(index), value: Binding(get: { Double(model.settings.gains[index]) },
                              set: { model.setGain(Float($0), index: index) }))
                    }
                }.disabled(!model.settings.enabled)
            }
            Divider()
            HStack {
                Text("Preamp").font(.subheadline)
                Slider(value: Binding(get: { Double(model.settings.preamp) }, set: { model.setPreamp(Float($0)) }), in: -12...12, step: 1)
                    .accessibilityLabel("Preamp")
                Text(String(format: "%+.0f dB", model.settings.preamp)).monospacedDigit().frame(width: 62)
            }.disabled(!model.settings.enabled)
            Text(String(format: "Automatic headroom: %.0f dB", model.settings.inputAttenuationDB)).font(.caption).foregroundStyle(.secondary)
        }.padding(12).modifier(PanelStyle())
    }
    private var mixerCard: some View {
        let visible = model.apps.filter { showInactive || $0.active || (model.volumes[$0.id] ?? 1) < 0.999 }
        return VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Application mixer").font(.headline)
                Spacer()
                Button("Reset all") { model.resetMixer() }.buttonStyle(.borderless)
            }
            Toggle("Show inactive audio processes", isOn: $showInactive).toggleStyle(.checkbox).font(.caption)
            Text("Apps with custom volume use independent channels (up to eight). Others use the shared channel.").font(.caption2).foregroundStyle(.secondary)
            if visible.isEmpty {
                VStack(spacing: 10) {
                    Image(systemName: "speaker.wave.2").font(.largeTitle).foregroundStyle(.secondary)
                    Text("No active audio applications").font(.headline)
                    Text("Play audio in Chrome, Music or another application.").font(.caption).foregroundStyle(.secondary).multilineTextAlignment(.center)
                }.frame(maxWidth: .infinity).padding(30)
            }
            ForEach(visible) { app in
                MixerRow(app: app, model: model)
                ChannelMeterRow(store: model.meterStore, key: app.id, active: model.isActive)
            }
        }.padding(12).modifier(PanelStyle())
    }
    private func frequencyLabel(_ index: Int) -> String {
        let f = EQSettings.frequencies[index]
        return f >= 1000 ? "\(Int(f/1000))k" : "\(Int(f))"
    }
}

private struct PanelStyle: ViewModifier {
    func body(content: Content) -> some View {
        content.frame(maxWidth: .infinity, alignment: .leading)
            .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 12))
            .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(Color.primary.opacity(0.08)))
    }
}

private struct Fader: View {
    let title: String
    @Binding var value: Double
    var body: some View {
        VStack(spacing: 6) {
            Text(String(format: "%+.0f", value)).font(.caption2.monospacedDigit()).foregroundStyle(.secondary).lineLimit(1)
            GeometryReader { geometry in
                let height = max(1, geometry.size.height - 14)
                let y = 7 + (12 - min(12,max(-12,value))) / 24 * height
                ZStack(alignment: .top) {
                    Capsule().fill(Color.secondary.opacity(0.17)).frame(width: 5)
                        .padding(.vertical,7)
                    Rectangle().fill(Color.secondary.opacity(0.5)).frame(width: 16, height: 1)
                        .position(x: geometry.size.width/2, y: geometry.size.height/2)
                    Capsule().fill(Color.accentColor).frame(width: 5, height: abs(y-geometry.size.height/2))
                        .position(x: geometry.size.width/2, y: (y+geometry.size.height/2)/2)
                    Circle().fill(Color.accentColor).frame(width: 14, height: 14)
                        .position(x: geometry.size.width/2, y: y)
                }.frame(maxWidth: .infinity, maxHeight: .infinity)
                    .contentShape(Rectangle())
                    .gesture(DragGesture(minimumDistance: 0, coordinateSpace: .local).onChanged { drag in
                        value = min(12,max(-12,(12 - (drag.location.y-7)/height*24).rounded()))
                    })
            }.frame(height: 104)
            Text(title).font(.caption2.monospacedDigit()).lineLimit(1).minimumScaleFactor(0.8)
        }.frame(maxWidth: .infinity)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(title + " gain")
            .accessibilityValue(String(format: "%+.0f decibels", value))
            .accessibilityAdjustableAction { direction in
                switch direction {
                case .increment: value = min(12,value+1)
                case .decrement: value = max(-12,value-1)
                @unknown default: break
                }
            }
    }
}

private struct BandGraph: View {
    let gains: [Float]
    var body: some View {
        Canvas { context, size in
            let w = size.width - 24, h = size.height - 18
            guard w > 0, h > 0, gains.count > 1 else { return }
            func point(_ index: Int) -> CGPoint {
                CGPoint(x: 12 + w*CGFloat(index)/CGFloat(gains.count-1), y: 9 + h*(12-CGFloat(gains[index]))/24)
            }
            for db in [-12,-6,0,6,12] {
                let y = 9 + h*CGFloat(12-db)/24
                var line = Path(); line.move(to: CGPoint(x: 12,y:y)); line.addLine(to: CGPoint(x: size.width-12,y:y))
                context.stroke(line, with: .color(.secondary.opacity(db == 0 ? 0.5 : 0.16)), lineWidth: 1)
            }
            var line = Path(); line.move(to: point(0))
            for i in 1..<gains.count { line.addLine(to: point(i)) }
            context.stroke(line, with: .color(.accentColor), style: StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))
            for i in gains.indices {
                let p = point(i)
                context.fill(Path(ellipseIn: CGRect(x:p.x-3,y:p.y-3,width:6,height:6)), with: .color(.accentColor))
            }
        }.background(Color.primary.opacity(0.035), in: RoundedRectangle(cornerRadius: 8))
    }
}

private struct MixerRow: View {
    let app: AudioApplication
    @ObservedObject var model: WaveEQModel
    var body: some View {
        let level = model.volumes[app.id] ?? 1
        HStack(spacing: 12) {
            if let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: app.id) {
                Image(nsImage: NSWorkspace.shared.icon(forFile: url.path)).resizable().frame(width: 32, height: 32)
            } else {
                Image(systemName: "app").font(.title2).frame(width: 32, height: 32)
            }
            VStack(alignment: .leading, spacing: 5) {
                HStack {
                    Text(app.name).font(.subheadline.weight(.medium)).lineLimit(1)
                    if app.active { Circle().fill(.green).frame(width: 6,height: 6).accessibilityLabel("Playing") }
                    Spacer()
                    Text("\(Int((level*100).rounded()))%").font(.caption.monospacedDigit()).foregroundStyle(.secondary)
                }
                Slider(value: Binding(get: { Double(model.volumes[app.id] ?? 1) }, set: { model.setVolume(Float($0), for: app.id) }), in: 0...1)
                    .accessibilityLabel(app.name + " volume")
            }
            Button { model.toggleMute(app.id) } label: {
                Image(systemName: level == 0 ? "speaker.slash.fill" : "speaker.wave.2.fill").frame(width: 22)
            }.buttonStyle(.borderless).help(level == 0 ? "Restore previous volume" : "Mute")
            Button { model.setVolume(1, for: app.id) } label: {
                Image(systemName: "arrow.counterclockwise").frame(width: 18)
            }.buttonStyle(.borderless).help("Reset volume to 100%")
        }.padding(10).background(Color.primary.opacity(0.035), in: RoundedRectangle(cornerRadius: 8))
    }
}
