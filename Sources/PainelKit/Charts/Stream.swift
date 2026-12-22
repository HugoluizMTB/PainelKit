import SwiftUI

/// Layers over labels: stacked areas, a stream centred round zero, or
/// overlapping areas. Hover scrubs a guide with a dot on each layer.
public struct PainelStream: View {
    @Environment(\.painelLocale) private var locale
    var labels: [String]
    var series: [PainelSeries]
    var offset: PainelStackOffset
    var height: CGFloat
    var axis: Bool
    var every: Int
    @Themed private var theme
    @Environment(\.painelUnit) private var u
    @State private var pick: PainelPick
    @Entrance private var progress

    public init(labels: [String], series: [PainelSeries], offset: PainelStackOffset = .stack, height: CGFloat = 170,
                axis: Bool = true, every: Int = 1, selection: Binding<Int?>? = nil) {
        self.labels = labels
        self.series = series
        self.offset = offset
        self.height = height
        self.axis = axis
        self.every = max(1, every)
        _pick = State(initialValue: PainelPick(external: selection))
    }

    public var body: some View {
        GeometryReader { box in
            let width = box.size.width
            let count = labels.count
            let top: CGFloat = 8
            let bottom: CGFloat = axis ? (u / 14) * (20) : 4
            let plot = height - top - bottom
            let stack = PainelStack.layers(series.map(\.values), offset: offset)
            let all = stack.lows.flatMap { $0 } + stack.highs.flatMap { $0 }
            let low = all.min() ?? 0
            let high = all.max() ?? 1
            let span = high - low == 0 ? 1 : high - low
            let x: (Int) -> CGFloat = { count > 1 ? CGFloat($0) / CGFloat(count - 1) * width : width / 2 }
            let y: (Double) -> CGFloat = { top + plot - CGFloat(($0 - low) / span) * plot }
            let order = offset == .overlap ? Array(series.indices.reversed()) : Array(series.indices)
            let shapes = order.map { layer in
                (layer: layer,
                 upper: stack.highs[layer].enumerated().map { CGPoint(x: x($0.offset), y: y($0.element)) },
                 lower: stack.lows[layer].enumerated().map { CGPoint(x: x($0.offset), y: y($0.element)) },
                 color: theme.colors.series(series[layer].color, index: layer))
            }
            let active = pick.active
            ZStack(alignment: .topLeading) {
                ZStack(alignment: .topLeading) {
                    ForEach(shapes, id: \.layer) { shape in
                        let band = BandShape(upper: shape.upper, lower: shape.lower)
                        band.fill(LinearGradient(
                            colors: [shape.color.opacity(offset == .overlap ? 0.75 : 0.95),
                                     shape.color.opacity(offset == .overlap ? 0.18 : 0.6)],
                            startPoint: .top, endPoint: .bottom))
                        band.stroke(offset == .overlap ? shape.color : theme.colors.card, lineWidth: offset == .overlap ? 1.2 : 0.8)
                        if offset == .overlap {
                            LineShape(points: shape.upper, smooth: true, baseline: nil).stroke(shape.color, lineWidth: 1.6)
                        }
                    }
                }
                .frame(width: width, height: top + plot)
                .scaleEffect(x: 1, y: offset == .stream ? 0.2 + progress * 0.8 : progress,
                             anchor: offset == .stream ? .center : .bottom)
                .opacity(min(1, progress * 2))
                if let active, active < count {
                    Path { $0.move(to: CGPoint(x: x(active), y: top)); $0.addLine(to: CGPoint(x: x(active), y: top + plot)) }
                        .stroke(theme.colors.strong, style: StrokeStyle(lineWidth: 1, dash: [3, 3]))
                    ForEach(shapes, id: \.layer) { shape in
                        if shape.upper.indices.contains(active) {
                            Circle().fill(shape.color).overlay(Circle().stroke(theme.colors.card, lineWidth: 1.5))
                                .frame(width: 7, height: 7).position(shape.upper[active])
                        }
                    }
                }
                if axis {
                    ForEach(Array(labels.enumerated()), id: \.offset) { index, label in
                        if index % every == 0 || index == active {
                            Text(label).font(theme.chartLabel(u, 10, strong: active == index))
                                .foregroundStyle(active == index ? theme.colors.strong : theme.colors.faint).fixedSize()
                                .frame(width: (u / 14) * (80), alignment: index == 0 ? .leading : index == count - 1 ? .trailing : .center)
                                .position(x: x(index) + (index == 0 ? (u / 14) * (40) : index == count - 1 ? -(u / 14) * (40) : 0),
                                          y: height - (u / 14) * (9))
                        }
                    }
                }
            }
            .contentShape(Rectangle())
            .onContinuousHover { phase in
                switch phase {
                case .active(let point): pick.hovering = PainelSlot.point.index(at: point.x, left: 0, width: width, count: count)
                case .ended: pick.hovering = nil
                }
            }
            .onTapGesture(coordinateSpace: .local) { point in
                pick.toggle(PainelSlot.point.index(at: point.x, left: 0, width: width, count: count))
            }
        }
        .frame(height: height)
        .settles(series)
        .enterProgress($progress, key: "\(offset)-\(labels.count)", duration: 0.9)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(series.map(\.name).joined(separator: ", "))
        .accessibilityValue(series.map { "\($0.name): " + $0.values.map { PainelFormat.compact($0, locale: locale) }.joined(separator: ", ") }.joined(separator: "; "))
    }
}

