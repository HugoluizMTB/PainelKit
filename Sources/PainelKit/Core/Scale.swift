import Foundation
import SwiftUI

/// One named row of values, drawn as a line, a layer or a group of bars.
public struct PainelSeries: Sendable, Identifiable, Equatable {
    public var id: String { name }
    public var name: String
    public var values: [Double]
    public var color: Color?

    public init(_ name: String, _ values: [Double], color: Color? = nil) {
        self.name = name
        self.values = values
        self.color = color
    }
}

/// A value axis: rounded ends and the ticks between them.
public struct PainelDomain: Equatable, Sendable {
    public var min: Double
    public var max: Double
    public var ticks: [Double]

    public init(min: Double, max: Double, ticks: [Double]) {
        self.min = min
        self.max = max
        self.ticks = ticks
    }

    /// The y of `value` in a plot `height` tall whose top is at `top` (y grows down).
    public func position(of value: Double, top: CGFloat, height: CGFloat) -> CGFloat {
        let span = max - min
        guard span > 0 else { return top + height }
        return top + height - CGFloat((value - min) / span) * height
    }

    /// The share of the way from `min` to `max`, clamped to 0...1.
    public func share(of value: Double) -> Double {
        let span = max - min
        guard span > 0 else { return 0 }
        return Swift.min(1, Swift.max(0, (value - min) / span))
    }
}

public enum PainelScale {
    /// A step of 1, 2, 2.5, 5 or 10 times a power of ten that splits `span` into about `count` parts.
    public static func niceStep(span: Double, count: Int) -> Double {
        let raw = span / Double(Swift.max(1, count))
        guard raw > 0, raw.isFinite else { return 1 }
        let power = pow(10, floor(log10(raw)))
        let fraction = raw / power
        let nice: Double = fraction <= 1 ? 1 : fraction <= 2 ? 2 : fraction <= 2.5 ? 2.5 : fraction <= 5 ? 5 : 10
        return nice * power
    }

    /// The domain that holds every value, its ends on a nice step; `zero` keeps zero inside it.
    public static func domain(_ values: [Double], count: Int = 3, zero: Bool = false) -> PainelDomain {
        let finite = values.filter(\.isFinite)
        guard let first = finite.first else { return PainelDomain(min: 0, max: 1, ticks: [0, 1]) }
        var low = finite.reduce(first, Swift.min)
        var high = finite.reduce(first, Swift.max)
        if zero {
            low = Swift.min(0, low)
            high = Swift.max(0, high)
        }
        let span = high - low != 0 ? high - low : (abs(high) != 0 ? abs(high) : 1)
        let step = niceStep(span: span, count: count)
        let min = floor(low / step) * step
        var max = ceil(high / step) * step
        if max == min { max = min + step }
        var ticks: [Double] = []
        var tick = min
        while tick <= max + step / 2 {
            ticks.append((tick * 1e10).rounded() / 1e10)
            tick += step
        }
        return PainelDomain(min: min, max: max, ticks: ticks)
    }

    /// A fixed domain with nice ticks inside it.
    public static func fixed(_ range: ClosedRange<Double>, count: Int = 3) -> PainelDomain {
        let step = niceStep(span: range.upperBound - range.lowerBound, count: count)
        var ticks: [Double] = []
        var tick = ceil(range.lowerBound / step) * step
        while tick <= range.upperBound + step / 1000 {
            ticks.append((tick * 1e10).rounded() / 1e10)
            tick += step
        }
        return PainelDomain(min: range.lowerBound, max: range.upperBound, ticks: ticks)
    }
}

public enum PainelPath {
    public static func line(_ points: [CGPoint]) -> Path {
        var path = Path()
        guard let first = points.first else { return path }
        path.move(to: first)
        for point in points.dropFirst() { path.addLine(to: point) }
        return path
    }

    /// A Catmull-Rom curve through every point, as cubic segments.
    public static func smooth(_ points: [CGPoint]) -> Path {
        guard points.count >= 3 else { return line(points) }
        var path = Path()
        path.move(to: points[0])
        addSmooth(points, to: &path)
        return path
    }

