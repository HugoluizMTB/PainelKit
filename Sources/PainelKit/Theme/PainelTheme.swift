import SwiftUI

// MARK: - Theme

/// Every token the widgets draw with, in one place: colours, radii, spacing,
/// the type scale and the motion curves. Sizes are multipliers of the base
/// unit `u` (see `painelUnit`), so a whole dashboard scales from one number.
public struct PainelTheme: Sendable {
    public var name: String
    public var colors: Colors
    public var radii: Radii
    public var spacing: Spacing
    public var type: Typography
    public var motion: Motion
    /// Cards get a soft drop shadow (light theme); off in dark, where the border carries the edge.
    public var cardShadow: Bool

    public init(name: String, colors: Colors, radii: Radii = .init(), spacing: Spacing = .init(),
                type: Typography = .init(), motion: Motion = .init(), cardShadow: Bool = false) {
        self.name = name
        self.colors = colors
        self.radii = radii
        self.spacing = spacing
        self.type = type
        self.motion = motion
        self.cardShadow = cardShadow
    }

    // MARK: Colours

    public struct Colors: Sendable {
        /// Page behind the cards.
        public var background: Color
        /// Every card and panel.
        public var card: Color
        /// Hairlines: card borders and row separators.
        public var border: Color
        /// Body text.
        public var text: Color
        /// Big numbers and headings.
        public var strong: Color
        /// Labels, captions, units, header rows.
        public var muted: Color
        /// Axis labels, empty values.
        public var faint: Color
        /// The empty part of a bar, ring or meter.
        public var track: Color
        /// Chart grid lines.
        public var grid: Color
        /// Hover and "current" wash.
        public var highlight: Color
        /// Neutral fill (idle ticks, inactive marks).
        public var dim: Color
        /// Text drawn on an accent or status fill.
        public var onAccent: Color
        public var ok: Color
        public var info: Color
        public var warn: Color
        public var crit: Color
        /// The one accent a chart may use for its data.
        public var accent: Color
        /// Series colours for charts with several series: the accent, then neutral steps.
        public var palette: [Color]

        public init(background: Color, card: Color, border: Color, text: Color, strong: Color, muted: Color,
                    faint: Color, track: Color, grid: Color, highlight: Color, dim: Color, onAccent: Color,
                    ok: Color, info: Color, warn: Color, crit: Color, accent: Color, palette: [Color]) {
            self.background = background
            self.card = card
            self.border = border
            self.text = text
            self.strong = strong
            self.muted = muted
            self.faint = faint
            self.track = track
            self.grid = grid
            self.highlight = highlight
            self.dim = dim
            self.onAccent = onAccent
            self.ok = ok
            self.info = info
            self.warn = warn
            self.crit = crit
            self.accent = accent
            self.palette = palette.isEmpty ? [accent] : palette
        }

        /// The series colour at `index`, wrapping round the palette, or `custom` when given.
        public func series(_ custom: Color? = nil, index: Int = 0, opacity: Double = 1) -> Color {
            let base = custom ?? palette[((index % palette.count) + palette.count) % palette.count]
            return opacity >= 1 ? base : base.opacity(opacity)
        }
    }

    // MARK: Shape, space, type, motion

    /// Corner radii as multipliers of `u`.
    public struct Radii: Sendable {
        public var tick: CGFloat = 0.08
        public var bar: CGFloat = 0.45
        public var row: CGFloat = 0.5
        public var panel: CGFloat = 0.8
        public init() {}
    }

    /// Spacing as multipliers of `u`.
    public struct Spacing: Sendable {
        public var hair: CGFloat = 0.2
        public var tight: CGFloat = 0.35
        public var small: CGFloat = 0.5
        public var row: CGFloat = 0.42
        public var gap: CGFloat = 0.9
        public var padX: CGFloat = 0.9
        public var padY: CGFloat = 0.8
        public var cardPad: CGFloat = 1.2
        public var loose: CGFloat = 1.4
        public init() {}
    }

    /// Point sizes as multipliers of `u`, and the floor for small text.
    public struct Typography: Sendable {
        public var caption: CGFloat = 0.82
        public var minCaption: CGFloat = 11
        public var label: CGFloat = 0.92
        public var body: CGFloat = 1
        public var title: CGFloat = 1.2
        public var value: CGFloat = 1.8
        public var headline: CGFloat = 2.0
        public var big: CGFloat = 2.6
        public var display: CGFloat = 2.6
        public init() {}
    }

