import SwiftUI
import WaveEQCore

struct StudioToneEnhancementPanel: View {
    @ObservedObject var model: WaveEQModel
    let bass: Bool
    var body: some View {
        VStack(alignment: .leading, spacing: Console.Space.md) {
            HStack(alignment: .top, spacing: Console.Space.lg) {
                ConsoleKnob(title: "Amount", value: Binding(get: {
                    Double(bass ? model.enhancement.bassAmount : model.enhancement.voiceAmount)
                }, set: { value in
                    var next = model.enhancement
                    if bass { next.setBass(Float(value)) } else { next.setVoice(Float(value)) }
                    model.updateEnhancement(next)
                }), range: 0...6, reset: 3, step: 0.5, format: { String(format: "%+.1f dB", $0) })
                .frame(width: 96)
                VStack(alignment: .leading, spacing: Console.Space.sm) {
                    Text(bass ? "90 Hz low shelf" : "Speech presence at 2.8 kHz")
                        .font(Console.Typeface.bodyStrong).foregroundStyle(Console.Palette.ink)
                    Note(bass ? "Enhances low-frequency balance." : "Reduces muddiness near 300 Hz and emphasizes speech presence.")
                    Button("Reset") {
                        var next = model.enhancement
                        if bass { next.setBass(3) } else { next.setVoice(3) }
                        model.updateEnhancement(next)
                    }
                    .buttonStyle(.consoleCompact)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .disabled(bass ? !model.enhancement.bassEnabled : !model.enhancement.voiceEnabled)
            Note("Automatic headroom compensation. The boost is relative to the rest of the spectrum.")
        }
    }
}
