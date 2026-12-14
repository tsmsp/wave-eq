import SwiftUI
import WaveEQCore

struct LiveAudioPanel: View {
    @ObservedObject var store: MeterStore
    let active: Bool
    @Binding var enabled: Bool
    var body: some View {
        let meter = store.overview
        VStack(alignment: .leading, spacing: 7) {
            HStack {
                Text("Live spectrum").font(.headline)
                Spacer()
                Toggle("Live spectrum", isOn: $enabled).labelsHidden().toggleStyle(.switch).controlSize(.small)
                    .help("Enable or disable spectrum analysis")
            }
            if enabled {
            HStack(alignment: .bottom, spacing: 3) {
                ForEach(0..<AudioMeter.bandCount, id: \.self) { i in
                    GeometryReader { g in
                        VStack {
                            Spacer(minLength: 0)
                            RoundedRectangle(cornerRadius: 2)
                                .fill(Color.accentColor.gradient)
                                .frame(height: max(2,g.size.height*CGFloat(AudioMeter.normalized(meter.bands[i]))))
                        }.frame(maxWidth: .infinity, maxHeight: .infinity)
                    }
                }
            }.frame(height: 55).padding(6)
                .background(Color.primary.opacity(0.04), in: RoundedRectangle(cornerRadius: 6))
                .accessibilityLabel("Measured mono spectrum by frequency")
            HStack {
                Text("25 Hz"); Spacer(); Text("20 kHz")
            }.font(.caption2.monospacedDigit()).foregroundStyle(.secondary)
            LevelBar(meter: meter)
            Text("Highest measured channel · not final output mix").font(.caption2).foregroundStyle(.secondary)
            }
        }.padding(12)
            .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 12))
            .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(Color.primary.opacity(0.08)))
    }
}
struct ChannelMeterRow: View {
    @ObservedObject var store: MeterStore
    let key: String
    let active: Bool
    var body: some View {
        if !active {
            Text("Audio processing off").font(.caption2).foregroundStyle(.secondary)
        } else if let meter = store.channels[key] {
            LevelBar(meter: meter).padding(.horizontal, 10)
        } else {
            Text("Shared channel — no separate meter").font(.caption2).foregroundStyle(.secondary).padding(.horizontal,10)
        }
    }
}
private struct LevelBar: View {
    let meter: AudioMeter
    var body: some View {
        HStack(spacing: 7) {
            GeometryReader { g in
                ZStack(alignment: .leading) {
                    Capsule().fill(Color.secondary.opacity(0.15))
                    Capsule().fill(Color.green).frame(width: g.size.width*CGFloat(AudioMeter.normalized(meter.rms)))
                    Rectangle().fill(meter.peak >= 0.98 ? Color.orange : Color.primary.opacity(0.75))
                        .frame(width: 2)
                        .offset(x: max(0,g.size.width*CGFloat(AudioMeter.normalized(meter.peak))-2))
                }
            }.frame(height: 6)
            Text(String(format: "%.0f dB", AudioMeter.db(meter.peak)))
                .font(.caption2.monospacedDigit()).foregroundStyle(.secondary).frame(width: 52,alignment: .trailing)
        }.accessibilityLabel("RMS and peak level")
    }
}
