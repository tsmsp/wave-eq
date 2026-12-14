import SwiftUI

/// One processor in the rack. The header carries power, the engraved name,
/// a state readout and the fold control; the body is a brushed faceplate.
struct RackModule<Accessory: View, Content: View>: View {
    enum State { case on, off, bypassed, fixed }

    let title: String
    @Binding var expanded: Bool
    var power: Binding<Bool>?
    /// True when the module is in the FX chain and Global FX Bypass is engaged.
    var fxBypassed = false
    @ViewBuilder var accessory: () -> Accessory
    @ViewBuilder var content: () -> Content

    private var state: State {
        guard let power else { return fxBypassed ? .bypassed : .fixed }
        if !power.wrappedValue { return .off }
        return fxBypassed ? .bypassed : .on
    }

    var body: some View {
        VStack(spacing: 0) {
            header
            if expanded {
                Groove(vertical: false)
                content()
                    .padding(Console.Space.lg)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                    // Disabled controls already dim themselves; the module only
                    // drains color so off and bypassed read at a glance.
                    .saturation(state == .bypassed ? 0.35 : (state == .off ? 0.4 : 1))
                    .opacity(state == .off ? 0.9 : 1)
                    .transition(.opacity)
            }
        }
        .frame(maxHeight: expanded ? .infinity : nil, alignment: .top)
        .background(FaceplateBackground())
        .clipShape(RoundedRectangle(cornerRadius: Console.Radius.module, style: .continuous))
        .raisedEdge()
        .shadow(color: .black.opacity(0.5), radius: 3, y: 2)
        .animation(Console.Motion.lamp, value: state)
    }

    private var header: some View {
        HStack(spacing: Console.Space.md) {
            RackScrew()
            if let power {
                Toggle(title, isOn: power).toggleStyle(.power)
                    .accessibilityLabel(title + " power")
            }
            Button {
                withAnimation(Console.Motion.panel) { expanded.toggle() }
            } label: {
                HStack(spacing: Console.Space.md) {
                    Text(title.uppercased())
                        .font(Console.Typeface.moduleTitle)
                        .tracking(Console.Typeface.titleTracking)
                        .foregroundStyle(state == .off ? Console.Palette.inkMuted : Console.Palette.ink)
                        .lineLimit(1)
                        .engraved()
                    Spacer(minLength: Console.Space.xs)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel((expanded ? "Collapse " : "Expand ") + title)
            accessory()
            stateReadout
            Button {
                withAnimation(Console.Motion.panel) { expanded.toggle() }
            } label: {
                Image(systemName: "chevron.down")
                    .font(.system(size: 9, weight: .bold))
                    .foregroundStyle(Console.Palette.inkMuted)
                    .rotationEffect(.degrees(expanded ? 0 : -90))
                    .frame(width: 18, height: 18)
                    .background(KeyCap(radius: 2))
            }
            .buttonStyle(.plain)
            .accessibilityLabel((expanded ? "Collapse " : "Expand ") + title)
            RackScrew()
        }
        .padding(.horizontal, Console.Space.sm)
        .frame(height: Console.Metrics.moduleHeader)
        .background(FaceplateBackground(gradient: Console.Gradients.header))
    }

    @ViewBuilder private var stateReadout: some View {
        switch state {
        case .on: Readout("ON", size: .small, minWidth: 34)
        case .off: Readout("OFF", size: .small, minWidth: 34).environment(\.isEnabled, false)
        case .bypassed: Readout("BYP", size: .small, tone: .red, minWidth: 34)
                .help("Global FX Bypass is engaged")
        case .fixed: EmptyView()
        }
    }
}

extension RackModule where Accessory == EmptyView {
    init(title: String, expanded: Binding<Bool>, power: Binding<Bool>? = nil, fxBypassed: Bool = false,
         @ViewBuilder content: @escaping () -> Content) {
        self.title = title
        self._expanded = expanded
        self.power = power
        self.fxBypassed = fxBypassed
        self.accessory = { EmptyView() }
        self.content = content
    }
}

// MARK: - Rack layout

enum RackSpan { case half, full }

private struct RackSpanKey: LayoutValueKey {
    static let defaultValue = RackSpan.full
}

extension View {
    func rackSpan(_ span: RackSpan) -> some View { layoutValue(key: RackSpanKey.self, value: span) }
}

/// Mounts modules like rack units: full-width modules take a row; half-width
/// modules pair up when the window is wide enough, otherwise stack.
struct RackLayout: Layout {
    var spacing: CGFloat = Console.Space.md
    var minColumn: CGFloat = Console.Metrics.rackColumnMin

    private struct Row { var indices: [Int]; var full: Bool }

    private func rows(_ subviews: Subviews, twoColumns: Bool) -> [Row] {
        var result: [Row] = []
        var pending: [Int] = []
        for i in subviews.indices {
            if subviews[i][RackSpanKey.self] == .full || !twoColumns {
                if !pending.isEmpty { result.append(Row(indices: pending, full: false)); pending = [] }
                result.append(Row(indices: [i], full: true))
            } else {
                pending.append(i)
                if pending.count == 2 { result.append(Row(indices: pending, full: false)); pending = [] }
            }
        }
        if !pending.isEmpty { result.append(Row(indices: pending, full: false)) }
        return result
    }

    private func measure(_ width: CGFloat, _ subviews: Subviews) -> (rows: [Row], heights: [CGFloat], column: CGFloat) {
        let two = width >= minColumn*2+spacing
        let column = two ? (width-spacing)/2 : width
        let rows = rows(subviews, twoColumns: two)
        let heights = rows.map { row in
            row.indices.map { subviews[$0].sizeThatFits(ProposedViewSize(width: row.full ? width : column, height: nil)).height }.max() ?? 0
        }
        return (rows, heights, column)
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? minColumn*2+spacing
        let m = measure(width, subviews)
        let height = m.heights.reduce(0, +)+spacing*CGFloat(max(0, m.heights.count-1))
        return CGSize(width: width, height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let m = measure(bounds.width, subviews)
        var y = bounds.minY
        for (r, row) in m.rows.enumerated() {
            let h = m.heights[r]
            // A half-width module alone in its row keeps half width so rack columns stay aligned.
            for (k, index) in row.indices.enumerated() {
                let w = row.full ? bounds.width : m.column
                let x = bounds.minX+CGFloat(k)*(m.column+spacing)
                subviews[index].place(at: CGPoint(x: x, y: y), anchor: .topLeading,
                                      proposal: ProposedViewSize(width: w, height: h))
            }
            y += h+spacing
        }
    }
}