    /// The curves every widget moves with: one calm ease-out for entering,
    /// a shorter one for settling on a new value, a quick one for hover, a spring for pins.
    public struct Motion: Sendable {
        public var enterDuration: Double = 0.72
        public var settleDuration: Double = 0.46
        public var quickDuration: Double = 0.16
        public init() {}

        public func enter(_ duration: Double? = nil) -> Animation {
            .timingCurve(0.22, 1, 0.36, 1, duration: duration ?? enterDuration)
        }
        public var settle: Animation { .timingCurve(0.22, 1, 0.36, 1, duration: settleDuration) }
        public var quick: Animation { .timingCurve(0.22, 1, 0.36, 1, duration: quickDuration) }
        public var spring: Animation { .spring(response: 0.42, dampingFraction: 0.82) }
    }
}

// MARK: - Fonts

extension PainelTheme {
    /// Small muted text: captions, column heads, notes. Never under `minCaption`.
    public func caption(_ u: CGFloat) -> CGFloat { max(type.minCaption, u * type.caption) }

    public func font(_ u: CGFloat, _ size: CGFloat, _ weight: Font.Weight = .regular) -> Font {
        .system(size: u * size, weight: weight)
    }

    /// Tabular digits, so columns of numbers line up and values don't jitter as they change.
    public func number(_ u: CGFloat, _ size: CGFloat, _ weight: Font.Weight = .regular) -> Font {
        .system(size: u * size, weight: weight).monospacedDigit()
    }

    public func captionFont(_ u: CGFloat, _ weight: Font.Weight = .regular) -> Font {
        .system(size: caption(u), weight: weight).monospacedDigit()
    }
}

// MARK: - Built-in themes

extension PainelTheme {
    /// The observability panel: near-black page, #111 cards with a hairline,
    /// grey text, colour only for status and one cool accent.
    public static let dark = PainelTheme(
        name: "dark",
        colors: Colors(
            background: Color(hex: 0x0A0A0B), card: Color(hex: 0x111113), border: Color(hex: 0x1F1F23),
            text: Color(hex: 0xC9C9CF), strong: Color(hex: 0xE4E4E7), muted: Color(hex: 0x8B8B94),
            faint: Color(hex: 0x5C5C64), track: Color.white.opacity(0.07), grid: Color.white.opacity(0.05),
            highlight: Color.white.opacity(0.045), dim: Color(hex: 0x2A2A30), onAccent: Color(hex: 0x0A0A0B),
            ok: Color(hex: 0x8B8B94), info: Color(hex: 0x7AA7E8), warn: Color(hex: 0xE5B567), crit: Color(hex: 0xF87171),
            accent: Color(hex: 0x7AA7E8),
            palette: [0x7AA7E8, 0xA1A1AA, 0x71717A, 0x52525B, 0x3F3F46, 0xD4D4D8].map { Color(hex: $0) }),
        cardShadow: false)

    /// The same language on a light page: zinc greys, white cards with a hairline.
    public static let light = PainelTheme(
        name: "light",
        colors: Colors(
            background: Color(hex: 0xF4F4F5), card: Color(hex: 0xFFFFFF), border: Color(hex: 0xE4E4E7),
            text: Color(hex: 0x3F3F46), strong: Color(hex: 0x18181B), muted: Color(hex: 0x71717A),
            faint: Color(hex: 0xA1A1AA), track: Color.black.opacity(0.06), grid: Color.black.opacity(0.06),
            highlight: Color.black.opacity(0.035), dim: Color(hex: 0xD4D4D8), onAccent: .white,
            ok: Color(hex: 0x71717A), info: Color(hex: 0x2563EB), warn: Color(hex: 0xC2780C), crit: Color(hex: 0xDC2626),
            accent: Color(hex: 0x2563EB),
            palette: [0x2563EB, 0x52525B, 0x8E8E96, 0xB4B4BB, 0x3F3F46, 0xD4D4D8].map { Color(hex: $0) }),
        cardShadow: true)

    public static func standard(_ scheme: ColorScheme) -> PainelTheme { scheme == .dark ? .dark : .light }
}

extension Color {
    /// A colour from a 0xRRGGBB literal.
    public init(hex: UInt32, opacity: Double = 1) {
        self.init(.sRGB, red: Double((hex >> 16) & 0xFF) / 255, green: Double((hex >> 8) & 0xFF) / 255,
                  blue: Double(hex & 0xFF) / 255, opacity: opacity)
    }
}

// MARK: - Strings

