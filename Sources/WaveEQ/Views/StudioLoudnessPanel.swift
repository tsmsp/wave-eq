import SwiftUI
import WaveEQCore

struct StudioLoudnessPanel: View {
    @ObservedObject var model: WaveEQModel
    var body: some View {
        VStack(alignment: .leading, spacing: Console.Space.md) {
            HStack(alignment: .top, spacing: Console.Space.lg) {
                ConsoleKnob(title: "Target RMS", value: Binding(get: { Double(model.loudness.targetDB) }, set: {
                    var next = model.loudness; next.setTarget(Float($0)); model.updateLoudness(next)
                }), range: -30 ... -12, reset: -20, step: 1, format: { String(format: "%.0f dBFS", $0) })
                .frame(width: 96)
                VStack(alignment: .leading, spacing: Console.Space.sm) {
                    Text("Reduce loud passages").font(Console.Typeface.bodyStrong).foregroundStyle(Console.Palette.ink)
                    Note("Quiet audio is never boosted. Source-level RMS, not LUFS. Manual volume stays independent.")
                    Button("Reset") { model.updateLoudness(LoudnessSettings(enabled: model.loudness.enabled)) }
                        .buttonStyle(.consoleCompact)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .disabled(!model.loudness.enabled)
            Note("Per route, up to 18 dB attenuation, slow recovery.")
        }
    }
}
