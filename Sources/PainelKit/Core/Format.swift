import Foundation

/// Number and time formats the widgets use. Brazilian Portuguese by default
/// (decimal comma, dot thousands); pass another locale where it matters.
public enum PainelFormat {
    public static let brazil = Locale(identifier: "pt_BR")

    /// A short number for a label: 1,2 mil / 3,4 mi, or two decimals under ten.
    public static func compact(_ value: Double) -> String { compact(value, locale: brazil) }

    public static func compact(_ value: Double, locale: Locale) -> String {
        if abs(value) >= 10_000 {
            return value.formatted(.number.notation(.compactName).precision(.fractionLength(0...1)).locale(locale))
        }
        if value.rounded() != value {
            return value.formatted(.number.precision(.fractionLength(abs(value) < 10 ? 2 : 1)).locale(locale))
        }
        return value.formatted(.number.precision(.fractionLength(0)).locale(locale))
    }

    /// Whole number with thousands grouping: 12.480.
    public static func grouped(_ value: Double, locale: Locale = brazil) -> String {
        value.formatted(.number.precision(.fractionLength(0)).locale(locale))
    }

    /// Fixed decimals: 7,4.
    public static func decimal(_ value: Double, _ digits: Int = 1, locale: Locale = brazil) -> String {
        value.formatted(.number.precision(.fractionLength(digits)).grouping(.never).locale(locale))
    }

    /// Hours and minutes, compact: 7h32, or 45 min under an hour.
    public static func hoursMinutes(seconds: Int) -> String {
        let s = max(0, seconds)
        return s >= 3600 ? "\(s / 3600)h" + String(format: "%02d", (s % 3600) / 60) : "\(s / 60) min"
    }

    /// Latency: 240 ms, or 1,2 s from a second up.
    public static func ms(_ value: Double?, locale: Locale = brazil) -> String {
        guard let value else { return "—" }
        return value >= 1000 ? decimal(value / 1000, 1, locale: locale) + " s" : "\(Int(value.rounded())) ms"
    }

    /// Percent: 99,92% under 100 with two decimals when close to it, 12% from ten up, 4,1% under.
    public static func percent(_ value: Double?, locale: Locale = brazil) -> String {
        guard let value else { return "—" }
        if value >= 99 && value < 100 { return decimal(value, 2, locale: locale) + "%" }
        return (value >= 10 ? "\(Int(value.rounded()))" : decimal(value, 1, locale: locale)) + "%"
    }

    /// Relative age: agora, 12 min, 3 h, 2 d.
    public static func age(_ seconds: TimeInterval, now: String = "agora") -> String {
        let m = max(0, Int((seconds / 60).rounded()))
        return m < 1 ? now : m < 60 ? "\(m) min" : m < 1440 ? "\(Int((Double(m) / 60).rounded())) h" : "\(Int((Double(m) / 1440).rounded())) d"
    }

    /// 24-hour clock: 07:45.
    public static func clock(_ date: Date, calendar: Calendar = .current) -> String {
        let c = calendar.dateComponents([.hour, .minute], from: date)
        return String(format: "%02d:%02d", c.hour ?? 0, c.minute ?? 0)
    }
}
