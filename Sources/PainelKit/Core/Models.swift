import Foundation
import SwiftUI

// MARK: - Time series

/// A value at a moment.
public struct PainelPoint: Identifiable, Sendable, Equatable {
    public var id: Date { t }
    public var t: Date
    public var v: Double

    public init(_ t: Date, _ v: Double) {
        self.t = t
        self.v = v
    }
}

public enum PainelBuckets {
    /// The mean of the points in each clock hour, in time order.
    public static func hourly(_ points: [PainelPoint], calendar: Calendar = .current) -> [PainelPoint] {
        var hours: [Date: (sum: Double, n: Int)] = [:]
        for p in points where p.v.isFinite {
            guard let start = calendar.dateInterval(of: .hour, for: p.t)?.start else { continue }
            let old = hours[start] ?? (0, 0)
            hours[start] = (old.sum + p.v, old.n + 1)
        }
        return hours.map { PainelPoint($0.key, $0.value.sum / Double($0.value.n)) }.sorted { $0.t < $1.t }
    }

    /// Averages a long series into at most `count` bars, each stamped with its first point's time.
    public static func downsample(_ points: [PainelPoint], into count: Int) -> [PainelPoint] {
        guard count > 0, !points.isEmpty else { return [] }
        let step = max(1, Int((Double(points.count) / Double(count)).rounded(.up)))
        return stride(from: 0, to: points.count, by: step).map { i in
            let chunk = points[i..<min(i + step, points.count)]
            return PainelPoint(chunk.first!.t, chunk.map(\.v).reduce(0, +) / Double(chunk.count))
        }
    }
}

// MARK: - Day columns

/// The head of one day column (or any period: week, sprint, month).
public struct PainelDayHeader: Identifiable, Sendable, Equatable {
    public var id: String { title + sub }
    public var title: String
    public var sub: String
    public var isCurrent: Bool

    public init(_ title: String, sub: String = "", isCurrent: Bool = false) {
        self.title = title
        self.sub = sub
        self.isCurrent = isCurrent
    }
}

/// One period of one row: the value that sizes the bar, the text over it, an
/// optional "part" drawn solid inside a lighter bar (e.g. failed out of total),
/// a caption under it and small glyphs.
public struct PainelDayCell: Sendable, Equatable {
    public var value: Double?
    public var text: String?
    public var part: Double?
    public var caption: String?
    public var icons: [String]
    public var status: PainelStatus

    /// `status` warn/crit paints the bar in the status colour.
    public init(_ value: Double?, text: String? = nil, part: Double? = nil, caption: String? = nil, icons: [String] = [],
                status: PainelStatus = .ok) {
        self.value = value
        self.text = text
        self.part = part
        self.caption = caption
        self.icons = icons
        self.status = status
    }
}

/// A row of the day columns: summary on the left, a cell per period.
public struct PainelDayRow: Identifiable, Sendable, Equatable {
    public var id: String { title }
    public var icon: String
    public var title: String
    public var value: String
    public var caption: String
    /// The bar colour; nil uses the theme accent.
    public var color: Color?
    /// The row's share of the height, relative to the other rows.
    public var weight: Double
    /// The bar scale never goes under this, so a quiet week does not look full.
    public var floor: Double
    public var cells: [PainelDayCell]

    public init(icon: String, title: String, value: String, caption: String, color: Color? = nil, weight: Double = 1,
                floor: Double = 0, cells: [PainelDayCell]) {
        self.icon = icon
        self.title = title
        self.value = value
        self.caption = caption
        self.color = color
        self.weight = weight
        self.floor = floor
        self.cells = cells
    }

    /// The top of the row's bar scale.
    public var scaleMax: Double { Swift.max(floor, cells.compactMap(\.value).max() ?? 0, .leastNonzeroMagnitude) }

    /// How full the bar at `index` is, 0...1.
    public func fraction(_ index: Int) -> Double {
        guard cells.indices.contains(index), let v = cells[index].value, v > 0 else { return 0 }
        return Swift.min(1, v / scaleMax)
    }
}

public enum PainelDayLayout {
    /// Width of the left summary column: the preferred width, at most 28% of the container, none under ~30 units.
    public static func summaryWidth(container: CGFloat, preferred: CGFloat, u: CGFloat) -> CGFloat {
        container < u * 30 ? 0 : min(preferred, container * 0.28)
    }

    /// Splits the height under the header between rows by their weights.
    public static func heights(total: CGFloat, header: CGFloat, weights: [Double]) -> [CGFloat] {
        let room = Swift.max(0, total - header)
        let sum = weights.map { Swift.max(0, $0) }.reduce(0, +)
        guard sum > 0 else { return weights.map { _ in weights.isEmpty ? 0 : room / CGFloat(weights.count) } }
        return weights.map { room * CGFloat(Swift.max(0, $0) / sum) }
    }
}