/// A band between a high and a low per label, hatched inside, with the
/// picked label's range marked and its value in a pill.
public struct PainelHatchedBand: View {
    public struct Point: Identifiable, Sendable {
        public var id: String { label }
        public var label: String
        public var high: Double
        public var low: Double
        public var value: String

        public init(_ label: String, high: Double, low: Double, value: String) {
            self.label = label
            self.high = high
            self.low = low
            self.value = value
        }
    }

    var points: [Point]
    var height: CGFloat
    var ticks: [Double]
    var customFormat: ((Double) -> String)?
    @Environment(\.painelLocale) private var locale
    /// The caller's format, else a compact number in the host's locale.
    var format: (Double) -> String { customFormat ?? { [locale] in PainelFormat.compact($0, locale: locale) } }
    var color: Color?
    @Themed private var theme
    @Environment(\.painelUnit) private var u
    @State private var selected: Int

    public init(_ points: [Point], height: CGFloat = 190, ticks: [Double], color: Color? = nil,
                format: ((Double) -> String)? = nil) {
        self.points = points
        self.height = height
        self.ticks = ticks
        self.color = color
        self.customFormat = format
        _selected = State(initialValue: max(0, points.count - 4))
    }

    public var body: some View {
        let axisWidth: CGFloat = 34
        VStack(alignment: .leading, spacing: 8) {
            GeometryReader { box in
                let width = box.size.width
                let low = ticks.first ?? 0
                let high = ticks.last ?? 1
                let plot = max(0, width - axisWidth)
                let step = points.count > 1 ? plot / CGFloat(points.count - 1) : 0
                let y: (Double) -> CGFloat = { 10 + (1 - CGFloat(($0 - low) / (high - low == 0 ? 1 : high - low))) * (height - 20) }
                let highs = points.enumerated().map { CGPoint(x: axisWidth + CGFloat($0.offset) * step, y: y($0.element.high)) }
                let lows = points.enumerated().map { CGPoint(x: axisWidth + CGFloat($0.offset) * step, y: y($0.element.low)) }
                let accent = color ?? theme.colors.accent
                ZStack(alignment: .topLeading) {
                    ForEach(ticks, id: \.self) { tick in
                        Path { $0.move(to: CGPoint(x: axisWidth, y: y(tick))); $0.addLine(to: CGPoint(x: width, y: y(tick))) }
                            .stroke(theme.colors.grid, style: StrokeStyle(lineWidth: 1, dash: [2, 5]))
                        Text(format(tick)).font(theme.chartNumber(u, 10.5)).foregroundStyle(theme.colors.faint).fixedSize()
                            .position(x: 12, y: y(tick))
                    }
                    Hatch(color: accent)
                        .clipShape(BandShape(upper: highs, lower: lows))
                    PainelPath.smooth(highs).stroke(accent.opacity(0.7), lineWidth: 1.4)
                    PainelPath.smooth(lows).stroke(accent.opacity(0.45), lineWidth: 1.2)
                    ForEach(Array(highs.enumerated()), id: \.offset) { _, point in
                        Circle().fill(accent).frame(width: 6, height: 6).position(point)
                    }
                    ForEach(Array(lows.enumerated()), id: \.offset) { _, point in
                        Circle().fill(accent.opacity(0.6)).frame(width: 5, height: 5).position(point)
                    }
                    if points.indices.contains(selected) {
                        let current = points[selected]
                        let cx = axisWidth + CGFloat(selected) * step
                        Path { $0.move(to: CGPoint(x: cx, y: y(current.high))); $0.addLine(to: CGPoint(x: cx, y: y(current.low))) }
                            .stroke(theme.colors.strong, lineWidth: 2)
                        Circle().fill(theme.colors.strong).frame(width: 9, height: 9).position(x: cx, y: y(current.high))
                        Circle().fill(theme.colors.strong).frame(width: 9, height: 9).position(x: cx, y: y(current.low))
                        Text(current.value).font(theme.chartLabel(u, 12.5, strong: true)).foregroundStyle(theme.colors.card)
                            .padding(.horizontal, 10).padding(.vertical, 4)
                            .background(Capsule().fill(theme.colors.strong))
                            .fixedSize()
                            .position(x: min(max(cx + 4, axisWidth + 30), width - 30), y: (y(current.high) + y(current.low)) / 2)
                            .allowsHitTesting(false)
                    }
                }
                .contentShape(Rectangle())
                .onTapGesture(coordinateSpace: .local) { point in
                    if let index = PainelSlot.point.index(at: point.x, left: axisWidth, width: plot, count: points.count) {
                        withAnimation(theme.motion.quick) { selected = index }
                    }
                }
                .onContinuousHover { phase in
                    if case .active(let point) = phase,
                       let index = PainelSlot.point.index(at: point.x, left: axisWidth, width: plot, count: points.count) {
                        selected = index
                    }
                }
            }
            .frame(height: height)
            HStack {
                ForEach(Array(points.enumerated()), id: \.offset) { index, point in
                    if index % 2 == 0 {
                        Text(point.label).font(theme.chartLabel(u, 12)).foregroundStyle(theme.colors.muted)
                        if index < points.count - 2 { Spacer(minLength: 0) }
                    }
                }
            }
            .padding(.leading, axisWidth - 8)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(points.map { "\($0.label): \($0.value)" }.joined(separator: ", "))
    }

    private struct Hatch: View {
        var color: Color

        var body: some View {
            Canvas { context, size in
                let spacing: CGFloat = 7
                let reach = size.width + size.height
                var x = -size.height
                while x < reach {
                    var line = Path()
                    line.move(to: CGPoint(x: x, y: size.height))
                    line.addLine(to: CGPoint(x: x + size.height * 0.84, y: 0))
                    context.stroke(line, with: .color(color), lineWidth: 3)
                    x += spacing / 0.766
                }
            }
        }
    }
}

/// A detail line over a strip of the whole series; dragging across the
/// strip picks the range the line shows.
public struct PainelBrush: View {
    var labels: [String]
    var values: [Double]
    var color: Color?
    var height: CGFloat
    var customFormat: ((Double) -> String)?
    @Environment(\.painelLocale) private var locale
    /// The caller's format, else a compact number in the host's locale.
    var format: (Double) -> String { customFormat ?? { [locale] in PainelFormat.compact($0, locale: locale) } }
    var onRange: ((ClosedRange<Int>) -> Void)?
    @Themed private var theme
    @Environment(\.painelUnit) private var u
    @State private var range: ClosedRange<Int>
    @State private var anchor: Int?

