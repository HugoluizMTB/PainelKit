import Charts
import SwiftUI

// MARK: - Delta card

/// A change over a window: "↗ 0,21 (29,2%) em 59m". `upIsGood` decides whether
/// a rise reads as fine (accent) or as a warning.
public struct PainelDelta: Sendable, Equatable {
    public var change: Double
    public var percent: Double?
    public var window: String
    public var upIsGood: Bool
    public var digits: Int

    public init(change: Double, percent: Double? = nil, window: String, upIsGood: Bool = true, digits: Int = 2) {
        self.change = change
        self.percent = percent
        self.window = window
        self.upIsGood = upIsGood
        self.digits = digits
    }

    /// From a previous and a current value; the percent is relative to the previous one.
    public init(from old: Double, to new: Double, window: String, upIsGood: Bool = true, digits: Int = 2) {
        self.init(change: new - old, percent: old == 0 ? nil : (new - old) / abs(old) * 100,
                  window: window, upIsGood: upIsGood, digits: digits)
    }

    public enum Direction: Sendable { case up, down, flat }

    public var direction: Direction { change > 0 ? .up : change < 0 ? .down : .flat }

    /// Good moves are `.ok`, bad ones `.warn`, no move is `.unknown` (muted).
    public var status: PainelStatus {
        switch direction {
        case .flat: .unknown
        case .up: upIsGood ? .ok : .warn
        case .down: upIsGood ? .warn : .ok
        }
    }

    public var icon: String {
        switch direction {
        case .up: "arrow.up.right"
        case .down: "arrow.down.right"
        case .flat: "arrow.right"
        }
    }

    /// "0,21 (29,2%) em 59m", without sign: the arrow says the direction.
    public func text(connector: String = "em", locale: Locale = PainelFormat.brazil) -> String {
        var s = PainelFormat.decimal(abs(change), digits, locale: locale)
        if let percent { s += " (" + PainelFormat.decimal(abs(percent), 1, locale: locale) + "%)" }
        if !window.isEmpty { s += " \(connector) \(window)" }
        return s
    }
}

/// A metric card with a delta line under the number and an area sparkline
/// along the bottom of the card.
public struct PainelDeltaCard: View {
    @Environment(\.painelUnit) private var u
    @Environment(\.painelStrings) private var strings
    @Environment(\.painelLocale) private var locale
    @Themed private var theme
    var icon: String
    var title: String
    var meta: String?
    var value: String
    var unit: String
    var status: PainelStatus
    var delta: PainelDelta
    var series: [Double]

    public init(icon: String, title: String, meta: String? = nil, value: String, unit: String = "",
                status: PainelStatus = .ok, delta: PainelDelta, series: [Double]) {
        self.icon = icon
        self.title = title
        self.meta = meta
        self.value = value
        self.unit = unit
        self.status = status
        self.delta = delta
        self.series = series
    }

    public var body: some View {
        let tone: Color = switch delta.status {
        case .ok: theme.colors.accent
        case .unknown: theme.colors.muted
        default: delta.status.color(theme)
        }
        PainelPanel(icon: icon, title: title, note: meta, status: status, fill: true) {
            PainelBigValue(value, unit: unit, color: status.isProblem ? status.color(theme) : nil)
            HStack(spacing: u * 0.3) {
                Image(systemName: delta.icon).font(.system(size: u * 0.8, weight: .semibold))
                Text(delta.text(connector: strings.during, locale: locale))
            }
            .font(theme.number(u, 0.92, .medium))
            .foregroundStyle(tone)
            .accessibilityElement(children: .combine)
            Spacer(minLength: u * 0.4)
            PainelSparkline(series, color: status.isProblem ? status.color(theme) : theme.colors.accent)
                .frame(height: u * 3)
                .padding(.horizontal, -u * theme.spacing.padX)
                .padding(.bottom, -u * theme.spacing.padY)
        }
    }
}

// MARK: - Time range

