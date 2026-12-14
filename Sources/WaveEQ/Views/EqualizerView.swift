import SwiftUI
import WaveEQCore

struct EqualizerView: View {
    @ObservedObject var model: WaveEQModel

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text("WaveEQ").font(.largeTitle.bold())
                    Text("Audio laboratory · Local file preview")
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Toggle("EQ enabled", isOn: Binding(
                    get: { model.settings.enabled }, set: { model.setEnabled($0) }
                )).toggleStyle(.switch)
            }

            HStack(spacing: 12) {
                ForEach(EQSettings.frequencies.indices, id: \.self) { index in
                    VStack(spacing: 9) {
                        Text(String(format: "%+.0f dB", model.settings.gains[index]))
                            .font(.caption.monospacedDigit())
                        Slider(value: Binding(
                            get: { Double(model.settings.gains[index]) },
                            set: { model.setGain(Float($0), index: index) }
                        ), in: -12...12, step: 1)
                        .frame(width: 150)
                        .rotationEffect(.degrees(-90))
                        .frame(width: 36, height: 156)
                        .accessibilityLabel("\(frequencyLabel(index)) Hz gain")
                        Text(frequencyLabel(index)).font(.caption)
                    }
                    .frame(maxWidth: .infinity)
                }
            }
            .padding(16)
            .background(.quaternary, in: RoundedRectangle(cornerRadius: 12))
            .disabled(!model.settings.enabled)

            HStack {
                Menu("Presets") {
                    ForEach(EQPreset.allCases) { preset in
                        Button(preset.rawValue) { model.selectPreset(preset) }
                    }
                }
                Text("Preamp")
                Slider(value: Binding(
                    get: { Double(model.settings.preamp) },
                    set: { model.setPreamp(Float($0)) }
                ), in: -12...12, step: 1)
                Text(String(format: "%+.0f dB", model.settings.preamp))
                    .monospacedDigit()
                Button("Reset") { model.selectPreset(.flat) }
            }
            Text(String(format: "Automatic headroom: %.0f dB · Not a peak limiter", model.settings.inputAttenuationDB))
                .font(.caption).foregroundStyle(.secondary)

            Divider()
            HStack {
                Button("Choose Audio File…") { model.chooseFile() }
                Text(model.fileName).lineLimit(1).truncationMode(.middle)
                Spacer()
                Button(model.isPlaying ? "Stop" : "Play Preview") {
                    if model.isPlaying { model.stop() } else { model.play() }
                }.buttonStyle(.borderedProminent)
            }
            Text(model.message).font(.caption).foregroundStyle(.secondary)
        }
        .padding(24)
    }

    private func frequencyLabel(_ index: Int) -> String {
        let frequency = EQSettings.frequencies[index]
        return frequency >= 1000 ? "\(Int(frequency / 1000))k" : "\(Int(frequency))"
    }
}
