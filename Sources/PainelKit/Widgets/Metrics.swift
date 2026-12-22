import Charts
import SwiftUI

// MARK: - Shared chart bits

/// Time labels every `every` units (hours as "08", days as "21/12") with faint grid lines.
func timeAxis(unit: Calendar.Component, every: Int, theme: PainelTheme, u: CGFloat, grid: Bool = true) -> some AxisContent {
    AxisMarks(values: .stride(by: unit, count: every)) { value in
        AxisGridLine().foregroundStyle(grid ? theme.colors.grid : .clear)
        AxisValueLabel(collisionResolution: .greedy) {
            if let d = value.as(Date.self) {
                Text(PainelTimeLabel.text(d, unit: unit))
            }
        }
        .font(theme.number(u, 0.82)).foregroundStyle(theme.colors.faint)
    }
}

@AxisContentBuilder
func valueAxis(values: [Double]?, theme: PainelTheme, u: CGFloat, format: @escaping (Double) -> String) -> some AxisContent {
    if let values {
        AxisMarks(position: .leading, values: values) { v in
            AxisGridLine().foregroundStyle(theme.colors.grid)
            AxisValueLabel(collisionResolution: .greedy) { Text(v.as(Double.self).map(format) ?? "") }.font(theme.number(u, 0.82)).foregroundStyle(theme.colors.faint)
        }
    } else {
        AxisMarks(position: .leading, values: .automatic(desiredCount: 3)) { v in
            AxisGridLine().foregroundStyle(theme.colors.grid)
            AxisValueLabel(collisionResolution: .greedy) { Text(v.as(Double.self).map(format) ?? "") }.font(theme.number(u, 0.82)).foregroundStyle(theme.colors.faint)
        }
    }
}

/// How an axis writes a date for a given step.
public enum PainelTimeLabel {
    public static func text(_ date: Date, unit: Calendar.Component, calendar: Calendar = .current) -> String {
        let c = calendar.dateComponents([.hour, .minute, .day, .month], from: date)
        switch unit {
        case .minute: return String(format: "%02d:%02d", c.hour ?? 0, c.minute ?? 0)
        case .hour: return String(format: "%02d", c.hour ?? 0)
        default: return String(format: "%02d/%02d", c.day ?? 0, c.month ?? 0)
        }
    }
}

extension PainelBuckets {
    /// The index of the point closest in time to `date`.
    public static func nearest(_ points: [PainelPoint], to date: Date) -> Int? {
        points.indices.min { abs(points[$0].t.timeIntervalSince(date)) < abs(points[$1].t.timeIntervalSince(date)) }
    }
}

/// Hover scrubs, a click pins: reads the date under the pointer from the chart.
struct ChartScrub: ViewModifier {
    var points: [PainelPoint]
    @Binding var hovered: Int?
    @Binding var pinned: Int?

    func body(content: Content) -> some View {
        content.chartOverlay { proxy in
            GeometryReader { geo in
                Rectangle().fill(.clear).contentShape(Rectangle())
                    .onContinuousHover { phase in
                        switch phase {
                        case .active(let at): hovered = index(at, proxy: proxy, geo: geo)
                        case .ended: hovered = nil
                        }
                    }
                    .onTapGesture(coordinateSpace: .local) { at in
                        let i = index(at, proxy: proxy, geo: geo)
                        pinned = pinned == i ? nil : i
                    }
            }
        }
    }

    private func index(_ at: CGPoint, proxy: ChartProxy, geo: GeometryProxy) -> Int? {
        guard let frame = proxy.plotFrame else { return nil }
        let x = at.x - geo[frame].origin.x
        guard let date: Date = proxy.value(atX: x) else { return nil }
        return PainelBuckets.nearest(points, to: date)
    }
}