/// One choice of a range selector: its label and the points it shows.
public struct PainelRange: Identifiable, Sendable {
    public var id: String { label }
    public var label: String
    public var points: [PainelPoint]
    public var axisUnit: Calendar.Component
    public var axisEvery: Int

    public init(_ label: String, points: [PainelPoint], axisUnit: Calendar.Component = .hour, axisEvery: Int = 4) {
        self.label = label
        self.points = points
        self.axisUnit = axisUnit
        self.axisEvery = axisEvery
    }

    public var minimum: Double? { points.map(\.v).min() }
    public var maximum: Double? { points.map(\.v).max() }
    public var current: Double? { points.last?.v }
}

/// A small segmented control drawn in SwiftUI (so it also shows in snapshots).
public struct PainelSegmented: View {
    @Environment(\.painelUnit) private var u
    @Themed private var theme
    @Namespace private var ns
    var options: [String]
    @Binding var selection: Int

    public init(_ options: [String], selection: Binding<Int>) {
        self.options = options
        self._selection = selection
    }

    public var body: some View {
        HStack(spacing: 2) {
            ForEach(Array(options.enumerated()), id: \.offset) { i, label in
                Button {
                    withAnimation(theme.motion.quick) { selection = i }
                } label: {
                    Text(label)
                        .font(theme.number(u, 0.85, i == selection ? .medium : .regular))
                        .foregroundStyle(i == selection ? theme.colors.strong : theme.colors.muted)
                        .padding(.horizontal, u * 0.6).padding(.vertical, u * 0.2)
                        .background {
                            if i == selection {
                                RoundedRectangle(cornerRadius: u * 0.3, style: .continuous)
                                    .fill(theme.colors.card)
                                    .overlay(RoundedRectangle(cornerRadius: u * 0.3, style: .continuous).strokeBorder(theme.colors.border))
                                    .matchedGeometryEffect(id: "pick", in: ns)
                            }
                        }
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(i == selection ? .isSelected : [])
            }
        }
        .padding(2)
        .background(theme.colors.track, in: RoundedRectangle(cornerRadius: u * 0.4, style: .continuous))
    }
}

/// An area trend with a range selector on the left, the current value on the
/// right and the range's max and min against the right edge of the plot.
public struct PainelRangeTrend: View {
    @Environment(\.painelUnit) private var u
    @Environment(\.painelStrings) private var strings
    @Themed private var theme
    @State private var picked: Int
    var ranges: [PainelRange]
    var selection: Binding<Int>?
    var unit: String
    var color: Color?
    var label: String
    var customFormat: ((Double) -> String)?
    @Environment(\.painelLocale) private var locale
    /// The caller's format, else a compact number in the host's locale.
    var format: (Double) -> String { customFormat ?? { [locale] in PainelFormat.compact($0, locale: locale) } }

    /// Pass `selection` to drive the range from outside; otherwise it starts at `initial`.
    public init(_ ranges: [PainelRange], selection: Binding<Int>? = nil, initial: Int = 0, unit: String = "",
                color: Color? = nil, label: String = "", format: ((Double) -> String)? = nil) {
        self.ranges = ranges
        self.selection = selection
        self._picked = State(initialValue: initial)
        self.unit = unit
        self.color = color
        self.label = label
        self.customFormat = format
    }

    public var body: some View {
        let binding = selection ?? $picked
        let index = min(max(0, binding.wrappedValue), max(0, ranges.count - 1))
        if ranges.isEmpty {
            EmptyView()
        } else {
            let r = ranges[index]
            VStack(alignment: .leading, spacing: u * 0.6) {
                HStack(alignment: .center) {
                    PainelSegmented(ranges.map(\.label), selection: binding)
                    Spacer(minLength: u)
                    if let c = r.current {
                        PainelBigValue(format(c), unit: unit, size: 1.6)
                    }
                }
                HStack(alignment: .top, spacing: u * 0.4) {
                    PainelAreaTrend(r.points, color: color, axisUnit: r.axisUnit, axisEvery: r.axisEvery, label: label, format: format)
                        .chartXScale(range: .plotDimension(endPadding: u))
                        .id(r.id)
                    VStack(alignment: .leading) {
                        edge(strings.maximum, r.maximum)
                        Spacer()
                        edge(strings.minimum, r.minimum)
                    }
                    .padding(.bottom, u * 1.6)
                    .frame(width: u * 3.6, alignment: .leading)
                }
            }
        }
    }

