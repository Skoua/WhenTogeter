import Foundation

/// 12- or 24-hour clock.
public enum ClockStyle: String, Codable, Sendable, CaseIterable {
    case twentyFourHour
    case twelveHour
}

/// Locale-independent time strings, used for copied text and in the widgets' fixed layouts.
/// (On screen the app prefers Foundation's localized `FormatStyle`.)
public enum ClockFormatting {
    /// "15:00" or "3:00 PM".
    public static func string(_ time: LocalTime, style: ClockStyle) -> String {
        switch style {
        case .twentyFourHour:
            return time.description
        case .twelveHour:
            let h = time.hour % 12 == 0 ? 12 : time.hour % 12
            return "\(h):" + String(format: "%02d", time.minute) + (time.hour < 12 ? " AM" : " PM")
        }
    }

    /// Short hour label for timeline cells: "15" / "3p" — with minutes when not on the hour.
    public static func hourLabel(_ time: LocalTime, style: ClockStyle) -> String {
        switch style {
        case .twentyFourHour:
            return time.minute == 0 ? String(time.hour) : time.description
        case .twelveHour:
            let h = time.hour % 12 == 0 ? 12 : time.hour % 12
            let suffix = time.hour < 12 ? "a" : "p"
            return time.minute == 0 ? "\(h)\(suffix)" : "\(h):" + String(format: "%02d", time.minute) + suffix
        }
    }
}

/// Builds the text copied by "Proposer un créneau":
/// "15:00 Paris / 09:00 New York / 18:30 Mumbai".
public enum SlotText {
    /// - Parameters:
    ///   - start: meeting start.
    ///   - end: optional meeting end; when present each place shows "15:00–16:00".
    ///   - places: rows, the first one being the reference for day markers.
    ///   - style: 12/24 h.
    /// Places whose local date differs from the first place get a "(+1)" / "(−1)" marker.
    public static func line(start: Date, end: Date? = nil, places: [Place], style: ClockStyle) -> String {
        guard let reference = places.first?.timeZone else { return "" }
        return places.map { place in
            let tz = place.timeZone
            var time = ClockFormatting.string(ZoneMath.localTime(at: start, in: tz), style: style)
            if let end {
                time += "–" + ClockFormatting.string(ZoneMath.localTime(at: end, in: tz), style: style)
            }
            let offset = ZoneMath.dayOffset(of: tz, relativeTo: reference, at: start)
            let marker = offset == 0 ? "" : " (" + (offset > 0 ? "+" : OffsetText.minus) + "\(abs(offset)))"
            return "\(time) \(place.cityName)\(marker)"
        }.joined(separator: " / ")
    }
}
