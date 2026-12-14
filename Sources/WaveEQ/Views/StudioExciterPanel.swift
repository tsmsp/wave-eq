import SwiftUI
import WaveEQCore

struct StudioExciterPanel: View {
    @ObservedObject var model: WaveEQModel
    private func binding(_ key: KeyPath<ExciterSettings,Float>,
                         _ change: @escaping (inout ExciterSettings,Float)->Void)->Binding<Double> {
        Binding(get: { Double(model.exciter[keyPath: key]) },set: { value in
            var next=model.exciter
            change(&next,Float(value))
            model.updateExciter(next)
        })
    }
    var body: some View {
        let airSupported=ExciterSettings.airSupported(sampleRate: model.outputSampleRate)
        VStack(alignment: .leading,spacing: 8) {
            HStack {
                Text("HARMONIC ENHANCEMENT").font(.caption2.weight(.semibold)).tracking(0.8).foregroundStyle(StudioTheme.muted)
                Spacer()
                StudioDisplay(value: model.exciter.enabled ? "ON" : "BYPASS")
            }
            HStack(spacing: 6) {
                StudioKnob(title: "Bass",value: binding(\.bass,{ $0.setBass($1) }),
                           range: 0...1,reset: 0.25,step: 0.01,format: { "\(Int(($0*100).rounded()))%" })
                StudioKnob(title: "Air",value: binding(\.air,{ $0.setAir($1) }),
                           range: 0...1,reset: 0.25,step: 0.01,format: { "\(Int(($0*100).rounded()))%" })
                    .disabled(!airSupported)
                StudioKnob(title: "Drive",value: binding(\.drive,{ $0.setDrive($1) }),
                           range: 1...4,reset: 2,step: 0.1,format: { String(format: "%.1f×",$0) })
            }.disabled(!model.exciter.enabled)
            HStack {
                Text("Bass · 40–180 Hz").font(.caption2).foregroundStyle(StudioTheme.muted)
                Spacer()
                Text(airSupported ? "Air · 1.8–5.5 kHz*" : "Air bypassed").font(.caption2)
                    .foregroundStyle(airSupported ? StudioTheme.muted : StudioTheme.warning)
            }
            HStack {
                Text("Parallel harmonic synthesis · compensated mix").font(.caption2).foregroundStyle(StudioTheme.muted)
                Spacer()
                Button("Reset") { model.resetExciter() }.buttonStyle(.borderless).font(.caption)
            }
            Text(airSupported ? "*Air source upper cutoff depends on sample rate. Start with low amounts." : "Air requires an output sample rate of at least 24 kHz.")
                .font(.caption2).foregroundStyle(StudioTheme.muted)
        }
    }
}
