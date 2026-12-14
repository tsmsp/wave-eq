import SwiftUI
import WaveEQCore

struct StudioLimiterPanel: View {
    @ObservedObject var store: MeterStore
    let active: Bool
    let enabled: Bool
    @Binding var ceiling: Double
    var body: some View {
        let reduction = active && enabled ? Double(store.overview.gainReductionDB) : 0
        HStack(alignment: .top, spacing: Console.Space.lg) {
            ConsoleKnob(title: "Ceiling", value: $ceiling, range: -12...0, reset: -1, step: 0.5,
                        format: { String(format: "%.1f dBFS", $0) })
                .frame(width: 96).disabled(!enabled)
            VStack(alignment: .leading, spacing: Console.Space.sm) {
                HStack(spacing: Console.Space.sm) {
                    Lamp(lit: reduction > 0.1, color: .red)
                    Legend("Gain reduction")
                    Spacer()
                    Readout(String(format: "−%.1f dB", reduction), minWidth: 64)
                }
                ReductionMeter(reductionDB: reduction, maxDB: 12)
                    .accessibilityLabel("Maximum route gain reduction")
                HStack { Text("0"); Spacer(); Text("6"); Spacer(); Text("12 dB") }
                    .font(Console.Typeface.scale).foregroundStyle(Console.Palette.inkFaint)
                Note(!enabled ? "Bypassed. The safety clamp remains." : (!active ? "Enable system audio to meter." : "Linked stereo, per route."))
            }
        }
    }
}