    private func edge(_ title: String, _ v: Double?) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(title).font(theme.captionFont(u)).foregroundStyle(theme.colors.faint)
            Text(v.map(format) ?? "—").font(theme.number(u, 0.9, .medium)).foregroundStyle(theme.colors.text)
                .contentTransition(.numericText())
        }
    }
}

// MARK: - Status chips

/// One named thing and its status.
public struct PainelChip: Identifiable, Sendable {
    public var id: String { name }
    public var name: String
    public var status: PainelStatus

    public init(_ name: String, status: PainelStatus = .ok) {
        self.name = name
        self.status = status
    }

    /// How many chips per status, for the header.
    public static func counts(_ chips: [PainelChip]) -> [PainelStatus: Int] {
        Dictionary(grouping: chips, by: \.status).mapValues(\.count)
    }
}

/// Counts per status on top, then a grid of chips tinted by status. Problems first.
public struct PainelChipGrid: View {
    @Environment(\.painelUnit) private var u
    @Environment(\.painelStrings) private var strings
    @Themed private var theme
    @Entrance private var progress
    var chips: [PainelChip]
    var columns: Int
    var sort: Bool
    var limit: Int?
    var counts: Bool

    /// `limit` keeps that many chips (problems first when sorted) and ends with a
    /// "+N" chip for the rest; `counts` false drops the counts row.
    public init(_ chips: [PainelChip], columns: Int = 3, sort: Bool = true, limit: Int? = nil, counts: Bool = true) {
        self.chips = chips
        self.columns = max(1, columns)
        self.sort = sort
        self.limit = limit.map { max(1, $0) }
        self.counts = counts
    }

    /// The chips drawn, problems first when sorted, and how many the "+N"
    /// chip stands for: with a limit, the last place goes to that chip.
    public static func kept(_ chips: [PainelChip], sort: Bool, limit: Int?) -> (chips: [PainelChip], rest: Int) {
        let shown = sort ? chips.enumerated().sorted {
            $0.element.status.rank != $1.element.status.rank ? $0.element.status.rank > $1.element.status.rank : $0.offset < $1.offset
        }.map(\.element) : chips
        let kept = limit.map { shown.count > $0 ? Array(shown.prefix(max(0, $0 - 1))) : shown } ?? shown
        return (kept, shown.count - kept.count)
    }

    public var body: some View {
        let counts = PainelChip.counts(chips)
        let (kept, rest) = Self.kept(chips, sort: sort, limit: limit)
        VStack(alignment: .leading, spacing: u * 0.7) {
            if self.counts {
            HStack(spacing: u) {
                ForEach([PainelStatus.ok, .warn, .crit], id: \.self) { s in
                    HStack(spacing: u * 0.3) {
                        PainelIcon(s.icon, size: 0.95, color: s.isProblem && (counts[s] ?? 0) > 0 ? s.color(theme) : theme.colors.muted)
                        Text("\(counts[s] ?? 0)").font(theme.number(u, 1.05, .medium))
                            .foregroundStyle((counts[s] ?? 0) > 0 && s.isProblem ? s.color(theme) : theme.colors.strong)
                    }
                    .accessibilityElement(children: .combine)
                    .accessibilityLabel("\(counts[s] ?? 0) \(s.label(strings))")
                }
                Spacer(minLength: 0)
            }
            }
            // 1, 2 or up to `columns` columns, by the width there is.
            PainelFlowGrid(minColumnWidth: u * 9.5, maxColumns: columns, spacing: u * 0.5, fillLastRow: false) {
                ForEach(Array(kept.enumerated()), id: \.element.id) { i, chip in
                    chipView(chip).opacity(staggered(progress, index: i, step: 0.04))
                }
                if rest > 0 { moreView(rest) }
            }
        }
    }

