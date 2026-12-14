import AppKit
import SwiftUI
import WaveEQCore

struct EqualizerView: View {
    @ObservedObject var model: WaveEQModel
    @AppStorage("waveeq.console.soundPresetsExpanded") private var soundPresetsExpanded = true
    @AppStorage("waveeq.console.loudnessExpanded") private var loudnessExpanded = true
    @AppStorage("waveeq.console.bassExpanded") private var bassExpanded = true
    @AppStorage("waveeq.console.voiceExpanded") private var voiceExpanded = true
    @State private var expertIndex = 0
    @AppStorage("waveeq.console.mixerExpanded") private var mixerExpanded = true
    @AppStorage("waveeq.console.spectrumExpanded") private var spectrumExpanded = true
    @AppStorage("waveeq.console.eqExpanded") private var eqExpanded = true
    @AppStorage("waveeq.console.limiterExpanded") private var limiterExpanded = true
    @AppStorage("waveeq.console.boosterExpanded") private var boosterExpanded = true
    @AppStorage("waveeq.console.stereoExpanded") private var stereoExpanded = true
    @AppStorage("waveeq.console.compressorExpanded") private var compressorExpanded = true
    @AppStorage("waveeq.console.exciterExpanded") private var exciterExpanded = false
    @AppStorage("waveeq.console.deviceProfilesExpanded") private var deviceProfilesExpanded = false
    @AppStorage("waveeq.console.correctionExpanded") private var correctionExpanded = false
    @AppStorage("waveeq.console.spaceExpanded") private var spaceExpanded = true
    @AppStorage("waveeq.console.echoExpanded") private var echoExpanded = true
    @State private var showSave = false
    @State private var showDelete = false
    @State private var presetName = ""
    @State private var showInactive = false

