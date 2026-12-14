import SwiftUI

/// Long-throw console fader: routed slot, printed scale, grooved cap with a
/// white index line, and an amber fill from the origin to the cap.
struct ConsoleFader: View {
    let label: String
    @Binding var value: Double
    let range: ClosedRange<Double>
    let step: Double
    let reset: Double
    var bipolar = false
    /// Optional legends printed beside the scale, as (value, text).
    var legends: [(Double, String)] = []
    var capWidth: CGFloat = 22

    @Environment(\.isEnabled) private var isEnabled
    @State private var dragging = false

    private var fraction: Double {
        min(1, max(0, (value-range.lowerBound)/(range.upperBound-range.lowerBound)))
    }

    var body: some View {
        GeometryReader { g in
            let capHeight = min(30, max(16, g.size.height*0.15))
            let inset = capHeight/2
            let travel = max(1, g.size.height-capHeight)
            let x = legends.isEmpty ? g.size.width/2 : g.size.width-capWidth/2-1
            let y = inset+CGFloat(1-fraction)*travel
            let origin = bipolar ? inset+travel/2 : inset+travel
            ZStack(alignment: .topLeading) {
                // scale ticks
                Canvas { context, size in
                    for i in 0...10 {
                        let ty = inset+CGFloat(i)*travel/10
                        let major = i == 0 || i == 10 || i == 5
                        var tick = Path()
                        let w: CGFloat = major ? 6 : 3.5
                        tick.move(to: CGPoint(x: x-capWidth/2-2-w, y: ty))
                        tick.addLine(to: CGPoint(x: x-capWidth/2-2, y: ty))
                        context.stroke(tick, with: .color(major ? Console.Palette.inkMuted.opacity(0.7) : Console.Palette.inkFaint.opacity(0.7)),
                                       lineWidth: 1)
                    }
                    for (mark, text) in legends {
                        let f = (mark-range.lowerBound)/(range.upperBound-range.lowerBound)
                        let ty = inset+CGFloat(1-f)*travel
                        context.draw(Text(text).font(Console.Typeface.scale).foregroundColor(Console.Palette.inkFaint),
                                     at: CGPoint(x: x-capWidth/2-12, y: ty), anchor: .trailing)
                    }
                }
                // slot
                RoundedRectangle(cornerRadius: 2)
                    .fill(Console.Palette.groove)
                    .overlay(RoundedRectangle(cornerRadius: 2).strokeBorder(
                        LinearGradient(colors: [.black, Console.Palette.bevelLight], startPoint: .leading, endPoint: .trailing),
                        lineWidth: 0.75))
                    .frame(width: 5, height: travel+4)
                    .position(x: x, y: g.size.height/2)
                Capsule()
                    .fill(isEnabled ? Console.Palette.amber : Console.Palette.amberDim)
                    .frame(width: 2, height: abs(y-origin))
                    .position(x: x, y: (y+origin)/2)
                    .shadow(color: isEnabled ? Console.Palette.amber.opacity(0.6) : .clear, radius: 2)
                // cap
                FaderCap(width: min(capWidth, g.size.width-2), height: capHeight, active: dragging)
                    .position(x: x, y: y)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .contentShape(Rectangle())
            .opacity(isEnabled ? 1 : 0.55)
            .gesture(DragGesture(minimumDistance: 0).onChanged { drag in
                dragging = true
                let f = min(1, max(0, 1-Double((drag.location.y-inset)/travel)))
                change(range.lowerBound+f*(range.upperBound-range.lowerBound))
            }.onEnded { _ in dragging = false })
            .onTapGesture(count: 2) { change(reset) }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(label)
        .accessibilityValue(String(format: "%.2f", value))
        .accessibilityAdjustableAction { direction in
            switch direction {
            case .increment: change(value+step)
            case .decrement: change(value-step)
            @unknown default: break
            }
        }
        .help("Drag to set. Double-click to reset.")
    }

    private func change(_ next: Double) {
        value = min(range.upperBound, max(range.lowerBound, (next/step).rounded()*step))
    }
}

private struct FaderCap: View {
    let width: CGFloat
    let height: CGFloat
    let active: Bool
    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 2).fill(Console.Gradients.faderCap)
            VStack(spacing: max(2, height/9)) {
                ForEach(0..<3, id: \.self) { _ in
                    Rectangle().fill(Color.black.opacity(0.45)).frame(height: 1)
                        .overlay(alignment: .bottom) { Rectangle().fill(Color.white.opacity(0.08)).frame(height: 0.5).offset(y: 1) }
                }
                Rectangle().fill(active ? Console.Palette.amber : Console.Palette.ink).frame(height: 1.5)
                ForEach(0..<3, id: \.self) { _ in
                    Rectangle().fill(Color.black.opacity(0.45)).frame(height: 1)
                        .overlay(alignment: .bottom) { Rectangle().fill(Color.white.opacity(0.08)).frame(height: 0.5).offset(y: 1) }
                }
            }
            .padding(.horizontal, 3)
            RoundedRectangle(cornerRadius: 2).strokeBorder(
                LinearGradient(colors: [.white.opacity(0.35), .black.opacity(0.6)], startPoint: .top, endPoint: .bottom),
                lineWidth: 0.75)
        }
        .frame(width: width, height: height)
        .shadow(color: .black.opacity(0.7), radius: 2.5, y: 2.5)
        .animation(Console.Motion.lamp, value: active)
    }
}