/// The few words the widgets write on their own. Portuguese by default; pass
/// `.english` or your own through `.painelStrings(_:)`.
public struct PainelStrings: Sendable {
    public var ok = "Normal"
    public var info = "Informação"
    public var warn = "Instável"
    public var crit = "Fora do ar"
    public var pending = "Sem dados"
    public var less = "Menos"
    public var more = "Mais"
    public var noData = "—"
    public var days = "dias"
    public var day = "dia"
    public var withIncident = "com incidente"
    public var lastDays = "últimos"
    public var source = "fonte"
    public var failed = "falhou"
    public var ofGoal = "da meta"
    public var checkedAgo: @Sendable (Int) -> String = { "verificado há \($0) s" }
    public var maximum = "máx"
    public var minimum = "mín"
    public var latest = "último"
    public var filter = "Filtrar"
    /// The log viewer's count: lines shown, then all lines.
    public var linesShown: @Sendable (Int, Int) -> String = { "\($0) de \($1) linhas" }
    public var on = "Ligado"
    public var off = "Desligado"
    public var today = "hoje"
    public var yesterday = "ontem"
    public var daysAgo: @Sendable (Int) -> String = { "há \($0) dias" }
    public var nothingYet = "Nada ainda."
    /// Joins a change to its window: "0,21 (29,2%) em 59m".
    public var during = "em"
    public var now = "agora"

    public init() {}

    public static let portuguese = PainelStrings()

    public static let english: PainelStrings = {
        var s = PainelStrings()
        s.ok = "Normal"; s.info = "Info"; s.warn = "Degraded"; s.crit = "Down"; s.pending = "No data"
        s.less = "Less"; s.more = "More"; s.days = "days"; s.day = "day"; s.withIncident = "with incidents"
        s.lastDays = "last"; s.source = "source"; s.failed = "failed"; s.ofGoal = "of goal"
        s.checkedAgo = { "checked \($0) s ago" }
        s.maximum = "max"; s.minimum = "min"; s.latest = "last"; s.filter = "Filter"
        s.linesShown = { "\($0) of \($1) lines" }
        s.on = "On"; s.off = "Off"; s.today = "today"; s.yesterday = "yesterday"
        s.daysAgo = { $0 == 1 ? "1 day ago" : "\($0) days ago" }
        s.nothingYet = "Nothing yet."; s.during = "in"; s.now = "now"
        return s
    }()
}

// MARK: - Environment

private struct ThemeKey: EnvironmentKey { static let defaultValue: PainelTheme? = nil }
private struct UnitKey: EnvironmentKey { static let defaultValue: CGFloat = 14 }
private struct StringsKey: EnvironmentKey { static let defaultValue = PainelStrings.portuguese }
private struct StillKey: EnvironmentKey { static let defaultValue = false }
private struct LocaleKey: EnvironmentKey { static let defaultValue = PainelFormat.brazil }

extension EnvironmentValues {
    /// A theme set by the host; without one, widgets follow the colour scheme.
    public var painelTheme: PainelTheme? {
        get { self[ThemeKey.self] }
        set { self[ThemeKey.self] = newValue }
    }
    /// The base unit every size is a multiple of. 14 by default.
    public var painelUnit: CGFloat {
        get { self[UnitKey.self] }
        set { self[UnitKey.self] = newValue }
    }
    public var painelStrings: PainelStrings {
        get { self[StringsKey.self] }
        set { self[StringsKey.self] = newValue }
    }
    /// The locale numbers are written in when the caller passes no format. Brazilian Portuguese by default.
    public var painelLocale: Locale {
        get { self[LocaleKey.self] }
        set { self[LocaleKey.self] = newValue }
    }
    /// Draws every widget in its final state with no motion (offscreen snapshots, tests).
    public var painelStill: Bool {
        get { self[StillKey.self] }
        set { self[StillKey.self] = newValue }
    }
}

extension View {
    public func painelTheme(_ theme: PainelTheme?) -> some View { environment(\.painelTheme, theme) }
    public func painelUnit(_ u: CGFloat) -> some View { environment(\.painelUnit, u) }
    public func painelStrings(_ strings: PainelStrings) -> some View { environment(\.painelStrings, strings) }
    public func painelStill(_ still: Bool = true) -> some View { environment(\.painelStill, still) }
    public func painelLocale(_ locale: Locale) -> some View { environment(\.painelLocale, locale) }
}

/// Reads the theme the way every widget does: the host's, else the one for the colour scheme.
@MainActor
@propertyWrapper
public struct Themed: DynamicProperty {
    @Environment(\.painelTheme) private var custom
    @Environment(\.colorScheme) private var scheme
    public init() {}
    public var wrappedValue: PainelTheme { custom ?? .standard(scheme) }
}
