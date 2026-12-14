import SwiftUI
import WaveEQCore

/// LED-column analyzer on smoked glass.
struct SpectrumDisplay: View {
    @ObservedObject var store: MeterStore
    let active: Bool
    var body: some View {
        let meter = store.overview
        VStack(alignment: .leading, spacing: Console.Space.sm) {
            HStack(spacing: Console.Space.sm) {
                Legend(active ? "Post-EQ" : "Signal off")
                Spacer()
                Legend("Peak", small: true)
                Readout(String(format: "%.0f dB", AudioMeter.db(active ? meter.peak : 0)), size: .small, minWidth: 50)
            }
            GraphWell(height: 92) {
                Canvas { context, size in
                    let count = AudioMeter.bandCount
                    let inset: CGFloat = 8
                    let gap: CGFloat = 3
                    let colWidth = (size.width-2*inset-CGFloat(count-1)*gap)/CGFloat(count)
                    let pitch: CGFloat = 4
                    let rows = Int((size.height-2*inset)/pitch)
                    for db in stride(from: 0, through: 60, by: 12) {
                        let y = inset+(size.height-2*inset)*CGFloat(db)/60
                        var grid = Path()
                        grid.move(to: CGPoint(x: inset, y: y)); grid.addLine(to: CGPoint(x: size.width-inset, y: y))
                        context.stroke(grid, with: .color(GraphInk.grid), lineWidth: 1)
                    }
                    for band in 0..<count {
                        let level = active ? AudioMeter.normalized(meter.bands[band]) : 0
                        let litRows = Int((level*Double(rows)).rounded())
                        let x = inset+CGFloat(band)*(colWidth+gap)
                        for r in 0..<rows {
                            let y = size.height-inset-CGFloat(r+1)*pitch+1
                            let on = r < litRows
                            let heat = Double(r)/Double(max(1, rows-1))
                            let color = on ? Console.Palette.amber.opacity(0.45+0.55*heat) : Console.Palette.amber.opacity(0.05)
                            context.fill(Path(CGRect(x: x, y: y, width: colWidth, height: pitch-1)), with: .color(color))
                        }
                    }
                }
            }
            .accessibilityLabel("Measured mono spectrum")
            HStack {
                Text("25 Hz"); Spacer(); Text("1 kHz"); Spacer(); Text("20 kHz")
            }
            .font(Console.Typeface.scale).foregroundStyle(Console.Palette.inkFaint)
            Note("Highest measured channel, not the final output mix.")
        }
    }
}
