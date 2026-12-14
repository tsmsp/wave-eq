import AppKit
import SwiftUI
import WaveEQCore

// MARK: - Equalizer

struct EqualizerPanel: View {
    @ObservedObject var model: WaveEQModel
    @Binding var expertIndex: Int
    @State private var showSave = false
    @State private var showDelete = false
    @State private var presetName = ""

    private var presetLabel: String {
        let id = model.selectedPresetID
        if let preset = EQPreset.allCases.first(where: { PresetSelection.builtinID($0) == id }) { return preset.rawValue }
        if let profile = model.visibleProfiles.first(where: { $0.selectionID == id }) { return profile.name }
        return "Custom"
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Console.Space.md) {
            controlRow
            if model.eqMode == "Expert" {
                if let bands = model.settings.expertBands {
                    StudioExpertEQ(bands: bands, sampleRate: model.outputSampleRate, selected: $expertIndex,
                                   update: { model.setExpertBand($0, index: $1) })
                        .disabled(!model.settings.enabled)
                }
            } else if model.eqMode == "Basic" {
                HStack(alignment: .top, spacing: 0) {
                    ForEach(ToneGroup.allCases) { group in
                        ConsoleKnob(title: group.rawValue,
                                    value: Binding(get: { Double(group.value(in: model.settings)) }, set: { model.setTone(group, value: Float($0)) }),
                                    range: -12...12, reset: 0, step: 1, bipolar: true, size: .large,
                                    format: { String(format: "%+.0f dB", $0) })
                    }
                }
                .frame(maxWidth: 520)
                .frame(maxWidth: .infinity)
                .disabled(!model.settings.enabled)
            } else {
                graphicBank
            }
            HStack(spacing: Console.Space.sm) {
                Legend("Smart Gain headroom", small: true)
                Readout(String(format: "%.1f dB", SmartGain.attenuationDB(settings: model.settings, sampleRate: model.outputSampleRate)),
                        size: .small, tone: .ink, minWidth: 54)
                Spacer()
            }
        }
        .sheet(isPresented: $showSave) {
            ConsoleSheet(title: "Save equalizer preset") {
                TextField("Preset name", text: $presetName).textFieldStyle(.roundedBorder)
            } actions: {
                Button("Cancel") { showSave = false }.keyboardShortcut(.cancelAction).buttonStyle(.console)
                Button("Save") { model.saveProfile(name: presetName); showSave = false }
                    .keyboardShortcut(.defaultAction).buttonStyle(.console)
                    .disabled(presetName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
        }
        .confirmationDialog("Delete this preset?", isPresented: $showDelete) {
            Button("Delete preset", role: .destructive) { model.deleteSelectedProfile() }
        }
    }

    private var controlRow: some View {
        HStack(spacing: Console.Space.sm) {
            SegmentSelector(options: [("Basic", "Basic"), ("Advanced", "Advanced"), ("Expert", "Expert")],
                            selection: Binding(get: { model.eqMode }, set: { model.setEQMode($0) }))
                .accessibilityLabel("Equalizer mode")
            Spacer(minLength: Console.Space.md)
            Legend("Preset", small: true)
            DisplayMenu(title: "Equalizer preset", value: presetLabel, minWidth: 150) {
                Picker("Preset", selection: Binding(get: { model.selectedPresetID }, set: { model.selectPresetID($0) })) {
                    if model.selectedPresetID == PresetSelection.custom { Text("Custom").tag(PresetSelection.custom) }
                    if model.eqMode != "Expert" {
                        Section("Factory presets") {
                            ForEach(EQPreset.allCases) { preset in Text(preset.rawValue).tag(PresetSelection.builtinID(preset)) }
                        }
                    }
                    if !model.visibleProfiles.isEmpty {
                        Section("My presets") {
                            ForEach(model.visibleProfiles) { profile in Text(profile.name).tag(profile.selectionID) }
                        }
                    }
                }
                .pickerStyle(.inline).labelsHidden()
            }
            .frame(maxWidth: 220)
            Button { presetName = ""; showSave = true } label: { Image(systemName: "plus") }
                .buttonStyle(.consoleCompact).help("Save as preset").accessibilityLabel("Save as preset")
            Button { showDelete = true } label: { Image(systemName: "trash") }
                .buttonStyle(.consoleDestructive).help("Delete selected preset").accessibilityLabel("Delete selected preset")
                .disabled(model.selectedProfile == nil)
            Button("Reset") { model.resetEQ() }.buttonStyle(.consoleCompact)
        }
    }

    /// Ten-band graphic EQ: the curve sits directly above its faders so each
    /// node lines up with the fader that moves it.
    private var graphicBank: some View {
        let count = EQSettings.frequencies.count
        return HStack(alignment: .top, spacing: Console.Space.sm) {
            VStack(spacing: 0) {
                Spacer().frame(height: 6)
                ForEach([12, 6, 0, -6, -12], id: \.self) { db in
                    Text(db > 0 ? "+\(db)" : "\(db)").font(Console.Typeface.scale)
                        .foregroundStyle(Console.Palette.inkFaint)
                        .frame(maxHeight: .infinity)
                }
                Spacer().frame(height: 6)
            }
            .frame(width: 20, height: 120)
            VStack(spacing: Console.Space.sm) {
                GraphWell(height: 120) { BandGraph(gains: model.settings.gains) }
                    .opacity(model.settings.enabled ? 1 : 0.5)
                    .accessibilityLabel("Equalizer band settings, not live spectrum")
                HStack(spacing: 0) {
                    ForEach(0..<count, id: \.self) { index in
                        VStack(spacing: Console.Space.xs) {
                            Readout(String(format: "%+.0f", model.settings.gains[index]), size: .small, minWidth: 30)
                            ConsoleFader(label: frequencyLabel(index)+" gain",
                                         value: Binding(get: { Double(model.settings.gains[index]) }, set: { model.setGain(Float($0), index: index) }),
                                         range: -12...12, step: 1, reset: 0, bipolar: true)
                                .frame(width: 34, height: 150)
                            Legend(frequencyLabel(index), small: true)
                        }
                        .frame(maxWidth: .infinity)
                    }
                }
                .disabled(!model.settings.enabled)
            }
        }
    }

    private func frequencyLabel(_ index: Int) -> String {
        let f = EQSettings.frequencies[index]
        return f >= 1000 ? "\(Int(f/1000))k" : "\(Int(f))"
    }
}

private struct BandGraph: View {
    let gains: [Float]
    var body: some View {
        Canvas { context, size in
            let count = gains.count
            guard count > 1 else { return }
            let column = size.width/CGFloat(count)
            let top: CGFloat = 8, h = size.height-16
            func y(_ db: CGFloat) -> CGFloat { top+h*(12-db)/24 }
            func point(_ i: Int) -> CGPoint { CGPoint(x: column*(CGFloat(i)+0.5), y: y(CGFloat(gains[i]))) }
            for db in [-12, -6, 0, 6, 12] {
                var line = Path(); line.move(to: CGPoint(x: 0, y: y(CGFloat(db)))); line.addLine(to: CGPoint(x: size.width, y: y(CGFloat(db))))
                context.stroke(line, with: .color(db == 0 ? GraphInk.gridStrong : GraphInk.grid), lineWidth: 1)
            }
            for i in 0..<count {
                var line = Path(); line.move(to: CGPoint(x: point(i).x, y: top)); line.addLine(to: CGPoint(x: point(i).x, y: top+h))
                context.stroke(line, with: .color(GraphInk.grid), lineWidth: 1)
            }
            // Catmull-Rom through the band nodes, extended flat to the edges.
            var points = [CGPoint(x: 0, y: point(0).y)]
            points += (0..<count).map(point)
            points.append(CGPoint(x: size.width, y: point(count-1).y))
            var curve = Path(); curve.move(to: points[0])
            for i in 0..<points.count-1 {
                let p0 = points[max(0, i-1)], p1 = points[i], p2 = points[i+1], p3 = points[min(points.count-1, i+2)]
                let c1 = CGPoint(x: p1.x+(p2.x-p0.x)/6, y: p1.y+(p2.y-p0.y)/6)
                let c2 = CGPoint(x: p2.x-(p3.x-p1.x)/6, y: p2.y-(p3.y-p1.y)/6)
                curve.addCurve(to: p2, control1: c1, control2: c2)
            }
            var area = curve
            area.addLine(to: CGPoint(x: size.width, y: y(0)))
            area.addLine(to: CGPoint(x: 0, y: y(0)))
            area.closeSubpath()
            context.fill(area, with: GraphInk.fill(top, y(0)))
            context.strokeGlow(curve)
            for i in 0..<count {
                let p = point(i)
                context.fill(Path(ellipseIn: CGRect(x: p.x-3, y: p.y-3, width: 6, height: 6)), with: .color(Console.Palette.glassBottom))
                context.stroke(Path(ellipseIn: CGRect(x: p.x-3, y: p.y-3, width: 6, height: 6)), with: .color(Console.Palette.amber), lineWidth: 1.25)
            }
        }
    }
}

// MARK: - Booster

struct BoosterPanel: View {
    @ObservedObject var model: WaveEQModel
    var body: some View {
        HStack(alignment: .top, spacing: Console.Space.lg) {
            ConsoleKnob(title: "Boost", value: Binding(get: { Double(model.boosterDB) }, set: { model.setBoosterDB(Float($0)) }),
                        range: 0...12, reset: 0, step: 0.5, format: { String(format: "%+.1f dB", $0) })
                .frame(width: 96).disabled(!model.boosterAvailable)
            VStack(alignment: .leading, spacing: Console.Space.sm) {
                HStack(spacing: Console.Space.sm) {
                    Lamp(lit: model.boosterDB > 0 && model.boosterAvailable, color: .red)
                    Legend(model.boosterDB > 0 ? "Boost active" : "Unity gain",
                           color: model.boosterDB > 0 ? Console.Palette.amber : Console.Palette.inkMuted)
                }
                Note(!model.isActive ? "Enable system audio."
                     : (!model.limiter.enabled ? "Enable the audio limiter first."
                        : (!model.boosterAvailable ? "Independent mixer routes are active. Reset the mixer, then restart system audio to use the booster."
                           : "Amplification before the limiter. Start low; high gain can damage hearing.")))
                Button("Reset to 0 dB") { model.setBoosterDB(0) }
                    .buttonStyle(.consoleCompact)
                    .disabled(model.boosterDB == 0)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

// MARK: - Mixer

struct MixerPanel: View {
    @ObservedObject var model: WaveEQModel
    @Binding var showInactive: Bool
    var body: some View {
        let visible = model.apps.filter { showInactive || $0.active || (model.volumes[$0.id] ?? 1) < 0.999 }
        VStack(alignment: .leading, spacing: Console.Space.md) {
            HStack(spacing: Console.Space.sm) {
                Toggle("Show inactive", isOn: $showInactive).toggleStyle(.lampKey)
                Spacer()
                Button("Reset all") { model.resetMixer() }.buttonStyle(.consoleCompact)
            }
            if visible.isEmpty {
                VStack(spacing: Console.Space.sm) {
                    Image(systemName: "waveform").font(.system(size: 18)).foregroundStyle(Console.Palette.inkFaint)
                    Text("Play audio in an app to give it a channel.")
                        .font(Console.Typeface.body).foregroundStyle(Console.Palette.inkMuted)
                }
                .frame(maxWidth: .infinity, minHeight: 150)
                .well()
            } else {
                ScrollView(.horizontal) {
                    HStack(spacing: 0) {
                        ForEach(visible) { app in
                            ChannelStrip(app: app, model: model, store: model.meterStore)
                            Groove()
                        }
                    }
                    .padding(.bottom, Console.Space.xs)
                }
                .well()
            }
            Note("Independent meters for custom-volume routes (up to eight). Other apps share the global channel.")
        }
    }
}

private struct ChannelStrip: View {
    let app: AudioApplication
    @ObservedObject var model: WaveEQModel
    @ObservedObject var store: MeterStore
    var body: some View {
        let level = model.volumes[app.id] ?? 1
        let muted = level == 0
        let meter = model.isActive ? store.channels[app.id] : nil
        VStack(spacing: Console.Space.sm) {
            Group {
                if let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: app.id) {
                    Image(nsImage: NSWorkspace.shared.icon(forFile: url.path)).resizable()
                } else {
                    Image(systemName: "app.dashed").resizable().foregroundStyle(Console.Palette.inkMuted)
                }
            }
            .frame(width: 24, height: 24)
            .opacity(app.active ? 1 : 0.5)
            Text(app.name).font(Console.Typeface.legendSmall).foregroundStyle(Console.Palette.ink)
                .lineLimit(1).help(app.name)
            HStack(alignment: .top, spacing: 4) {
                ConsoleFader(label: app.name + " volume",
                             value: Binding(get: { Double(model.volumes[app.id] ?? 1) }, set: { model.setVolume(Float($0), for: app.id) }),
                             range: 0...1, step: 0.01, reset: 1, capWidth: 20)
                    .frame(width: 28)
                LEDLadder(level: meter.map { AudioMeter.normalized($0.rms) }, peak: meter.map { AudioMeter.normalized($0.peak) })
                    .frame(width: 7)
                    .opacity(meter == nil ? 0.5 : 1)
                    .accessibilityLabel(meter == nil ? "No independent meter" : "Measured audio level")
                    .help(meter == nil ? "Shared audio channel or no signal" : "RMS and peak")
            }
            .frame(height: 104)
            Button { model.setVolume(1, for: app.id) } label: {
                Readout("\(Int((level*100).rounded()))%", size: .small, minWidth: 44)
            }
            .buttonStyle(.plain).help("Reset to 100%")
            Button { model.toggleMute(app.id) } label: {
                HStack(spacing: 4) {
                    Lamp(lit: muted, color: .red, size: 4)
                    Text("M")
                }
                .frame(width: 34)
            }
            .buttonStyle(.consoleCompact)
            .help(muted ? "Restore volume" : "Mute")
            .accessibilityLabel(muted ? "Restore " + app.name : "Mute " + app.name)
        }
        .padding(.vertical, Console.Space.md)
        .frame(width: 72)
    }
}