    public init(labels: [String], values: [Double], color: Color? = nil, height: CGFloat = 150,
                initial: ClosedRange<Int>? = nil, format: ((Double) -> String)? = nil,
                onRange: ((ClosedRange<Int>) -> Void)? = nil) {
        self.labels = labels
        self.values = values
        self.color = color
        self.height = height
        self.customFormat = format
        self.onRange = onRange
        let count = values.count
        _range = State(initialValue: initial ?? (Int(Double(count) * 0.55)...max(0, count - 1)))
    }

    public var body: some View {
        let tint = color ?? theme.colors.accent
        let strip: CGFloat = 44
        VStack(spacing: 12) {
            PainelLines(labels: Array(labels[range]), series: [PainelSeries("detail", Array(values[range]), color: tint)],
                      height: height, area: .fade, glow: true,
                      every: max(1, Int(ceil(Double(range.count) / 5))), format: format)
                .id(range)
            GeometryReader { box in
                let width = box.size.width
                let count = values.count
                let low = values.min() ?? 0
                let high = values.max() ?? 1
                let x: (Int) -> CGFloat = { count > 1 ? CGFloat($0) / CGFloat(count - 1) * width : 0 }
                let y: (Double) -> CGFloat = { 4 + (strip - 8) * (1 - CGFloat(($0 - low) / (high - low == 0 ? 1 : high - low))) }
                let points = values.enumerated().map { CGPoint(x: x($0.offset), y: y($0.element)) }
                ZStack(alignment: .topLeading) {
                    RoundedRectangle(cornerRadius: 10, style: .continuous).fill(theme.colors.track)
                    PainelPath.area(points, baseline: strip).fill(tint.opacity(0.12))
                    PainelPath.smooth(points).stroke(theme.colors.faint, lineWidth: 1.2)
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(tint.opacity(0.18))
                        .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).stroke(tint, lineWidth: 1.5))
                        .frame(width: max(6, x(range.upperBound) - x(range.lowerBound)), height: strip)
                        .offset(x: x(range.lowerBound))
                    ForEach([range.lowerBound, range.upperBound], id: \.self) { edge in
                        RoundedRectangle(cornerRadius: 2).fill(tint).frame(width: 4, height: 18)
                            .position(x: x(edge), y: strip / 2)
                    }
                }
                .contentShape(Rectangle())
                .gesture(DragGesture(minimumDistance: 4).onChanged { drag in
                    guard count > 1, width > 0 else { return }
                    let at: (CGFloat) -> Int = { Int((min(1, max(0, $0 / width)) * CGFloat(count - 1)).rounded()) }
                    let start = anchor ?? at(drag.startLocation.x)
                    anchor = start
                    let end = at(drag.location.x)
                    let next = min(start, end)...max(start, end)
                    guard next.count > 2, next != range else { return }
                    range = next
                    onRange?(next)
                }.onEnded { _ in anchor = nil })
            }
            .frame(height: strip)
            .accessibilityLabel("\(labels.indices.contains(range.lowerBound) ? labels[range.lowerBound] : "")–\(labels.indices.contains(range.upperBound) ? labels[range.upperBound] : "")")
        }
    }
}
