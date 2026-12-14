import SwiftUI
import WaveEQCore

struct StudioAcousticSpacesPanel: View {
    @ObservedObject var model: WaveEQModel
    private func binding(_ key: KeyPath<SpaceParameters, Float>,
                         _ change: @escaping (inout SpaceParameters, Float) -> Void) -> Binding<Double> {
        Binding(get: { Double(model.space.parameters[keyPath: key]) }, set: { value in
            var next = model.space
            change(&next.parameters, Float(value))
            model.updateSpace(next)
        })
    }
    var body: some View {
        let settings = model.space
        VStack(alignment: .leading, spacing: Console.Space.md) {
            HStack(spacing: Console.Space.sm) {
                Legend("Space")
                DisplayMenu(title: "Acoustic space preset", value: settings.preset.rawValue + (settings.customized ? " (edited)" : "")) {
                    Picker("Acoustic space", selection: Binding(get: { model.space.preset }, set: { model.selectSpace($0) })) {
                        ForEach(AcousticSpace.allCases) { space in Text(space.rawValue).tag(space) }
                    }
                    .pickerStyle(.inline).labelsHidden()
                }
                Button("Reset") { model.resetSpace() }.buttonStyle(.consoleCompact).disabled(!settings.enabled)
            }
            GraphWell(height: 60) {
                Canvas { context, size in
                    let mid = size.height/2
                    var axis = Path()
                    axis.move(to: CGPoint(x: 6, y: mid)); axis.addLine(to: CGPoint(x: size.width-6, y: mid))
                    context.stroke(axis, with: .color(GraphInk.gridStrong), lineWidth: 1)
                    // Illustrative RT60 envelope, not a measured live impulse response.
                    let delay = Double(settings.parameters.preDelay)/1000
                    let decay = Double(settings.parameters.decay)
                    let duration = max(0.2, delay+decay)
                    let count = max(24, Int((size.width-12)/4))
                    for i in 0..<count {
                        let t = duration*Double(i)/Double(count-1)
                        let amp = t < delay || !settings.enabled ? 0 : pow(10, -3*(t-delay)/decay)*Double(settings.parameters.mix)/100
                        let x = 6+(size.width-12)*CGFloat(i)/CGFloat(count-1)
                        let h = CGFloat(amp)*mid*0.9
                        var line = Path(); line.move(to: CGPoint(x: x, y: mid-h)); line.addLine(to: CGPoint(x: x, y: mid+h))
                        context.stroke(line, with: .color(Console.Palette.amber.opacity(0.35+0.65*amp)), lineWidth: 2)
                    }
                    context.scaleLabel(String(format: "RT60 %.1f s", settings.parameters.decay),
                                       at: CGPoint(x: size.width-8, y: 9), anchor: .trailing)
                }
            }
            .accessibilityLabel("Illustrative reverb decay envelope, not a live measurement")
            HStack(alignment: .top, spacing: 0) {
                ConsoleKnob(title: "Room", value: binding(\.size, { $0.setSize($1) }),
                            range: 0...100, reset: Double(settings.preset.parameters.size), step: 1, size: .small, format: { String(format: "%.0f%%", $0) })
                ConsoleKnob(title: "Decay", value: binding(\.decay, { $0.setDecay($1) }),
                            range: 0.2...10, reset: Double(settings.preset.parameters.decay), step: 0.1, size: .small, format: { String(format: "%.1f s", $0) })
                ConsoleKnob(title: "Pre-delay", value: binding(\.preDelay, { $0.setPreDelay($1) }),
                            range: 0...100, reset: Double(settings.preset.parameters.preDelay), step: 1, size: .small, format: { String(format: "%.0f ms", $0) })
                ConsoleKnob(title: "Damping", value: binding(\.damping, { $0.setDamping($1) }),
                            range: 0...100, reset: Double(settings.preset.parameters.damping), step: 1, size: .small, format: { String(format: "%.0f%%", $0) })
                ConsoleKnob(title: "Wet", value: binding(\.mix, { $0.setMix($1) }),
                            range: 0...100, reset: Double(settings.preset.parameters.mix), step: 1, size: .small, format: { String(format: "%.0f%%", $0) })
            }
            .disabled(!settings.enabled)
            Note("Algorithmic stereo reverb, per route. The dry signal is immediate; wet reflections are delayed. Settings are global.")
        }
    }
}