// MARK: - Breakdown and timeline

/// One part of a whole for `PainelBreakdown`: name, amount, its text, optional colour.
public struct PainelShare: Identifiable, Sendable, Equatable {
    public var id: String { name }
    public var name: String
    public var value: Double
    public var text: String
    public var color: Color?

    public init(_ name: String, value: Double, text: String? = nil, color: Color? = nil, locale: Locale = PainelFormat.brazil) {
        self.name = name
        self.value = value
        self.text = text ?? PainelFormat.compact(value, locale: locale)
        self.color = color
    }

    /// Each part's share of the whole.
    public static func shares(_ parts: [PainelShare]) -> [Double] {
        let total = parts.map { Swift.max(0, $0.value) }.reduce(0, +)
        guard total > 0 else { return parts.map { _ in 0 } }
        return parts.map { Swift.max(0, $0.value) / total }
    }
}

/// A stretch of time in one category (index into the categories shown).
public struct PainelSegment: Identifiable, Sendable, Equatable {
    public var id: Date { start }
    public var start: Date
    public var end: Date
    public var category: Int

    public init(start: Date, end: Date, category: Int) {
        self.start = start
        self.end = end
        self.category = category
    }

    /// Each segment's start and width as shares of the whole span, for drawing.
    public static func layout(_ segments: [PainelSegment]) -> [(x: Double, width: Double)] {
        guard let a = segments.map(\.start).min(), let b = segments.map(\.end).max(), b > a else {
            return segments.map { _ in (0, 0) }
        }
        let span = b.timeIntervalSince(a)
        return segments.map { ($0.start.timeIntervalSince(a) / span, Swift.max(0, $0.end.timeIntervalSince($0.start)) / span) }
    }
}

/// A coloured stretch of a gauge's scale.
public struct PainelGaugeZone: Sendable, Equatable {
    public var range: ClosedRange<Double>
    public var color: Color

    public init(_ range: ClosedRange<Double>, color: Color) {
        self.range = range
        self.color = color
    }
}

// MARK: - Gauge and ring

public enum PainelGaugeMath {
    /// The angle in degrees of `value` on a half circle from `low` (180°, left) to `high` (360°, right).
    public static func angle(_ value: Double, low: Double, high: Double) -> Double {
        guard high > low else { return 180 }
        let clamped = Swift.min(Swift.max(value, low), high)
        return 180 + 180 * (clamped - low) / (high - low)
    }

    /// A progress ring's two laps: the first up to 100%, the second for what goes past it.
    public static func laps(_ progress: Double) -> (first: Double, second: Double) {
        let p = Swift.max(0, progress.isFinite ? progress : 0)
        return (Swift.min(1, p), Swift.min(1, Swift.max(0, p - 1)))
    }
}

// MARK: - Status board

/// A row of `PainelSparkTable`: name and tag with a message under them, a
/// sparkline (nil points are failures, drawn as dots on top) and value cells.
/// When the row has a problem status its values take the status colour, unless
/// `tones` sets a cell's own.
public struct PainelSparkRow: Identifiable, Sendable, Equatable {
    public var id: String { name + " " + tag }
    public var name: String
    public var tag: String
    public var message: String?
    public var status: PainelStatus
    public var series: [Double?]
    public var values: [String]
    public var tones: [Int: PainelStatus]

    public init(name: String, tag: String = "", message: String? = nil, status: PainelStatus = .ok,
                series: [Double?] = [], values: [String] = [], tones: [Int: PainelStatus] = [:]) {
        self.name = name
        self.tag = tag
        self.message = message
        self.status = status
        self.series = series
        self.values = values
        self.tones = tones
    }

    /// The status a value cell is drawn in.
    public func tone(_ index: Int) -> PainelStatus {
        tones[index] ?? (status.isProblem ? status : .ok)
    }

    /// Worst first; rows still waiting for data last; then by name.
    public static func ordered(_ rows: [PainelSparkRow]) -> [PainelSparkRow] {
        rows.sorted { a, b in
            let ra = a.status == .unknown ? 0 : a.status.rawValue + 1
            let rb = b.status == .unknown ? 0 : b.status.rawValue + 1
            return ra != rb ? ra > rb : (a.name, a.tag) < (b.name, b.tag)
        }
    }
}

/// How bad a day was on a 90-day strip.
public enum PainelDayState: Sendable, Equatable {
    case clear, minor, major, unknown
}

/// An incident on a provider's history.
public struct PainelIncidentSpan: Sendable, Equatable {
    public enum Impact: Sendable { case none, minor, major }
    public var start: Date
    public var end: Date?
    public var impact: Impact

