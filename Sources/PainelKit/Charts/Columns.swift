import SwiftUI

/// A bar that grows from its base edge up to `progress` of its height,
/// rounded at most to half its width or its grown height.
struct BarShape: Shape {
    var bar: CGRect
    var growsUp: Bool
    var radius: CGFloat
    var progress: Double

    var animatableData: AnimatablePair<Double, CGRect.AnimatableData> {
        get { AnimatablePair(progress, bar.animatableData) }
        set {
            progress = newValue.first
            bar.animatableData = newValue.second
        }
    }

    func path(in rect: CGRect) -> Path {
        let height = bar.height * progress
        guard height > 0 else { return Path() }
        let y = growsUp ? bar.maxY - height : bar.minY
        let shown = CGRect(x: bar.minX, y: y, width: bar.width, height: height)
        let corner = min(radius, bar.width / 2, height / 2)
        return Path(roundedRect: shown, cornerRadius: corner, style: .continuous)
    }
}

/// Vertical bars over labels: side by side, stacked, above and below a zero
/// line, or floating between a low and a high. Hover scrubs, a click pins.
public struct PainelColumns: View {
    public enum Mode: Sendable { case grouped, stacked, diverging, floating }
    public enum Paint: Sendable { case series, bar }
    public enum Emphasis: Sendable { case max, last }

    public struct Reference: Sendable {
        public var value: Double
        public var label: String

        public init(_ value: Double, label: String) {
            self.value = value
            self.label = label
        }
    }

    var labels: [String]
    var series: [PainelSeries]
    var mode: Mode
    var ranges: [ClosedRange<Double>]
    var height: CGFloat
    var track: Bool
    var paint: Paint
    var emphasis: Emphasis?
    var reference: Reference?
    var axis: Bool
    var every: Int
    var ticks: Bool
    var thickness: CGFloat
    var radius: CGFloat
    var customFormat: ((Double) -> String)?
    @Environment(\.painelLocale) private var locale
    /// The caller's format, else a compact number in the host's locale.
    var format: (Double) -> String { customFormat ?? { [locale] in PainelFormat.compact($0, locale: locale) } }
    @Themed private var theme
    @Environment(\.painelUnit) private var u
    @State private var pick: PainelPick
    @Entrance private var progress

    public init(labels: [String], series: [PainelSeries], mode: Mode = .grouped, ranges: [ClosedRange<Double>] = [],
                height: CGFloat = 160, track: Bool = false, paint: Paint = .series, emphasis: Emphasis? = nil,
                reference: Reference? = nil, axis: Bool = true, every: Int = 1, ticks: Bool = false, thickness: CGFloat = 0.56,
                radius: CGFloat = 6, format: ((Double) -> String)? = nil,
                selection: Binding<Int?>? = nil) {
        self.labels = labels
        self.series = series
        self.mode = mode
        self.ranges = ranges
        self.height = height
        self.track = track
        self.paint = paint
        self.emphasis = emphasis
        self.reference = reference
        self.axis = axis
        self.every = max(1, every)
        self.ticks = ticks
        self.thickness = thickness
        self.radius = radius
        self.customFormat = format
        _pick = State(initialValue: PainelPick(external: selection))
    }

    struct Bar: Identifiable {
        var id: String
        var index: Int
        var rect: CGRect
        var growsUp: Bool
        var color: Color
        var delay: Double
    }

    struct Layout {
        var left: CGFloat
        var top: CGFloat
        var plot: CGFloat
        var band: CGFloat
        var barWidth: CGFloat
        var groups: Int
        var domain: PainelDomain
        var bars: [Bar]
        var totals: [Double]
        var zero: CGFloat

        func y(_ value: Double) -> CGFloat { domain.position(of: value, top: top, height: plot) }
    }

