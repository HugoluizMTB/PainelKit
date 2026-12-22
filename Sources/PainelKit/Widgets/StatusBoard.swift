import SwiftUI

// MARK: - Global header

/// The page's headline: a big status glyph, what is wrong (or that all is
/// well) and the detail under it; a legend of the status colours and a clock.
public struct PainelStatusHeader: View {
    @Environment(\.painelUnit) private var u
    @Environment(\.painelStrings) private var strings
    @Themed private var theme
    var status: PainelStatus
    var title: String
    var subtitle: String
    var legend: [PainelLegendEntry]?
    var checkedAt: Date?
    var clock: Date?

    /// `legend` nil shows the four standard entries; `clock` fixes the time shown (else it ticks live).
    public init(status: PainelStatus, title: String, subtitle: String, legend: [PainelLegendEntry]? = nil,
                checkedAt: Date? = nil, clock: Date? = nil) {
        self.status = status
        self.title = title
        self.subtitle = subtitle
        self.legend = legend
        self.checkedAt = checkedAt
        self.clock = clock
    }

    public var body: some View {
        // Wide: one line. Narrow: the legend and clock go under the title.
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .center, spacing: u * 1.5) {
                headline.layoutPriority(1)
                Spacer(minLength: u)
                legendRow
                clockRow
            }
            VStack(alignment: .leading, spacing: u * 0.6) {
                headline
                HStack(spacing: u * 1.2) {
                    legendRow
                    Spacer(minLength: u * 0.5)
                    clockRow
                }
            }
            VStack(alignment: .leading, spacing: u * 0.6) {
                headline
                legendRow
                clockRow
            }
        }
        .font(theme.font(u, 1))
    }

    private var headline: some View {
        let tone = status == .ok ? theme.colors.muted : status.color(theme)
        return HStack(spacing: u * 0.7) {
            PainelIcon(status.icon, size: 2.4, color: tone)
                .contentTransition(.symbolEffect(.replace))
            VStack(alignment: .leading, spacing: u * 0.2) {
                Text(title).font(theme.font(u, 2, .medium)).foregroundStyle(tone).lineLimit(2)
                    .minimumScaleFactor(0.7)
                    .contentTransition(.opacity).settles(title)
                Text(subtitle).foregroundStyle(theme.colors.muted).lineLimit(2)
            }
            .fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
    }

    private var legendRow: some View {
        HStack(spacing: u * 1.2) {
            ForEach(legend ?? Self.standardLegend(strings)) { e in PainelStatusLegend(e).fixedSize() }
        }
        .font(theme.captionFont(u))
    }

    @ViewBuilder private var clockRow: some View {
        if let clock {
            clockView(clock).fixedSize()
        } else {
            TimelineView(.periodic(from: .now, by: 1)) { ctx in clockView(ctx.date) }.fixedSize()
        }
    }

    private func clockView(_ now: Date) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: u * 0.6) {
            Text(PainelFormat.clock(now)).font(theme.number(u, 1.8, .medium))
            if let checkedAt {
                Text(strings.checkedAgo(max(0, Int(now.timeIntervalSince(checkedAt))))).font(theme.captionFont(u))
            }
        }
        .foregroundStyle(theme.colors.muted)
    }

    public static func standardLegend(_ s: PainelStrings) -> [PainelLegendEntry] {
        [.init(.crit, s.crit), .init(.warn, s.warn), .init(.info, s.info, icon: "info.circle"), .init(.ok, s.ok)]
    }
}

/// A status colour key: glyph and word in the status colour.
public struct PainelStatusLegend: View {
    @Themed private var theme
    var entry: PainelLegendEntry

    public init(_ entry: PainelLegendEntry) { self.entry = entry }

    public var body: some View {
        let tone = entry.status == .ok ? theme.colors.muted : entry.status.color(theme)
        HStack(spacing: 4) {
            PainelIcon(entry.icon ?? entry.status.icon, size: 1.0, color: tone)
            Text(entry.text)
        }
        .foregroundStyle(tone)
        .fontWeight(entry.status.weight)
    }
}