    private func moreView(_ count: Int) -> some View {
        let shape = RoundedRectangle(cornerRadius: u * 0.45, style: .continuous)
        return Text("+\(count)")
            .font(theme.number(u, 0.92, .medium)).foregroundStyle(theme.colors.muted)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, u * 0.6).padding(.vertical, u * 0.45)
            .overlay(shape.strokeBorder(theme.colors.border, style: StrokeStyle(lineWidth: 1, dash: [3, 3])))
            .accessibilityLabel(strings.more + " \(count)")
    }

    private func chipView(_ chip: PainelChip) -> some View {
        let problem = chip.status.isProblem
        let tone = problem ? chip.status.color(theme) : theme.colors.muted
        let shape = RoundedRectangle(cornerRadius: u * 0.45, style: .continuous)
        return HStack(spacing: u * 0.45) {
            PainelIcon(chip.status.icon, size: 0.9, color: tone)
            Text(chip.name).lineLimit(1).truncationMode(.tail)
                .foregroundStyle(problem ? chip.status.color(theme) : theme.colors.text)
                .fontWeight(chip.status.weight)
            Spacer(minLength: 0)
        }
        .font(theme.font(u, 0.92))
        .padding(.horizontal, u * 0.6).padding(.vertical, u * 0.45)
        .background(problem ? chip.status.color(theme).opacity(0.1) : theme.colors.highlight, in: shape)
        .overlay(shape.strokeBorder(problem ? chip.status.color(theme).opacity(0.35) : theme.colors.border))
        .accessibilityElement(children: .combine)
        .accessibilityValue(chip.status.label(strings))
    }
}

extension PainelStatus {
    /// Sort weight: crit > warn > info > ok > unknown.
    var rank: Int {
        switch self {
        case .crit: 4
        case .warn: 3
        case .info: 2
        case .ok: 1
        case .unknown: 0
        }
    }
}

// MARK: - Log viewer

public struct PainelLogLine: Identifiable, Sendable {
    public enum Level: String, Sendable, CaseIterable {
        case debug = "DEBUG", info = "INFO", warn = "WARN", error = "ERROR"
        /// A line that names no level: the viewer leaves its badge empty.
        case none = ""

        public var status: PainelStatus {
            switch self {
            case .error: .crit
            case .warn: .warn
            case .info, .debug, .none: .unknown
            }
        }

        /// The level a raw line names, as a word of its own: ERROR, ERR, FATAL,
        /// PANIC, CRITICAL, WARN, WARNING, INFO, DEBUG, TRACE (any case).
        public static func named(in text: String) -> Level {
            let words = text.split(whereSeparator: { !$0.isLetter }).prefix(12).map { $0.uppercased() }
            for word in words {
                switch word {
                case "ERROR", "ERR", "FATAL", "PANIC", "CRITICAL", "CRIT": return .error
                case "WARN", "WARNING": return .warn
                case "INFO", "NOTICE": return .info
                case "DEBUG", "TRACE": return .debug
                default: continue
                }
            }
            return .none
        }
    }

    public var id: Int
    public var source: String
    public var time: String
    public var level: Level
    public var message: String

    public init(id: Int, source: String, time: String, level: Level, message: String) {
        self.id = id
        self.source = source
        self.time = time
        self.level = level
        self.message = message
    }

    /// A raw log line read as one: a leading time (`12:04:05`, `2026-12-22T12:04:05Z`,
    /// `2026-12-22 12:04:05`) becomes `time` as hours, minutes and seconds, a
    /// leading `[name]` or `name:` before the level becomes `source`, and the
    /// level is the first level word. The message is the line as written.
    public static func parse(_ raw: String, id: Int) -> PainelLogLine {
        var time = ""
        if let m = raw.firstMatch(of: /^(?:\d{4}-\d{2}-\d{2}[T ])?(\d{2}:\d{2}:\d{2})/) { time = String(m.1) }
        var source = ""
        if let m = raw.firstMatch(of: /\[([A-Za-z0-9_.\/-]{1,24})\]/) { source = String(m.1) }
        return PainelLogLine(id: id, source: source, time: time, level: .named(in: raw), message: raw)
    }