/// The picked point: a dashed guide with its value in a small tag.
@ChartContentBuilder
func scrubMarks(_ p: PainelPoint?, color: Color, text: String, theme: PainelTheme, u: CGFloat, dot: Bool = true) -> some ChartContent {
    if let p {
        RuleMark(x: .value("t", p.t))
            .foregroundStyle(theme.colors.faint)
            .lineStyle(StrokeStyle(lineWidth: 1, dash: [3, 3]))
            .annotation(position: .top, spacing: 2, overflowResolution: .init(x: .fit(to: .chart), y: .disabled)) {
                Text(text).font(theme.number(u, 0.82, .medium)).foregroundStyle(theme.colors.strong)
                    .padding(.horizontal, u * 0.4).padding(.vertical, u * 0.12)
                    .background(theme.colors.card, in: RoundedRectangle(cornerRadius: u * 0.3, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: u * 0.3, style: .continuous).strokeBorder(theme.colors.border))
            }
        if dot {
            PointMark(x: .value("t", p.t), y: .value("v", p.v))
                .symbolSize(u * u * 0.35)
                .foregroundStyle(color)
        }
    }
}

func summary(_ points: [PainelPoint], strings: PainelStrings, format: (Double) -> String) -> String {
    guard let lo = points.map(\.v).min(), let hi = points.map(\.v).max(), let last = points.last else { return "" }
    return "\(strings.minimum) \(format(lo)), \(strings.maximum) \(format(hi)), \(strings.latest) \(format(last.v))"
}

// MARK: - Area trend

/// A value over time as a line over a soft area. Hover scrubs, a click pins.
public struct PainelAreaTrend: View {
    @Environment(\.painelUnit) private var u
    @Environment(\.painelStrings) private var strings
    @Themed private var theme
    @Entrance private var progress
    @State private var hovered: Int?
    @State private var pinned: Int?
    var points: [PainelPoint]
    var color: Color?
    var domain: ClosedRange<Double>?
    var ticks: [Double]?
    var axisUnit: Calendar.Component
    var axisEvery: Int
    var label: String
    var customFormat: ((Double) -> String)?
    @Environment(\.painelLocale) private var locale
    /// The caller's format, else a compact number in the host's locale.
    var format: (Double) -> String { customFormat ?? { [locale] in PainelFormat.compact($0, locale: locale) } }

    /// `domain` nil fits the data (from zero); `color` nil uses the theme accent.
    public init(_ points: [PainelPoint], color: Color? = nil, domain: ClosedRange<Double>? = nil, ticks: [Double]? = nil,
                axisUnit: Calendar.Component = .hour, axisEvery: Int = 4, label: String = "",
                format: ((Double) -> String)? = nil) {
        self.points = points
        self.color = color
        self.domain = domain
        self.ticks = ticks
        self.axisUnit = axisUnit
        self.axisEvery = axisEvery
        self.label = label
        self.customFormat = format
    }

    public var body: some View {
        let tint = color ?? theme.colors.accent
        let d = domain.map { PainelScale.fixed($0) } ?? PainelScale.domain(points.map(\.v), count: 2, zero: true)
        let base = d.min
        let active = (hovered ?? pinned).flatMap { points.indices.contains($0) ? points[$0] : nil }
        Chart {
            ForEach(points) { p in
                let v = base + (p.v - base) * progress
                AreaMark(x: .value("t", p.t), yStart: .value("base", base), yEnd: .value("v", v))
                    .foregroundStyle(LinearGradient(colors: [tint.opacity(0.22), tint.opacity(0)], startPoint: .top, endPoint: .bottom))
                    .interpolationMethod(.monotone)
                LineMark(x: .value("t", p.t), y: .value("v", v))
                    .foregroundStyle(tint)
                    .lineStyle(StrokeStyle(lineWidth: 1.6, lineCap: .round, lineJoin: .round))
                    .interpolationMethod(.monotone)
            }
            scrubMarks(active, color: tint, text: active.map { format($0.v) } ?? "", theme: theme, u: u)
        }
        .chartYScale(domain: d.min...d.max)
        .chartXAxis { timeAxis(unit: axisUnit, every: axisEvery, theme: theme, u: u) }
        .chartYAxis { valueAxis(values: ticks ?? d.ticks, theme: theme, u: u, format: format) }
        .modifier(ChartScrub(points: points, hovered: $hovered, pinned: $pinned))
        .settles(points)
        .enterProgress($progress, key: points.count, duration: 0.9)
        .accessibilityLabel(label)
        .accessibilityValue(summary(points, strings: strings, format: format))
    }
}

// MARK: - Bar series

