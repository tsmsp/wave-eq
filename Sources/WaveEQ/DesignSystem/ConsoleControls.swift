import SwiftUI

// MARK: - Digital readout

/// Smoked-glass display with amber phosphor digits.
struct Readout: View {
    enum Size { case small, regular, large }
    enum Tone { case amber, red, ink }
    let value: String
    var size: Size = .regular
    var tone: Tone = .amber
    var lit = false
    var minWidth: CGFloat = 48
    @Environment(\.isEnabled) private var isEnabled

    init(_ value: String, size: Size = .regular, tone: Tone = .amber, lit: Bool = false, minWidth: CGFloat = 48) {
        self.value = value; self.size = size; self.tone = tone; self.lit = lit; self.minWidth = minWidth
    }

    private var color: Color {
        guard isEnabled else { return tone == .ink ? Console.Palette.inkFaint : Console.Palette.amberDim }
        switch tone {
        case .amber: return Console.Palette.amber
        case .red: return Console.Palette.red
        case .ink: return Console.Palette.ink
        }
    }
    private var font: Font {
        switch size {
        case .small: return Console.Typeface.readoutSmall
        case .regular: return Console.Typeface.readout
        case .large: return Console.Typeface.readoutLarge
        }
    }
    var body: some View {
        Text(value)
            .font(font)
            .foregroundStyle(color)
            .shadow(color: isEnabled && tone != .ink ? color.opacity(lit ? 0.9 : 0.5) : .clear, radius: lit ? 3 : 1.5)
            .lineLimit(1).minimumScaleFactor(0.6)
            .padding(.horizontal, size == .small ? 4 : 6)
            .padding(.vertical, size == .large ? 5 : 3)
            .frame(minWidth: minWidth)
            .well(glass: true, radius: Console.Radius.display)
            .animation(Console.Motion.lamp, value: lit)
    }
}

// MARK: - Buttons

/// Hardware key cap. Presses sink into the panel.
struct ConsoleButtonStyle: ButtonStyle {
    enum Role { case standard, destructive }
    var role: Role = .standard
    var compact = false
    @Environment(\.isEnabled) private var isEnabled
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(Console.Typeface.key)
            .tracking(0.3)
            .foregroundStyle(!isEnabled ? Console.Palette.inkFaint : (role == .destructive ? Console.Palette.red : Console.Palette.ink))
            .lineLimit(1)
            .padding(.horizontal, compact ? 7 : 10)
            .frame(minHeight: compact ? 18 : Console.Metrics.keyHeight)
            .background(KeyCap(pressed: configuration.isPressed))
            .offset(y: configuration.isPressed ? 0.5 : 0)
            .contentShape(Rectangle())
    }
}

struct KeyCap: View {
    var pressed = false
    var radius: CGFloat = Console.Radius.key
    var body: some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        shape.fill(pressed ? Console.Gradients.keyPressed : Console.Gradients.key)
            .overlay(shape.strokeBorder(LinearGradient(colors: [.white.opacity(pressed ? 0.04 : 0.16), .black.opacity(0.7)],
                                                        startPoint: .top, endPoint: .bottom), lineWidth: 0.75))
            .shadow(color: .black.opacity(pressed ? 0.2 : 0.55), radius: pressed ? 0.5 : 1.5, y: pressed ? 0.5 : 1.5)
    }
}

extension ButtonStyle where Self == ConsoleButtonStyle {
    static var console: ConsoleButtonStyle { ConsoleButtonStyle() }
    static var consoleCompact: ConsoleButtonStyle { ConsoleButtonStyle(compact: true) }
    static var consoleDestructive: ConsoleButtonStyle { ConsoleButtonStyle(role: .destructive, compact: true) }
}

// MARK: - Toggles

/// Illuminated push key: label on the cap, lamp beside it.
struct LampKeyToggleStyle: ToggleStyle {
    var hue: Lamp.Hue = .amber
    @Environment(\.isEnabled) private var isEnabled
    func makeBody(configuration: Configuration) -> some View {
        Button { configuration.isOn.toggle() } label: {
            HStack(spacing: Console.Space.sm) {
                Lamp(lit: configuration.isOn && isEnabled, color: hue, size: 5)
                configuration.label
            }
        }
        .buttonStyle(ConsoleButtonStyle(compact: true))
        .accessibilityAddTraits(configuration.isOn ? .isSelected : [])
        .accessibilityValue(configuration.isOn ? "On" : "Off")
    }
}

/// Round power button with an amber collar when engaged.
struct PowerToggleStyle: ToggleStyle {
    var diameter: CGFloat = 18
    @Environment(\.isEnabled) private var isEnabled
    func makeBody(configuration: Configuration) -> some View {
        let on = configuration.isOn
        Button { configuration.isOn.toggle() } label: {
            ZStack {
                Circle().fill(Console.Gradients.key)
                    .shadow(color: .black.opacity(0.6), radius: 1.5, y: 1.5)
                Circle().strokeBorder(on && isEnabled ? Console.Palette.amber : Console.Palette.groove, lineWidth: 1.5)
                    .shadow(color: on && isEnabled ? Console.Palette.amber.opacity(0.8) : .clear, radius: 3)
                Image(systemName: "power")
                    .font(.system(size: diameter*0.45, weight: .bold))
                    .foregroundStyle(on && isEnabled ? Console.Palette.amber : Console.Palette.inkFaint)
            }
            .frame(width: diameter, height: diameter)
            .contentShape(Circle())
            .animation(Console.Motion.lamp, value: on)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text("Power"))
        .accessibilityValue(on ? "On" : "Off")
        .accessibilityAddTraits(on ? .isSelected : [])
    }
}