    /// Lines whose source or message contains `query` (case and accent insensitive); all lines for an empty query.
    public static func filter(_ lines: [PainelLogLine], query: String) -> [PainelLogLine] {
        let q = query.trimmingCharacters(in: .whitespaces)
        guard !q.isEmpty else { return lines }
        return lines.filter { line in
            [line.source, line.message, line.level.rawValue].contains { $0.range(of: q, options: [.caseInsensitive, .diacriticInsensitive]) != nil }
        }
    }

    /// Ranges of `query` in `text`, case and accent insensitive.
    public static func matches(_ text: String, query: String) -> [Range<String.Index>] {
        let q = query.trimmingCharacters(in: .whitespaces)
        guard !q.isEmpty else { return [] }
        var out: [Range<String.Index>] = []
        var from = text.startIndex
        while from < text.endIndex,
              let r = text.range(of: q, options: [.caseInsensitive, .diacriticInsensitive], range: from..<text.endIndex) {
            out.append(r)
            from = r.upperBound
        }
        return out
    }
}

/// Monospaced log lines (source | time | LEVEL | message) under a search row
/// with an "N de M linhas" count. Matches are highlighted; ERROR and WARN get
/// tinted badges. Scrolls inside its frame.
public struct PainelLogViewer: View {
    @Environment(\.painelUnit) private var u
    @Environment(\.painelStrings) private var strings
    @Environment(\.painelStill) private var still
    @Themed private var theme
    @State private var ownQuery: String
    var lines: [PainelLogLine]
    var query: Binding<String>?
    var customPlaceholder: String?
    var filterable: Bool
    var summary: String?
    var marks: (@Sendable (String) -> [Range<String.Index>])?
    var columns: Bool
    private var placeholder: String { customPlaceholder ?? strings.filter }

    /// `placeholder` nil uses `PainelStrings.filter`. With `filterable` false the
    /// lines are shown as given (the host filtered them) and the field becomes
    /// `summary`, else the line count. `marks` finds what to highlight in a
    /// message when there is no query. `columns` false hides the source, time
    /// and level columns when no line has them.
    public init(_ lines: [PainelLogLine], query: Binding<String>? = nil, initialQuery: String = "", placeholder: String? = nil,
                filterable: Bool = true, summary: String? = nil, marks: (@Sendable (String) -> [Range<String.Index>])? = nil,
                columns: Bool = true) {
        self.lines = lines
        self.query = query
        self._ownQuery = State(initialValue: initialQuery)
        self.customPlaceholder = placeholder
        self.filterable = filterable
        self.summary = summary
        self.marks = marks
        self.columns = columns
    }

    public var body: some View {
        let binding = query ?? $ownQuery
        let shown = filterable ? PainelLogLine.filter(lines, query: binding.wrappedValue) : lines
        VStack(alignment: .leading, spacing: u * 0.5) {
            if !filterable {
                Text(summary ?? strings.linesShown(lines.count, lines.count))
                    .font(theme.captionFont(u)).foregroundStyle(theme.colors.muted).lineLimit(1)
                    .contentTransition(.numericText())
            } else {
            HStack(spacing: u * 0.45) {
                PainelIcon("magnifyingglass", size: 0.9, color: theme.colors.muted)
                if still {
                    Text(binding.wrappedValue.isEmpty ? placeholder : binding.wrappedValue)
                        .foregroundStyle(binding.wrappedValue.isEmpty ? theme.colors.faint : theme.colors.strong)
                } else {
                    TextField(placeholder, text: binding).textFieldStyle(.plain)
                }
                Spacer(minLength: u * 0.5)
                Text(strings.linesShown(shown.count, lines.count)).foregroundStyle(theme.colors.muted)
                    .contentTransition(.numericText())
            }
            .font(theme.font(u, 0.92))
            .padding(.horizontal, u * 0.6).padding(.vertical, u * 0.4)
            .background(theme.colors.highlight, in: RoundedRectangle(cornerRadius: u * 0.4, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: u * 0.4, style: .continuous).strokeBorder(theme.colors.border))
            }

            let list = VStack(alignment: .leading, spacing: 0) {
                ForEach(shown) { line in row(line, query: filterable ? binding.wrappedValue : "") }
            }
            if still {
                list.frame(maxHeight: .infinity, alignment: .bottom).clipped()
            } else {
                ScrollView(.vertical) { list }.scrollIndicators(.automatic).defaultScrollAnchor(.bottom)
            }
        }
    }