    static func addSmooth(_ points: [CGPoint], to path: inout Path) {
        guard points.count >= 3 else {
            for point in points.dropFirst() { path.addLine(to: point) }
            return
        }
        for index in 0..<(points.count - 1) {
            let p0 = points[Swift.max(0, index - 1)]
            let p1 = points[index]
            let p2 = points[index + 1]
            let p3 = points[Swift.min(points.count - 1, index + 2)]
            let c1 = CGPoint(x: p1.x + (p2.x - p0.x) / 6, y: p1.y + (p2.y - p0.y) / 6)
            let c2 = CGPoint(x: p2.x - (p3.x - p1.x) / 6, y: p2.y - (p3.y - p1.y) / 6)
            path.addCurve(to: p2, control1: c1, control2: c2)
        }
    }

    /// The line closed down to `baseline`, for an area under it.
    public static func area(_ points: [CGPoint], baseline: CGFloat, smooth: Bool = true) -> Path {
        guard let first = points.first, let last = points.last else { return Path() }
        var path = smooth ? self.smooth(points) : line(points)
        path.addLine(to: CGPoint(x: last.x, y: baseline))
        path.addLine(to: CGPoint(x: first.x, y: baseline))
        path.closeSubpath()
        return path
    }

    /// The band between an upper and a lower edge, both smooth.
    public static func band(upper: [CGPoint], lower: [CGPoint]) -> Path {
        guard let first = upper.first else { return Path() }
        var path = Path()
        path.move(to: first)
        addSmooth(upper, to: &path)
        let back = Array(lower.reversed())
        if let start = back.first {
            path.addLine(to: start)
            addSmooth(back, to: &path)
        }
        path.closeSubpath()
        return path
    }
}

public enum PainelStackOffset: Sendable {
    case stack, stream, overlap
}

public enum PainelStack {
    /// Each layer's low and high edge at every index: on top of the layers
    /// before it, centred round zero for a stream, or all from zero.
    public static func layers(_ series: [[Double]], offset: PainelStackOffset) -> (lows: [[Double]], highs: [[Double]]) {
        let count = series.map(\.count).max() ?? 0
        var running: [Double] = (0..<count).map { index in
            guard offset == .stream else { return 0 }
            let total = series.reduce(0) { $0 + (index < $1.count ? $1[index] : 0) }
            return -total / 2
        }
        var lows: [[Double]] = []
        var highs: [[Double]] = []
        for values in series {
            var low: [Double] = []
            var high: [Double] = []
            for index in 0..<count {
                let value = index < values.count ? values[index] : 0
                let base = offset == .overlap ? 0 : running[index]
                low.append(base)
                high.append(base + value)
                if offset != .overlap { running[index] = base + value }
            }
            lows.append(low)
            highs.append(high)
        }
        return (lows, highs)
    }
}

/// Which slot a horizontal position falls in: the nearest point of a line, or the band of a bar.
public enum PainelSlot: Sendable {
    case point, band

    public func index(at x: CGFloat, left: CGFloat, width: CGFloat, count: Int) -> Int? {
        guard count > 0, width > 0 else { return nil }
        let share = (x - left) / width
        let raw: Int
        switch self {
        case .point: raw = count > 1 ? Int((share * CGFloat(count - 1)).rounded()) : 0
        case .band: raw = Int(floor(share * CGFloat(count)))
        }
        return Swift.min(count - 1, Swift.max(0, raw))
    }
}

/// A chart's picked index: the host's when it passes a binding, else its own.
/// Hover scrubs on the Mac; a click pins or unpins.
struct PainelPick {
    var external: Binding<Int?>?
    var pinned: Int?
    var hovering: Int?

    var active: Int? { hovering ?? resting }
    var resting: Int? { external?.wrappedValue ?? pinned }

    mutating func toggle(_ index: Int?) {
        guard let index else { return }
        let next = resting == index ? nil : index
        if let external { external.wrappedValue = next } else { pinned = next }
    }
}
