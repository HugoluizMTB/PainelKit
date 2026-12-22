import SwiftUI

/// One part of a whole, for a donut or a pie.
public struct PainelSlice: Identifiable, Sendable {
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

/// Shares of a whole as a ring of arcs or a pie. A click picks a slice: the
/// others dim, and a pie's slice lifts out.
public struct PainelDonut<Center: View>: View {
    @Environment(\.painelLocale) private var locale
    public enum Variant: Sendable { case ring, pie }

    var slices: [PainelSlice]
    var size: CGFloat
    var thickness: CGFloat
    var variant: Variant
    var gap: Double
    var round: Bool
    var track: Bool
    var total: Double?
    var center: Center
    @Themed private var theme
    @Environment(\.painelUnit) private var u
    @State private var pick: PainelPick
    @Entrance private var progress

    public init(_ slices: [PainelSlice], size: CGFloat = 168, thickness: CGFloat = 16, variant: Variant = .ring,
                gap: Double = 0.05, round: Bool = true, track: Bool = false, total: Double? = nil,
                selection: Binding<Int?>? = nil, @ViewBuilder center: () -> Center) {
        self.slices = slices
        self.size = size
        self.thickness = thickness
        self.variant = variant
        self.gap = gap
        self.round = round
        self.track = track
        self.total = total
        self.center = center()
        _pick = State(initialValue: PainelPick(external: selection))
    }

    struct Segment {
        var index: Int
        var start: Double
        var end: Double
        var mid: Double
    }

    /// Each slice's arc in turns, a gap between slices and room for round caps.
    static func segments(_ values: [Double], total: Double?, gap: Double, capTurns: Double) -> [Segment] {
        let sum = total ?? values.reduce(0, +)
        var before = 0.0
        let spacer = values.count > 1 ? gap / (2 * .pi) / 2 + capTurns : 0
        return values.enumerated().map { index, value in
            let share = sum > 0 ? value / sum : 0
            let start = before
            let end = before + share
            before = end
            return Segment(index: index, start: start + spacer, end: max(start + spacer + 0.0002, end - spacer),
                           mid: (start + end) / 2)
        }
    }

    public var body: some View {
        let radius = variant == .pie ? size / 2 - 6 : size / 2 - thickness / 2 - 2
        let capTurns = variant == .ring && round ? Double(thickness / 2 / radius) / (2 * .pi) : 0
        let segments = Self.segments(slices.map(\.value), total: total, gap: gap, capTurns: capTurns)
        let active = pick.active
        ZStack {
            if track && variant == .ring {
                Circle().inset(by: size / 2 - radius).stroke(theme.colors.track, lineWidth: thickness)
            }
            ForEach(segments, id: \.index) { segment in
                let color = theme.colors.series(slices[segment.index].color, index: segment.index)
                let dim = active != nil && active != segment.index
                Group {
                    if variant == .pie {
                        let lift: CGFloat = active == segment.index ? 7 : 0
                        WedgeShape(start: segment.start, end: segment.end, progress: progress, inset: size / 2 - radius)
                            .fill(color)
                            .offset(x: sin(segment.mid * 2 * .pi) * lift, y: -cos(segment.mid * 2 * .pi) * lift)
                    } else {
                        ArcShape(start: segment.start, end: segment.end, progress: progress, inset: size / 2 - radius)
                            .stroke(color, style: StrokeStyle(lineWidth: thickness, lineCap: round ? .round : .butt))
                    }
                }
                .opacity(dim ? 0.3 : 1)
                .animation(theme.motion.quick, value: active)
            }
            center
        }
        .frame(width: size, height: size)
        .contentShape(Circle())
        .onTapGesture(coordinateSpace: .local) { point in
            withAnimation(theme.motion.quick) { pick.toggle(index(at: point, segments: segments, radius: radius)) }
        }
        .enterProgress($progress, key: slices.count)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(slices.map { "\($0.label) \(PainelFormat.compact($0.value, locale: locale))" }.joined(separator: ", "))
    }