// MARK: - Spark table

/// A dense table of monitored things: name and tag with the current problem
/// under them, a sparkline of the recent series, value columns and a status
/// glyph. Worst first; a critical row is tinted, warn/crit values take the
/// status colour.
public struct PainelSparkTable: View {
    @Environment(\.painelUnit) private var u
    @Themed private var theme
    var rows: [PainelSparkRow]
    var nameTitle: String
    var sparkTitle: String
    var columns: [PainelColumn]
    var threshold: Double?
    var sort: Bool

    /// `columns` describe the value cells (width in `u`); `threshold` keeps quiet sparklines low
    /// and is shaded as a band.
    public init(_ rows: [PainelSparkRow], nameTitle: String, sparkTitle: String, columns: [PainelColumn],
                threshold: Double? = nil, sort: Bool = true) {
        self.rows = rows
        self.nameTitle = nameTitle
        self.sparkTitle = sparkTitle
        self.columns = columns
        self.threshold = threshold
        self.sort = sort
    }

    public var body: some View {
        // Narrow containers drop value columns from the end, then the sparkline.
        ViewThatFits(in: .horizontal) {
            ForEach(Array(stride(from: columns.count, through: 0, by: -1)), id: \.self) { n in
                table(visible: n, spark: true)
            }
            table(visible: 0, spark: false)
        }
    }

    private func table(visible: Int, spark: Bool) -> some View {
        let shown = sort ? PainelSparkRow.ordered(rows) : rows
        return VStack(spacing: 0) {
            grid(name: AnyView(Text(nameTitle)), spark: spark ? AnyView(Text(sparkTitle)) : nil,
                 values: columns.prefix(visible).map { AnyView(Text($0.title)) }, visible: visible,
                 status: AnyView(EmptyView()))
                .font(theme.captionFont(u)).foregroundStyle(theme.colors.muted)
                .padding(.horizontal, u * 0.4).padding(.bottom, u * 0.3)
                .accessibilityHidden(true)
            ForEach(Array(shown.enumerated()), id: \.element.id) { i, row in
                rowView(row, first: i == 0, visible: visible, spark: spark).frame(height: u * 3.15)
            }
        }
    }

    private func grid(name: AnyView, spark: AnyView?, values: [AnyView], visible: Int, status: AnyView) -> some View {
        HStack(spacing: u * 0.6) {
            if let spark {
                name.frame(width: u * 8.8, alignment: .leading)
                spark.frame(minWidth: u * 4, maxWidth: .infinity, alignment: .leading)
            } else {
                name.frame(minWidth: u * 6, maxWidth: .infinity, alignment: .leading)
            }
            ForEach(Array(columns.prefix(visible).enumerated()), id: \.offset) { i, col in
                (i < values.count ? values[i] : AnyView(EmptyView()))
                    .frame(width: u * (col.width ?? 4), alignment: col.alignment)
            }
            status.frame(width: u * 1.4, alignment: .trailing)
        }
        .lineLimit(1)
    }