    private func row(_ line: PainelLogLine, query: String) -> some View {
        let mono = Font.system(size: u * 0.86, design: .monospaced)
        let problem = line.level.status.isProblem
        let sources = columns && lines.contains { !$0.source.isEmpty }
        let times = columns && lines.contains { !$0.time.isEmpty }
        let levels = columns && lines.contains { $0.level != .none }
        return HStack(alignment: .firstTextBaseline, spacing: u * 0.6) {
            if sources {
                Text(line.source).foregroundStyle(theme.colors.muted).frame(width: u * 5.6, alignment: .leading).lineLimit(1)
            }
            if times { Text(line.time).foregroundStyle(theme.colors.faint).frame(width: u * 4.6, alignment: .leading) }
            if levels {
            Text(line.level.rawValue)
                .font(.system(size: u * 0.74, weight: problem ? .semibold : .regular, design: .monospaced))
                .foregroundStyle(problem ? line.level.status.color(theme) : theme.colors.faint)
                .padding(.horizontal, u * 0.3).padding(.vertical, 1)
                .background(problem ? line.level.status.color(theme).opacity(0.13) : .clear,
                            in: RoundedRectangle(cornerRadius: u * 0.2, style: .continuous))
                .frame(width: u * 3.6, alignment: .leading)
            }
            Text(highlighted(line.message, query: query)).foregroundStyle(theme.colors.text).lineLimit(1)
            Spacer(minLength: 0)
        }
        .font(mono)
        .padding(.vertical, u * 0.22).padding(.horizontal, u * 0.3)
        .hoverWash(u * 0.3)
        .accessibilityElement(children: .combine)
    }

    private func highlighted(_ text: String, query: String) -> AttributedString {
        var a = AttributedString(text)
        let ranges = query.isEmpty ? (marks?(text) ?? []) : PainelLogLine.matches(text, query: query)
        for r in ranges {
            guard let lo = AttributedString.Index(r.lowerBound, within: a), let hi = AttributedString.Index(r.upperBound, within: a) else { continue }
            a[lo..<hi].backgroundColor = theme.colors.warn.opacity(0.28)
            a[lo..<hi].foregroundColor = theme.colors.strong
        }
        return a
    }
}

// MARK: - Action tiles

public enum PainelActionState: Sendable, Equatable {
    case idle, running, done, failed
}

/// A large button: SF Symbol, label and optional subtitle. While the action
/// runs the icon turns; when it ends the tile shows done (or failed) for a
/// moment. Pass `state` to drive it from outside.
public struct PainelActionTile: View {
    @Environment(\.painelUnit) private var u
    @Environment(\.accessibilityReduceMotion) private var reduce
    @Environment(\.painelStill) private var still
    @Themed private var theme
    @State private var own: PainelActionState = .idle
    var icon: String
    var title: String
    var subtitle: String?
    var state: PainelActionState?
    var perform: (@MainActor () async -> Bool)?

    public init(icon: String, title: String, subtitle: String? = nil, state: PainelActionState? = nil,
                perform: (@MainActor () async -> Bool)? = nil) {
        self.icon = icon
        self.title = title
        self.subtitle = subtitle
        self.state = state
        self.perform = perform
    }