// MARK: - Meters

/// Segmented LED ladder. `level` and `peak` are normalized 0...1 over the
/// -60...0 dB meter range.
struct LEDLadder: View {
    var level: Double?
    var peak: Double? = nil
    var vertical = true
    var segmentPitch: CGFloat = 4

    var body: some View {
        Canvas { context, size in
            let length = vertical ? size.height : size.width
            let thickness = vertical ? size.width : size.height
            let count = max(4, Int(length/segmentPitch))
            let gap: CGFloat = 1
            let seg = (length-CGFloat(count-1)*gap)/CGFloat(count)
            let peakIndex = peak.map { Int(($0*Double(count)).rounded(.down)) - 1 }
            for i in 0..<count {
                let f = Double(i+1)/Double(count)
                let db = Console.Meter.floorDB*(1-f)
                let hue = Console.Meter.color(forDB: db)
                let on = (level ?? 0) >= f - 0.5/Double(count) && level != nil
                let isPeak = peakIndex == i && level != nil
                let rect: CGRect = vertical
                    ? CGRect(x: 0, y: length-CGFloat(i+1)*seg-CGFloat(i)*gap, width: thickness, height: seg)
                    : CGRect(x: CGFloat(i)*(seg+gap), y: 0, width: seg, height: thickness)
                context.fill(Path(rect), with: .color(on || isPeak ? hue : hue.opacity(0.1)))
            }
        }
        .padding(1.5)
        .background(Console.Palette.groove, in: RoundedRectangle(cornerRadius: 1.5))
        .drawingGroup()
    }
}

/// Gain-reduction ladder: amber segments grow from the left as the processor
/// pulls level down.
struct ReductionMeter: View {
    var reductionDB: Double
    var maxDB: Double
    var body: some View {
        Canvas { context, size in
            let count = max(8, Int(size.width/5))
            let gap: CGFloat = 1
            let seg = (size.width-CGFloat(count-1)*gap)/CGFloat(count)
            let lit = Int((min(1, max(0, reductionDB/maxDB))*Double(count)).rounded())
            for i in 0..<count {
                let rect = CGRect(x: CGFloat(i)*(seg+gap), y: 0, width: seg, height: size.height)
                context.fill(Path(rect), with: .color(i < lit ? Console.Palette.amber : Console.Palette.amberUnlit))
            }
        }
        .padding(1.5)
        .background(Console.Palette.groove, in: RoundedRectangle(cornerRadius: 1.5))
        .frame(height: 9)
    }
}

/// Printed scale for meters: labels at given dB marks along a -60...0 range.
struct MeterScale: View {
    var marks: [Int] = [0, -6, -12, -18, -30, -48, -60]
    var body: some View {
        GeometryReader { g in
            ForEach(marks, id: \.self) { db in
                Text(db == 0 ? "0" : "\(db)")
                    .font(Console.Typeface.scale)
                    .foregroundStyle(Console.Palette.inkFaint)
                    .position(x: g.size.width/2, y: 1.5+(g.size.height-3)*CGFloat(Double(-db)/60))
            }
        }
        .frame(width: 18)
        .accessibilityHidden(true)
    }
}
