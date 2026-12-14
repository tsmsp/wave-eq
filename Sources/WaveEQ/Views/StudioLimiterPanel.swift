import SwiftUI
import WaveEQCore

struct StudioLimiterPanel: View {
    @ObservedObject var store: MeterStore
    let active: Bool
    let enabled: Bool
    @Binding var ceiling: Double
    var body: some View {
        let reduction = active && enabled ? store.overview.gainReductionDB : 0
        HStack(spacing: 16) {
            StudioKnob(title: "Ceiling",value: $ceiling,range: -12...0,reset: -1,step: 0.5,
                       format: { String(format: "%.1f dBFS",$0) })
                .frame(width: 105).disabled(!enabled)
            VStack(alignment: .leading,spacing: 7) {
                HStack {
                    Text("GAIN REDUCTION").font(.caption2.weight(.semibold)).tracking(0.8)
                        .foregroundStyle(StudioTheme.muted)
                    Spacer()
                    Circle().fill(reduction > 0.1 ? StudioTheme.warning : StudioTheme.muted.opacity(0.3))
                        .frame(width: 6,height: 6)
                }
                StudioDisplay(value: String(format: "−%.1f dB",reduction))
                GeometryReader { g in
                    ZStack(alignment: .leading) {
                        RoundedRectangle(cornerRadius: 2).fill(StudioTheme.recess)
                        RoundedRectangle(cornerRadius: 2).fill(StudioTheme.blue)
                            .frame(width: g.size.width*CGFloat(min(1,reduction/12)))
                    }
                }.frame(height: 7)
                    .accessibilityLabel("Maximum route gain reduction")
                HStack {
                    Text("0"); Spacer(); Text("6"); Spacer(); Text("12 dB")
                }.font(.caption2.monospacedDigit()).foregroundStyle(StudioTheme.muted)
                Text(!enabled ? "Bypassed · safety clamp remains" : (!active ? "Enable system audio" : "Linked stereo · per route"))
                    .font(.caption2).foregroundStyle(StudioTheme.muted)
            }
        }
    }
}
