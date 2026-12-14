import SwiftUI
import WaveEQCore

/// Four presentations of the same sixteen measured logarithmic frequency bands.
/// A view-owned sampler runs only while visible; history contains no PCM.
struct SpectrumDisplay: View {
    private enum Mode: String, CaseIterable {
        case bars = "Bars", curve = "Curve", led = "LED", waterfall = "Waterfall"
    }
    @ObservedObject var store: MeterStore
    let active: Bool
    var compact = false
    var graphHeight: CGFloat = 156
    @AppStorage("waveeq.console.spectrumMode.v1") private var mode: Mode = .led
    @AppStorage("waveeq.console.spectrumPeakHold.v1") private var peakHold = true
    @State private var history = SpectrumHistory()

    var body: some View {
        let meter = store.overview
        VStack(alignment: .leading, spacing: Console.Space.sm) {
            if !compact {
            HStack(spacing: Console.Space.sm) {
                Legend(active ? "Signal" : "Signal off")
                Spacer()
                Legend("Peak", small: true)
                Readout(String(format: "%.0f dB", AudioMeter.db(active ? meter.peak : 0)), size: .small, minWidth: 50)
            }
            ViewThatFits(in: .horizontal) {
                HStack {
                    modeSelector
                    Spacer(minLength: Console.Space.xs)
                    peakKey
                }
                VStack(alignment: .leading, spacing: Console.Space.xs) {
                    modeSelector
                    peakKey
                }
            }
            }
            GraphWell(height: graphHeight) {
                Canvas { context, size in
                    draw(context,size)
                }
            }
            .accessibilityLabel("Measured mono spectrum, " + mode.rawValue)
            if !compact {
            HStack {
                Legend("16 bands · Log",small: true)
                Spacer()
                Legend(mode == .waterfall ? "Recent 6 s · Newest top" : "0 to −60 dB",small: true)
            }
            Note("Highest measured level per band across routes, not the final output mix.")
            }
        }
        .task(id: active) { @MainActor in
            history.reset()
            guard active else { return }
            while !Task.isCancelled {
                history.sample(store.overview.bands,at: ProcessInfo.processInfo.systemUptime)
                do { try await Task.sleep(for: .milliseconds(100)) }
                catch { break }
            }
        }
    }
    private var modeSelector: some View {
        SegmentSelector(options: Mode.allCases.map { ($0,$0.rawValue) },selection: $mode)
    }
    private var peakKey: some View {
        Toggle("Peak hold",isOn: $peakHold)
            .toggleStyle(.lampKey)
            .disabled(mode == .waterfall)
            .help("Hold band peaks briefly before they decay")
    }

