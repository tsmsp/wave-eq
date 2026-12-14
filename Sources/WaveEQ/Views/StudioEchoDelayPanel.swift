import SwiftUI
import WaveEQCore

struct StudioEchoDelayPanel: View {
    @ObservedObject var model: WaveEQModel
    private func binding(_ key: KeyPath<EchoParameters, Float>,
                         _ change: @escaping (inout EchoParameters, Float) -> Void) -> Binding<Double> {
        Binding(get: { Double(model.echo.parameters[keyPath: key]) }, set: { value in
            var next = model.echo
            change(&next.parameters, Float(value))
            model.updateEcho(next)
        })
    }
    var body: some View {
        let settings = model.echo
        let p = settings.parameters
        VStack(alignment: .leading, spacing: Console.Space.md) {
            HStack(spacing: Console.Space.sm) {
                Legend("Echo")
                DisplayMenu(title: "Echo preset", value: settings.preset.rawValue + (settings.customized ? " (edited)" : "")) {
                    Picker("Echo preset", selection: Binding(get: { model.echo.preset }, set: { model.selectEcho($0) })) {
                        ForEach(EchoPreset.allCases) { preset in Text(preset.rawValue).tag(preset) }
                    }
                    .pickerStyle(.inline).labelsHidden()
                }
                Button("Reset") { model.resetEcho() }.buttonStyle(.consoleCompact).disabled(!settings.enabled)
            }
            GraphWell(height: 60) {
                Canvas { context, size in
                    let mid = size.height/2
                    var axis = Path()
                    axis.move(to: CGPoint(x: 8, y: mid)); axis.addLine(to: CGPoint(x: size.width-8, y: mid))
                    context.stroke(axis, with: .color(GraphInk.gridStrong), lineWidth: 1)
                    let mix = settings.enabled ? Double(p.mix)/100 : 0
                    let feedback = Double(p.feedback)/100
                    for i in 0...6 {
                        let x = 14+(size.width-28)*CGFloat(i)/6
                        let a = i == 0 ? 1-mix : mix*(1-feedback)*pow(feedback, Double(i-1))
                        let h = CGFloat(a)*mid*0.85
                        let sign: CGFloat = p.pingPong && i > 0 && i % 2 == 0 ? -1 : 1
                        var line = Path()
                        line.move(to: CGPoint(x: x, y: mid))
                        line.addLine(to: CGPoint(x: x, y: mid-sign*h))
                        if i == 0 {
                            context.stroke(line, with: .color(Console.Palette.ink.opacity(0.6)), style: StrokeStyle(lineWidth: 3, lineCap: .round))
                        } else {
                            context.strokeGlow(line, width: 3)
                        }
                    }
                    context.scaleLabel(String(format: "%.0f ms", p.time), at: CGPoint(x: size.width-8, y: 9), anchor: .trailing)
                }
            }
            .accessibilityLabel("Illustrative echo repeats, not a live signal meter")
            HStack(alignment: .top, spacing: 0) {
                ConsoleKnob(title: "Delay", value: binding(\.time, { $0.setTime($1) }),
                            range: 20...1000, reset: Double(settings.preset.parameters.time), step: 5, size: .small, format: { String(format: "%.0f ms", $0) })
                ConsoleKnob(title: "Feedback", value: binding(\.feedback, { $0.setFeedback($1) }),
                            range: 0...80, reset: Double(settings.preset.parameters.feedback), step: 1, size: .small, format: { String(format: "%.0f%%", $0) })
                ConsoleKnob(title: "Damping", value: binding(\.damping, { $0.setDamping($1) }),
                            range: 0...100, reset: Double(settings.preset.parameters.damping), step: 1, size: .small, format: { String(format: "%.0f%%", $0) })
                ConsoleKnob(title: "Wet", value: binding(\.mix, { $0.setMix($1) }),
                            range: 0...100, reset: Double(settings.preset.parameters.mix), step: 1, size: .small, format: { String(format: "%.0f%%", $0) })
            }
            .disabled(!settings.enabled)
            HStack(alignment: .top, spacing: Console.Space.md) {
                Toggle("Ping pong", isOn: Binding(get: { model.echo.parameters.pingPong }, set: { value in
                    var next = model.echo; next.parameters.pingPong = value; model.updateEcho(next)
                }))
                .toggleStyle(.lampKey).disabled(!settings.enabled)
                Note("Stereo delay after the reverb. Ping pong alternates repeats left and right. Feedback-compensated mix; damping applies to repeats. Settings are global.")
            }
        }
    }
}
