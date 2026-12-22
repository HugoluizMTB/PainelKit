import SwiftUI

extension PainelTheme {
    /// A chart label at `size` points for a 14-point unit, scaled to `u`.
    func chartLabel(_ u: CGFloat, _ size: CGFloat, strong: Bool = false) -> Font {
        .system(size: size * u / 14, weight: strong ? .medium : .regular)
    }

    /// A chart number: tabular digits so ticks and values line up.
    func chartNumber(_ u: CGFloat, _ size: CGFloat, strong: Bool = false) -> Font {
        .system(size: size * u / 14, weight: strong ? .semibold : .regular).monospacedDigit()
    }
}

/// A list of numbers SwiftUI can interpolate, so lines and areas morph to new values.
public struct PainelVector: VectorArithmetic, Sendable {
    public var values: [Double]

    public init(_ values: [Double]) { self.values = values }

    public static var zero: PainelVector { PainelVector([]) }

    private static func combine(_ a: PainelVector, _ b: PainelVector, _ op: (Double, Double) -> Double) -> PainelVector {
        let n = max(a.values.count, b.values.count)
        return PainelVector((0..<n).map { op($0 < a.values.count ? a.values[$0] : 0, $0 < b.values.count ? b.values[$0] : 0) })
    }

    public static func + (a: PainelVector, b: PainelVector) -> PainelVector { combine(a, b, +) }
    public static func - (a: PainelVector, b: PainelVector) -> PainelVector { combine(a, b, -) }
    public mutating func scale(by rhs: Double) { values = values.map { $0 * rhs } }
    public var magnitudeSquared: Double { values.reduce(0) { $0 + $1 * $1 } }
}

/// A line (or the area under it, down to `baseline`) through points that
/// animate to their new places when the data changes.
struct LineShape: Shape {
    var points: [CGPoint]
    var smooth: Bool
    var baseline: CGFloat?

    var animatableData: PainelVector {
        get { PainelVector(points.flatMap { [Double($0.x), Double($0.y)] }) }
        set {
            let v = newValue.values
            points = stride(from: 0, to: v.count - 1, by: 2).map { CGPoint(x: v[$0], y: v[$0 + 1]) }
        }
    }

    func path(in rect: CGRect) -> Path {
        if let baseline { return PainelPath.area(points, baseline: baseline, smooth: smooth) }
        return smooth ? PainelPath.smooth(points) : PainelPath.line(points)
    }
}

/// The band between two edges, animating like `LineShape`.
struct BandShape: Shape {
    var upper: [CGPoint]
    var lower: [CGPoint]

    var animatableData: PainelVector {
        get { PainelVector((upper + lower).flatMap { [Double($0.x), Double($0.y)] }) }
        set {
            let v = newValue.values
            let all = stride(from: 0, to: v.count - 1, by: 2).map { CGPoint(x: v[$0], y: v[$0 + 1]) }
            let half = min(upper.count, all.count)
            upper = Array(all.prefix(half))
            lower = Array(all.dropFirst(half))
        }
    }

    func path(in rect: CGRect) -> Path { PainelPath.band(upper: upper, lower: lower) }
}
