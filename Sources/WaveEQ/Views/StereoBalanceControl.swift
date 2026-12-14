import SwiftUI

struct StereoBalanceControl: View {
    @Binding var value: Double
    var body: some View {
        VStack(spacing: 3) {
            HStack {
                Text("Balance").font(.caption).foregroundStyle(.secondary)
                Spacer()
                Button {
                    value = 0
                } label: {
                    Label(value == 0 ? "Centered" : "Center", systemImage: "scope")
                        .font(.caption.weight(.medium))
                }.buttonStyle(.borderless).help("Reset stereo balance to center")
            }
            HStack(spacing: 8) {
                Button("L") { value = -1 }.buttonStyle(.borderless).font(.caption)
                    .help("Left channel")
                GeometryReader { geometry in
                    let width = max(1,geometry.size.width-16)
                    let middle = geometry.size.width/2
                    let x = 8 + (min(1,max(-1,value))+1)*width/2
                    ZStack {
                        Capsule().fill(Color.secondary.opacity(0.2)).frame(height: 5)
                        Rectangle().fill(Color.secondary.opacity(0.8)).frame(width: 1,height: 14)
                            .position(x: middle,y: geometry.size.height/2)
                        Capsule().fill(Color.accentColor).frame(width: abs(x-middle),height: 5)
                            .position(x: (x+middle)/2,y: geometry.size.height/2)
                        Circle().fill(Color.accentColor).frame(width: 16,height: 16)
                            .position(x: x,y: geometry.size.height/2)
                    }.frame(maxWidth: .infinity,maxHeight: .infinity)
                        .contentShape(Rectangle())
                        .gesture(DragGesture(minimumDistance: 0).onChanged { drag in
                            value = min(1,max(-1,2*(drag.location.x-8)/width-1))
                        })
                }.frame(height: 24)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("Stereo balance")
                    .accessibilityValue(value == 0 ? "Centered" : "\(Int(abs(value)*100)) percent \(value < 0 ? "left" : "right")")
                    .accessibilityAdjustableAction { direction in
                        switch direction {
                        case .increment: value = min(1,value+0.1)
                        case .decrement: value = max(-1,value-0.1)
                        @unknown default: break
                        }
                    }
                Button("R") { value = 1 }.buttonStyle(.borderless).font(.caption)
                    .help("Right channel")
            }
        }
    }
}
