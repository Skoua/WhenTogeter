import Foundation

/// Compact, locale-neutral rendering of UTC offsets ("+5:30", "−3", "0").
public enum OffsetText {
    /// Typographic minus sign (U+2212), aligned with "+" in proportional fonts.
    public static let minus = "\u{2212}"

    /// "+5:30", "−9", "+5:45", "0".
    public static func compact(seconds: Int) -> String {
        if seconds == 0 { return "0" }
        let sign = seconds > 0 ? "+" : minus
        let total = abs(seconds) / 60
        let h = total / 60
        let m = total % 60
        return m == 0 ? "\(sign)\(h)" : "\(sign)\(h):" + String(format: "%02d", m)
    }

    /// "UTC+5:30", "UTC−3", "UTC".
    public static func utc(seconds: Int) -> String {
        seconds == 0 ? "UTC" : "UTC" + compact(seconds: seconds)
    }
}