    private func index(at point: CGPoint, segments: [Segment], radius: CGFloat) -> Int? {
        let dx = point.x - size / 2
        let dy = point.y - size / 2
        let distance = hypot(dx, dy)
        if variant == .ring, abs(distance - radius) > thickness { return nil }
        if variant == .pie, distance > radius + 8 { return nil }
        var turn = atan2(dx, -dy) / (2 * .pi)
        if turn < 0 { turn += 1 }
        return segments.first { turn >= $0.start - 0.01 && turn <= $0.end + 0.01 }?.index
    }
}

/// One item of `PainelRings`: a share from 0 to 1.
public struct PainelRingItem: Identifiable, Sendable {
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

/// Concentric rings, one per item, outermost first, like an activity ring.
public struct PainelRings<Center: View>: View {
    var items: [PainelRingItem]
    var size: CGFloat
    var stroke: CGFloat
    var gap: CGFloat
    var track: Bool
    var start: Double
    var sweep: Double
    var center: Center
    @Themed private var theme
    @Environment(\.painelUnit) private var u
    @State private var pick: PainelPick
    @Entrance private var progress

    public init(_ items: [PainelRingItem], size: CGFloat = 168, stroke: CGFloat = 12, gap: CGFloat = 6,
                track: Bool = true, start: Double = 0, sweep: Double = 1, selection: Binding<Int?>? = nil,
                @ViewBuilder center: () -> Center) {
        self.items = items
        self.size = size
        self.stroke = stroke
        self.gap = gap
        self.track = track
        self.start = start
        self.sweep = sweep
        self.center = center()
        _pick = State(initialValue: PainelPick(external: selection))
    }

    public var body: some View {
        let active = pick.active
        ZStack {
            ForEach(Array(items.enumerated()), id: \.offset) { index, item in
                let inset = stroke / 2 + CGFloat(index) * (stroke + gap)
                let delay = Double(index) * 0.08
                let local = min(1, max(0, (progress - delay) / (1 - delay)))
                ZStack {
                    if track {
                        ArcShape(start: start, end: start + sweep, inset: inset)
                            .stroke(theme.colors.track, style: StrokeStyle(lineWidth: stroke, lineCap: .round))
                    }
                    ArcShape(start: start, end: start + max(0, min(1, item.value)) * sweep * local, inset: inset)
                        .stroke(theme.colors.series(item.color, index: index), style: StrokeStyle(lineWidth: stroke, lineCap: .round))
                        .opacity((active != nil && active != index ? 0.25 : 1) * (local > 0 ? 1 : 0))
                }
            }
            center
        }
        .frame(width: size, height: size)
        .contentShape(Circle())
        .onTapGesture(coordinateSpace: .local) { point in
            let distance = hypot(point.x - size / 2, point.y - size / 2)
            let ring = Int(((size / 2 - stroke / 2 - distance) / (stroke + gap)).rounded())
            withAnimation(theme.motion.quick) { pick.toggle(ring >= 0 && ring < items.count ? ring : nil) }
        }
        .enterProgress($progress, key: items.count)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(items.map { "\($0.label) \(Int($0.value * 100))%" }.joined(separator: ", "))
    }
}

extension PainelDonut where Center == EmptyView {
    public init(_ slices: [PainelSlice], size: CGFloat = 168, thickness: CGFloat = 16, variant: PainelDonut<EmptyView>.Variant = .ring,
                gap: Double = 0.05, round: Bool = true, track: Bool = false, total: Double? = nil,
                selection: Binding<Int?>? = nil) {
        self.init(slices, size: size, thickness: thickness, variant: variant, gap: gap, round: round, track: track, total: total, selection: selection) { EmptyView() }
    }
}

extension PainelRings where Center == EmptyView {
    public init(_ items: [PainelRingItem], size: CGFloat = 168, stroke: CGFloat = 12, gap: CGFloat = 6,
                track: Bool = true, start: Double = 0, sweep: Double = 1, selection: Binding<Int?>? = nil) {
        self.init(items, size: size, stroke: stroke, gap: gap, track: track, start: start, sweep: sweep, selection: selection) { EmptyView() }
    }
}
