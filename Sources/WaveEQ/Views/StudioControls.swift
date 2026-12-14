import SwiftUI
import WaveEQCore

enum StudioTheme {
    static let carbon = Color(red: 20/255, green: 22/255, blue: 26/255)
    static let panel = Color(red: 29/255, green: 32/255, blue: 38/255)
    static let rail = Color(red: 40/255, green: 43/255, blue: 50/255)
    static let recess = Color(red: 13/255, green: 15/255, blue: 19/255)
    static let edge = Color(red: 52/255, green: 57/255, blue: 66/255)
    static let metal = Color(red: 69/255, green: 73/255, blue: 81/255)
    static let blue = Color(red: 148/255, green: 182/255, blue: 245/255)
    static let platinum = Color(red: 227/255, green: 231/255, blue: 238/255)
    static let muted = Color(red: 155/255, green: 165/255, blue: 180/255)
    static let warning = Color(red: 228/255, green: 110/255, blue: 101/255)
    static let metalGradient = LinearGradient(colors: [Color(white: 0.46),metal,rail,Color(white: 0.18)],startPoint: .topLeading,endPoint: .bottomTrailing)
    static let rackGradient = LinearGradient(colors: [rail,panel],startPoint: .top,endPoint: .bottom)
}

struct StudioDisplay: View {
    let value: String
    var body: some View {
        Text(value).font(.system(size: 11, weight: .medium, design: .monospaced))
            .foregroundStyle(StudioTheme.platinum)
            .lineLimit(1).minimumScaleFactor(0.65)
            .padding(.horizontal,6).padding(.vertical,4)
            .frame(minWidth: 48)
            .background(StudioTheme.recess,in: RoundedRectangle(cornerRadius: 4))
            .overlay(RoundedRectangle(cornerRadius: 4).strokeBorder(StudioTheme.edge))
    }
}

struct StudioPanel<Content: View>: View {
    let title: String
    @Binding var expanded: Bool
    var enabled: Binding<Bool>? = nil
    @ViewBuilder let content: () -> Content
    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 9) {
                if let enabled {
                    Toggle(title,isOn: enabled).labelsHidden().toggleStyle(.switch).controlSize(.small)
                        .accessibilityLabel(title + " enabled")
                }
                Button {
                    expanded.toggle()
                } label: {
                    HStack {
                        Text(title.uppercased()).font(.system(size: 10,weight: .semibold)).tracking(1.1)
                        Spacer()
                        Image(systemName: expanded ? "chevron.up" : "chevron.down").font(.caption2.weight(.semibold))
                    }.contentShape(Rectangle())
                }.buttonStyle(.plain).accessibilityLabel((expanded ? "Collapse " : "Expand ") + title)
            }.padding(.horizontal,10).frame(height: 38).background(StudioTheme.rackGradient)
            if expanded {
                content().padding(10).frame(maxWidth: .infinity,alignment: .leading)
                    .background(StudioTheme.panel)
            }
        }.clipShape(RoundedRectangle(cornerRadius: 6))
            .overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(StudioTheme.edge))
    }
}

struct StudioKnob: View {
    let title: String
    @Binding var value: Double
    let range: ClosedRange<Double>
    let reset: Double
    let step: Double
    var bipolar = false
    var format: (Double) -> String
    @State private var dragStart: Double?
    private var fraction: Double { min(1,max(0,(value-range.lowerBound)/(range.upperBound-range.lowerBound))) }
    private var angle: Double { -135 + 270*fraction }
    private func change(_ next: Double) {
        let clamped = min(range.upperBound,max(range.lowerBound,next))
        value = min(range.upperBound,max(range.lowerBound,(clamped/step).rounded()*step))
    }
    var body: some View {
        VStack(spacing: 4) {
            Text(title.uppercased()).font(.system(size: 10,weight: .medium)).tracking(0.8)
                .foregroundStyle(StudioTheme.muted)
            ZStack {
                Canvas { context, size in
                    let center = CGPoint(x: size.width/2,y: size.height/2)
                    let radius = min(size.width,size.height)/2
                    func point(_ degrees: Double,_ r: CGFloat) -> CGPoint {
                        let rad = degrees*Double.pi/180
                        return CGPoint(x: center.x+CGFloat(sin(rad))*r,y: center.y-CGFloat(cos(rad))*r)
                    }
                    for i in 0...20 {
                        let a = -135+Double(i)*13.5
                        let lit = bipolar ? (a >= min(0,angle) && a <= max(0,angle)) : a <= angle
                        var tick = Path()
                        tick.move(to: point(a,radius-7))
                        tick.addLine(to: point(a,radius-2))
                        context.stroke(tick,with: .color(lit ? StudioTheme.blue : StudioTheme.edge),lineWidth: i==10 ? 2 : 1.3)
                    }
                }
                Circle().fill(StudioTheme.recess).padding(10).offset(y: 2)
                Circle().fill(StudioTheme.metalGradient).padding(11)
                    .overlay(Circle().strokeBorder(Color.black.opacity(0.35),lineWidth: 3).padding(13))
                    .overlay(Circle().strokeBorder(StudioTheme.muted.opacity(0.35)).padding(11))
                    .shadow(color: .black.opacity(0.4),radius: 2,y: 2)
                Capsule().fill(StudioTheme.blue).frame(width: 3,height: 13)
                    .offset(y: -20).rotationEffect(.degrees(angle))
            }.frame(width: 82,height: 82).contentShape(Rectangle())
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
            Button { change(reset) } label: { StudioDisplay(value: format(value)) }
                .buttonStyle(.plain).help("Reset " + title)
        }.frame(maxWidth: .infinity)
    }
}