    private func draw(_ context: GraphicsContext,_ size: CGSize) {
        let plot = compact ? CGRect(x: 5,y: 4,width: max(1,size.width-10),height: max(1,size.height-8)) : CGRect(x: 30,y: 9,width: max(1,size.width-38),height: max(1,size.height-27))
        let count = AudioMeter.bandCount
        let levels = active ? history.levels : Array(repeating: 0.0,count: count)
        let peaks = active ? history.peaks : Array(repeating: 0.0,count: count)
        let column = plot.width/CGFloat(count)
        let gap = min(3,column*0.22)
        func y(_ value: Double) -> CGFloat { plot.maxY-CGFloat(value)*plot.height }
        func center(_ i: Int) -> CGFloat { plot.minX+(CGFloat(i)+0.5)*column }

        if mode == .waterfall {
            if active, let latest = history.frames.last?.time {
                let rowHeight = plot.height/CGFloat(SpectrumHistory.capacity)
                for frame in history.frames {
                    let age = max(0,latest-frame.time)
                    let top = plot.minY+CGFloat(age/SpectrumHistory.duration)*plot.height
                    let height = min(rowHeight,max(0,plot.maxY-top))
                    for i in 0..<count {
                        let level = frame.levels[i]
                        let rect = CGRect(x: plot.minX+CGFloat(i)*column,y: top,width: column+0.2,height: height)
                        // Monochromatic phosphor ramp matches the rest of the console.
                        context.fill(Path(rect),with: .color(Console.Palette.amber.opacity(pow(level,1.6))))
                    }
                }
            }
        }
        for tick in 0...5 {
            let py = plot.minY+plot.height*CGFloat(tick)/5
            var line = Path()
            line.move(to: CGPoint(x: plot.minX,y: py)); line.addLine(to: CGPoint(x: plot.maxX,y: py))
            context.stroke(line,with: .color(tick == 0 || tick == 5 ? GraphInk.gridStrong : GraphInk.grid),lineWidth: 0.75)
            let label = mode == .waterfall ? String(format: "%.1f",Double(tick)*1.2) : String(-12*tick)
            if !compact { context.scaleLabel(label,at: CGPoint(x: plot.minX-5,y: py),anchor: .trailing) }
        }
        for (hz,label) in [(25.0,"25"),(100.0,"100"),(1000.0,"1k"),(10000.0,"10k"),(20000.0,"20k")] {
            let x = plot.minX+CGFloat(log(hz/25)/log(20000/25))*plot.width
            var line = Path()
            line.move(to: CGPoint(x: x,y: plot.minY)); line.addLine(to: CGPoint(x: x,y: plot.maxY))
            context.stroke(line,with: .color(GraphInk.grid),lineWidth: 0.75)
            if !compact { context.scaleLabel(label,at: CGPoint(x: x,y: plot.maxY+9),
                               anchor: hz == 25 ? .leading : hz == 20000 ? .trailing : .center) }
        }
        switch mode {
        case .bars:
            for i in 0..<count {
                let top = y(levels[i])
                let rect = CGRect(x: center(i)-(column-gap)/2,y: top,width: column-gap,height: max(0,plot.maxY-top))
                context.fill(Path(rect),with: .linearGradient(Gradient(colors: [Console.Palette.amber,Console.Palette.amberDim]),
                                                            startPoint: CGPoint(x: 0,y: top),endPoint: CGPoint(x: 0,y: plot.maxY)))
            }
        case .curve:
            var curve = Path()
            curve.move(to: CGPoint(x: center(0),y: y(levels[0])))
            for i in 1..<count { curve.addLine(to: CGPoint(x: center(i),y: y(levels[i]))) }
            var fill = curve
            fill.addLine(to: CGPoint(x: center(count-1),y: plot.maxY))
            fill.addLine(to: CGPoint(x: center(0),y: plot.maxY)); fill.closeSubpath()
            context.fill(fill,with: GraphInk.fill(plot.minY,plot.maxY))
            context.strokeGlow(curve)
        case .led:
            let rows = compact ? max(4,min(24,Int(plot.height/4))) : 24
            let pitch = plot.height/CGFloat(rows)
            for i in 0..<count {
                let lit = Int((levels[i]*Double(rows)).rounded(.down))
                for row in 0..<rows {
                    let rect = CGRect(x: center(i)-(column-gap)/2,y: plot.maxY-CGFloat(row+1)*pitch+1,
                                      width: column-gap,height: max(1,pitch-1.5))
                    let heat = Double(row)/Double(rows-1)
                    let color = row < lit ? Console.Palette.amber.opacity(0.55+0.45*heat) : Console.Palette.amber.opacity(0.055)
                    context.fill(Path(rect),with: .color(color))
                }
            }
        case .waterfall: break
        }
        if peakHold && active && mode != .waterfall {
            if mode == .curve {
                var path = Path()
                path.move(to: CGPoint(x: center(0),y: y(peaks[0])))
                for i in 1..<count { path.addLine(to: CGPoint(x: center(i),y: y(peaks[i]))) }
                context.stroke(path,with: .color(Console.Palette.amber.opacity(0.45)),style: StrokeStyle(lineWidth: 1,dash: [3,3]))
            } else {
                for i in 0..<count where peaks[i] > 0 {
                    let py = min(plot.maxY-1,max(plot.minY,y(peaks[i])))
                    context.fill(Path(CGRect(x: center(i)-(column-gap)/2,y: py,width: column-gap,height: 1.5)),
                                 with: .color(Console.Palette.alloyLight))
                }
            }
        }
    }
}
