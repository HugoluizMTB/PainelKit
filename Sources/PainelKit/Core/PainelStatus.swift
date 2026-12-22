import SwiftUI

/// How healthy something is, worst last. `unknown` is a probe or source that
/// has not answered yet.
public enum PainelStatus: Int, Comparable, Sendable, CaseIterable {
    case unknown, ok, info, warn, crit

    public static func < (a: Self, b: Self) -> Bool { a.rawValue < b.rawValue }

    public func color(_ theme: PainelTheme) -> Color {
        switch self {
        case .crit: theme.colors.crit
        case .warn: theme.colors.warn
        case .info: theme.colors.info
        case .ok: theme.colors.ok
        case .unknown: theme.colors.muted
        }
    }

    /// The SF Symbol drawn for the status.
    public var icon: String {
        switch self {
        case .crit: "exclamationmark.octagon"
        case .warn: "exclamationmark.triangle"
        case .info: "wrench.adjustable"
        case .ok: "checkmark.circle"
        case .unknown: "circle.dashed"
        }
    }

    /// Problems read a touch heavier.
    public var weight: Font.Weight { self >= .warn ? .medium : .regular }

    /// Is this a problem worth colouring?
    public var isProblem: Bool { self >= .warn }

    public func label(_ strings: PainelStrings) -> String {
        switch self {
        case .crit: strings.crit
        case .warn: strings.warn
        case .info: strings.info
        case .ok: strings.ok
        case .unknown: strings.pending
        }
    }

    /// The worst of a set, or `.ok` for none.
    public static func worst<S: Sequence>(_ all: S) -> PainelStatus where S.Element == PainelStatus {
        all.max() ?? .ok
    }
}
