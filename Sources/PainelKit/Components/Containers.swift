import SwiftUI

/// An SF Symbol sized to the unit, in a fixed box so rows line up.
public struct PainelIcon: View {
    @Environment(\.painelUnit) private var u
    @Themed private var theme
    var name: String
    var size: CGFloat
    var color: Color?

    public init(_ name: String, size: CGFloat = 1.1, color: Color? = nil) {
        self.name = name
        self.size = size
        self.color = color
    }

    public var body: some View {
        Image(systemName: name)
            .font(.system(size: u * size * 0.95, weight: .regular))
            .frame(width: u * 1.25 * size / 1.1, height: u * 1.25 * size / 1.1)
            .foregroundStyle(color ?? theme.colors.text)
            .accessibilityHidden(true)
    }
}

/// The surface every card shares: fill, hairline border all round (tinted by
/// status, never one side), soft shadow on light themes, a quick hover lift.
struct CardSurface: ViewModifier {
    var radius: CGFloat
    var fill: Color
    var status: PainelStatus = .ok
    var hover = true
    @Themed private var theme
    @State private var over = false

    func body(content: Content) -> some View {
        let c = theme.colors
        let stroke: Color = status == .crit ? c.crit.opacity(0.65) : status == .warn ? c.warn.opacity(0.6)
            : over && hover ? c.faint.opacity(0.55) : c.border
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        content
            .background(status == .crit ? c.crit.opacity(0.06) : .clear)
            .background(fill)
            .clipShape(shape)
            .overlay(shape.strokeBorder(stroke, lineWidth: 1))
            .shadow(color: theme.cardShadow ? .black.opacity(over && hover ? 0.07 : 0.04) : .clear,
                    radius: over && hover ? 8 : 3, y: 1)
            .onHover { inside in withAnimation(theme.motion.quick) { over = inside } }
    }
}

extension View {
    /// Wraps any view in the PainelKit card surface.
    public func painelCard(radius: CGFloat? = nil, status: PainelStatus = .ok) -> some View {
        modifier(CardSurfaceReader(radius: radius, status: status))
    }
}

struct CardSurfaceReader: ViewModifier {
    var radius: CGFloat?
    var status: PainelStatus
    @Themed private var theme
    @Environment(\.painelUnit) private var u

    func body(content: Content) -> some View {
        content.modifier(CardSurface(radius: radius ?? u * theme.radii.panel, fill: theme.colors.card, status: status))
    }
}

/// A status panel: muted icon and title on top, an optional note on the right,
/// tinted all round when something inside is wrong.
public struct PainelPanel<Content: View>: View {
    @Environment(\.painelUnit) private var u
    @Themed private var theme
    var icon: String
    var title: String
    var note: String?
    var noteStatus: PainelStatus?
    var status: PainelStatus
    var fill: Bool
    var content: Content

    public init(icon: String, title: String, note: String? = nil, noteStatus: PainelStatus? = nil,
                status: PainelStatus = .ok, fill: Bool = false, @ViewBuilder content: () -> Content) {
        self.icon = icon
        self.title = title
        self.note = note
        self.noteStatus = noteStatus
        self.status = status
        self.fill = fill
        self.content = content()
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: u * theme.spacing.small) {
            HStack(spacing: u * 0.45) {
                PainelIcon(icon, size: 1.0, color: theme.colors.muted)
                Text(title).accessibilityAddTraits(.isHeader)
                Spacer(minLength: 0)
                if let note {
                    Text(note).foregroundStyle(noteStatus.map { $0.isProblem ? $0.color(theme) : theme.colors.muted } ?? theme.colors.muted)
                        .fontWeight(noteStatus?.weight ?? .regular)
                }
            }
            .font(theme.captionFont(u))
            .foregroundStyle(theme.colors.muted)
            .lineLimit(1)
            content
            if fill { Spacer(minLength: 0) }
        }
        .font(theme.number(u, theme.type.body))
        .foregroundStyle(theme.colors.text)
        .padding(.vertical, u * theme.spacing.padY)
        .padding(.horizontal, u * theme.spacing.padX)
        .frame(maxWidth: .infinity, maxHeight: fill ? .infinity : nil, alignment: .topLeading)
        .painelCard(status: status)
    }
}

/// Big number with its small unit on the same baseline. Digits are tabular and
/// roll when the value changes.
public struct PainelBigValue: View {
    @Environment(\.painelUnit) private var u
    @Themed private var theme
    var value: String
    var unit: String
    var size: CGFloat
    var color: Color?
    var minimumScale: CGFloat