    func layout(width: CGFloat) -> Layout {
        let count = labels.count
        let left: CGFloat = ticks ? (u / 14) * (34) : 0
        let top: CGFloat = (u / 14) * (reference != nil ? 16 : 18)
        let bottom: CGFloat = axis ? (u / 14) * (20) : 2
        let plotWidth = max(0, width - left)
        let plot = height - top - bottom
        let totals = (0..<count).map { index in series.reduce(0) { $0 + value($1, index) } }
        let values: [Double]
        switch mode {
        case .floating: values = ranges.flatMap { [$0.lowerBound, $0.upperBound] }
        case .stacked: values = totals
        case .diverging: values = (series.first?.values ?? []) + (series.dropFirst().first?.values ?? []).map { -abs($0) }
        case .grouped: values = series.flatMap(\.values)
        }
        let domain = PainelScale.domain(reference.map { values + [$0.value] } ?? values, count: 3, zero: mode != .floating)
        let y: (Double) -> CGFloat = { domain.position(of: $0, top: top, height: plot) }
        let zero = y(min(domain.max, max(domain.min, 0)))
        let band = count > 0 ? plotWidth / CGFloat(count) : 0
        let groups = mode == .grouped ? max(1, series.count) : 1
        let barWidth = max(2, band * thickness / CGFloat(groups))
        let peak: Int? = switch emphasis {
        case .max: totals.indices.max { totals[$0] < totals[$1] }
        case .last: count - 1
        case nil: nil
        }

        func tint(_ custom: Color?, layer: Int, index: Int) -> Color {
            let faded = peak != nil && peak != index
            return paint == .bar
                ? theme.colors.series(index: index, opacity: faded ? 0.35 : 1)
                : theme.colors.series(custom, index: layer, opacity: faded ? 0.35 : 1)
        }

        var bars: [Bar] = []
        for index in 0..<count {
            let center = left + CGFloat(index) * band + band / 2
            let delay = Double(index) * 0.035
            switch mode {
            case .floating:
                let range = index < ranges.count ? ranges[index] : 0...0
                let rect = CGRect(x: center - barWidth / 2, y: y(range.upperBound), width: barWidth,
                                  height: max(2, y(range.lowerBound) - y(range.upperBound)))
                bars.append(Bar(id: "f\(index)", index: index, rect: rect, growsUp: true,
                                color: theme.colors.series(series.first?.color, index: paint == .bar ? index : 0), delay: delay))
            case .stacked:
                var running = 0.0
                for (layer, item) in series.enumerated() {
                    let amount = value(item, index)
                    let from = y(running)
                    let to = y(running + amount)
                    running += amount
                    let last = layer == series.count - 1
                    let rect = CGRect(x: center - barWidth / 2, y: to + (last ? 0 : 1), width: barWidth,
                                      height: max(0, from - to - (last ? 0 : 1)))
                    bars.append(Bar(id: "s\(index)-\(layer)", index: index, rect: rect, growsUp: true,
                                    color: tint(item.color, layer: layer, index: index), delay: delay + Double(layer) * 0.06))
                }
            case .diverging:
                for (layer, item) in series.prefix(2).enumerated() {
                    let amount = abs(value(item, index))
                    let edge = layer == 0 ? y(amount) : y(-amount)
                    let rect = layer == 0
                        ? CGRect(x: center - barWidth / 2, y: edge, width: barWidth, height: max(0, zero - edge - 1))
                        : CGRect(x: center - barWidth / 2, y: zero + 1, width: barWidth, height: max(0, edge - zero - 1))
                    bars.append(Bar(id: "d\(index)-\(layer)", index: index, rect: rect, growsUp: layer == 0,
                                    color: tint(item.color, layer: layer, index: index), delay: delay))
                }
            case .grouped:
                for (layer, item) in series.enumerated() {
                    let amount = value(item, index)
                    let x = center - barWidth * CGFloat(groups) / 2 + CGFloat(layer) * barWidth
                    let inset: CGFloat = groups > 1 ? 1 : 0
                    let rect = CGRect(x: x + inset, y: min(y(amount), zero), width: barWidth - inset * 2,
                                      height: abs(zero - y(amount)))
                    bars.append(Bar(id: "g\(index)-\(layer)", index: index, rect: rect, growsUp: amount >= 0,
                                    color: tint(item.color, layer: layer, index: index), delay: delay + Double(layer) * 0.04))
                }
            }
        }
        return Layout(left: left, top: top, plot: plot, band: band, barWidth: barWidth, groups: groups,
                      domain: domain, bars: bars, totals: totals, zero: zero)
    }

    private func value(_ item: PainelSeries, _ index: Int) -> Double {
        index < item.values.count ? item.values[index] : 0
    }

    private func accessibleText(_ index: Int) -> String {
        if mode == .floating {
            return index < ranges.count ? "\(format(ranges[index].lowerBound))–\(format(ranges[index].upperBound))" : ""
        }
        return series.map { format(value($0, index)) }.joined(separator: " · ")
    }

    private func activeText(_ index: Int, layout: Layout) -> String {
        switch mode {
        case .floating:
            guard index < ranges.count else { return "" }
            return "\(format(ranges[index].lowerBound))–\(format(ranges[index].upperBound))"
        case .grouped where series.count > 1:
            return series.map { format(value($0, index)) }.joined(separator: " · ")
        case .diverging:
            return "\(format(series.first.map { value($0, index) } ?? 0)) / \(format(series.dropFirst().first.map { value($0, index) } ?? 0))"
        default:
            return format(layout.totals[index])
        }
    }

