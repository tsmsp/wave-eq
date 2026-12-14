import SwiftUI
import WaveEQCore

struct StudioExpertEQ: View {
    let bands: [ExpertBand]
    let sampleRate: Double
    @Binding var selected: Int
    let update: (ExpertBand, Int) -> Void
    private var index: Int { min(max(0, selected), bands.count-1) }
    private var band: ExpertBand { bands[index] }
    private func edit(_ change: (inout ExpertBand) -> Void) {
        var next = band
        change(&next)
        update(next, index)
    }
    var body: some View {
        VStack(alignment: .leading, spacing: Console.Space.md) {
            GraphWell(height: 150) { ExpertResponseGraph(bands: bands, sampleRate: sampleRate, selected: index) }
                .accessibilityLabel("Calculated parametric EQ frequency response, clipped to minus 30 through plus 18 decibels")
            HStack(spacing: Console.Space.xs) {
                ForEach(bands.indices, id: \.self) { i in
                    let on = i == index
                    Button { selected = i } label: {
                        VStack(spacing: 2) {
                            HStack(spacing: 4) {
                                Lamp(lit: bands[i].enabled, size: 4)
                                Text("B\(i+1)").font(Console.Typeface.key)
                                    .foregroundStyle(on ? Console.Palette.ink : Console.Palette.inkMuted)
                            }
                            Text(Self.hz(bands[i].frequency)).font(Console.Typeface.readoutSmall)
                                .foregroundStyle(bands[i].enabled ? Console.Palette.amber : Console.Palette.amberDim)
                                .lineLimit(1).minimumScaleFactor(0.7)
                        }
                        .frame(maxWidth: .infinity).padding(.vertical, 4)
                        .background(KeyCap(pressed: on))
                        .overlay(RoundedRectangle(cornerRadius: Console.Radius.key)
                            .strokeBorder(on ? Console.Palette.amber.opacity(0.7) : .clear, lineWidth: 1))
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Band \(i+1), \(Self.hz(bands[i].frequency))")
                    .accessibilityAddTraits(on ? .isSelected : [])
                }
            }
            HStack(alignment: .center, spacing: Console.Space.md) {
                VStack(alignment: .leading, spacing: Console.Space.sm) {
                    Toggle("Band \(index+1)", isOn: Binding(get: { band.enabled }, set: { value in edit { $0.enabled = value } }))
                        .toggleStyle(.lampKey)
                    DisplayMenu(title: "Filter type", value: band.type.rawValue, minWidth: 110) {
                        Picker("Filter type", selection: Binding(get: { band.type }, set: { value in edit { $0.type = value } })) {
                            ForEach(ExpertFilterType.allCases) { type in Text(type.rawValue).tag(type) }
                        }
                        .pickerStyle(.inline).labelsHidden()
                    }
                }
                .fixedSize()
                HStack(alignment: .top, spacing: 0) {
                    ConsoleKnob(title: "Frequency", value: Binding(get: { log10(band.frequency) }, set: { value in edit { $0.setFrequency(pow(10, value)) } }),
                                range: log10(20.0)...log10(20000.0), reset: log10(ExpertEQ.flat[index].frequency), step: 0.01,
                                format: { Self.hz(pow(10, $0)) })
                    ConsoleKnob(title: "Gain", value: Binding(get: { band.gain }, set: { value in edit { $0.setGain(value) } }),
                                range: -12...12, reset: 0, step: 0.5, bipolar: true, format: { String(format: "%+.1f dB", $0) })
                        .disabled(!band.type.usesGain)
                    ConsoleKnob(title: "Q", value: Binding(get: { band.q }, set: { value in edit { $0.setQ(value) } }),
                                range: 0.2...10, reset: 1.41421356, step: 0.05, format: { String(format: "%.2f", $0) })
                        .disabled(!band.type.usesQ)
                }
                .disabled(!band.enabled)
            }
            if !ExpertEQ.supported(band, sampleRate: sampleRate) {
                Note("Band bypassed at this output sample rate. Lower its frequency.", tone: .warning)
            } else {
                Note("Six parametric bands. The response is drawn before Smart Gain and the limiter. Shelves use a fixed slope.")
            }
        }
    }
    static func hz(_ value: Double) -> String {
        value >= 1000 ? String(format: "%.2f k", value/1000) : String(format: "%.0f Hz", value)
    }
}

private struct ExpertResponseGraph: View {
    let bands: [ExpertBand]
    let sampleRate: Double
    let selected: Int
    var body: some View {
        let filters = bands.map { ExpertEQ.coefficients($0, sampleRate: sampleRate) }
        Canvas { context, size in
            let w = max(1, size.width-34), h = max(1, size.height-22)
            let top = 18.0, bottom = -30.0
            let high = max(20.1, min(20000, sampleRate/2))
            func x(_ frequency: Double) -> CGFloat {
                26+w*CGFloat(log(max(20, frequency)/20)/log(high/20))
            }
            func y(_ db: Double) -> CGFloat { 6+h*CGFloat((top-min(top, max(bottom, db)))/(top-bottom)) }
            for db in [-30, -18, -6, 0, 6, 18] {
                var line = Path()
                line.move(to: CGPoint(x: 26, y: y(Double(db))))
                line.addLine(to: CGPoint(x: size.width-8, y: y(Double(db))))
                context.stroke(line, with: .color(db == 0 ? GraphInk.gridStrong : GraphInk.grid), lineWidth: 1)
                context.scaleLabel("\(db)", at: CGPoint(x: 12, y: y(Double(db))))
            }
            for hz in [20.0, 50, 100, 200, 500, 1000, 2000, 5000, 10000, 20000] where hz <= high {
                var line = Path()
                line.move(to: CGPoint(x: x(hz), y: 6)); line.addLine(to: CGPoint(x: x(hz), y: 6+h))
                context.stroke(line, with: .color(GraphInk.grid), lineWidth: 1)
                if [20.0, 100, 1000, 10000].contains(hz) || hz == 20000 {
                    context.scaleLabel(hz >= 1000 ? "\(Int(hz/1000))k" : "\(Int(hz))",
                                       at: CGPoint(x: min(size.width-12, max(26, x(hz))), y: size.height-7))
                }
            }
            var path = Path()
            for i in 0...240 {
                let frequency = 20*pow(high/20, Double(i)/240)
                let point = CGPoint(x: x(frequency), y: y(ExpertEQ.responseDB(filters, frequency: frequency, sampleRate: sampleRate)))
                if i == 0 { path.move(to: point) } else { path.addLine(to: point) }
            }
            var area = path
            area.addLine(to: CGPoint(x: x(high), y: y(0)))
            area.addLine(to: CGPoint(x: x(20), y: y(0)))
            area.closeSubpath()
            context.fill(area, with: GraphInk.fill(6, y(0)))
            context.strokeGlow(path)
            for i in bands.indices where bands[i].enabled && bands[i].frequency <= high && ExpertEQ.supported(bands[i], sampleRate: sampleRate) {
                let frequency = bands[i].frequency
                let point = CGPoint(x: x(frequency), y: y(ExpertEQ.responseDB(filters, frequency: frequency, sampleRate: sampleRate)))
                let r: CGFloat = i == selected ? 5 : 3
                if i == selected {
                    var marker = Path(); marker.move(to: CGPoint(x: point.x, y: 6)); marker.addLine(to: CGPoint(x: point.x, y: 6+h))
                    context.stroke(marker, with: .color(Console.Palette.ink.opacity(0.18)), style: StrokeStyle(lineWidth: 1, dash: [2, 3]))
                }
                context.fill(Path(ellipseIn: CGRect(x: point.x-r, y: point.y-r, width: 2*r, height: 2*r)),
                             with: .color(i == selected ? Console.Palette.ink : Console.Palette.amber))
                context.draw(Text("\(i+1)").font(Console.Typeface.scale).foregroundColor(i == selected ? Console.Palette.ink : GraphInk.label),
                             at: CGPoint(x: point.x, y: point.y-r-7))
            }
        }
    }
}