extension ToggleStyle where Self == LampKeyToggleStyle {
    static var lampKey: LampKeyToggleStyle { LampKeyToggleStyle() }
}
extension ToggleStyle where Self == PowerToggleStyle {
    static var power: PowerToggleStyle { PowerToggleStyle() }
}

// MARK: - Selectors

/// Interlocked radio keys (only one down at a time).
struct SegmentSelector<Value: Hashable>: View {
    let options: [(Value, String)]
    @Binding var selection: Value
    var body: some View {
        HStack(spacing: 1) {
            ForEach(options.indices, id: \.self) { i in
                let (value, title) = options[i]
                let on = value == selection
                Button { selection = value } label: {
                    VStack(spacing: 2) {
                        Capsule().fill(on ? Console.Palette.amber : Console.Palette.amberUnlit)
                            .frame(width: 12, height: 2)
                            .shadow(color: on ? Console.Palette.amber.opacity(0.8) : .clear, radius: 2)
                        Text(title)
                            .font(Console.Typeface.key)
                            .foregroundStyle(on ? Console.Palette.ink : Console.Palette.inkMuted)
                    }
                    .padding(.horizontal, 10).padding(.vertical, 3)
                    .frame(maxWidth: .infinity)
                    .background(KeyCap(pressed: on, radius: 1.5))
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(on ? .isSelected : [])
            }
        }
        .padding(1.5)
        .background(Console.Palette.groove, in: RoundedRectangle(cornerRadius: Console.Radius.key))
        .fixedSize()
        .animation(Console.Motion.lamp, value: selection)
    }
}

/// Menu that looks like a selector display: the current choice on glass,
/// the choices in a native menu.
struct DisplayMenu<Content: View>: View {
    let title: String
    let value: String
    var minWidth: CGFloat = 120
    @ViewBuilder let content: () -> Content
    @Environment(\.isEnabled) private var isEnabled
    var body: some View {
        Menu { content() } label: {
            HStack(spacing: Console.Space.sm) {
                Text(value)
                    .font(Console.Typeface.readout)
                    .foregroundStyle(isEnabled ? Console.Palette.amber : Console.Palette.amberDim)
                    .shadow(color: isEnabled ? Console.Palette.amber.opacity(0.45) : .clear, radius: 1.5)
                    .lineLimit(1).truncationMode(.tail)
                Spacer(minLength: Console.Space.xs)
                Image(systemName: "chevron.up.chevron.down")
                    .font(.system(size: 8, weight: .bold))
                    .foregroundStyle(Console.Palette.inkMuted)
            }
            .padding(.horizontal, Console.Space.md).padding(.vertical, 4)
            .frame(minWidth: minWidth, alignment: .leading)
            .well(glass: true, radius: Console.Radius.display)
            .contentShape(Rectangle())
        }
        .menuStyle(.button)
        .buttonStyle(.plain)
        .menuIndicator(.hidden)
        .accessibilityLabel(title)
        .accessibilityValue(value)
        .help(title)
    }
}

// MARK: - Graph well

/// Display window for graphs: glass floor, grid drawn by the content.
struct GraphWell<Content: View>: View {
    var height: CGFloat
    @ViewBuilder let content: () -> Content
    var body: some View {
        content()
            .frame(height: height)
            .frame(maxWidth: .infinity)
            .well(glass: true)
            .clipShape(RoundedRectangle(cornerRadius: Console.Radius.well))
    }
}

enum GraphInk {
    static let grid = Console.Palette.amber.opacity(0.07)
    static let gridStrong = Console.Palette.amber.opacity(0.2)
    static let label = Console.Palette.amber.opacity(0.45)
    static let curve = Console.Palette.amber
    static func fill(_ top: CGFloat, _ bottom: CGFloat) -> GraphicsContext.Shading {
        .linearGradient(Gradient(colors: [Console.Palette.amber.opacity(0.28), Console.Palette.amber.opacity(0.02)]),
                        startPoint: CGPoint(x: 0, y: top), endPoint: CGPoint(x: 0, y: bottom))
    }
}

extension GraphicsContext {
    /// Draws a phosphor curve: soft glow pass, then the line.
    func strokeGlow(_ path: Path, color: Color = GraphInk.curve, width: CGFloat = 1.75) {
        stroke(path, with: .color(color.opacity(0.25)), style: StrokeStyle(lineWidth: width*3.5, lineCap: .round, lineJoin: .round))
        stroke(path, with: .color(color), style: StrokeStyle(lineWidth: width, lineCap: .round, lineJoin: .round))
    }
    func scaleLabel(_ text: String, at point: CGPoint, anchor: UnitPoint = .center) {
        draw(Text(text).font(Console.Typeface.scale).foregroundColor(GraphInk.label), at: point, anchor: anchor)
    }
}
