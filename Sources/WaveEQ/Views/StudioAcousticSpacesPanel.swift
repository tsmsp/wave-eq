import SwiftUI
import WaveEQCore

struct StudioAcousticSpacesPanel: View {
    @ObservedObject var model: WaveEQModel
    private func binding(_ key: KeyPath<SpaceParameters,Float>,
                         _ change: @escaping (inout SpaceParameters,Float)->Void)->Binding<Double> {
        Binding(get: { Double(model.space.parameters[keyPath: key]) },set: { value in
            var next=model.space
            change(&next.parameters,Float(value))
            model.updateSpace(next)
        })
    }
    var body: some View {
        let settings=model.space
        VStack(alignment: .leading,spacing: 8) {
            HStack {
                Picker("Acoustic space",selection: Binding(get: { model.space.preset },set: { model.selectSpace($0) })) {
                    ForEach(AcousticSpace.allCases) { space in Text(space.rawValue).tag(space) }
                }.labelsHidden().accessibilityLabel("Acoustic space preset")
                StudioDisplay(value: !settings.enabled ? "BYPASS" : (settings.customized ? "CUSTOM" : "ON"))
            }
            Canvas { context,size in
                let mid=size.height/2
                var axis=Path()
                axis.move(to: CGPoint(x: 6,y: mid));axis.addLine(to: CGPoint(x: size.width-6,y: mid))
                context.stroke(axis,with: .color(StudioTheme.edge),lineWidth: 1)
                // Illustrative RT60 envelope, not a measured live impulse response.
                let delay=Double(settings.parameters.preDelay)/1000
                let decay=Double(settings.parameters.decay)
                let duration=max(0.2,delay+decay)
                for i in 0..<72 {
                    let t=duration*Double(i)/71
                    let amp=t<delay || !settings.enabled ? 0 : pow(10,-3*(t-delay)/decay)*Double(settings.parameters.mix)/100
                    let x=6+(size.width-12)*CGFloat(i)/71
                    let h=CGFloat(amp)*mid*0.9
                    var line=Path();line.move(to: CGPoint(x: x,y: mid-h));line.addLine(to: CGPoint(x: x,y: mid+h))
                    context.stroke(line,with: .color(StudioTheme.blue),lineWidth: 2)
                }
            }.frame(height: 64).background(StudioTheme.recess,in: RoundedRectangle(cornerRadius: 5))
                .accessibilityLabel("Illustrative reverb decay envelope, not a live measurement")
            HStack {
                Text("REVERB TAIL · ESTIMATE").font(.caption2).foregroundStyle(StudioTheme.muted)
                Spacer()
                Text(String(format: "%.1f s",settings.parameters.decay)).font(.caption2.monospacedDigit())
                    .foregroundStyle(StudioTheme.blue)
            }
            HStack(spacing: 6) {
                StudioKnob(title: "Room Size",value: binding(\.size,{ $0.setSize($1) }),
                           range: 0...100,reset: Double(settings.preset.parameters.size),step: 1,format: { String(format: "%.0f%%",$0) })
                StudioKnob(title: "Decay",value: binding(\.decay,{ $0.setDecay($1) }),
                           range: 0.2...10,reset: Double(settings.preset.parameters.decay),step: 0.1,format: { String(format: "%.1f s",$0) })
                StudioKnob(title: "Wet Mix",value: binding(\.mix,{ $0.setMix($1) }),
                           range: 0...100,reset: Double(settings.preset.parameters.mix),step: 1,format: { String(format: "%.0f%%",$0) })
            }.disabled(!settings.enabled)
            HStack(spacing: 6) {
                StudioKnob(title: "Damping",value: binding(\.damping,{ $0.setDamping($1) }),
                           range: 0...100,reset: Double(settings.preset.parameters.damping),step: 1,format: { String(format: "%.0f%%",$0) })
                StudioKnob(title: "Pre-delay",value: binding(\.preDelay,{ $0.setPreDelay($1) }),
                           range: 0...100,reset: Double(settings.preset.parameters.preDelay),step: 1,format: { String(format: "%.0f ms",$0) })
                Button("Reset") { model.resetSpace() }.buttonStyle(.borderless).font(.caption)
                    .frame(maxWidth: .infinity)
            }.disabled(!settings.enabled)
            Text("Algorithmic stereo reverb · per route. Dry signal is immediate; wet reflections are delayed. Settings are global.")
                .font(.caption2).foregroundStyle(StudioTheme.muted)
        }
    }
}