    public var body: some View {
        let s = state ?? own
        let tint: Color = switch s {
        case .idle: theme.colors.text
        case .running, .done: theme.colors.accent
        case .failed: theme.colors.crit
        }
        let glyph = switch s {
        case .idle: icon
        case .running: "arrow.triangle.2.circlepath"
        case .done: "checkmark.circle"
        case .failed: "exclamationmark.circle"
        }
        Button {
            guard s != .running, let perform else { return }
            Task { @MainActor in
                withAnimation(theme.motion.quick) { own = .running }
                let ok = await perform()
                withAnimation(theme.motion.settle) { own = ok ? .done : .failed }
                try? await Task.sleep(for: .seconds(1.6))
                withAnimation(theme.motion.settle) { own = .idle }
            }
        } label: {
            VStack(alignment: .leading, spacing: u * 0.25) {
                Image(systemName: glyph)
                    .font(.system(size: u * 1.5, weight: .regular))
                    .foregroundStyle(tint)
                    .painelSpinning(s == .running && !reduce && !still)
                    .contentTransition(.symbolEffect(.replace))
                    .frame(height: u * 1.9, alignment: .leading)
                Spacer(minLength: u * 0.4)
                Text(title).font(theme.font(u, 1, .medium)).foregroundStyle(theme.colors.strong).lineLimit(1)
                if let subtitle {
                    Text(subtitle).font(theme.captionFont(u)).foregroundStyle(s == .failed ? theme.colors.crit : theme.colors.muted).lineLimit(1)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .padding(u)
            .contentShape(Rectangle())
        }
        .buttonStyle(TileButtonStyle(radius: u * theme.radii.panel, status: s == .failed ? .crit : .ok, running: s == .running))
        .disabled(perform == nil && state == nil)
        .accessibilityLabel(title)
        .accessibilityValue(subtitle ?? "")
    }
}

struct TileButtonStyle: ButtonStyle {
    var radius: CGFloat
    var status: PainelStatus
    var running: Bool
    @Themed private var theme
    @Environment(\.accessibilityReduceMotion) private var reduce
    @State private var over = false

    func makeBody(configuration: Configuration) -> some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        return configuration.label
            .background(running ? theme.colors.accent.opacity(0.08) : over ? theme.colors.highlight : .clear, in: shape)
            .painelCard(radius: radius, status: status)
            .overlay(shape.strokeBorder(running ? theme.colors.accent.opacity(0.5) : .clear))
            .scaleEffect(configuration.isPressed && !reduce ? 0.97 : 1)
            .animation(theme.motion.quick, value: configuration.isPressed)
            .onHover { inside in withAnimation(theme.motion.quick) { over = inside } }
    }
}

/// An on/off tile: icon, title, an on/off subtitle, a switch and a small status dot.
public struct PainelToggleTile: View {
    @Environment(\.painelUnit) private var u
    @Environment(\.painelStrings) private var strings
    @Themed private var theme
    var icon: String
    var title: String
    var customOn: String?
    var customOff: String?
    private var onText: String { customOn ?? strings.on }
    private var offText: String { customOff ?? strings.off }
    @Binding var isOn: Bool

    /// `onText` and `offText` nil use `PainelStrings.on` and `.off`.
    public init(icon: String, title: String, onText: String? = nil, offText: String? = nil, isOn: Binding<Bool>) {
        self.icon = icon
        self.title = title
        self.customOn = onText
        self.customOff = offText
        self._isOn = isOn
    }

