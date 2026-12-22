import SwiftUI

/// An arc round a circle, from `start` to `end` in turns (0 is twelve
/// o'clock, 1 a full turn), drawn up to `progress` of its way.
struct ArcShape: Shape {
    var start: Double
    var end: Double
    var progress: Double = 1
    var inset: CGFloat = 0

    var animatableData: AnimatablePair<Double, AnimatablePair<Double, Double>> {
        get { AnimatablePair(progress, AnimatablePair(start, end)) }
        set {
            progress = newValue.first
            start = newValue.second.first
            end = newValue.second.second
        }
    }

    func path(in rect: CGRect) -> Path {
        let radius = min(rect.width, rect.height) / 2 - inset
        let from = start * progress
        let to = max(from + 0.0001, end * progress)
        var path = Path()
        path.addArc(
            center: CGPoint(x: rect.midX, y: rect.midY), radius: max(0, radius),
            startAngle: .radians(from * 2 * .pi - .pi / 2),
            endAngle: .radians(min(to, from + 0.99999) * 2 * .pi - .pi / 2),
            clockwise: false)
        return path
    }
}

/// A pie wedge from the centre, in turns like `ArcShape`.
struct WedgeShape: Shape {
    var start: Double
    var end: Double
    var progress: Double = 1
    var inset: CGFloat = 0

    var animatableData: Double {
        get { progress }
        set { progress = newValue }
    }

    func path(in rect: CGRect) -> Path {
        let radius = min(rect.width, rect.height) / 2 - inset
        let center = CGPoint(x: rect.midX, y: rect.midY)
        let from = start * progress
        let to = end * progress
        guard to > from else { return Path() }
        var path = Path()
        path.move(to: center)
        path.addArc(
            center: center, radius: max(0, radius),
            startAngle: .radians(from * 2 * .pi - .pi / 2),
            endAngle: .radians(min(to, from + 0.99999) * 2 * .pi - .pi / 2),
            clockwise: false)
        path.closeSubpath()
        return path
    }
}

/// One value out of 100 as a ring, with anything in its middle.
public struct PainelRing<Center: View>: View {
    var value: Double
    var size: CGFloat
    var stroke: CGFloat
    var color: Color?
    var center: Center
    @Themed private var theme

    public init(value: Double, size: CGFloat = 56, stroke: CGFloat = 5, color: Color? = nil,
                @ViewBuilder center: () -> Center) {
        self.value = value
        self.size = size
        self.stroke = stroke
        self.color = color
        self.center = center()
    }

    public var body: some View {
        EasedReader(target: min(1, max(0, value / 100))) { shown in
            ZStack {
                Circle().inset(by: stroke / 2).stroke(theme.colors.track, lineWidth: stroke)
                ArcShape(start: 0, end: shown, inset: stroke / 2)
                    .stroke(color ?? theme.colors.accent, style: StrokeStyle(lineWidth: stroke, lineCap: .round))
                    .opacity(shown > 0.001 ? 1 : 0)
                center
            }
        }
        .frame(width: size, height: size)
        .accessibilityElement(children: .combine)
        .accessibilityValue("\(Int(value.rounded()))%")
    }
}

/// A thin bar filled to a value out of 100.
public struct PainelMeter: View {
    var value: Double
    var height: CGFloat
    var color: Color?
    var label: String
    @Themed private var theme

    public init(value: Double, height: CGFloat = 6, color: Color? = nil, label: String = "") {
        self.value = value
        self.height = height
        self.color = color
        self.label = label
    }

    /// The colour a usage meter takes: calm, then warning from 65, danger from 85.
    public static func tone(_ value: Double, theme: PainelTheme = .light) -> Color {
        if value >= 85 { return theme.colors.crit }
        if value >= 65 { return theme.colors.warn }
        return theme.colors.accent
    }

    public var body: some View {
        EasedReader(target: min(1, max(0, value / 100))) { shown in
            GeometryReader { box in
                ZStack(alignment: .leading) {
                    Capsule().fill(theme.colors.track)
                    Capsule().fill(color ?? theme.colors.accent)
                        .frame(width: box.size.width * shown)
                }
            }
        }
        .frame(height: height)
        .accessibilityElement()
        .accessibilityLabel(label)
        .accessibilityValue("\(Int(value.rounded()))%")
    }
}

/// A small line of recent values with a fading area under it.
public struct PainelSparkline: View {
    @Environment(\.painelLocale) private var locale
    var values: [Double]
    var color: Color?
    var max: Double?
    @Themed private var theme
    @Environment(\.painelUnit) private var u

    public init(_ values: [Double], color: Color? = nil, max: Double? = nil) {
        self.values = values
        self.color = color
        self.max = max
    }

    public var body: some View {
        GeometryReader { box in
            let points = self.points(in: box.size)
            let tint = color ?? theme.colors.accent
            if points.count >= 2 {
                ZStack {
                    PainelPath.area(points, baseline: box.size.height)
                        .fill(LinearGradient(colors: [tint.opacity(0.22), tint.opacity(0)],
                                             startPoint: .top, endPoint: .bottom))
                    PainelPath.smooth(points)
                        .stroke(tint, style: StrokeStyle(lineWidth: 1.8, lineCap: .round, lineJoin: .round))
                }
            }
        }
        .accessibilityElement()
        .accessibilityLabel(values.map { PainelFormat.compact($0, locale: locale) }.joined(separator: ", "))
    }

