import SwiftUI
import WaveEQCore

struct StudioCompressorPanel: View {
    @ObservedObject var model: WaveEQModel
    @ObservedObject var store: MeterStore
    private var settings: CompressorSettings { model.compressor }
    private func binding(_ key: KeyPath<CompressorSettings,Float>,
                         _ change: @escaping (inout CompressorSettings,Float)->Void)->Binding<Double> {
        Binding(get: { Double(model.compressor[keyPath: key]) },set: { value in
            var next=model.compressor
            change(&next,Float(value))
            model.updateCompressor(next)
        })
    }
    var body: some View {
        let reduction=model.isActive && settings.enabled ? store.overview.compressorReductionDB : 0
        VStack(alignment: .leading,spacing: 8) {
            Canvas { context,size in
                let w=max(1,size.width-28),h=max(1,size.height-22)
                func point(_ x: Double,_ y: Double)->CGPoint {
                    CGPoint(x: 20+w*CGFloat((x+60)/60),y: 5+h*CGFloat(-y/60))
                }
                for db in [-60,-40,-20,0] {
                    var grid=Path()
                    grid.move(to: point(Double(db),0));grid.addLine(to: point(Double(db),-60))
                    grid.move(to: point(-60,Double(db)));grid.addLine(to: point(0,Double(db)))
                    context.stroke(grid,with: .color(StudioTheme.edge),lineWidth: 1)
                    context.draw(Text("\(db)").font(.system(size: 8,design: .monospaced)).foregroundColor(StudioTheme.muted),
                                 at: CGPoint(x: 10,y: point(0,Double(db)).y))
                    context.draw(Text("\(db)").font(.system(size: 8,design: .monospaced)).foregroundColor(StudioTheme.muted),
                                 at: CGPoint(x: min(size.width-9,point(Double(db),0).x),y: size.height-7))
                }
                var unity=Path();unity.move(to: point(-60,-60));unity.addLine(to: point(0,0))
                context.stroke(unity,with: .color(StudioTheme.muted.opacity(0.5)),style: StrokeStyle(lineWidth: 1,dash: [3,3]))
                var curve=Path();curve.move(to: point(-60,-60))
                curve.addLine(to: point(Double(settings.threshold),Double(settings.outputDB(settings.threshold))))
                curve.addLine(to: point(0,Double(settings.outputDB(0))))
                context.stroke(curve,with: .color(StudioTheme.blue),lineWidth: 2)
            }.frame(height: 98).background(StudioTheme.recess,in: RoundedRectangle(cornerRadius: 5))
                .accessibilityLabel("Static compressor transfer curve before makeup gain")
            HStack {
                Text("GAIN REDUCTION").font(.caption2.weight(.semibold)).tracking(0.8).foregroundStyle(StudioTheme.muted)
                Spacer()
                StudioDisplay(value: String(format: "−%.1f dB",reduction))
            }
            GeometryReader { g in
                ZStack(alignment: .leading) {
                    RoundedRectangle(cornerRadius: 2).fill(StudioTheme.recess)
                    RoundedRectangle(cornerRadius: 2).fill(StudioTheme.blue)
                        .frame(width: g.size.width*CGFloat(min(1,reduction/24)))
                }
            }.frame(height: 7).accessibilityLabel("Maximum route compression")
            HStack(spacing: 6) {
                StudioKnob(title: "Threshold",value: binding(\.threshold,{ $0.setThreshold($1) }),
                           range: -60...0,reset: -18,step: 1,format: { String(format: "%.0f dBFS",$0) })
                StudioKnob(title: "Ratio",value: binding(\.ratio,{ $0.setRatio($1) }),
                           range: 1...20,reset: 3,step: 0.5,format: { String(format: "%.1f:1",$0) })
                StudioKnob(title: "Makeup",value: binding(\.makeup,{ $0.setMakeup($1) }),
                           range: 0...6,reset: 0,step: 0.5,format: { String(format: "+%.1f dB",$0) })
                    .disabled(!model.boosterAvailable)
            }.disabled(!settings.enabled)
            HStack(spacing: 6) {
                StudioKnob(title: "Attack",value: binding(\.attack,{ $0.setAttack($1) }),
                           range: 1...100,reset: 10,step: 1,format: { String(format: "%.0f ms",$0) })
                StudioKnob(title: "Release",value: binding(\.release,{ $0.setRelease($1) }),
                           range: 20...1000,reset: 150,step: 10,format: { String(format: "%.0f ms",$0) })
                Button("Reset") { model.resetCompressor() }.buttonStyle(.borderless).font(.caption)
                    .frame(maxWidth: .infinity)
            }.disabled(!settings.enabled)
            Text("Linked peak compressor · per route. " + (model.boosterAvailable ? "Makeup before limiter; start low." : "Makeup bypassed until a shared route and limiter are active."))
                .font(.caption2).foregroundStyle(StudioTheme.muted)
        }
    }
}
