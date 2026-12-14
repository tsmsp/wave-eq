import SwiftUI
import WaveEQCore

struct StudioEchoDelayPanel: View {
    @ObservedObject var model: WaveEQModel
    private func binding(_ key: KeyPath<EchoParameters,Float>,
                         _ change: @escaping (inout EchoParameters,Float)->Void)->Binding<Double> {
        Binding(get: { Double(model.echo.parameters[keyPath: key]) },set: { value in
            var next=model.echo
            change(&next.parameters,Float(value))
            model.updateEcho(next)
        })
    }
    var body: some View {
        let settings=model.echo
        let p=settings.parameters
        VStack(alignment: .leading,spacing: 8) {
            HStack {
                Picker("Echo preset",selection: Binding(get: { model.echo.preset },set: { model.selectEcho($0) })) {
                    ForEach(EchoPreset.allCases) { preset in Text(preset.rawValue).tag(preset) }
                }.labelsHidden().accessibilityLabel("Echo preset")
                StudioDisplay(value: !settings.enabled ? "BYPASS" : (settings.customized ? "CUSTOM" : "ON"))
            }
            Canvas { context,size in
                let mid=size.height/2
                var axis=Path()
                axis.move(to: CGPoint(x: 8,y: mid));axis.addLine(to: CGPoint(x: size.width-8,y: mid))
                context.stroke(axis,with: .color(StudioTheme.edge),lineWidth: 1)
                let mix=settings.enabled ? Double(p.mix)/100 : 0
                let feedback=Double(p.feedback)/100
                for i in 0...6 {
                    let x=8+(size.width-16)*CGFloat(i)/6
                    let a=i==0 ? 1-mix : mix*(1-feedback)*pow(feedback,Double(i-1))
                    let h=CGFloat(a)*mid*0.85
                    let sign: CGFloat=p.pingPong && i>0 && i%2==0 ? -1 : 1
                    var line=Path()
                    line.move(to: CGPoint(x: x,y: mid))
                    line.addLine(to: CGPoint(x: x,y: mid-sign*h))
                    context.stroke(line,with: .color(i==0 ? StudioTheme.muted : StudioTheme.blue),lineWidth: 3)
                }
            }.frame(height: 60).background(StudioTheme.recess,in: RoundedRectangle(cornerRadius: 5))
                .accessibilityLabel("Illustrative echo repeats, not a live signal meter")
            HStack {
                Text("ECHO REPEATS · ESTIMATE").font(.caption2).foregroundStyle(StudioTheme.muted)
                Spacer()
                Text(String(format: "%.0f ms",p.time)).font(.caption2.monospacedDigit()).foregroundStyle(StudioTheme.blue)
            }
            HStack(spacing: 6) {
                StudioKnob(title: "Delay",value: binding(\.time,{ $0.setTime($1) }),
                           range: 20...1000,reset: Double(settings.preset.parameters.time),step: 5,format: { String(format: "%.0f ms",$0) })
                StudioKnob(title: "Feedback",value: binding(\.feedback,{ $0.setFeedback($1) }),
                           range: 0...80,reset: Double(settings.preset.parameters.feedback),step: 1,format: { String(format: "%.0f%%",$0) })
                StudioKnob(title: "Wet Mix",value: binding(\.mix,{ $0.setMix($1) }),
                           range: 0...100,reset: Double(settings.preset.parameters.mix),step: 1,format: { String(format: "%.0f%%",$0) })
            }.disabled(!settings.enabled)
            HStack(spacing: 6) {
                StudioKnob(title: "Damping",value: binding(\.damping,{ $0.setDamping($1) }),
                           range: 0...100,reset: Double(settings.preset.parameters.damping),step: 1,format: { String(format: "%.0f%%",$0) })
                VStack(alignment: .leading,spacing: 8) {
                    Toggle("Ping Pong",isOn: Binding(get: { model.echo.parameters.pingPong },set: { value in
                        var next=model.echo;next.parameters.pingPong=value;model.updateEcho(next)
                    })).toggleStyle(.checkbox)
                    Button("Reset") { model.resetEcho() }.buttonStyle(.borderless)
                }.font(.caption).frame(maxWidth: .infinity)
            }.disabled(!settings.enabled)
            Text("Independent stereo delay · after reverb. Ping Pong alternates repeats in stereo. Feedback-compensated mix; damping applies to repeats. Global settings.")
                .font(.caption2).foregroundStyle(StudioTheme.muted)
        }
    }
}
