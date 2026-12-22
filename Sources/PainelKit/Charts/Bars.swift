import SwiftUI

/// One labelled value of `PainelHBars`.
public struct PainelBarRow: Identifiable, Sendable {
    public var id: String { label }
    public var label: String
    public var value: Double
    public var color: Color?

    public init(_ label: String, _ value: Double, color: Color? = nil) {
        self.label = label
        self.value = value
        self.color = color
    }
}

/// Horizontal bars: a label and value over a rounded track, or a stair of
/// solid bars with the label inside.
public struct PainelHBars: View {
    public enum Variant: Sendable { case track, stair }

    var rows: [PainelBarRow]
    var variant: Variant
    var max: Double?
    var gradient: (Color, Color)?
    var color: Color?
    var showsValues: Bool
    var showsLabels: Bool
    var customFormat: ((Double) -> String)?
    @Environment(\.painelLocale) private var locale
    /// The caller's format, else a compact number in the host's locale.
    var format: (Double) -> String { customFormat ?? { [locale] in PainelFormat.compact($0, locale: locale) } }
    @Themed private var theme
    @Environment(\.painelUnit) private var u
    @State private var pick: PainelPick
    @Entrance private var progress

    public init(_ rows: [PainelBarRow], variant: Variant = .track, max: Double? = nil, gradient: (Color, Color)? = nil,
                color: Color? = nil, values: Bool = true, labels: Bool = true,
                format: ((Double) -> String)? = nil, selection: Binding<Int?>? = nil) {
        self.rows = rows
        self.variant = variant
        self.max = max
        self.gradient = gradient
        self.color = color
        self.showsValues = values
        self.showsLabels = labels
        self.customFormat = format
        _pick = State(initialValue: PainelPick(external: selection))
    }

    private var top: Double {
        let peak = max ?? rows.map(\.value).max() ?? 1
        return peak > 0 ? peak : 1
    }

    public var body: some View {
        Group {
            if variant == .stair { stair } else { tracks }
        }
        .settles(rows.map(\.value))
        .enterProgress($progress, key: rows.count, duration: 0.62 + Double(rows.count) * 0.06)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(rows.map { "\($0.label): \(format($0.value))" }.joined(separator: ", "))
    }

    private func grown(_ share: Double, index: Int) -> Double {
        let delay = Swift.min(0.5, Double(index) * 0.06)
        let local = Swift.min(1, Swift.max(0, (progress - delay) / (1 - delay)))
        return share * local
    }

    private var tracks: some View {
        VStack(alignment: .leading, spacing: 10) {
            ForEach(Array(rows.enumerated()), id: \.offset) { index, row in
                let active = pick.active
                let base = row.color ?? color ?? theme.colors.accent
                let fill = LinearGradient(colors: [gradient?.0 ?? base, gradient?.1 ?? base],
                                          startPoint: .leading, endPoint: .trailing)
                VStack(alignment: .leading, spacing: 4) {
                    if showsLabels {
                        HStack(alignment: .firstTextBaseline) {
                            Text(row.label)
                                .font(theme.chartLabel(u, 12.5, strong: active == index))
                                .foregroundStyle(active == index ? theme.colors.strong : theme.colors.muted)
                            Spacer(minLength: 8)
                            if showsValues {
                                Text(format(row.value)).font(theme.chartNumber(u, 11.5, strong: true))
                                    .monospacedDigit().foregroundStyle(theme.colors.strong)
                            }
                        }
                    }
                    GeometryReader { box in
                        ZStack(alignment: .leading) {
                            Capsule().fill(theme.colors.track)
                            Capsule().fill(fill)
                                .frame(width: box.size.width * grown(Swift.min(1, row.value / top), index: index))
                                .opacity(active != nil && active != index ? 0.35 : 1)
                        }
                    }
                    .frame(height: 7)
                }
                .contentShape(Rectangle())
                .onTapGesture { withAnimation(theme.motion.quick) { pick.toggle(index) } }
                .onHover { inside in withAnimation(theme.motion.quick) { pick.hovering = inside ? index : nil } }
            }
        }
    }

    private var stair: some View {
        VStack(alignment: .leading, spacing: 3) {
            ForEach(Array(rows.enumerated()), id: \.offset) { index, row in
                let active = pick.active
                let share = Swift.max(0.28, row.value / top)
                let tint = (row.color ?? color ?? theme.colors.accent).opacity( Swift.max(0.62, 1 - Double(index) * 0.05))
                GeometryReader { box in
                    HStack(spacing: 6) {
                        Text(row.label).font(theme.chartLabel(u, 11.5, strong: true)).lineLimit(1)
                        Spacer(minLength: 4)
                        if showsValues && (active == index || share > 0.55) {
                            Text(format(row.value)).font(theme.chartNumber(u, 10.5, strong: true))
                        }
                    }
                    .foregroundStyle(theme.colors.onAccent)
                    .padding(.horizontal, 10)
                    .frame(width: box.size.width * grown(share, index: index), height: 24, alignment: .leading)
                    .background(UnevenRoundedRectangle(bottomTrailingRadius: 5, topTrailingRadius: 5, style: .continuous).fill(tint))
                    .clipped()
                    .opacity(active != nil && active != index ? 0.35 : 1)
                }
                .frame(height: 24)
                .contentShape(Rectangle())
                .onTapGesture { withAnimation(theme.motion.quick) { pick.toggle(index) } }
                .onHover { inside in withAnimation(theme.motion.quick) { pick.hovering = inside ? index : nil } }
            }
        }
    }
}