    private func points(in size: CGSize) -> [CGPoint] {
        guard values.count >= 2 else { return [] }
        let top = max ?? values.max() ?? 1
        let low = max == nil ? (values.min() ?? 0) : 0
        let span = top - low == 0 ? 1 : top - low
        let step = size.width / CGFloat(values.count - 1)
        return values.enumerated().map { index, value in
            let share = (Swift.min(value, top) - low) / span
            return CGPoint(x: CGFloat(index) * step, y: size.height - 2 - CGFloat(share) * (size.height - 4))
        }
    }
}

/// The key to a chart's colours, in a row or stacked, each entry pickable.
public struct PainelLegend: View {
    public struct Item: Identifiable, Sendable {
        public var id: String { label }
        public var label: String
        public var color: Color?
        public var value: String?

        public init(_ label: String, color: Color? = nil, value: String? = nil) {
            self.label = label
            self.color = color
            self.value = value
        }
    }

    public enum Mark: Sendable { case dot, pill, square }

    var items: [Item]
    var mark: Mark
    var stacked: Bool
    var selection: Binding<Int?>?
    @Themed private var theme
    @Environment(\.painelUnit) private var u

    public init(_ items: [Item], mark: Mark = .pill, stacked: Bool = false, selection: Binding<Int?>? = nil) {
        self.items = items
        self.mark = mark
        self.stacked = stacked
        self.selection = selection
    }

    public var body: some View {
        if stacked {
            VStack(alignment: .leading, spacing: 8) { entries }
        } else {
            FlowRow(spacing: 16, lineSpacing: 8) { entries }
        }
    }

    private var entries: some View {
        ForEach(Array(items.enumerated()), id: \.offset) { index, item in
            let dim = selection?.wrappedValue != nil && selection?.wrappedValue != index
            HStack(spacing: 8) {
                swatch(theme.colors.series(item.color, index: index))
                Text(item.label).font(theme.chartLabel(u, 12)).foregroundStyle(theme.colors.muted)
                if stacked { Spacer(minLength: 8) }
                if let value = item.value {
                    Text(value).font(theme.chartNumber(u, 12, strong: true)).monospacedDigit().foregroundStyle(theme.colors.strong)
                }
            }
            .opacity(dim ? 0.4 : 1)
            .contentShape(Rectangle())
            .onTapGesture {
                guard let selection else { return }
                selection.wrappedValue = selection.wrappedValue == index ? nil : index
            }
        }
    }

    @ViewBuilder
    private func swatch(_ color: Color) -> some View {
        switch mark {
        case .dot: Circle().fill(color).frame(width: 8, height: 8)
        case .pill: Capsule().fill(color).frame(width: 16, height: 8)
        case .square: RoundedRectangle(cornerRadius: 3, style: .continuous).fill(color).frame(width: 10, height: 10)
        }
    }
}

/// Lays its children left to right and wraps them onto new lines.
struct FlowRow: Layout {
    var spacing: CGFloat
    var lineSpacing: CGFloat

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let rows = arrange(width: proposal.width ?? .infinity, subviews: subviews)
        let height = rows.map(\.height).reduce(0, +) + lineSpacing * CGFloat(max(0, rows.count - 1))
        let width = rows.map(\.width).max() ?? 0
        return CGSize(width: proposal.width ?? width, height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var y = bounds.minY
        for row in arrange(width: bounds.width, subviews: subviews) {
            var x = bounds.minX
            for index in row.indices {
                let size = subviews[index].sizeThatFits(.unspecified)
                subviews[index].place(at: CGPoint(x: x, y: y + (row.height - size.height) / 2), proposal: .unspecified)
                x += size.width + spacing
            }
            y += row.height + lineSpacing
        }
    }

    private struct Row {
        var indices: [Int] = []
        var width: CGFloat = 0
        var height: CGFloat = 0
    }

    private func arrange(width: CGFloat, subviews: Subviews) -> [Row] {
        var rows: [Row] = [Row()]
        for index in subviews.indices {
            let size = subviews[index].sizeThatFits(.unspecified)
            let extra = rows[rows.count - 1].indices.isEmpty ? size.width : size.width + spacing
            if rows[rows.count - 1].width + extra > width, !rows[rows.count - 1].indices.isEmpty {
                rows.append(Row())
            }
            let gap = rows[rows.count - 1].indices.isEmpty ? 0 : spacing
            rows[rows.count - 1].indices.append(index)
            rows[rows.count - 1].width += size.width + gap
            rows[rows.count - 1].height = max(rows[rows.count - 1].height, size.height)
        }
        return rows.filter { !$0.indices.isEmpty }
    }
}

extension PainelRing where Center == EmptyView {
    public init(value: Double, size: CGFloat = 56, stroke: CGFloat = 5, color: Color? = nil) {
        self.init(value: value, size: size, stroke: stroke, color: color) { EmptyView() }
    }
}