    public var body: some View {
        GeometryReader { box in
            let width = box.size.width
            let layout = layout(width: width)
            let active = pick.active
            ZStack(alignment: .topLeading) {
                if ticks {
                    ForEach(layout.domain.ticks, id: \.self) { tick in
                        Path { $0.move(to: CGPoint(x: layout.left, y: layout.y(tick))); $0.addLine(to: CGPoint(x: width, y: layout.y(tick))) }
                            .stroke(theme.colors.grid, lineWidth: 1)
                        Text(format(tick)).font(theme.chartNumber(u, 10)).foregroundStyle(theme.colors.faint)
                            .frame(width: layout.left - 8, alignment: .trailing)
                            .position(x: (layout.left - 8) / 2, y: layout.y(tick))
                    }
                }
                if mode == .diverging {
                    Path { $0.move(to: CGPoint(x: layout.left, y: layout.zero)); $0.addLine(to: CGPoint(x: width, y: layout.zero)) }
                        .stroke(theme.colors.grid, lineWidth: 1)
                }
                if track {
                    ForEach(labels.indices, id: \.self) { index in
                        let w = layout.barWidth * CGFloat(layout.groups)
                        RoundedRectangle(cornerRadius: min(radius, w / 2), style: .continuous)
                            .fill(theme.colors.track)
                            .frame(width: w, height: layout.plot)
                            .position(x: layout.left + CGFloat(index) * layout.band + layout.band / 2,
                                      y: layout.top + layout.plot / 2)
                    }
                }
                if let active, !track {
                    RoundedRectangle(cornerRadius: u * theme.radii.row, style: .continuous).fill(theme.colors.highlight)
                        .frame(width: max(0, layout.band - 4), height: layout.plot + 6)
                        .position(x: layout.left + CGFloat(active) * layout.band + layout.band / 2,
                                  y: layout.top - 6 + (layout.plot + 6) / 2)
                }
                ForEach(layout.bars) { bar in
                    let local = min(1, max(0, (progress - min(bar.delay, 0.55)) / (1 - min(bar.delay, 0.55))))
                    BarShape(bar: bar.rect, growsUp: bar.growsUp, radius: radius, progress: local)
                        .fill(bar.color)
                        .opacity(active != nil && active != bar.index ? 0.3 : 1)
                }
                if let reference {
                    let ry = layout.y(reference.value)
                    Path { $0.move(to: CGPoint(x: layout.left, y: ry)); $0.addLine(to: CGPoint(x: width, y: ry)) }
                        .stroke(theme.colors.warn, style: StrokeStyle(lineWidth: 1, dash: [4, 4]))
                    Text(reference.label).font(theme.chartNumber(u, 9.5, strong: true)).foregroundStyle(theme.colors.warn)
                        .fixedSize().frame(width: width, alignment: .trailing).position(x: width / 2, y: ry - (u / 14) * (9))
                }
                if let active, labels.indices.contains(active) {
                    let barsHere = layout.bars.filter { $0.index == active }
                    let topY = mode == .floating && active < ranges.count
                        ? layout.y(ranges[active].upperBound)
                        : (barsHere.map(\.rect.minY).min() ?? layout.zero)
                    let cx = layout.left + CGFloat(active) * layout.band + layout.band / 2
                    Text(activeText(active, layout: layout)).font(theme.chartNumber(u, 11, strong: true))
                        .foregroundStyle(theme.colors.strong).fixedSize()
                        .position(x: min(width - 30, max(layout.left + 30, cx)), y: max((u / 14) * (7), topY - (u / 14) * (11)))
                }
                if axis {
                    ForEach(Array(labels.enumerated()), id: \.offset) { index, label in
                        if index % every == 0 || index == active {
                            Text(label).font(theme.chartLabel(u, 10, strong: active == index))
                                .foregroundStyle(active == index ? theme.colors.strong : theme.colors.faint).fixedSize()
                                .position(x: layout.left + CGFloat(index) * layout.band + layout.band / 2,
                                          y: height - (u / 14) * (9))
                        }
                    }
                }
            }
            .contentShape(Rectangle())
            .onContinuousHover { phase in
                switch phase {
                case .active(let point):
                    pick.hovering = PainelSlot.band.index(at: point.x, left: layout.left, width: width - layout.left, count: labels.count)
                case .ended:
                    pick.hovering = nil
                }
            }
            .onTapGesture(coordinateSpace: .local) { point in
                pick.toggle(PainelSlot.band.index(at: point.x, left: layout.left, width: width - layout.left, count: labels.count))
            }
        }
        .frame(height: height)
        .settles(series)
        .enterProgress($progress, key: "\(mode)-\(labels.count)-\(series.count)", duration: 0.9)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(series.map(\.name).joined(separator: ", "))
        .accessibilityValue(labels.indices.map { "\(labels[$0]): \(accessibleText($0))" }.joined(separator: "; "))
    }
}
