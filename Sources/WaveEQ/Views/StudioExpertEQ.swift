import SwiftUI
import WaveEQCore

struct StudioExpertEQ: View {
    let bands: [ExpertBand]
    let sampleRate: Double
    @Binding var selected: Int
    let update: (ExpertBand,Int) -> Void
    private var index: Int { min(max(0,selected),bands.count-1) }
    private var band: ExpertBand { bands[index] }
    private func edit(_ change: (inout ExpertBand)->Void) {
        var next=band
        change(&next)
        update(next,index)
    }
    var body: some View {
        VStack(alignment: .leading,spacing: 8) {
            ExpertResponseGraph(bands: bands,sampleRate: sampleRate,selected: index).frame(height: 124)
            HStack(spacing: 4) {
                ForEach(bands.indices,id: \.self) { i in
                    Button {
                        selected=i
                    } label: {
                        VStack(spacing: 3) {
                            Text("B\(i+1)").font(.caption.weight(.semibold))
                            Text(Self.hz(bands[i].frequency)).font(.system(size: 9,design: .monospaced))
                                .lineLimit(1).minimumScaleFactor(0.7)
                        }.frame(maxWidth: .infinity).padding(.vertical,5)
                            .background(i==index ? StudioTheme.blue.opacity(0.2) : StudioTheme.recess,in: RoundedRectangle(cornerRadius: 4))
                            .foregroundStyle(bands[i].enabled ? StudioTheme.platinum : StudioTheme.muted)
                            .overlay(RoundedRectangle(cornerRadius: 4).strokeBorder(i==index ? StudioTheme.blue : StudioTheme.edge))
                    }.buttonStyle(.plain).accessibilityLabel("Band \(i+1), \(Self.hz(bands[i].frequency))")
                }
            }
            HStack {
                Toggle("Band \(index+1)",isOn: Binding(get: { band.enabled },set: { value in edit { $0.enabled=value } }))
                    .toggleStyle(.checkbox)
                Spacer()
                Picker("Filter type",selection: Binding(get: { band.type },set: { value in edit { $0.type=value } })) {
                    ForEach(ExpertFilterType.allCases) { type in Text(type.rawValue).tag(type) }
                }.labelsHidden().accessibilityLabel("Filter type")
            }
            HStack(spacing: 6) {
                StudioKnob(title: "Frequency",value: Binding(get: { log10(band.frequency) },set: { value in edit { $0.setFrequency(pow(10,value)) } }),
                           range: log10(20.0)...log10(20000.0),reset: log10(ExpertEQ.flat[index].frequency),step: 0.01,
                           format: { Self.hz(pow(10,$0)) })
                StudioKnob(title: "Gain",value: Binding(get: { band.gain },set: { value in edit { $0.setGain(value) } }),
                           range: -12...12,reset: 0,step: 0.5,bipolar: true,format: { String(format: "%+.1f dB",$0) })
                    .disabled(!band.type.usesGain)
                StudioKnob(title: "Q",value: Binding(get: { band.q },set: { value in edit { $0.setQ(value) } }),
                           range: 0.2...10,reset: 1.41421356,step: 0.05,format: { String(format: "%.2f",$0) })
                    .disabled(!band.type.usesQ)
            }.disabled(!band.enabled)
            if !ExpertEQ.supported(band,sampleRate: sampleRate) {
                Text("Band bypassed at this output sample rate. Lower its frequency.").font(.caption2).foregroundStyle(StudioTheme.warning)
            } else {
                Text("Six parametric bands · response before Smart Gain and limiter. Shelves use fixed slope.")
                    .font(.caption2).foregroundStyle(StudioTheme.muted)
            }
        }
    }
    static func hz(_ value: Double) -> String {
        value >= 1000 ? String(format: "%.2f k",value/1000) : String(format: "%.0f Hz",value)
    }
}

private struct ExpertResponseGraph: View {
    let bands: [ExpertBand]
    let sampleRate: Double
    let selected: Int
    var body: some View {
        let filters = bands.map { ExpertEQ.coefficients($0,sampleRate: sampleRate) }
        Canvas { context,size in
            let w=max(1,size.width-30), h=max(1,size.height-20)
            let top=18.0, bottom = -30.0
            let high=max(20.1,min(20000,sampleRate/2))
            func x(_ frequency: Double)->CGFloat {
                25+w*CGFloat(log(max(20,frequency)/20)/log(high/20))
            }
            func y(_ db: Double)->CGFloat { 5+h*CGFloat((top-min(top,max(bottom,db)))/(top-bottom)) }
            for db in [-30,-18,-6,0,6,18] {
                var line=Path()
                line.move(to: CGPoint(x: 25,y: y(Double(db))))
                line.addLine(to: CGPoint(x: size.width-5,y: y(Double(db))))
                context.stroke(line,with: .color(StudioTheme.muted.opacity(db==0 ? 0.6 : 0.18)),lineWidth: 1)
                context.draw(Text("\(db)").font(.system(size: 8,design: .monospaced)).foregroundColor(StudioTheme.muted),at: CGPoint(x: 11,y: y(Double(db))))
            }
            for hz in [20.0,100,1000,10000,20000] where hz<=high {
                var line=Path()
                line.move(to: CGPoint(x: x(hz),y: 5));line.addLine(to: CGPoint(x: x(hz),y: 5+h))
                context.stroke(line,with: .color(StudioTheme.edge),lineWidth: 1)
                context.draw(Text(hz>=1000 ? "\(Int(hz/1000))k" : "\(Int(hz))").font(.system(size: 8,design: .monospaced)).foregroundColor(StudioTheme.muted),
                             at: CGPoint(x: min(size.width-12,max(25,x(hz))),y: size.height-6))
            }
            var path=Path()
            for i in 0...240 {
                let frequency=20*pow(high/20,Double(i)/240)
                let point=CGPoint(x: x(frequency),y: y(ExpertEQ.responseDB(filters,frequency: frequency,sampleRate: sampleRate)))
                if i==0 { path.move(to: point) } else { path.addLine(to: point) }
            }
            context.stroke(path,with: .color(StudioTheme.blue),style: StrokeStyle(lineWidth: 2,lineCap: .round,lineJoin: .round))
            for i in bands.indices where bands[i].enabled && bands[i].frequency<=high && ExpertEQ.supported(bands[i],sampleRate: sampleRate) {
                let frequency=bands[i].frequency
                let point=CGPoint(x: x(frequency),y: y(ExpertEQ.responseDB(filters,frequency: frequency,sampleRate: sampleRate)))
                let r: CGFloat=i==selected ? 4.5 : 2.5
                context.fill(Path(ellipseIn: CGRect(x: point.x-r,y: point.y-r,width: 2*r,height: 2*r)),with: .color(i==selected ? StudioTheme.platinum : StudioTheme.blue))
            }
        }.background(StudioTheme.recess,in: RoundedRectangle(cornerRadius: 5))
            .accessibilityLabel("Calculated parametric EQ frequency response, clipped to minus 30 through plus 18 decibels")
    }
}