    private func rowView(_ row: PainelSparkRow, first: Bool, visible: Int, spark: Bool) -> some View {
        let pending = row.status == .unknown
        let tone: Color = row.status.isProblem ? row.status.color(theme) : theme.colors.muted
        return grid(
            name: AnyView(VStack(alignment: .leading, spacing: 0) {
                (Text(row.name).foregroundStyle(pending ? theme.colors.muted : theme.colors.text)
                    + Text(row.tag.isEmpty ? "" : " " + row.tag).font(theme.font(u, 0.92)).foregroundStyle(theme.colors.muted))
                if let m = row.message {
                    Text(m).font(theme.captionFont(u, pending ? .regular : row.status.weight))
                        .foregroundStyle(pending ? theme.colors.muted : row.status.color(theme))
                }
            }),
            spark: spark ? AnyView(PainelStatusSpark(row.series, status: row.status, threshold: threshold).frame(height: u * 1.9)) : nil,
            values: columns.indices.prefix(visible).map { i in
                let t = row.tone(i)
                return AnyView(Text(i < row.values.count ? row.values[i] : "—")
                    .foregroundStyle(t.isProblem ? t.color(theme) : theme.colors.muted).fontWeight(t.weight))
            },
            visible: visible,
            status: AnyView(PainelIcon(row.status.icon, size: 1.0, color: tone)))
        .font(theme.number(u, 1))
        .padding(.horizontal, u * 0.4)
        .frame(maxHeight: .infinity)
        .background(row.status == .crit ? theme.colors.crit.opacity(0.09) : .clear,
                    in: RoundedRectangle(cornerRadius: u * theme.radii.row, style: .continuous))
        .hoverWash(u * theme.radii.row, enabled: row.status != .crit)
        .overlay(alignment: .top) { if row.status != .crit && !first { PainelDivider() } }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(row.name) \(row.tag)")
        .accessibilityValue(([row.message] + zip(columns, row.values).map { "\($0.title) \($1)" }).compactMap { $0 }.joined(separator: ", "))
    }
}

/// A status sparkline: one value per sample, `nil` for a failed sample (a dot
/// in the critical colour on top). The line takes the status colour when
/// there is a problem; the shaded band marks the threshold zone.
public struct PainelStatusSpark: View {
    @Themed private var theme
    @Entrance private var progress
    var values: [Double?]
    var status: PainelStatus
    var threshold: Double?

    public init(_ values: [Double?], status: PainelStatus = .ok, threshold: Double? = nil) {
        self.values = values
        self.status = status
        self.threshold = threshold
    }

    /// The y share (0 bottom, 1 top) of each sample; failures sit at the top.
    public static func shares(_ values: [Double?], threshold: Double?) -> [Double] {
        let top = max(values.compactMap { $0 }.max() ?? 1, (threshold ?? 0) * 0.6, .leastNonzeroMagnitude)
        return values.map { v in v.map { min(max(0, $0), top) / top } ?? 1 }
    }

    public var body: some View {
        let shares = Self.shares(values, threshold: threshold)
        let tone = status.isProblem ? status.color(theme) : theme.colors.muted
        GeometryReader { g in
            let w = g.size.width, h = g.size.height
            let pts = shares.enumerated().map { i, s in
                CGPoint(x: values.count > 1 ? w * CGFloat(i) / CGFloat(values.count - 1) : 0, y: h - 1.5 - (h - 3) * CGFloat(s))
            }
            ZStack(alignment: .topLeading) {
                if threshold != nil {
                    Rectangle().fill(theme.colors.highlight.opacity(1.4))
                        .frame(height: h * 10 / 24).offset(y: h * 9 / 24)
                }
                LineShape(points: pts, smooth: false, baseline: nil)
                    .trim(from: 0, to: progress)
                    .stroke(tone, style: StrokeStyle(lineWidth: 1.5, lineCap: .round, lineJoin: .round))
                ForEach(Array(values.enumerated()), id: \.offset) { i, v in
                    if v == nil {
                        Circle().fill(theme.colors.crit).frame(width: 3, height: 3)
                            .position(x: pts[i].x, y: 1.5).opacity(progress)
                    }
                }
            }
        }
        .settles(shares)
        .enterProgress($progress, key: values.count, duration: 0.9)
        .accessibilityHidden(true)
    }
}

// MARK: - 90-day strip and provider card

/// One tick per day, oldest left: grey for a clear day, amber for a minor
/// incident, red for a major one, dashed for days the source does not cover.
/// Hovering a tick tells which day it is.
public struct PainelUptimeStrip: View {
    @Environment(\.painelUnit) private var u
    @Environment(\.painelStrings) private var strings
    @Themed private var theme
    @Entrance private var progress
    @State private var hovered: Int?
    var days: PainelUptimeDays
    var showsCaption: Bool
    var words: PainelStripWords?

    /// `words` names the ticks when each is not a day (an hour, a slice of a
    /// window): nil writes days with `PainelStrings`.
    public init(_ days: PainelUptimeDays, caption: Bool = true, words: PainelStripWords? = nil) {
        self.days = days
        self.showsCaption = caption
        self.words = words
    }