    public init(start: Date, end: Date? = nil, impact: Impact) {
        self.start = start
        self.end = end
        self.impact = impact
    }
}

public struct PainelUptimeDays: Sendable, Equatable {
    public var days: [PainelDayState]
    /// Days of history the source covers.
    public var known: Int
    /// Days with an incident.
    public var bad: Int

    public init(days: [PainelDayState]) {
        self.days = days
        known = days.filter { $0 != .unknown }.count
        bad = days.filter { $0 == .minor || $0 == .major }.count
    }

    /// Paints each incident over the days it spans (a major day stays major), oldest day first.
    /// With `coverageFrom`, days before it are unknown (the source keeps a short history).
    public static func build(_ incidents: [PainelIncidentSpan], count: Int = 90, now: Date = Date(),
                             coverageFrom: Date? = nil, calendar: Calendar = .current) -> PainelUptimeDays {
        var out = [PainelDayState](repeating: .clear, count: count)
        let today = calendar.startOfDay(for: now)
        func slot(_ date: Date) -> Int {
            let back = calendar.dateComponents([.day], from: calendar.startOfDay(for: date), to: today).day ?? 0
            return count - 1 - back
        }
        for incident in incidents where incident.impact != .none {
            let a = slot(incident.start), b = slot(incident.end ?? now)
            guard b >= 0, a < count else { continue }
            for k in Swift.max(0, a)...Swift.min(count - 1, b) {
                if incident.impact == .major { out[k] = .major } else if out[k] != .major { out[k] = .minor }
            }
        }
        if let coverageFrom {
            let first = slot(coverageFrom)
            for k in 0..<Swift.max(0, Swift.min(count, first)) { out[k] = .unknown }
        }
        return PainelUptimeDays(days: out)
    }
}

/// A part of a provider (API, Actions, Pages…).
public struct PainelComponent: Identifiable, Sendable, Equatable {
    public var id: String { name }
    public var name: String
    public var status: PainelStatus
    /// Shown when the status is not `.ok`, e.g. "Degradado".
    public var label: String?

    public init(_ name: String, status: PainelStatus = .ok, label: String? = nil) {
        self.name = name
        self.status = status
        self.label = label
    }

    /// Problems first, keeping each group in its given order.
    public static func ordered(_ all: [PainelComponent]) -> [PainelComponent] {
        all.filter { $0.status != .ok } + all.filter { $0.status == .ok }
    }
}

/// An item of an event or pipeline list.
public struct PainelEvent: Identifiable, Sendable, Equatable {
    public var id: String
    public var status: PainelStatus
    public var title: String
    public var detail: String?
    public var trailing: String
    /// Overrides the status icon (e.g. a spinner glyph for a running pipeline).
    public var icon: String?

    public init(id: String? = nil, status: PainelStatus, title: String, detail: String? = nil, trailing: String,
                icon: String? = nil) {
        self.id = id ?? (title + trailing)
        self.status = status
        self.title = title
        self.detail = detail
        self.trailing = trailing
        self.icon = icon
    }

    /// Problems first, newest first inside each group (by the given order).
    public static func ordered(_ events: [PainelEvent]) -> [PainelEvent] {
        let indexed = events.enumerated().map { ($0.offset, $0.element) }
        return indexed.sorted { a, b in
            let pa = a.1.status.isProblem ? 1 : 0, pb = b.1.status.isProblem ? 1 : 0
            return pa != pb ? pa > pb : a.0 < b.0
        }.map(\.1)
    }
}

/// A pipeline run.
public struct PainelPipeline: Identifiable, Sendable, Equatable {
    public enum State: Sendable { case running, failed, passed, other }
    public var id: String { repo + branch + workflow }
    public var repo: String
    public var branch: String
    public var workflow: String
    public var state: State
    /// Duration for passed runs, conclusion for others.
    public var result: String
    public var age: String

    public init(repo: String, branch: String, workflow: String, state: State, result: String = "", age: String) {
        self.repo = repo
        self.branch = branch
        self.workflow = workflow
        self.state = state
        self.result = result
        self.age = age
    }

    public var status: PainelStatus {
        switch state {
        case .running: .info
        case .failed: .crit
        case .passed, .other: .ok
        }
    }
}

/// A legend entry of the global status header.
public struct PainelLegendEntry: Identifiable, Sendable, Equatable {
    public var id: String { text }
    public var status: PainelStatus
    public var text: String
    public var icon: String?

    public init(_ status: PainelStatus, _ text: String, icon: String? = nil) {
        self.status = status
        self.text = text
        self.icon = icon
    }
}