    /// `minimumScale` is how far a long number may shrink to stay on one line.
    public init(_ value: String, unit: String = "", size: CGFloat = 2.6, color: Color? = nil, minimumScale: CGFloat = 0.6) {
        self.value = value
        self.unit = unit
        self.size = size
        self.color = color
        self.minimumScale = minimumScale
    }

    public var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: u * 0.35) {
            Text(value)
                .font(theme.number(u, size, .medium))
                .foregroundStyle(color ?? theme.colors.strong)
                .contentTransition(.numericText())
                .settles(value)
                .minimumScaleFactor(minimumScale)
                .lineLimit(1)
            if !unit.isEmpty {
                Text(unit).font(theme.font(u, max(0.92, size * 0.36))).foregroundStyle(theme.colors.muted).lineLimit(1)
            }
        }
        .accessibilityElement(children: .combine)
    }
}

/// A small label over a medium number, for stats beside a chart.
public struct PainelSideStat: View {
    @Environment(\.painelUnit) private var u
    @Themed private var theme
    var label: String
    var value: String
    var unit: String

    public init(_ label: String, value: String, unit: String = "") {
        self.label = label
        self.value = value
        self.unit = unit
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: u * 0.2) {
            Text(label).font(theme.captionFont(u)).foregroundStyle(theme.colors.muted)
            HStack(alignment: .firstTextBaseline, spacing: u * 0.25) {
                Text(value).font(theme.number(u, 1.4, .medium)).foregroundStyle(theme.colors.strong)
                    .contentTransition(.numericText()).settles(value)
                if !unit.isEmpty { Text(unit).font(theme.captionFont(u)).foregroundStyle(theme.colors.muted) }
            }
        }
        .lineLimit(1)
        .accessibilityElement(children: .combine)
    }
}

/// The small metric in a card's corner, label over value ("p95 240 ms").
public struct PainelCornerMetric: View {
    @Environment(\.painelUnit) private var u
    @Themed private var theme
    var label: String
    var value: String
    var tone: Color?

    public init(_ label: String, value: String, tone: Color? = nil) {
        self.label = label
        self.value = value
        self.tone = tone
    }

    public var body: some View {
        VStack(alignment: .trailing, spacing: 0) {
            Text(label).font(theme.captionFont(u)).foregroundStyle(theme.colors.muted)
            Text(value).font(theme.number(u, 1.4, .medium)).foregroundStyle(tone ?? theme.colors.strong)
                .contentTransition(.numericText()).settles(value)
        }
        .lineLimit(1)
        .accessibilityElement(children: .combine)
    }
}

/// A metric card in the panel language: the muted header row (icon, label,
/// right-aligned meta), a big tabular number with its small unit and an
/// optional corner metric, then any chart or detail filling the rest.
/// A problem `status` colours the number and tints the border all round.
public struct PainelMetricCard<Corner: View, Content: View>: View {
    @Environment(\.painelUnit) private var u
    @Themed private var theme
    var icon: String
    var title: String
    var meta: String?
    var value: String
    var unit: String
    var status: PainelStatus
    var corner: Corner
    var content: Content

    public init(icon: String, title: String, meta: String? = nil, value: String, unit: String = "",
                status: PainelStatus = .ok, @ViewBuilder corner: () -> Corner, @ViewBuilder content: () -> Content) {
        self.icon = icon
        self.title = title
        self.meta = meta
        self.value = value
        self.unit = unit
        self.status = status
        self.corner = corner()
        self.content = content()
    }

    public var body: some View {
        PainelPanel(icon: icon, title: title, note: meta, status: status, fill: true) {
            HStack(alignment: .lastTextBaseline) {
                PainelBigValue(value, unit: unit, color: status.isProblem ? status.color(theme) : nil)
                Spacer(minLength: u * 0.5)
                corner
            }
            .padding(.bottom, u * 0.3)
            content.frame(maxHeight: .infinity)
        }
    }
}

extension PainelMetricCard where Corner == EmptyView {
    public init(icon: String, title: String, meta: String? = nil, value: String, unit: String = "",
                status: PainelStatus = .ok, @ViewBuilder content: () -> Content) {
        self.init(icon: icon, title: title, meta: meta, value: value, unit: unit, status: status,
                  corner: { EmptyView() }, content: content)
    }
}

/// A one-pixel separator in the border colour.
public struct PainelDivider: View {
    @Themed private var theme
    public init() {}
    public var body: some View { Rectangle().fill(theme.colors.border).frame(height: 1) }
}