/// Bars over time: thin fixed-width bars for a dense series, or one bar per
/// hour/day with `binned`. They rise from zero, or from just under the lowest
/// value with `.belowMin` so small swings read. `tone` can colour a bar by its
/// value (e.g. warn above a threshold). Hover scrubs, a click pins.
public struct PainelBarSeries: View {
    public enum Baseline: Sendable { case zero, belowMin }

    @Environment(\.painelUnit) private var u
    @Environment(\.painelStrings) private var strings
    @Themed private var theme
    @Entrance private var progress
    @State private var hovered: Int?
    @State private var pinned: Int?
    var points: [PainelPoint]
    var color: Color?
    var baseline: Baseline
    var domain: ClosedRange<Double>?
    var binned: Calendar.Component?
    var axisUnit: Calendar.Component
    var axisEvery: Int
    var label: String
    var customFormat: ((Double) -> String)?
    @Environment(\.painelLocale) private var locale
    /// The caller's format, else a compact number in the host's locale.
    var format: (Double) -> String { customFormat ?? { [locale] in PainelFormat.compact($0, locale: locale) } }
    var tone: ((Double) -> PainelStatus)?

    public init(_ points: [PainelPoint], color: Color? = nil, baseline: Baseline = .zero, domain: ClosedRange<Double>? = nil,
                binned: Calendar.Component? = nil, axisUnit: Calendar.Component = .hour, axisEvery: Int = 4,
                label: String = "", format: ((Double) -> String)? = nil,
                tone: ((Double) -> PainelStatus)? = nil) {
        self.points = points
        self.color = color
        self.baseline = baseline
        self.domain = domain
        self.binned = binned
        self.axisUnit = axisUnit
        self.axisEvery = axisEvery
        self.label = label
        self.customFormat = format
        self.tone = tone
    }

    /// The range the bars rise in: the given domain, zero to a nice top, or a floor just under the lowest value.
    public static func range(_ values: [Double], baseline: Baseline, domain: ClosedRange<Double>?) -> ClosedRange<Double> {
        if let domain { return domain }
        switch baseline {
        case .zero:
            let d = PainelScale.domain(values, count: 2, zero: true)
            return d.min...d.max
        case .belowMin:
            let lo = values.min() ?? 0, hi = values.max() ?? 1
            let pad = Swift.max(1, (hi - lo) * 0.25)
            return (lo - pad)...Swift.max(lo - pad + 1, hi + pad * 0.3)
        }
    }

    @ChartContentBuilder
    private func bar(_ p: PainelPoint, index: Int, range: ClosedRange<Double>, tint: Color, dimmed: Bool) -> some ChartContent {
        let local: Double = staggered(progress, index: index, step: 0.015)
        let v: Double = range.lowerBound + (p.v - range.lowerBound) * local
        let status: PainelStatus = tone?(p.v) ?? .ok
        let c: Color = status.isProblem ? status.color(theme) : tint
        let shape = RoundedRectangle(cornerRadius: 2, style: .continuous)
        if let binned {
            BarMark(x: .value("t", p.t, unit: binned), yStart: .value("base", range.lowerBound), yEnd: .value("v", v),
                    width: .ratio(0.62))
                .foregroundStyle(c).clipShape(shape).opacity(dimmed ? 0.4 : 1)
        } else {
            BarMark(x: .value("t", p.t), yStart: .value("base", range.lowerBound), yEnd: .value("v", v),
                    width: .fixed(max(2, u * 0.4)))
                .foregroundStyle(c).clipShape(shape).opacity(dimmed ? 0.4 : 1)
        }
    }

    public var body: some View {
        let tint = color ?? theme.colors.accent
        let range = Self.range(points.map(\.v), baseline: baseline, domain: domain)
        let active = (hovered ?? pinned).flatMap { points.indices.contains($0) ? points[$0] : nil }
        Chart {
            ForEach(Array(points.enumerated()), id: \.offset) { i, p in
                bar(p, index: i, range: range, tint: tint, dimmed: active != nil && active?.t != p.t)
            }
            scrubMarks(active, color: tint, text: active.map { "\(PainelFormat.clock($0.t)) · \(format($0.v))" } ?? "",
                       theme: theme, u: u, dot: false)
        }
        .chartYScale(domain: range)
        .chartXScale(range: .plotDimension(padding: u * 0.6))
        .chartXAxis { timeAxis(unit: axisUnit, every: axisEvery, theme: theme, u: u, grid: false) }
        .chartYAxis { valueAxis(values: nil, theme: theme, u: u, format: format) }
        .modifier(ChartScrub(points: points, hovered: $hovered, pinned: $pinned))
        .settles(points)
        .enterProgress($progress, key: points.count, duration: 0.9)
        .accessibilityLabel(label)
        .accessibilityValue(summary(points, strings: strings, format: format))
    }
}

