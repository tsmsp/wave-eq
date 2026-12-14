import SwiftUI
import WaveEQCore

struct StudioStereoPanel: View {
    @ObservedObject var model: WaveEQModel
    var body: some View {
        VStack(alignment: .leading,spacing: 8) {
            HStack {
                Text("STEREO FIELD").font(.caption2.weight(.semibold)).tracking(1).foregroundStyle(StudioTheme.muted)
                Spacer()
                StudioDisplay(value: !model.stereo.enabled ? "BYPASS" : (model.stereo.mono || model.stereo.width == 0 ? "MONO" : "STEREO"))
            }
            StereoField(width: Double(model.stereo.effectiveWidth)).frame(height: 70)
            HStack(spacing: 10) {
                StudioKnob(title: "Width",value: Binding(get: { Double(model.stereo.width) },set: { model.setStereoWidth(Float($0)) }),
                           range: 0...1.5,reset: 1,step: 0.01,format: { "\(Int(($0*100).rounded()))%" })
                StudioKnob(title: "Crossfeed",value: Binding(get: { Double(model.stereo.crossfeed) },set: { model.setStereoCrossfeed(Float($0)) }),
                           range: 0...0.35,reset: 0,step: 0.01,format: { "\(Int(($0*100).rounded()))%" })
            }.disabled(!model.stereo.enabled || model.stereo.mono)
            HStack {
                Toggle("Mono check",isOn: Binding(get: { model.stereo.mono },set: { model.setStereoMono($0) }))
                    .toggleStyle(.checkbox).disabled(!model.stereo.enabled)
                Spacer()
                Button("Reset") { model.resetStereo() }.buttonStyle(.borderless)
            }.font(.caption)
            Text("Width 100% = original stereo. Widening reserves headroom; crossfeed narrows low frequencies. Stereo routes only. Mono check is before balance.")
                .font(.caption2).foregroundStyle(StudioTheme.muted)
            if !model.isActive {
                Text("Enable System Audio to hear changes.").font(.caption2).foregroundStyle(StudioTheme.muted)
            }
        }
    }
}

private struct StereoField: View {
    let width: Double
    var body: some View {
        Canvas { context,size in
            let cx=size.width/2, cy=size.height/2, span=max(0,(size.width-50)/2)
            let extent=span*CGFloat(min(1,max(0,width/1.5)))
            var axis=Path(); axis.move(to: CGPoint(x: 20,y: cy)); axis.addLine(to: CGPoint(x: size.width-20,y: cy))
            context.stroke(axis,with: .color(StudioTheme.edge),lineWidth: 1)
            for i in 0...8 {
                let x=20+(size.width-40)*CGFloat(i)/8
                var tick=Path();tick.move(to: CGPoint(x: x,y: cy-5));tick.addLine(to: CGPoint(x: x,y: cy+5))
                context.stroke(tick,with: .color(StudioTheme.muted.opacity(0.5)),lineWidth: 1)
            }
            let field=CGRect(x: cx-extent,y: cy-10,width: max(1,2*extent),height: 20)
            context.fill(Path(roundedRect: field,cornerRadius: 6),with: .color(StudioTheme.blue.opacity(0.18)))
            for x in [cx-extent,cx+extent] {
                context.fill(Path(ellipseIn: CGRect(x: x-4,y: cy-4,width: 8,height: 8)),with: .color(StudioTheme.blue))
            }
            context.draw(Text("L").font(.caption2).foregroundColor(StudioTheme.muted),at: CGPoint(x: 12,y: cy))
            context.draw(Text("R").font(.caption2).foregroundColor(StudioTheme.muted),at: CGPoint(x: size.width-12,y: cy))
            context.draw(Text("C").font(.caption2).foregroundColor(StudioTheme.muted),at: CGPoint(x: cx,y: cy+22))
        }.background(StudioTheme.recess,in: RoundedRectangle(cornerRadius: 5))
            .accessibilityLabel("Configured stereo width, not a live signal meter")
    }
}
