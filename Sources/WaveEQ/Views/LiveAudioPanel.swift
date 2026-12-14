import SwiftUI
import WaveEQCore

struct StudioSpectrum: View {
    @ObservedObject var store: MeterStore
    let active: Bool
    var body: some View {
        let meter = store.overview
        VStack(alignment: .leading,spacing: 5) {
            HStack {
                Text(active ? "POST-EQ" : "OFF").font(.caption2.monospacedDigit()).foregroundStyle(StudioTheme.muted)
                Spacer()
                StudioDisplay(value: String(format: "%.0f dB",AudioMeter.db(meter.peak)))
            }
            HStack(alignment: .bottom,spacing: 3) {
                ForEach(0..<AudioMeter.bandCount,id: \.self) { i in
                    GeometryReader { g in
                        VStack {
                            Spacer(minLength: 0)
                            RoundedRectangle(cornerRadius: 1)
                                .fill(LinearGradient(colors: [StudioTheme.blue,StudioTheme.blue.opacity(0.25)],startPoint: .top,endPoint: .bottom))
                                .frame(height: max(1,g.size.height*CGFloat(AudioMeter.normalized(meter.bands[i]))))
                        }.frame(maxWidth: .infinity,maxHeight: .infinity)
                    }
                }
            }.frame(height: 53).padding(7)
                .background(StudioTheme.recess,in: RoundedRectangle(cornerRadius: 4))
                .accessibilityLabel("Measured mono spectrum")
            HStack {
                Text("25 Hz"); Spacer(); Text("20 kHz")
            }.font(.caption2.monospacedDigit()).foregroundStyle(StudioTheme.muted)
            Text("Highest measured channel · not final output mix").font(.caption2).foregroundStyle(StudioTheme.muted)
        }
    }
}