// MARK: - Progress ring

/// A single progress ring on a track, with anything in its middle. A second,
/// lighter lap shows what goes past 100%.
public struct PainelProgressRing<Center: View>: View {
    @Environment(\.painelUnit) private var u
    @Themed private var theme
    var progress: Double
    var color: Color?
    var width: CGFloat
    var center: Center

    /// `width` is in units of `u`; `color` nil uses the accent.
    public init(progress: Double, color: Color? = nil, width: CGFloat = 0.5, @ViewBuilder center: () -> Center) {
        self.progress = progress
        self.color = color
        self.width = width
        self.center = center()
    }

    public var body: some View {
        let tint = color ?? theme.colors.accent
        let laps = PainelGaugeMath.laps(progress)
        let w = u * width
        ZStack {
            Circle().inset(by: w / 2).stroke(theme.colors.track, lineWidth: w)
            EasedReader(target: laps.first) { shown in
                ArcShape(start: 0, end: shown, inset: w / 2)
                    .stroke(tint, style: StrokeStyle(lineWidth: w, lineCap: .round))
                    .opacity(shown > 0.001 ? 1 : 0)
            }
            if laps.second > 0 {
                EasedReader(target: laps.second) { shown in
                    ArcShape(start: 0, end: shown, inset: w * 2)
                        .stroke(tint.opacity(0.45), style: StrokeStyle(lineWidth: w * 0.6, lineCap: .round))
                }
            }
            center
        }
        .accessibilityElement(children: .combine)
        .accessibilityValue("\(Int((progress * 100).rounded()))%")
    }
}

extension PainelProgressRing where Center == EmptyView {
    public init(progress: Double, color: Color? = nil, width: CGFloat = 0.5) {
        self.init(progress: progress, color: color, width: width) { EmptyView() }
    }
}

/// Progress toward a target as a ring with the percentage inside and stats beside it.
public struct PainelRingStats<Side: View>: View {
    @Environment(\.painelUnit) private var u
    @Themed private var theme
    var progress: Double
    var caption: String
    var color: Color?
    var side: Side

    public init(progress: Double, caption: String, color: Color? = nil, @ViewBuilder side: () -> Side) {
        self.progress = progress
        self.caption = caption
        self.color = color
        self.side = side()
    }

