import SwiftUI
import WaveEQCore

struct StudioStereoPanel: View {
    @ObservedObject var model: WaveEQModel
    var body: some View {
        VStack(alignment: .leading, spacing: Console.Space.md) {
            HStack(spacing: Console.Space.sm) {
                Legend("Stereo field")
                Spacer()
                Readout(model.stereo.mono || model.stereo.width == 0 ? "MONO" : "STEREO", size: .small, minWidth: 56)
                    .disabled(!model.stereo.enabled)
            }
            GraphWell(height: 64) { StereoField(width: Double(model.stereo.effectiveWidth)) }
                .accessibilityLabel("Configured stereo width, not a live signal meter")
            HStack(alignment: .top, spacing: 0) {
                ConsoleKnob(title: "Width", value: Binding(get: { Double(model.stereo.width) }, set: { model.setStereoWidth(Float($0)) }),
                            range: 0...1.5, reset: 1, step: 0.01, format: { "\(Int(($0*100).rounded()))%" })
                ConsoleKnob(title: "Crossfeed", value: Binding(get: { Double(model.stereo.crossfeed) }, set: { model.setStereoCrossfeed(Float($0)) }),
                            range: 0...0.35, reset: 0, step: 0.01, format: { "\(Int(($0*100).rounded()))%" })
            }
            .disabled(!model.stereo.enabled || model.stereo.mono)
            HStack(spacing: Console.Space.sm) {
                Toggle("Mono check", isOn: Binding(get: { model.stereo.mono }, set: { model.setStereoMono($0) }))
                    .toggleStyle(.lampKey).disabled(!model.stereo.enabled)
                Spacer()
                Button("Reset") { model.resetStereo() }.buttonStyle(.consoleCompact)
            }
            Note("Width 100% is the original stereo image. Widening reserves headroom; crossfeed narrows low frequencies. Stereo routes only. Mono check runs before balance.")
            if !model.isActive { Note("Enable system audio to hear changes.") }
        }
    }
}

private struct StereoField: View {
    let width: Double
    var body: some View {
        Canvas { context, size in
            let cx = size.width/2, cy = size.height/2, span = max(0, (size.width-50)/2)
            let extent = span*CGFloat(min(1, max(0, width/1.5)))
            var axis = Path(); axis.move(to: CGPoint(x: 20, y: cy)); axis.addLine(to: CGPoint(x: size.width-20, y: cy))
            context.stroke(axis, with: .color(GraphInk.gridStrong), lineWidth: 1)
            for i in 0...8 {
                let x = 20+(size.width-40)*CGFloat(i)/8
                var tick = Path(); tick.move(to: CGPoint(x: x, y: cy-(i == 4 ? 8 : 4))); tick.addLine(to: CGPoint(x: x, y: cy+(i == 4 ? 8 : 4)))
                context.stroke(tick, with: .color(GraphInk.gridStrong), lineWidth: 1)
            }
            let field = CGRect(x: cx-extent, y: cy-11, width: max(1, 2*extent), height: 22)
            context.fill(Path(roundedRect: field, cornerRadius: 2),
                         with: .linearGradient(Gradient(colors: [Console.Palette.amber.opacity(0.05), Console.Palette.amber.opacity(0.3),
                                                                 Console.Palette.amber.opacity(0.05)]),
                                               startPoint: CGPoint(x: cx-extent, y: cy), endPoint: CGPoint(x: cx+extent, y: cy)))
            for x in [cx-extent, cx+extent] {
                var edge = Path(); edge.move(to: CGPoint(x: x, y: cy-11)); edge.addLine(to: CGPoint(x: x, y: cy+11))
                context.strokeGlow(edge, width: 1.5)
            }
            context.scaleLabel("L", at: CGPoint(x: 10, y: cy))
            context.scaleLabel("R", at: CGPoint(x: size.width-10, y: cy))
        }
    }
}
