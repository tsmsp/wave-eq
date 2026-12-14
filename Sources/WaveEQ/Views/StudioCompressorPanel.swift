import SwiftUI
import WaveEQCore

struct StudioCompressorPanel: View {
    @ObservedObject var model: WaveEQModel
    @ObservedObject var store: MeterStore
    private var settings: CompressorSettings { model.compressor }
    private func binding(_ key: KeyPath<CompressorSettings, Float>,
                         _ change: @escaping (inout CompressorSettings, Float) -> Void) -> Binding<Double> {
        Binding(get: { Double(model.compressor[keyPath: key]) }, set: { value in
            var next = model.compressor
            change(&next, Float(value))
            model.updateCompressor(next)
        })
    }
    var body: some View {
        let reduction = model.isActive && settings.enabled ? Double(store.overview.compressorReductionDB) : 0
        VStack(alignment: .leading, spacing: Console.Space.md) {
            HStack(alignment: .top, spacing: Console.Space.md) {
                GraphWell(height: 104) {
                    Canvas { context, size in
                        let w = max(1, size.width-30), h = max(1, size.height-22)
                        func point(_ x: Double, _ y: Double) -> CGPoint {
                            CGPoint(x: 22+w*CGFloat((x+60)/60), y: 6+h*CGFloat(-y/60))
                        }
                        for db in [-60, -40, -20, 0] {
                            var grid = Path()
                            grid.move(to: point(Double(db), 0)); grid.addLine(to: point(Double(db), -60))
                            grid.move(to: point(-60, Double(db))); grid.addLine(to: point(0, Double(db)))
                            context.stroke(grid, with: .color(GraphInk.grid), lineWidth: 1)
                            context.scaleLabel("\(db)", at: CGPoint(x: 11, y: point(0, Double(db)).y))
                            context.scaleLabel("\(db)", at: CGPoint(x: min(size.width-9, point(Double(db), 0).x), y: size.height-7))
                        }
                        var unity = Path(); unity.move(to: point(-60, -60)); unity.addLine(to: point(0, 0))
                        context.stroke(unity, with: .color(GraphInk.gridStrong), style: StrokeStyle(lineWidth: 1, dash: [3, 3]))
                        var curve = Path(); curve.move(to: point(-60, -60))
                        curve.addLine(to: point(Double(settings.threshold), Double(settings.outputDB(settings.threshold))))
                        curve.addLine(to: point(0, Double(settings.outputDB(0))))
                        context.strokeGlow(curve)
                        let knee = point(Double(settings.threshold), Double(settings.outputDB(settings.threshold)))
                        context.fill(Path(ellipseIn: CGRect(x: knee.x-3, y: knee.y-3, width: 6, height: 6)), with: .color(Console.Palette.ink))
                    }
                }
                .frame(maxWidth: 150)
                .accessibilityLabel("Static compressor transfer curve before makeup gain")
                VStack(alignment: .leading, spacing: Console.Space.sm) {
                    HStack(spacing: Console.Space.sm) {
                        Legend("Gain reduction")
                        Spacer()
                        Readout(String(format: "−%.1f dB", reduction), minWidth: 64)
                    }
                    ReductionMeter(reductionDB: reduction, maxDB: 24)
                        .accessibilityLabel("Maximum route compression")
                    HStack { Text("0"); Spacer(); Text("12"); Spacer(); Text("24 dB") }
                        .font(Console.Typeface.scale).foregroundStyle(Console.Palette.inkFaint)
                    Spacer(minLength: 0)
                    Button("Reset") { model.resetCompressor() }.buttonStyle(.consoleCompact)
                        .disabled(!settings.enabled)
                }
            }
            HStack(alignment: .top, spacing: 0) {
                ConsoleKnob(title: "Threshold", value: binding(\.threshold, { $0.setThreshold($1) }),
                            range: -60...0, reset: -18, step: 1, size: .small, format: { String(format: "%.0f dB", $0) })
                ConsoleKnob(title: "Ratio", value: binding(\.ratio, { $0.setRatio($1) }),
                            range: 1...20, reset: 3, step: 0.5, size: .small, format: { String(format: "%.1f:1", $0) })
                ConsoleKnob(title: "Attack", value: binding(\.attack, { $0.setAttack($1) }),
                            range: 1...100, reset: 10, step: 1, size: .small, format: { String(format: "%.0f ms", $0) })
                ConsoleKnob(title: "Release", value: binding(\.release, { $0.setRelease($1) }),
                            range: 20...1000, reset: 150, step: 10, size: .small, format: { String(format: "%.0f ms", $0) })
                ConsoleKnob(title: "Makeup", value: binding(\.makeup, { $0.setMakeup($1) }),
                            range: 0...6, reset: 0, step: 0.5, size: .small, format: { String(format: "+%.1f dB", $0) })
                    .disabled(!model.boosterAvailable)
            }
            .disabled(!settings.enabled)
            Note("Linked peak compressor, per route. " + (model.boosterAvailable ? "Makeup is applied before the limiter; start low." : "Makeup is bypassed until a shared route and the limiter are active."))
        }
    }
}