    public var body: some View {
        VStack(spacing: u * 0.3) {
            GeometryReader { g in
                let n = CGFloat(max(1, days.days.count)), w = (g.size.width - (n - 1)) / n
                HStack(spacing: 1) {
                    ForEach(Array(days.days.enumerated()), id: \.offset) { i, d in
                        tick(d, lifted: hovered == i)
                            .frame(width: max(1, w))
                            .scaleEffect(y: staggered(progress, index: i, step: 0.006), anchor: .bottom)
                    }
                }
                .contentShape(Rectangle())
                .onContinuousHover { phase in
                    switch phase {
                    case .active(let p): hovered = PainelSlot.band.index(at: p.x, left: 0, width: g.size.width, count: days.days.count)
                    case .ended: hovered = nil
                    }
                }
            }
            .frame(height: u * 0.9)
            if showsCaption {
                HStack {
                    if let hovered {
                        let back = days.days.count - 1 - hovered
                        Text(words.map { $0.ago(back) } ?? (back == 0 ? strings.today : back == 1 ? strings.yesterday : strings.daysAgo(back)))
                            + Text(" · " + label(days.days[hovered]))
                    } else if let words {
                        Text(words.span)
                    } else {
                        Text(days.known < days.days.count ? "\(strings.lastDays) \(days.known) \(strings.days)" : "\(days.days.count) \(strings.days)")
                    }
                    Spacer()
                    Text(words.map { $0.incidents(days.bad) } ?? "\(days.bad) \(days.bad == 1 ? strings.day : strings.days) \(strings.withIncident)")
                }
                .font(theme.captionFont(u)).foregroundStyle(theme.colors.muted).lineLimit(1)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(days.days.count) \(strings.days)")
        .accessibilityValue("\(days.bad) \(days.bad == 1 ? strings.day : strings.days) \(strings.withIncident)")
    }

    private func label(_ d: PainelDayState) -> String {
        switch d {
        case .clear: strings.ok.lowercased()
        case .minor: strings.warn.lowercased()
        case .major: strings.crit.lowercased()
        case .unknown: strings.pending.lowercased()
        }
    }

    @ViewBuilder
    private func tick(_ d: PainelDayState, lifted: Bool) -> some View {
        let shape = RoundedRectangle(cornerRadius: 1)
        Group {
            switch d {
            case .minor: shape.fill(theme.colors.warn)
            case .major: shape.fill(theme.colors.crit)
            case .unknown: shape.stroke(theme.colors.dim, style: StrokeStyle(lineWidth: 1, dash: [2, 2]))
            case .clear: shape.fill(theme.colors.dim)
            }
        }
        .opacity(hovered == nil || lifted ? 1 : 0.55)
    }
}

/// What an uptime strip writes when a tick is not a day: the hovered tick's
/// age (0 is the newest), the whole span, and the count of bad ticks.
public struct PainelStripWords: Sendable {
    public var ago: @Sendable (Int) -> String
    public var span: String
    public var incidents: @Sendable (Int) -> String

    public init(ago: @escaping @Sendable (Int) -> String, span: String, incidents: @escaping @Sendable (Int) -> String) {
        self.ago = ago
        self.span = span
        self.incidents = incidents
    }
}

/// A provider's status page in a card: name and overall status, the 90-day
/// strip, its components (problems first), the open incident if any, and the
/// source as a footnote (with a stale warning when it stopped updating).
public struct PainelProviderCard: View {
    @Environment(\.painelUnit) private var u
    @Environment(\.painelStrings) private var strings
    @Themed private var theme
    var name: String
    var icon: String
    var status: PainelStatus
    var statusText: String?
    var days: PainelUptimeDays?
    var components: [PainelComponent]
    var incident: PainelEvent?
    var source: String
    var stale: String?

    /// `days` nil means the source has not answered: the card says so instead of showing history.
    var words: PainelStripWords?

    /// `words` names the strip's ticks when they are not days.
    public init(name: String, icon: String, status: PainelStatus, statusText: String? = nil, days: PainelUptimeDays?,
                components: [PainelComponent] = [], incident: PainelEvent? = nil, source: String, stale: String? = nil,
                words: PainelStripWords? = nil) {
        self.words = words
        self.name = name
        self.icon = icon
        self.status = status
        self.statusText = statusText
        self.days = days
        self.components = components
        self.incident = incident
        self.source = source
        self.stale = stale
    }

    public var body: some View {
        let hasData = days != nil
        let tone = status == .ok || !hasData ? theme.colors.muted : status.color(theme)
        VStack(alignment: .leading, spacing: u * 0.55) {
            HStack(spacing: u * 0.5) {
                PainelIcon(icon, size: 1.1, color: theme.colors.text)
                Text(name).foregroundStyle(theme.colors.strong)
                Spacer(minLength: 0)
                HStack(spacing: u * 0.35) {
                    Text(hasData ? statusText ?? status.label(strings) : strings.pending)
                    PainelIcon(hasData ? status.icon : "minus.circle", size: 0.9, color: tone)
                }
                .font(theme.font(u, 0.86, hasData ? status.weight : .regular)).foregroundStyle(tone)
            }
            .font(theme.font(u, 1.2, .medium))
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.isHeader)
            if let days {
                PainelUptimeStrip(days, words: words)
                VStack(spacing: 0) {
                    ForEach(PainelComponent.ordered(components)) { c in
                        ComponentRow(c: c).frame(height: u * 1.55)
                    }
                }
                if let i = incident {
                    HStack(alignment: .top, spacing: u * 0.5) {
                        PainelIcon(i.status.icon, size: 1.0, color: i.status.color(theme))
                        VStack(alignment: .leading, spacing: 0) {
                            Text(i.title).foregroundStyle(theme.colors.text).lineLimit(1)
                            Text([i.detail, i.trailing].compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: " · "))
                                .font(theme.captionFont(u)).foregroundStyle(theme.colors.muted).lineLimit(1)
                        }
                    }
                    .padding(.top, u * 0.5)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .overlay(alignment: .top) { PainelDivider() }
                    .accessibilityElement(children: .combine)
                }
            } else {
                Text(strings.pending).foregroundStyle(theme.colors.muted)
                    .frame(maxWidth: .infinity, minHeight: u * 4)
            }
            HStack {
                Text("\(strings.source): \(source)")
                Spacer()
                if let stale { Text(stale).foregroundStyle(theme.colors.warn) }
            }
            .font(theme.captionFont(u)).foregroundStyle(theme.colors.muted).lineLimit(1)
        }
        .font(theme.font(u, 1))
        .foregroundStyle(theme.colors.text)
        .padding(.vertical, u * theme.spacing.padY)
        .padding(.horizontal, u * theme.spacing.padX)
        .frame(maxWidth: .infinity, alignment: .topLeading)
        .painelCard(status: hasData ? status : .ok)
    }
}

