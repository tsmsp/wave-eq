import SwiftUI
import WaveEQCore

struct StudioExciterPanel: View {
    @ObservedObject var model: WaveEQModel
    private func binding(_ key: KeyPath<ExciterSettings, Float>,
                         _ change: @escaping (inout ExciterSettings, Float) -> Void) -> Binding<Double> {
        Binding(get: { Double(model.exciter[keyPath: key]) }, set: { value in
            var next = model.exciter
            change(&next, Float(value))
            model.updateExciter(next)
        })
    }
    var body: some View {
        let airSupported = ExciterSettings.airSupported(sampleRate: model.outputSampleRate)
        VStack(alignment: .leading, spacing: Console.Space.md) {
            HStack(alignment: .top, spacing: 0) {
                ConsoleKnob(title: "Bass", value: binding(\.bass, { $0.setBass($1) }),
                            range: 0...1, reset: 0.25, step: 0.01, format: { "\(Int(($0*100).rounded()))%" })
                ConsoleKnob(title: "Air", value: binding(\.air, { $0.setAir($1) }),
                            range: 0...1, reset: 0.25, step: 0.01, format: { "\(Int(($0*100).rounded()))%" })
                    .disabled(!airSupported)
                ConsoleKnob(title: "Drive", value: binding(\.drive, { $0.setDrive($1) }),
                            range: 1...4, reset: 2, step: 0.1, format: { String(format: "%.1f×", $0) })
            }
            .disabled(!model.exciter.enabled)
            HStack(spacing: 0) {
                Legend("Bass 40–180 Hz", small: true).frame(maxWidth: .infinity)
                Legend(airSupported ? "Air 1.8–5.5 kHz*" : "Air bypassed", small: true,
                       color: airSupported ? Console.Palette.inkMuted : Console.Palette.red).frame(maxWidth: .infinity)
                Legend("Harmonic drive", small: true).frame(maxWidth: .infinity)
            }
            HStack(alignment: .top) {
                Note(airSupported ? "Parallel harmonic synthesis with a compensated mix. *The Air source's upper cutoff depends on sample rate. Start with low amounts."
                                  : "Air requires an output sample rate of at least 24 kHz.",
                     tone: airSupported ? .normal : .warning)
                Button("Reset") { model.resetExciter() }.buttonStyle(.consoleCompact)
            }
        }
    }
}
