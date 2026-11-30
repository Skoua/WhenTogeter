import Foundation
import TimeCore

/// Localized date strings in a given time zone (time strings come from `ClockFormatting`
/// so that the 12/24 h setting is honoured everywhere, including widgets).
enum Formatting {
    static func time(_ date: Date, in timeZone: TimeZone, style: ClockStyle) -> String {
        ClockFormatting.string(ZoneMath.localTime(at: date, in: timeZone), style: style)
    }

    /// "Tue 1 Dec" / "mar. 1 déc."
    static func shortDate(_ date: Date, in timeZone: TimeZone) -> String {
        var style = Date.FormatStyle.dateTime.weekday(.abbreviated).day().month(.abbreviated)
        style.timeZone = timeZone
        return date.formatted(style)
    }

    /// "Tuesday 1 December 2026"
    static func longDate(_ date: Date, in timeZone: TimeZone) -> String {
        var style = Date.FormatStyle.dateTime.weekday(.wide).day().month(.wide).year()
        style.timeZone = timeZone
        return date.formatted(style)
    }

    /// "1 Dec" for day separators in the timeline.
    static func dayMonth(_ date: Date, in timeZone: TimeZone) -> String {
        var style = Date.FormatStyle.dateTime.day().month(.abbreviated)
        style.timeZone = timeZone
        return date.formatted(style)
    }

    /// Relative offset shown under each place ("+4:30 h"), or the UTC offset for the reference row.
    static func offset(of place: Place, reference: Place?, at date: Date) -> String {
        guard let reference, reference.id != place.id else {
            return OffsetText.utc(seconds: ZoneMath.utcOffset(at: date, in: place.timeZone))
        }
        let seconds = ZoneMath.offset(of: place.timeZone, relativeTo: reference.timeZone, at: date)
        return seconds == 0 ? "±0 h" : OffsetText.compact(seconds: seconds) + " h"
    }

    /// Localized country name.
    static func country(_ code: String) -> String {
        guard !code.isEmpty else { return "" }
        return Locale.current.localizedString(forRegionCode: code) ?? code
    }
}