    var body: some View {
        VStack(spacing: 0) {
            header
            masterCard
                .padding(.horizontal,10).padding(.bottom,8)
            comparisonCard.padding(.horizontal,10).padding(.bottom,8)
            ScrollView {
                VStack(spacing: 6) {
                    StudioPanel(title: "Sound Presets",expanded: $soundPresetsExpanded) {
                        StudioSoundPresetsPanel(model: model)
                    }
                    StudioPanel(title: "Device Profiles",expanded: $deviceProfilesExpanded) {
                        StudioDeviceProfilesPanel(model: model)
                    }
                    StudioPanel(title: "Application Mixer",expanded: $mixerExpanded) { mixerCard }
                    StudioPanel(title: "Live Spectrum",expanded: $spectrumExpanded,
                                enabled: Binding(get: { model.spectrumEnabled },set: { model.setSpectrumEnabled($0) })) {
                        if model.spectrumEnabled {
                            StudioSpectrum(store: model.meterStore,active: model.isActive)
                        } else {
                            Text("Spectrum analysis off").font(.caption).foregroundStyle(StudioTheme.muted)
                        }
                    }
                    StudioPanel(title: "Headphone Correction",expanded: $correctionExpanded) {
                        StudioHeadphoneCorrectionPanel(model: model)
                    }
                    StudioPanel(title: "Equalizer",expanded: $eqExpanded,
                                enabled: Binding(get: { model.settings.enabled },set: { model.setEnabled($0) })) { equalizerCard }
                    StudioPanel(title: "Stereo Enhancement",expanded: $stereoExpanded,
                                enabled: Binding(get: { model.stereo.enabled },set: { model.setStereoEnabled($0) })) {
                        StudioStereoPanel(model: model)
                    }
                    StudioPanel(title: "Audio Exciter",expanded: $exciterExpanded,
                                enabled: Binding(get: { model.exciter.enabled },set: { model.setExciterEnabled($0) })) {
                        StudioExciterPanel(model: model)
                    }
                    StudioPanel(title: "Acoustic Spaces",expanded: $spaceExpanded,
                                enabled: Binding(get: { model.space.enabled },set: { model.setSpaceEnabled($0) })) {
                        StudioAcousticSpacesPanel(model: model)
                    }
                    StudioPanel(title: "Echo & Delay",expanded: $echoExpanded,
                                enabled: Binding(get: { model.echo.enabled },set: { model.setEchoEnabled($0) })) {
                        StudioEchoDelayPanel(model: model)
                    }
                    StudioPanel(title: "Bass Enhancer",expanded: $bassExpanded,
                                enabled: Binding(get: { model.enhancement.bassEnabled },set: { model.setBassEnabled($0) })) {
                        StudioToneEnhancementPanel(model: model,bass: true)
                    }
                    StudioPanel(title: "Voice Clarity",expanded: $voiceExpanded,
                                enabled: Binding(get: { model.enhancement.voiceEnabled },set: { model.setVoiceEnabled($0) })) {
                        StudioToneEnhancementPanel(model: model,bass: false)
                    }
                    StudioPanel(title: "Loudness Equalization",expanded: $loudnessExpanded,
                                enabled: Binding(get: { model.loudness.enabled },set: { model.setLoudnessEnabled($0) })) {
                        StudioLoudnessPanel(model: model)
                    }
                    StudioPanel(title: "Dynamics Compressor",expanded: $compressorExpanded,
                                enabled: Binding(get: { model.compressor.enabled },set: { model.setCompressorEnabled($0) })) {
                        StudioCompressorPanel(model: model,store: model.meterStore)
                    }
                    StudioPanel(title: "Volume Booster",expanded: $boosterExpanded) {
                        boosterCard
                    }
                    StudioPanel(title: "Audio Limiter",expanded: $limiterExpanded,
                                enabled: Binding(get: { model.limiter.enabled },set: { model.setLimiterEnabled($0) })) {
                        StudioLimiterPanel(store: model.meterStore,active: model.isActive,enabled: model.limiter.enabled,
                                           ceiling: Binding(get: { Double(model.limiter.ceilingDB) },set: { model.setLimiterCeiling(Float($0)) }))
                    }
                }.padding(.horizontal,10).padding(.bottom,10)
            }.frame(maxHeight: .infinity)
            outputCard
            status
        }
        .background(StudioTheme.carbon)
        .foregroundStyle(StudioTheme.platinum)
        .tint(StudioTheme.blue)
        .preferredColorScheme(.dark)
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
    private var comparisonCard: some View {
        VStack(alignment: .leading,spacing: 5) {
            HStack {
                Text("A/B COMPARISON").font(.caption2.weight(.semibold)).foregroundStyle(StudioTheme.muted)
                Spacer()
                Toggle("FX Bypass",isOn: Binding(get: { model.effectsBypassed },set: { model.setEffectsBypassed($0) }))
                    .toggleStyle(.switch).controlSize(.small)
            }
            HStack {
                ForEach(SoundComparison.Slot.allCases,id: \.self) { slot in
                    Button {
                        if model.comparison.snapshot(in: slot) == nil { model.captureComparison(slot) }
                        else { model.selectComparison(slot) }
                    } label: {
                        Text(slot.rawValue + (model.comparison.active == slot ? " · Active" : model.comparison.snapshot(in: slot) == nil ? " · Empty" : ""))
                            .frame(maxWidth: .infinity)
                    }.tint(model.comparison.active == slot ? StudioTheme.blue : StudioTheme.muted)
                }
                Menu("Capture") {
                    Button("Save current to A") { model.captureComparison(.a) }
                    Button("Save current to B") { model.captureComparison(.b) }
                }.fixedSize()
            }
            Text(model.effectsBypassed ? "FX BYPASSED · Mixer, balance and limiter remain active." : "Switch A/B to compare sounds. Empty slots capture current settings.")
                .font(.caption2).foregroundStyle(model.effectsBypassed ? Color.orange : StudioTheme.muted)
        }.padding(8).background(StudioTheme.rail,in: RoundedRectangle(cornerRadius: 5))
    }
    private var header: some View {
        HStack(spacing: 8) {
            Image(systemName: "waveform").foregroundStyle(StudioTheme.blue).font(.title2)
            VStack(alignment: .leading,spacing: 2) {
                Text("WaveEQ").font(.system(size: 17,weight: .semibold)).tracking(1.0)
                Text("STUDIO CONSOLE").font(.system(size: 9,weight: .medium)).tracking(1.6).foregroundStyle(StudioTheme.muted)
            }
            Spacer()
            Toggle("System audio",isOn: Binding(get: { model.isActive },set: { if $0 { model.start() } else { model.stop() } }))
                .toggleStyle(.switch).controlSize(.small).fixedSize()
        }.padding(.horizontal,12).padding(.vertical,10)
    }
    private var masterCard: some View {
        VStack(spacing: 5) {
            HStack {
                Text("MASTER CONTROL").font(.system(size: 10,weight: .semibold)).tracking(1.3)
                    .foregroundStyle(StudioTheme.muted)
                Spacer()
                Circle().fill(model.isActive ? StudioTheme.blue : StudioTheme.muted.opacity(0.35)).frame(width: 5,height: 5)
                Text(model.isActive ? "ACTIVE" : "OFF").font(.caption2.monospacedDigit())
                    .foregroundStyle(StudioTheme.muted)
            }
            HStack(spacing: 12) {
                VStack(spacing: 4) {
                    StudioKnob(title: "Volume",value: Binding(get: { Double(model.master) },set: { model.setMaster(Float($0)) }),
                               range: 0...1,reset: 1,step: 0.01,format: { "\(Int(($0*100).rounded()))%" })
                    Button { model.toggleMasterMute() } label: {
                        Label(model.master == 0 ? "Unmute" : "Mute",systemImage: model.master == 0 ? "speaker.slash.fill" : "speaker.wave.2")
                            .font(.caption2)
                    }.buttonStyle(.borderless)
                }.frame(maxWidth: .infinity)
                VStack(spacing: 4) {
                    StudioKnob(title: "Balance",value: Binding(get: { Double(model.balance) },set: { model.setBalance(Float($0)) }),
                               range: -1...1,reset: 0,step: 0.01,bipolar: true,
                               format: { $0 == 0 ? "CENTER" : "\($0 < 0 ? "L" : "R") \(Int((abs($0)*100).rounded()))%" })
                    HStack(spacing: 10) {
                        Button("L") { model.setBalance(-1) }
                        Button("Center") { model.setBalance(0) }
                        Button("R") { model.setBalance(1) }
                    }.buttonStyle(.borderless).font(.caption2)
                }.frame(maxWidth: .infinity)
                VStack(spacing: 4) {
                    StudioKnob(title: "Preamp",value: Binding(get: { Double(model.settings.preamp) },set: { model.setPreamp(Float($0)) }),
                               range: -12...12,reset: 0,step: 1,bipolar: true,
                               format: { String(format: "%+.0f dB",$0) })
                        .disabled(!model.settings.enabled)
                    Text("EQ gain").font(.caption2).foregroundStyle(StudioTheme.muted)
                }.frame(maxWidth: .infinity)
            }
        }.padding(10).background(StudioTheme.panel,in: RoundedRectangle(cornerRadius: 6))
            .overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(StudioTheme.edge))
    }
    private var boosterCard: some View {
        HStack(spacing: 12) {
            StudioKnob(title: "Boost",value: Binding(get: { Double(model.boosterDB) },set: { model.setBoosterDB(Float($0)) }),
                       range: 0...12,reset: 0,step: 0.5,format: { String(format: "%+.1f dB",$0) })
                .frame(width: 105).disabled(!model.boosterAvailable)
            VStack(alignment: .leading,spacing: 7) {
                Text(model.boosterDB > 0 ? "BOOST ACTIVE" : "UNITY GAIN").font(.caption2.weight(.semibold))
                    .tracking(0.8).foregroundStyle(model.boosterDB > 0 ? StudioTheme.blue : StudioTheme.muted)
                Text(!model.isActive ? "Enable System Audio." : (!model.limiter.enabled ? "Enable Audio Limiter first." : (!model.boosterAvailable ? "Independent mixer routes active. Reset mixer, then restart System Audio to use boost." : "Amplification before the limiter. Start low; high gain can damage hearing.")))
                    .font(.caption2).foregroundStyle(StudioTheme.muted)
                    .fixedSize(horizontal: false,vertical: true)
                Button("Reset to 0 dB") { model.setBoosterDB(0) }.buttonStyle(.borderless).font(.caption)
                    .disabled(model.boosterDB == 0)
            }
            Spacer(minLength: 0)
        }
    }
    private var outputCard: some View {
        VStack(alignment: .leading,spacing: 4) {
            HStack(spacing: 8) {
                Image(systemName: "speaker.wave.2").foregroundStyle(StudioTheme.blue)
                Text("OUTPUT").font(.caption2.weight(.semibold)).tracking(1).foregroundStyle(StudioTheme.muted)
                Picker("Output device",selection: Binding(get: { model.selectedOutputUID },set: { model.selectOutput($0) })) {
                    Text("System default — " + model.defaultOutputName).tag("")
                    ForEach(model.outputDevices) { device in Text(device.name).tag(device.id) }
                }.labelsHidden().accessibilityLabel("Output device")
            }
            if let warning = model.outputWarning {
                Text(warning).font(.caption2).foregroundStyle(StudioTheme.warning)
                    .fixedSize(horizontal: false,vertical: true).textSelection(.enabled)
            }
        }.padding(9).background(StudioTheme.rail)
    }
    private var status: some View {
        HStack(spacing: 6) {
            Circle().fill(model.hasError ? StudioTheme.warning : (model.isActive ? StudioTheme.blue : StudioTheme.muted)).frame(width: 6,height: 6)
            Text(model.message).font(.caption2).foregroundStyle(model.hasError ? StudioTheme.warning : StudioTheme.muted)
                .lineLimit(model.hasError ? nil : 2).fixedSize(horizontal: false,vertical: true).textSelection(.enabled).help(model.message)
            Spacer(minLength: 4)
            Text("0.9.3").font(.caption2.monospacedDigit()).foregroundStyle(StudioTheme.muted).fixedSize()
        }.padding(.horizontal,10).padding(.vertical,6)
    }
    private var equalizerCard: some View {
        VStack(alignment: .leading,spacing: 8) {
            HStack {
                Picker("Mode",selection: Binding(get: { model.eqMode },set: { model.setEQMode($0) })) {
                    Text("Basic").tag("Basic")
                    Text("Advanced").tag("Advanced")
                    Text("Expert").tag("Expert")
                }.pickerStyle(.segmented).labelsHidden()
                Button("Reset") { model.resetEQ() }.buttonStyle(.borderless)
            }
            HStack {
                Text("PRESET").font(.caption2.weight(.medium)).foregroundStyle(StudioTheme.muted)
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
                }.labelsHidden().frame(maxWidth: .infinity)
                Button { presetName = ""; showSave = true } label: { Image(systemName: "plus") }.help("Save as preset")
                Button { showDelete = true } label: { Image(systemName: "trash") }.help("Delete selected preset").disabled(model.selectedProfile == nil)
            }
            if model.eqMode == "Expert" {
                if let bands = model.settings.expertBands {
                    StudioExpertEQ(bands: bands,sampleRate: model.outputSampleRate,selected: $expertIndex,update: { model.setExpertBand($0,index: $1) })
                        .disabled(!model.settings.enabled)
                }
            } else if model.eqMode == "Basic" {
                HStack(spacing: 8) {
                    ForEach(ToneGroup.allCases) { group in
                        StudioKnob(title: group.rawValue,value: Binding(get: { Double(group.value(in: model.settings)) },set: { model.setTone(group,value: Float($0)) }),
                                   range: -12...12,reset: 0,step: 1,bipolar: true,
                                   format: { String(format: "%+.0f dB",$0) })
                    }
                }.disabled(!model.settings.enabled)
            } else {
                BandGraph(gains: model.settings.gains).frame(height: 65)
                    .opacity(model.settings.enabled ? 1 : 0.4)
                    .accessibilityLabel("Equalizer band settings, not live spectrum")
                HStack(spacing: 2) {
                    ForEach(EQSettings.frequencies.indices,id: \.self) { index in
                        VStack(spacing: 4) {
                            Text(String(format: "%+.0f",model.settings.gains[index])).font(.caption2.monospacedDigit())
                            StudioFader(label: frequencyLabel(index)+" gain",
                                        value: Binding(get: { Double(model.settings.gains[index]) },set: { model.setGain(Float($0),index: index) }),
                                        range: -12...12,step: 1,reset: 0,bipolar: true).frame(height: 94)
                            Text(frequencyLabel(index)).font(.caption2.monospacedDigit()).lineLimit(1).minimumScaleFactor(0.8)
                        }.frame(maxWidth: .infinity)
                    }
                }.disabled(!model.settings.enabled)
            }
            Text(String(format: "Smart Gain · headroom %.1f dB",SmartGain.attenuationDB(settings: model.settings,sampleRate: model.outputSampleRate)))
                .font(.caption2.monospacedDigit()).foregroundStyle(StudioTheme.muted)
        }
    }
    private var mixerCard: some View {
        let visible = model.apps.filter { showInactive || $0.active || (model.volumes[$0.id] ?? 1) < 0.999 }
        return VStack(alignment: .leading,spacing: 6) {
            HStack {
                Toggle("Show inactive",isOn: $showInactive).toggleStyle(.checkbox).font(.caption2)
                Spacer()
                Button("Reset all") { model.resetMixer() }.buttonStyle(.borderless).font(.caption)
            }
            if visible.isEmpty {
                Text("Play audio in an application to see its channel.").font(.caption)
                    .foregroundStyle(StudioTheme.muted).frame(maxWidth: .infinity).padding(.vertical,14)
            } else {
                ScrollView(.horizontal) {
                    HStack(spacing: 5) {
                        ForEach(visible) { app in
                            StudioChannel(app: app,model: model,store: model.meterStore)
                        }
                    }.padding(.bottom,3)
                }
            }
            Text("Independent meters for custom-volume routes (up to eight). Other apps share the global channel.")
                .font(.caption2).foregroundStyle(StudioTheme.muted)
        }
    }
    private func frequencyLabel(_ index: Int) -> String {
        let f = EQSettings.frequencies[index]
        return f >= 1000 ? "\(Int(f/1000))k" : "\(Int(f))"
    }
}

