import SwiftUI

/// Rotary control: knurled bakelite skirt, spun-alloy cap, engraved pointer
/// and an amber LED collar showing the value (from center when bipolar).
struct ConsoleKnob: View {
    enum Size {
        case small, regular, large
        var diameter: CGFloat {
            switch self { case .small: return 38; case .regular: return 50; case .large: return 70 }
        }
    }
    let title: String
    @Binding var value: Double
    let range: ClosedRange<Double>
    let reset: Double
    let step: Double
    var bipolar = false
    var size: Size = .regular
    var format: (Double) -> String

    @Environment(\.isEnabled) private var isEnabled
    @State private var dragStart: Double?
    @State private var hovering = false

    private var fraction: Double {
        min(1, max(0, (value-range.lowerBound)/(range.upperBound-range.lowerBound)))
    }
    private var angle: Double { -135 + 270*fraction }
    private func change(_ next: Double) {
        let clamped = min(range.upperBound, max(range.lowerBound, next))
        value = min(range.upperBound, max(range.lowerBound, (clamped/step).rounded()*step))
    }

    var body: some View {
        VStack(spacing: Console.Space.xs) {
            Legend(title, small: size == .small)
            dial
            Button { change(reset) } label: {
                Readout(format(value), size: size == .small ? .small : .regular,
                        lit: dragStart != nil || hovering, minWidth: size.diameter+8)
            }
            .buttonStyle(.plain).help("Reset " + title)
        }
        .frame(maxWidth: .infinity)
    }

    private var dial: some View {
        let d = size.diameter
        let collar = d + 14
        let low = bipolar ? min(0.5, fraction) : 0
        let high = bipolar ? max(0.5, fraction) : fraction
        let lit = isEnabled
        return ZStack {
            // printed scale
            Canvas { context, canvas in
                let center = CGPoint(x: canvas.width/2, y: canvas.height/2)
                let r = canvas.width/2
                for i in 0...10 {
                    let a = (-135 + Double(i)*27)*Double.pi/180
                    var tick = Path()
                    let inner = r - (i % 5 == 0 ? 3.5 : 2)
                    tick.move(to: CGPoint(x: center.x+CGFloat(sin(a))*inner, y: center.y-CGFloat(cos(a))*inner))
                    tick.addLine(to: CGPoint(x: center.x+CGFloat(sin(a))*r, y: center.y-CGFloat(cos(a))*r))
                    context.stroke(tick, with: .color(Console.Palette.inkFaint), lineWidth: 1)
                }
            }
            .frame(width: collar+10, height: collar+10)
            // LED collar track
            Circle().trim(from: 0, to: 0.75)
                .stroke(Console.Palette.groove, style: StrokeStyle(lineWidth: 3, lineCap: .round))
                .rotationEffect(.degrees(135))
                .frame(width: collar, height: collar)
            Circle().trim(from: 0.75*low, to: 0.75*high)
                .stroke(lit ? Console.Palette.amber : Console.Palette.amberDim,
                        style: StrokeStyle(lineWidth: 2.2, lineCap: .round))
                .rotationEffect(.degrees(135))
                .frame(width: collar, height: collar)
                .shadow(color: lit ? Console.Palette.amber.opacity(hovering || dragStart != nil ? 0.9 : 0.55) : .clear,
                        radius: 3)
            // skirt
            Circle().fill(Console.Gradients.skirt)
                .frame(width: d, height: d)
                .shadow(color: .black.opacity(0.75), radius: 3, y: 3)
                .shadow(color: .black.opacity(0.4), radius: 0.5, y: 0.5)
            // knurling rotates with the knob
            Canvas { context, canvas in
                let center = CGPoint(x: canvas.width/2, y: canvas.height/2)
                let r = canvas.width/2
                let count = size == .large ? 48 : 36
                for i in 0..<count {
                    let a = Double(i)/Double(count)*2*Double.pi
                    var line = Path()
                    line.move(to: CGPoint(x: center.x+CGFloat(sin(a))*(r-3.5), y: center.y-CGFloat(cos(a))*(r-3.5)))
                    line.addLine(to: CGPoint(x: center.x+CGFloat(sin(a))*(r-0.5), y: center.y-CGFloat(cos(a))*(r-0.5)))
                    context.stroke(line, with: .color(.white.opacity(i % 2 == 0 ? 0.08 : 0.02)), lineWidth: 1)
                }
                // pointer engraved into the skirt
                var pointer = Path()
                pointer.move(to: CGPoint(x: center.x, y: center.y-r+2))
                pointer.addLine(to: CGPoint(x: center.x, y: center.y-r*0.66))
                context.stroke(pointer, with: .color(Console.Palette.ink), style: StrokeStyle(lineWidth: 2, lineCap: .round))
            }
            .frame(width: d, height: d)
            .rotationEffect(.degrees(angle))
            // alloy cap: highlights stay fixed to the light, like the real thing
            Circle().fill(Console.Gradients.alloyCap)
                .frame(width: d*0.6, height: d*0.6)
                .overlay(Circle().strokeBorder(LinearGradient(colors: [.white.opacity(0.55), .black.opacity(0.5)],
                                                              startPoint: .top, endPoint: .bottom), lineWidth: 0.75))
                .overlay(Circle().fill(RadialGradient(colors: [.clear, .black.opacity(0.18)], center: .center,
                                                      startRadius: d*0.1, endRadius: d*0.3)))
                .shadow(color: .black.opacity(0.6), radius: 1.5, y: 1)
            Circle().fill(Console.Palette.ink.opacity(0.85))
                .frame(width: 2.5, height: 2.5)
                .offset(y: -d*0.2)
                .rotationEffect(.degrees(angle))
        }
        .frame(width: collar+10, height: collar+10)
        .contentShape(Circle())
        .opacity(isEnabled ? 1 : 0.55)
        .onHover { hovering = $0 && isEnabled }
        .gesture(DragGesture(minimumDistance: 1).onChanged { drag in
            if dragStart == nil { dragStart = value }
            let delta = Double(drag.translation.width-drag.translation.height)
            change((dragStart ?? value)+delta*(range.upperBound-range.lowerBound)/150)
        }.onEnded { _ in dragStart = nil })
        .onTapGesture(count: 2) { change(reset) }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(title)
        .accessibilityValue(format(value))
        .accessibilityAdjustableAction { direction in
            switch direction {
            case .increment: change(value+step)
            case .decrement: change(value-step)
            @unknown default: break
            }
        }
        .help("Drag up/down or left/right. Double-click to reset.")
    }
}