/// A grid of days or hours shaded by value in a few steps, with a key.
public struct PainelHeatmap: View {
    @Environment(\.painelLocale) private var locale
    public struct Row: Identifiable, Sendable {
        public var id: String { label }
        public var label: String
        public var values: [Double]

        public init(_ label: String, _ values: [Double]) {
            self.label = label
            self.values = values
        }
    }

    var columns: [String]
    var rows: [Row]
    var color: Color?
    var levels: Int
    var gap: CGFloat
    var less: String?
    var more: String?
    @Environment(\.painelStrings) private var strings
    @Themed private var theme
    @Environment(\.painelUnit) private var u
    @State private var active: (row: Int, column: Int)?
    @Entrance private var progress

    var square = true
    var legend = true

    /// `square` false stretches the cells to fill the space given, so a long
    /// year or a short card fits; `legend` false drops the less/more scale.
    public init(columns: [String], rows: [Row], color: Color? = nil, levels: Int = 5, gap: CGFloat = 4,
                less: String? = nil, more: String? = nil, square: Bool = true, legend: Bool = true) {
        self.square = square
        self.legend = legend
        self.columns = columns
        self.rows = rows
        self.color = color
        self.levels = Swift.max(2, levels)
        self.gap = gap
        self.less = less
        self.more = more
    }

    /// The shade step of `value` between the lowest and highest value.
    static func level(_ value: Double, low: Double, high: Double, levels: Int) -> Int {
        guard high > low else { return levels - 1 }
        return Swift.min(levels - 1, Int(floor((value - low) / (high - low) * Double(levels))))
    }

    private func alpha(_ step: Int) -> Double { 0.14 + Double(step) / Double(levels - 1) * 0.86 }

    public var body: some View {
        let all = rows.flatMap(\.values)
        let low = all.min() ?? 0
        let high = all.max() ?? 1
    VStack(alignment: .leading, spacing: square ? gap : gap / 2) {
            if columns.contains(where: { !$0.isEmpty }) {
            HStack(spacing: square ? gap : gap / 2) {
                if square || rows.contains(where: { !$0.label.isEmpty }) { Color.clear.frame(width: 34, height: 1) }
                ForEach(Array(columns.enumerated()), id: \.offset) { index, column in
                    Text(column).font(theme.chartLabel(u, 9.5, strong: active?.column == index))
                        .foregroundStyle(theme.colors.faint).lineLimit(1).minimumScaleFactor(0.5)
                        .frame(maxWidth: square ? 26 : .infinity).frame(maxWidth: .infinity)
                }
            }
            }
            ForEach(Array(rows.enumerated()), id: \.offset) { rowIndex, row in
                HStack(spacing: square ? gap : gap / 2) {
                    if square || rows.contains(where: { !$0.label.isEmpty }) {
                        Text(row.label).font(theme.chartLabel(u, 10)).foregroundStyle(theme.colors.muted)
                            .lineLimit(1).frame(width: 34, alignment: .leading)
                    }
                    ForEach(Array(row.values.enumerated()), id: \.offset) { column, value in
                        let on = active?.row == rowIndex && active?.column == column
                        let delay = Swift.min(0.6, Double(rowIndex + column) * 0.022)
                        let local = Swift.min(1, Swift.max(0, (progress - delay) / (1 - delay)))
                        RoundedRectangle(cornerRadius: square ? 4 : 2, style: .continuous)
                            .fill((color ?? theme.colors.accent).opacity( alpha(Self.level(value, low: low, high: high, levels: levels))))
                            .overlay(RoundedRectangle(cornerRadius: square ? 4 : 2, style: .continuous)
                                .strokeBorder(on ? theme.colors.strong : .clear, lineWidth: 1.5))
                            .aspectRatio(square ? 1 : nil, contentMode: .fit)
                            .frame(maxWidth: square ? 26 : .infinity, maxHeight: square ? nil : .infinity)
                            .frame(maxWidth: .infinity)
                            .scaleEffect(local)
                            .opacity(local)
                            .help("\(row.label) · \(columns.indices.contains(column) ? columns[column] : "") · \(PainelFormat.compact(value, locale: locale))")
                            .onTapGesture {
                                active = on ? nil : (rowIndex, column)
                            }
                    }
                }
                .frame(maxHeight: square ? nil : .infinity)
            }
            if legend {
            HStack(spacing: 6) {
                Spacer()
                Text(less ?? strings.less).font(theme.chartLabel(u, 10)).foregroundStyle(theme.colors.faint)
                ForEach(0..<levels, id: \.self) { step in
                    RoundedRectangle(cornerRadius: 3, style: .continuous)
                        .fill((color ?? theme.colors.accent).opacity( alpha(step))).frame(width: 10, height: 10)
                }
                Text(more ?? strings.more).font(theme.chartLabel(u, 10)).foregroundStyle(theme.colors.faint)
            }
            .padding(.top, 4)
            }
        }
        .enterProgress($progress, key: rows.count, duration: 0.9)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(rows.map { "\($0.label): " + $0.values.map { PainelFormat.compact($0, locale: locale) }.joined(separator: ", ") }.joined(separator: "; "))
    }

}