    public var body: some View {
        HStack(alignment: .top, spacing: u * 0.7) {
            Image(systemName: icon).font(.system(size: u * 1.3)).foregroundStyle(isOn ? theme.colors.accent : theme.colors.muted)
                .frame(width: u * 1.8, height: u * 1.8)
            VStack(alignment: .leading, spacing: u * 0.15) {
                Text(title).font(theme.font(u, 1, .medium)).foregroundStyle(theme.colors.strong).lineLimit(1)
                HStack(spacing: u * 0.35) {
                    Circle().fill(isOn ? theme.colors.accent : theme.colors.dim).frame(width: u * 0.45, height: u * 0.45)
                    Text(isOn ? onText : offText).font(theme.captionFont(u)).foregroundStyle(theme.colors.muted)
                        .contentTransition(.opacity)
                }
            }
            Spacer(minLength: u * 0.5)
            PainelSwitch(isOn: $isOn, label: title)
        }
        .padding(u)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .painelCard()
        .contentShape(Rectangle())
        .onTapGesture { withAnimation(theme.motion.spring) { isOn.toggle() } }
    }
}

/// A switch drawn in SwiftUI: accent track when on, knob slides with a spring.
public struct PainelSwitch: View {
    @Environment(\.painelUnit) private var u
    @Environment(\.painelStrings) private var strings
    @Themed private var theme
    var state: Bool?
    var label: String
    var flip: () -> Void

    /// A switch that turns its own binding.
    public init(isOn: Binding<Bool>, label: String = "") {
        self.state = isOn.wrappedValue
        self.label = label
        self.flip = { isOn.wrappedValue.toggle() }
    }

    /// A switch whose state lives elsewhere: `state` nil is not known yet (the
    /// knob sits in the middle on a dashed track), and a press only calls
    /// `action`; the drawn state changes when `state` does.
    public init(state: Bool?, label: String = "", action: @escaping () -> Void) {
        self.state = state
        self.label = label
        self.flip = action
    }

    public var body: some View {
        let w = u * 2.3, h = u * 1.35
        let isOn = state == true
        Capsule()
            .fill(isOn ? theme.colors.accent : theme.colors.dim.opacity(state == nil ? 0.35 : 1))
            .overlay {
                if state == nil { Capsule().strokeBorder(theme.colors.dim, style: StrokeStyle(lineWidth: 1, dash: [2, 2])) }
            }
            .frame(width: w, height: h)
            .overlay(alignment: state == nil ? .center : isOn ? .trailing : .leading) {
                Circle().fill(.white).shadow(color: .black.opacity(0.2), radius: 1, y: 0.5)
                    .padding(2)
            }
            .animation(theme.motion.spring, value: state)
            .onTapGesture { withAnimation(theme.motion.spring) { flip() } }
            .accessibilityElement()
            .accessibilityLabel(label)
            .accessibilityValue(state == nil ? strings.pending : isOn ? strings.on : strings.off)
            .accessibilityAddTraits(.isButton)
            .accessibilityAction { flip() }
    }
}

// MARK: - Uptime row

/// Compact uptime: name and big percentage on the left, the day strip inline.
public struct PainelUptimeRow: View {
    @Environment(\.painelUnit) private var u
    @Environment(\.painelLocale) private var locale
    @Themed private var theme
    var name: String?
    var percent: Double
    var days: PainelUptimeDays
    var target: Double

    /// Below `target` the percentage reads warn; under `target - 1` it reads crit.
    public init(name: String? = nil, percent: Double, days: PainelUptimeDays, target: Double = 99.9) {
        self.name = name
        self.percent = percent
        self.days = days
        self.target = target
    }

    public static func status(_ percent: Double, target: Double) -> PainelStatus {
        percent >= target ? .ok : percent >= target - 1 ? .warn : .crit
    }

    public var body: some View {
        let s = Self.status(percent, target: target)
        HStack(alignment: .center, spacing: u) {
            VStack(alignment: .leading, spacing: 0) {
                if let name {
                    Text(name).font(theme.captionFont(u)).foregroundStyle(theme.colors.muted).lineLimit(1)
                }
                PainelBigValue(PainelFormat.decimal(percent, percent >= 99.995 ? 0 : 2, locale: locale), unit: "%", size: 1.6,
                               color: s.isProblem ? s.color(theme) : nil)
            }
            .frame(width: u * 7.2, alignment: .leading)
            PainelUptimeStrip(days, caption: false)
        }
        .accessibilityElement(children: .combine)
    }
}
