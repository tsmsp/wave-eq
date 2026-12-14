import SwiftUI
import WaveEQCore

struct EqualizerView: View {
    @ObservedObject var model: WaveEQModel
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                HStack {
                    VStack(alignment: .leading, spacing: 5) {
                        Text("WaveEQ").font(.largeTitle.bold())
                        Label(model.outputName, systemImage: "speaker.wave.2").foregroundStyle(.secondary)
                    }
                    Spacer()
                    Button(model.isActive ? "Disable System Audio" : "Enable System Audio") {
                        if model.isActive { model.stop() } else { model.start() }
                    }.buttonStyle(.borderedProminent)
                }
                Text(model.message).font(.caption).foregroundStyle(.secondary)
                HStack {
                    Text("Master volume").font(.headline)
                    Slider(value: Binding(get: { Double(model.master) }, set: { model.setMaster(Float($0)) }), in: 0...1)
                    Text("\(Int(model.master*100))%").monospacedDigit().frame(width: 48)
                }
                Divider()
                HStack {
                    Text("Global Equalizer").font(.title2.bold())
                    Spacer()
                    Toggle("EQ enabled", isOn: Binding(get: { model.settings.enabled }, set: { model.setEnabled($0) })).toggleStyle(.switch)
                }
                HStack(spacing: 12) {
                    ForEach(EQSettings.frequencies.indices, id: \.self) { index in
                        VStack(spacing: 9) {
                            Text(String(format: "%+.0f dB", model.settings.gains[index])).font(.caption.monospacedDigit())
                            Slider(value: Binding(get: { Double(model.settings.gains[index]) }, set: { model.setGain(Float($0), index: index) }), in: -12...12, step: 1)
                                .frame(width: 150).rotationEffect(.degrees(-90)).frame(width: 36, height: 156)
                                .accessibilityLabel("\(frequencyLabel(index)) Hz gain")
                            Text(frequencyLabel(index)).font(.caption)
                        }.frame(maxWidth: .infinity)
                    }
                }.padding(16).background(.quaternary, in: RoundedRectangle(cornerRadius: 12)).disabled(!model.settings.enabled)
                HStack {
                    Menu("Presets") { ForEach(EQPreset.allCases) { preset in Button(preset.rawValue) { model.selectPreset(preset) } } }
                    Text("Preamp")
                    Slider(value: Binding(get: { Double(model.settings.preamp) }, set: { model.setPreamp(Float($0)) }), in: -12...12, step: 1)
                    Text(String(format: "%+.0f dB", model.settings.preamp)).monospacedDigit()
                    Button("Reset") { model.selectPreset(.flat) }
                }
                Divider()
                HStack {
                    Text("Application Mixer").font(.title2.bold())
                    Spacer()
                    Button("Refresh") { model.refresh() }
                }
                Text("Apps using Core Audio appear automatically. Volume changes are applied when system audio is enabled.").font(.caption).foregroundStyle(.secondary)
                let visible = model.apps.filter { $0.active || (model.volumes[$0.id] ?? 1) < 0.999 }
                if visible.isEmpty { Text("Play audio in an app to see its controls.").foregroundStyle(.secondary) }
                ForEach(visible) { app in
                    HStack(spacing: 12) {
                        Image(systemName: app.active ? "speaker.wave.2.fill" : "speaker")
                        Text(app.name).frame(width: 170, alignment: .leading).lineLimit(1)
                        Slider(value: Binding(get: { Double(model.volumes[app.id] ?? 1) }, set: { model.setVolume(Float($0), for: app.id) }), in: 0...1)
                        Text("\(Int((model.volumes[app.id] ?? 1)*100))%").monospacedDigit().frame(width: 48)
                        Button((model.volumes[app.id] ?? 1) == 0 ? "Unmute" : "Mute") {
                            model.setVolume((model.volumes[app.id] ?? 1) == 0 ? 1 : 0, for: app.id)
                        }.frame(width: 72)
                    }.padding(10).background(.quaternary, in: RoundedRectangle(cornerRadius: 8))
                }
            }.padding(24)
        }
    }
    private func frequencyLabel(_ index: Int) -> String {
        let f = EQSettings.frequencies[index]
        return f >= 1000 ? "\(Int(f/1000))k" : "\(Int(f))"
    }
}
