import SwiftUI

// MARK: - Surfaces

/// Brushed faceplate: gradient metal, tiled grain, top bevel highlight.
struct FaceplateBackground: View {
    var gradient: LinearGradient = Console.Gradients.faceplate
    var body: some View {
        ZStack {
            Rectangle().fill(gradient)
            BrushedGrain.image.resizable(resizingMode: .tile).blendMode(.overlay).opacity(0.9)
        }
    }
}

/// A recessed well cut into the faceplate: dark floor, inner shadow on the
/// upper edge and a light catch on the lower lip.
struct WellBackground: View {
    var glass = false
    var radius: CGFloat = Console.Radius.well
    var body: some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        ZStack {
            if glass { shape.fill(Console.Gradients.glass) } else { shape.fill(Console.Palette.well) }
            shape.strokeBorder(LinearGradient(colors: [Console.Palette.bevelDark, .clear, Console.Palette.bevelLight],
                                              startPoint: .top, endPoint: .bottom), lineWidth: 1)
            shape.fill(LinearGradient(colors: [Color.black.opacity(0.45), .clear], startPoint: .top, endPoint: .init(x: 0.5, y: 0.12)))
                .allowsHitTesting(false)
        }
    }
}

extension View {
    func faceplate() -> some View { background(FaceplateBackground()) }
    func well(glass: Bool = false, radius: CGFloat = Console.Radius.well) -> some View {
        background(WellBackground(glass: glass, radius: radius))
    }
    /// Raised edge: light on top, shadow at the bottom.
    func raisedEdge(radius: CGFloat = Console.Radius.module) -> some View {
        overlay(RoundedRectangle(cornerRadius: radius, style: .continuous)
            .strokeBorder(LinearGradient(colors: [Console.Palette.bevelLight, Console.Palette.seam.opacity(0.6)],
                                         startPoint: .top, endPoint: .bottom), lineWidth: 1))
    }
    /// Engraved silkscreen text: dark cut with a light catch below.
    func engraved() -> some View {
        shadow(color: .black.opacity(0.7), radius: 0, x: 0, y: -0.5)
            .shadow(color: .white.opacity(0.06), radius: 0, x: 0, y: 0.75)
    }
}

// MARK: - Typography helpers

struct Legend: View {
    let text: String
    var small = false
    var color: Color = Console.Palette.inkMuted
    init(_ text: String, small: Bool = false, color: Color = Console.Palette.inkMuted) {
        self.text = text; self.small = small; self.color = color
    }
    var body: some View {
        Text(text.uppercased())
            .font(small ? Console.Typeface.legendSmall : Console.Typeface.legend)
            .tracking(Console.Typeface.legendTracking)
            .foregroundStyle(color)
            .lineLimit(1)
            .engraved()
    }
}

/// Explanatory note: sentence case, quiet, wraps.
struct Note: View {
    let text: String
    var tone: Tone = .normal
    enum Tone { case normal, warning }
    init(_ text: String, tone: Tone = .normal) { self.text = text; self.tone = tone }
    var body: some View {
        Text(text)
            .font(Console.Typeface.caption)
            .foregroundStyle(tone == .warning ? Console.Palette.red : Console.Palette.inkFaint)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}

// MARK: - Hardware details

/// Phillips-head rack screw.
struct RackScrew: View {
    var size: CGFloat = 7
    var body: some View {
        ZStack {
            Circle().fill(LinearGradient(colors: [Color(hex: 0x6B6E73), Color(hex: 0x2A2C2F)],
                                         startPoint: .topLeading, endPoint: .bottomTrailing))
            Circle().strokeBorder(Color.black.opacity(0.6), lineWidth: 0.5)
            Rectangle().fill(Color.black.opacity(0.55)).frame(width: size*0.62, height: 1)
            Rectangle().fill(Color.black.opacity(0.55)).frame(width: 1, height: size*0.62)
        }
        .rotationEffect(.degrees(23))
        .frame(width: size, height: size)
        .shadow(color: .black.opacity(0.5), radius: 0.5, y: 0.5)
        .accessibilityHidden(true)
    }
}

/// Indicator lamp: unlit glass when off, glowing when lit.
struct Lamp: View {
    enum Hue { case amber, red, green }
    var lit: Bool
    var color: Hue = .amber
    var size: CGFloat = Console.Metrics.lamp
    private var hue: Color {
        switch color {
        case .amber: return Console.Palette.amber
        case .red: return Console.Palette.red
        case .green: return Console.Palette.meterGreen
        }
    }
    private var unlit: Color {
        switch color {
        case .amber: return Console.Palette.amberUnlit
        case .red: return Console.Palette.redDim.opacity(0.6)
        case .green: return Color(hex: 0x1D2A18)
        }
    }
    var body: some View {
        Circle()
            .fill(lit ? AnyShapeStyle(RadialGradient(colors: [.white.opacity(0.9), hue, hue.opacity(0.8)],
                                                     center: .init(x: 0.4, y: 0.35), startRadius: 0, endRadius: size*0.6))
                      : AnyShapeStyle(unlit))
            .overlay(Circle().strokeBorder(Color.black.opacity(0.6), lineWidth: 0.5))
            .frame(width: size, height: size)
            .shadow(color: lit ? hue.opacity(0.85) : .clear, radius: lit ? size*0.8 : 0)
            .animation(Console.Motion.lamp, value: lit)
            .accessibilityHidden(true)
    }
}

/// Vertical divider routed into the faceplate.
struct Groove: View {
    var vertical = true
    var body: some View {
        if vertical {
            HStack(spacing: 0) {
                Rectangle().fill(Console.Palette.seam).frame(width: 1)
                Rectangle().fill(Console.Palette.bevelLight).frame(width: 1)
            }.frame(width: 2)
        } else {
            VStack(spacing: 0) {
                Rectangle().fill(Console.Palette.seam).frame(height: 1)
                Rectangle().fill(Console.Palette.bevelLight).frame(height: 1)
            }.frame(height: 2)
        }
    }
}