struct ComponentRow: View {
    @Environment(\.painelUnit) private var u
    @Themed private var theme
    var c: PainelComponent

    var body: some View {
        let s = c.status
        let tone = s == .ok || s == .unknown ? theme.colors.muted : s.color(theme)
        HStack(spacing: u * 0.6) {
            Text(c.name).foregroundStyle(s == .ok ? theme.colors.muted : theme.colors.text).lineLimit(1)
                .frame(maxWidth: .infinity, alignment: .leading)
            HStack(spacing: u * 0.35) {
                if s != .ok, let label = c.label { Text(label) }
                PainelIcon(s == .unknown ? "minus.circle" : s.icon, size: 0.9, color: tone)
            }
            .font(theme.captionFont(u, s.weight)).foregroundStyle(tone)
        }
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Event and pipeline lists

/// One line of a list: status glyph, text, and a small right-hand note.
public struct PainelStatusLine: View {
    @Environment(\.painelUnit) private var u
    @Themed private var theme
    var status: PainelStatus
    var icon: String?
    var text: Text
    var trailing: String
    var trailingColor: Color?
    var first: Bool
    var spins: Bool

    public init(status: PainelStatus, icon: String? = nil, text: Text, trailing: String, trailingColor: Color? = nil,
                first: Bool = false, spins: Bool = false) {
        self.status = status
        self.icon = icon
        self.text = text
        self.trailing = trailing
        self.trailingColor = trailingColor
        self.first = first
        self.spins = spins
    }

    public var body: some View {
        HStack(spacing: u * 0.5) {
            PainelIcon(icon ?? status.icon, size: 1.0, color: status.color(theme))
                .fontWeight(status.weight)
                .painelSpinning(spins)
            text.foregroundStyle(theme.colors.text).lineLimit(1).truncationMode(.tail)
                .frame(maxWidth: .infinity, alignment: .leading)
            Text(trailing).font(theme.captionFont(u)).foregroundStyle(trailingColor ?? theme.colors.muted).lineLimit(1)
        }
        .font(theme.font(u, 1))
        .padding(.vertical, u * theme.spacing.row)
        .padding(.horizontal, u * 0.3)
        .hoverWash(u * theme.radii.row)
        .overlay(alignment: .top) { if !first { PainelDivider() } }
        .accessibilityElement(children: .combine)
    }
}

/// Events of the last hours, problems first. Shows `empty` when there are none.
public struct PainelEventList: View {
    @Environment(\.painelStrings) private var strings
    @Themed private var theme
    var events: [PainelEvent]
    var customEmpty: String?
    private var empty: String { customEmpty ?? strings.nothingYet }
    var limit: Int?
    var sort: Bool

    /// `empty` nil uses `PainelStrings.nothingYet`.
    public init(_ events: [PainelEvent], empty: String? = nil, limit: Int? = nil, sort: Bool = true) {
        self.events = events
        self.customEmpty = empty
        self.limit = limit
        self.sort = sort
    }

    public var body: some View {
        let shown = (sort ? PainelEvent.ordered(events) : events).prefix(limit ?? .max)
        VStack(spacing: 0) {
            if shown.isEmpty { Text(empty).foregroundStyle(theme.colors.muted).frame(maxWidth: .infinity, alignment: .leading) }
            ForEach(Array(shown.enumerated()), id: \.element.id) { i, e in
                PainelStatusLine(status: e.status, icon: e.icon,
                                 text: Text(e.title) + Text(e.detail.map { " " + $0 } ?? "").foregroundColor(theme.colors.muted),
                                 trailing: e.trailing, first: i == 0)
            }
        }
    }
}

/// CI runs: a red glyph and note for a broken one, a turning glyph while running.
public struct PainelPipelineList: View {
    @Environment(\.painelStrings) private var strings
    @Environment(\.accessibilityReduceMotion) private var reduce
    @Environment(\.painelStill) private var still
    @Themed private var theme
    var runs: [PainelPipeline]

    public init(_ runs: [PainelPipeline]) { self.runs = runs }

    public var body: some View {
        VStack(spacing: 0) {
            ForEach(Array(runs.enumerated()), id: \.element.id) { i, r in
                PainelStatusLine(
                    status: r.status,
                    icon: r.state == .running ? "arrow.triangle.2.circlepath" : r.state == .passed ? "checkmark.circle" : nil,
                    text: Text(r.repo + " ") + Text("\(r.branch) · \(r.workflow)").foregroundColor(theme.colors.muted),
                    trailing: [r.state == .failed ? strings.failed : r.result, r.age].filter { !$0.isEmpty }.joined(separator: " · "),
                    trailingColor: r.state == .failed ? theme.colors.crit : nil,
                    first: i == 0, spins: r.state == .running && !reduce && !still)
            }
        }
    }
}

// MARK: - Numeric table

/// A column of `PainelNumericTable`: title, width in units of `u` (nil = takes the rest), alignment.
public struct PainelColumn: Sendable {
    public var title: String
    public var width: CGFloat?
    public var alignment: Alignment

    public init(_ title: String, width: CGFloat? = nil, alignment: Alignment = .trailing) {
        self.title = title
        self.width = width
        self.alignment = alignment
    }
}

/// A row of `PainelNumericTable`. `tones` colours single cells by status
/// (critical counts in amber, a rejected build in red); `detail` is a small
/// line under the first cell.
public struct PainelTableRow: Identifiable, Sendable {
    public var id: String { cells.first ?? "" }
    public var cells: [String]
    public var tones: [Int: PainelStatus]
    public var detail: String?
    public var detailStatus: PainelStatus

    public init(_ cells: [String], tones: [Int: PainelStatus] = [:], detail: String? = nil, detailStatus: PainelStatus = .ok) {
        self.cells = cells
        self.tones = tones
        self.detail = detail
        self.detailStatus = detailStatus
    }
}

/// A compact table of counts (Dependabot alerts, App Store builds): muted
/// numbers, coloured only where something needs a look, and a footnote row.
public struct PainelNumericTable: View {
    @Environment(\.painelUnit) private var u
    @Themed private var theme
    var columns: [PainelColumn]
    var rows: [PainelTableRow]
    var footer: String?

    public init(columns: [PainelColumn], rows: [PainelTableRow], footer: String? = nil) {
        self.columns = columns
        self.rows = rows
        self.footer = footer
    }

    public var body: some View {
        // Narrow containers drop columns from the end (the first one always stays).
        ViewThatFits(in: .horizontal) {
            ForEach(Array(stride(from: columns.count, through: 1, by: -1)), id: \.self) { n in
                table(visible: n)
            }
        }
    }

    private func table(visible: Int) -> some View {
        VStack(spacing: 0) {
            line(columns.map(\.title), head: true, row: nil, visible: visible)
                .font(theme.captionFont(u)).foregroundStyle(theme.colors.muted)
                .accessibilityHidden(true)
            ForEach(Array(rows.enumerated()), id: \.offset) { _, r in
                line(r.cells, head: false, row: r, visible: visible)
                    .hoverWash(u * theme.radii.row)
                    .overlay(alignment: .top) { PainelDivider() }
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(r.cells.first ?? "")
                    .accessibilityValue(zip(columns.dropFirst(), r.cells.dropFirst()).map { "\($0.title) \($1)" }.joined(separator: ", "))
            }
            if let footer {
                Text(footer).font(theme.captionFont(u)).foregroundStyle(theme.colors.muted)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.vertical, u * theme.spacing.row)
                    .overlay(alignment: .top) { PainelDivider() }
            }
        }
    }

    private func line(_ cells: [String], head: Bool, row: PainelTableRow?, visible: Int) -> some View {
        HStack(spacing: u * 0.5) {
            ForEach(Array(columns.prefix(visible).enumerated()), id: \.offset) { i, col in
                let text = i < cells.count ? cells[i] : ""
                let tone = row?.tones[i]
                Group {
                    if i == 0, let row, let d = row.detail {
                        VStack(alignment: .leading, spacing: 0) {
                            Text(text).foregroundStyle(theme.colors.text)
                            Text(d).font(theme.captionFont(u, row.detailStatus.weight))
                                .foregroundStyle(row.detailStatus == .ok ? theme.colors.muted : row.detailStatus.color(theme))
                        }
                    } else {
                        Text(text)
                            .foregroundStyle(tone.map { $0.isProblem || $0 == .info ? $0.color(theme) : theme.colors.muted }
                                             ?? (i == 0 && !head ? theme.colors.text : theme.colors.muted))
                            .fontWeight(tone?.weight ?? .regular)
                    }
                }
                .frame(width: col.width.map { u * $0 }, alignment: col.alignment)
                .frame(maxWidth: col.width == nil ? .infinity : nil, alignment: col.alignment)
            }
        }
        .lineLimit(1)
        .font(head ? theme.captionFont(u) : theme.number(u, 1))
        .padding(.vertical, u * theme.spacing.row)
        .padding(.horizontal, u * 0.2)
    }
}