struct StudioFader: View {
    let label: String
    @Binding var value: Double
    let range: ClosedRange<Double>
    let step: Double
    let reset: Double
    var bipolar = false
    var body: some View {
        GeometryReader { g in
            let travel = max(1,g.size.height-16)
            let x = g.size.width/2
            let y = 8+CGFloat(1-min(1,max(0,(value-range.lowerBound)/(range.upperBound-range.lowerBound))))*travel
            let origin = bipolar ? g.size.height/2 : g.size.height-8
            ZStack {
                ForEach(0..<11,id: \.self) { i in
                    Rectangle().fill(StudioTheme.muted.opacity(i==5 ? 0.65 : 0.3))
                        .frame(width: 5,height: 1)
                        .position(x: max(3,x-10),y: 8+CGFloat(i)*travel/10)
                }
                Capsule().fill(StudioTheme.recess).frame(width: 5,height: travel).position(x: x,y: g.size.height/2)
                Capsule().fill(StudioTheme.blue.opacity(0.8)).frame(width: 3,height: abs(y-origin))
                    .position(x: x,y: (y+origin)/2)
                RoundedRectangle(cornerRadius: 3).fill(StudioTheme.metalGradient)
                    .overlay(RoundedRectangle(cornerRadius: 3).strokeBorder(StudioTheme.muted.opacity(0.45)))
                    .overlay(Rectangle().fill(StudioTheme.platinum.opacity(0.8)).frame(height: 1).padding(.horizontal,3))
                    .frame(width: min(23,g.size.width-2),height: 14).position(x: x,y: y)
            }.frame(maxWidth: .infinity,maxHeight: .infinity).contentShape(Rectangle())
                .gesture(DragGesture(minimumDistance: 0).onChanged { drag in
                    let f = min(1,max(0,1-Double((drag.location.y-8)/travel)))
                    change(range.lowerBound+f*(range.upperBound-range.lowerBound))
                })
                .onTapGesture(count: 2) { change(reset) }
        }.accessibilityElement(children: .ignore).accessibilityLabel(label)
            .accessibilityValue(String(format: "%.2f",value))
            .accessibilityAdjustableAction { direction in
                switch direction {
                case .increment: change(value+step)
                case .decrement: change(value-step)
                @unknown default: break
                }
            }
    }
    private func change(_ next: Double) {
        value = min(range.upperBound,max(range.lowerBound,(next/step).rounded()*step))
    }
}

struct StudioVerticalMeter: View {
    let meter: AudioMeter?
    var body: some View {
        GeometryReader { g in
            let rms = CGFloat(AudioMeter.normalized(meter?.rms ?? 0))
            let peak = CGFloat(AudioMeter.normalized(meter?.peak ?? 0))
            ZStack(alignment: .bottom) {
                RoundedRectangle(cornerRadius: 2).fill(StudioTheme.recess)
                if let meter {
                    VStack(spacing: 2) {
                        ForEach(0..<20,id: \.self) { i in
                            let threshold = CGFloat(20-i)/20
                            RoundedRectangle(cornerRadius: 1)
                                .fill((i < 3 ? StudioTheme.warning : i < 7 ? Color.yellow : Color.green).opacity(rms >= threshold ? 0.9 : 0.12))
                                .frame(maxHeight: .infinity)
                        }
                    }
                    Rectangle().fill(meter.peak >= 0.98 ? StudioTheme.warning : StudioTheme.platinum)
                        .frame(height: 1).offset(y: -max(0,g.size.height*peak-1))
                }
            }
        }.frame(width: 9)
            .accessibilityLabel(meter == nil ? "No independent meter" : "Measured audio level")
            .help(meter == nil ? "Shared audio channel or no signal" : "RMS and peak")
    }
}