    public var body: some View {
        HStack(spacing: u * 1.6) {
            PainelProgressRing(progress: progress, color: color, width: 0.7) {
                VStack(spacing: 0) {
                    Text("\(Int((max(0, progress) * 100).rounded()))%")
                        .font(theme.number(u, 1.7, .medium)).foregroundStyle(theme.colors.strong)
                        .contentTransition(.numericText()).settles(progress)
                    Text(caption).font(theme.captionFont(u)).foregroundStyle(theme.colors.muted)
                }
            }
            .aspectRatio(1, contentMode: .fit)
            .frame(maxWidth: u * 11)
            VStack(alignment: .leading, spacing: u) { side }
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Breakdown and timeline

/// Parts of a whole as rows of thin bars with their amounts and, optionally,
/// the same categories over time as a strip. Hovering a row lifts its stretches.
public struct PainelBreakdown: View {
    @Environment(\.painelUnit) private var u
    @Themed private var theme
    @Entrance private var progress
    @State private var hovered: Int?
    var parts: [PainelShare]
    var segments: [PainelSegment]

    public init(_ parts: [PainelShare], segments: [PainelSegment] = []) {
        self.parts = parts
        self.segments = segments
    }

    public var body: some View {
        let shares = PainelShare.shares(parts)
        let colors = parts.enumerated().map { theme.colors.series($0.element.color, index: $0.offset) }
        VStack(spacing: u * 0.55) {
            ForEach(Array(parts.enumerated()), id: \.offset) { i, part in
                HStack(spacing: u * 0.6) {
                    RoundedRectangle(cornerRadius: 2).fill(colors[i]).frame(width: u * 0.55, height: u * 0.55)
                    Text(part.name).lineLimit(1).frame(width: u * 6.5, alignment: .leading)
                        .foregroundStyle(hovered == i ? theme.colors.strong : theme.colors.text)
                    GeometryReader { r in
                        ZStack(alignment: .leading) {
                            Capsule().fill(theme.colors.track)
                            Capsule().fill(colors[i])
                                .frame(width: max(u * 0.4, r.size.width * shares[i] * staggered(progress, index: i, step: 0.08)))
                        }
                    }
                    .frame(height: u * 0.45)
                    Text(part.text).monospacedDigit().foregroundStyle(theme.colors.muted).frame(width: u * 3.6, alignment: .trailing)
                }
                .font(theme.font(u, 0.92))
                .opacity(hovered == nil || hovered == i ? 1 : 0.45)
                .contentShape(Rectangle())
                .onHover { inside in withAnimation(theme.motion.quick) { hovered = inside ? i : (hovered == i ? nil : hovered) } }
                .accessibilityElement(children: .combine)
            }
            if !segments.isEmpty {
                Spacer(minLength: 0)
                PainelTimelineStrip(segments, colors: colors, highlighted: hovered)
            }
        }
    }
}

/// Stretches of time coloured by category, with the start and end times under them.
public struct PainelTimelineStrip: View {
    @Environment(\.painelUnit) private var u
    @Themed private var theme
    @Entrance private var progress
    var segments: [PainelSegment]
    var colors: [Color]?
    var highlighted: Int?
    var labels: Bool

    /// `colors` per category; nil uses the theme palette.
    public init(_ segments: [PainelSegment], colors: [Color]? = nil, highlighted: Int? = nil, labels: Bool = true) {
        self.segments = segments
        self.colors = colors
        self.highlighted = highlighted
        self.labels = labels
    }

    public var body: some View {
        let lay = PainelSegment.layout(segments)
        VStack(spacing: u * 0.3) {
            GeometryReader { g in
                ZStack(alignment: .leading) {
                    Rectangle().fill(theme.colors.track)
                    ForEach(Array(segments.enumerated()), id: \.offset) { i, s in
                        let c = colors.flatMap { $0.indices.contains(s.category) ? $0[s.category] : nil }
                            ?? theme.colors.series(index: s.category)
                        Rectangle().fill(c)
                            .opacity(highlighted == nil || highlighted == s.category ? 1 : 0.22)
                            .frame(width: max(0.5, g.size.width * lay[i].width))
                            .offset(x: g.size.width * lay[i].x)
                    }
                }
                .frame(width: g.size.width, height: g.size.height, alignment: .leading)
                .mask(alignment: .leading) { Rectangle().frame(width: g.size.width * progress) }
            }
            .frame(height: u * 1.1)
            .clipShape(RoundedRectangle(cornerRadius: u * 0.25, style: .continuous))
            if labels, let a = segments.map(\.start).min(), let b = segments.map(\.end).max() {
                HStack {
                    Text(PainelFormat.clock(a))
                    Spacer()
                    Text(PainelFormat.clock(b))
                }
                .font(theme.number(u, 0.82)).foregroundStyle(theme.colors.faint)
            }
        }
        .enterProgress($progress, key: segments.count, duration: 0.9)
        .accessibilityHidden(true)
    }
}

// MARK: - Arc gauge

/// A half-circle gauge: a track over the scale, optional coloured zones (or a
/// fill up to the value when there are none), and a needle that swings to the
/// value. Optional status word and note under it.
public struct PainelArcGauge: View {
    @Environment(\.painelUnit) private var u
    @Environment(\.painelLocale) private var locale
    @Themed private var theme
    var value: Double
    var scale: ClosedRange<Double>
    var zones: [PainelGaugeZone]
    var color: Color?
    var status: String?
    var statusColor: Color?
    var note: String?
    var label: String
    var customFormat: ((Double) -> String)?
    /// The caller's format for the scale ends, else a compact number in the host's locale.
    private var format: (Double) -> String { customFormat ?? { [locale] in PainelFormat.compact($0, locale: locale) } }

    public init(value: Double, scale: ClosedRange<Double> = 0...100, zones: [PainelGaugeZone] = [], color: Color? = nil,
                status: String? = nil, statusColor: Color? = nil, note: String? = nil, label: String = "",
                format: ((Double) -> String)? = nil) {
        self.value = value
        self.scale = scale
        self.zones = zones
        self.color = color
        self.status = status
        self.statusColor = statusColor
        self.note = note
        self.label = label
        self.customFormat = format
    }

    public var body: some View {
        VStack(spacing: u * 0.4) {
            GeometryReader { g in
                let r = min(g.size.width / 2, g.size.height) * 0.9
                let lw = max(4, r * 0.1)
                let c = CGPoint(x: g.size.width / 2, y: g.size.height * 0.95)
                let ang: (Double) -> Double = { PainelGaugeMath.angle($0, low: scale.lowerBound, high: scale.upperBound) }
                ZStack {
                    GaugeArc(center: c, radius: r, from: ang(scale.lowerBound), to: ang(scale.upperBound))
                        .stroke(theme.colors.track, style: StrokeStyle(lineWidth: lw, lineCap: .butt))
                    if zones.isEmpty {
                        EasedReader(target: ang(value), start: 180) { a in
                            GaugeArc(center: c, radius: r, from: 180, to: a)
                                .stroke(color ?? theme.colors.accent, style: StrokeStyle(lineWidth: lw, lineCap: .butt))
                        }
                    } else {
                        ForEach(Array(zones.enumerated()), id: \.offset) { _, z in
                            GaugeArc(center: c, radius: r, from: ang(z.range.lowerBound), to: ang(z.range.upperBound))
                                .stroke(z.color, style: StrokeStyle(lineWidth: lw, lineCap: .butt))
                        }
                    }
                    EasedReader(target: ang(value), start: 180) { a in
                        Needle(center: c, length: r * 0.8, degrees: a)
                            .stroke(theme.colors.strong, style: StrokeStyle(lineWidth: max(1.5, lw * 0.28), lineCap: .round))
                    }
                    Circle().fill(theme.colors.strong).frame(width: lw * 0.75, height: lw * 0.75).position(c)
                    Text(format(scale.lowerBound)).position(x: c.x - r, y: c.y + u * 0.9)
                    Text(format(scale.upperBound)).position(x: c.x + r, y: c.y + u * 0.9)
                }
                .font(theme.number(u, 0.82)).foregroundStyle(theme.colors.faint)
            }
            .padding(.bottom, u * 0.8)
            .frame(maxHeight: .infinity)
            if let status {
                Text(status).font(theme.font(u, 1, .medium)).foregroundStyle(statusColor ?? theme.colors.text)
            }
            if let note {
                Text(note).font(theme.captionFont(u)).foregroundStyle(theme.colors.muted).lineLimit(1).minimumScaleFactor(0.8)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(label)
        .accessibilityValue([format(value), status, note].compactMap { $0 }.joined(separator: ", "))
    }
}

/// An arc on a circle at `center`, angles in degrees (180 is left, 270 top, 360 right).
struct GaugeArc: Shape {
    var center: CGPoint
    var radius: CGFloat
    var from: Double
    var to: Double

    var animatableData: Double {
        get { to }
        set { to = newValue }
    }

    func path(in rect: CGRect) -> Path {
        var p = Path()
        p.addArc(center: center, radius: radius, startAngle: .degrees(from), endAngle: .degrees(max(from + 0.01, to)), clockwise: false)
        return p
    }
}

struct Needle: Shape {
    var center: CGPoint
    var length: CGFloat
    var degrees: Double

    var animatableData: Double {
        get { degrees }
        set { degrees = newValue }
    }

    func path(in rect: CGRect) -> Path {
        let a = degrees * .pi / 180
        var p = Path()
        p.move(to: center)
        p.addLine(to: CGPoint(x: center.x + cos(a) * length, y: center.y + sin(a) * length))
        return p
    }
}