private struct StudioChannel: View {
    let app: AudioApplication
    @ObservedObject var model: WaveEQModel
    @ObservedObject var store: MeterStore
    var body: some View {
        let level = model.volumes[app.id] ?? 1
        VStack(spacing: 4) {
            if let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: app.id) {
                Image(nsImage: NSWorkspace.shared.icon(forFile: url.path)).resizable().frame(width: 26,height: 26)
            } else {
                Image(systemName: "app").font(.title2).frame(width: 26,height: 26)
            }
            Text(app.name).font(.caption2).lineLimit(1).help(app.name)
            HStack(spacing: 3) {
                StudioFader(label: app.name + " volume",
                            value: Binding(get: { Double(model.volumes[app.id] ?? 1) },set: { model.setVolume(Float($0),for: app.id) }),
                            range: 0...1,step: 0.01,reset: 1)
                StudioVerticalMeter(meter: model.isActive ? store.channels[app.id] : nil)
            }.frame(height: 94)
            Button { model.setVolume(1,for: app.id) } label: { StudioDisplay(value: "\(Int((level*100).rounded()))%") }
                .buttonStyle(.plain).help("Reset to 100%")
            Button { model.toggleMute(app.id) } label: {
                Image(systemName: level == 0 ? "speaker.slash.fill" : "speaker.wave.2")
                    .foregroundStyle(level == 0 ? StudioTheme.blue : StudioTheme.muted)
            }.buttonStyle(.borderless).help(level == 0 ? "Restore volume" : "Mute")
        }.padding(6).frame(width: 70)
            .background(StudioTheme.rail,in: RoundedRectangle(cornerRadius: 5))
            .overlay(RoundedRectangle(cornerRadius: 5).strokeBorder(StudioTheme.edge))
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
        }.background(StudioTheme.recess, in: RoundedRectangle(cornerRadius: 8))
    }
}

