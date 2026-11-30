import Foundation

/// A wall-clock time (hour and minute) in some time zone.
public struct LocalTime: Hashable, Comparable, Sendable, CustomStringConvertible {
    public var hour: Int
    public var minute: Int

    public init(hour: Int, minute: Int) {
        self.hour = hour
        self.minute = minute
    }

    /// Minutes elapsed since local midnight (0...1439).
    public var minuteOfDay: Int { hour * 60 + minute }

    public static func < (lhs: LocalTime, rhs: LocalTime) -> Bool { lhs.minuteOfDay < rhs.minuteOfDay }

    public var description: String {
        String(format: "%02d:%02d", hour, minute)
    }
}

/// A calendar date (no time, no zone) used to compare "which day is it" between zones.
public struct LocalDay: Hashable, Comparable, Sendable, CustomStringConvertible {
    public var year: Int
    public var month: Int
    public var day: Int

    public init(year: Int, month: Int, day: Int) {
        self.year = year
        self.month = month
        self.day = day
    }

    /// Days since 1970-01-01 in the proleptic Gregorian calendar (civil-from-days algorithm),
    /// independent of any time zone.
    public var ordinal: Int {
        let y = month <= 2 ? year - 1 : year
        let era = (y >= 0 ? y : y - 399) / 400
        let yoe = y - era * 400
        let mp = (month + 9) % 12
        let doy = (153 * mp + 2) / 5 + day - 1
        let doe = yoe * 365 + yoe / 4 - yoe / 100 + doy
        return era * 146_097 + doe - 719_468
    }

    public static func < (lhs: LocalDay, rhs: LocalDay) -> Bool { lhs.ordinal < rhs.ordinal }

    public var description: String {
        String(format: "%04d-%02d-%02d", year, month, day)
    }
}

/// All time zone arithmetic used by the app. Every conversion goes through Foundation's
/// `TimeZone` / `Calendar` backed by the system IANA database: no offset is ever hard-coded,
/// so daylight-saving rules and tz database updates are picked up automatically.
public enum ZoneMath {
    /// A Gregorian calendar pinned to `timeZone`. Locale-independent on purpose.
    public static func calendar(for timeZone: TimeZone) -> Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        calendar.locale = Locale(identifier: "en_US_POSIX")
        calendar.firstWeekday = 2
        return calendar
    }

    /// Wall-clock time at `date` in `timeZone`.
    public static func localTime(at date: Date, in timeZone: TimeZone) -> LocalTime {
        let c = calendar(for: timeZone).dateComponents([.hour, .minute], from: date)
        return LocalTime(hour: c.hour ?? 0, minute: c.minute ?? 0)
    }

    /// Calendar day at `date` in `timeZone`.
    public static func localDay(at date: Date, in timeZone: TimeZone) -> LocalDay {
        let c = calendar(for: timeZone).dateComponents([.year, .month, .day], from: date)
        return LocalDay(year: c.year ?? 1970, month: c.month ?? 1, day: c.day ?? 1)
    }

    /// Weekday at `date` in `timeZone` (1 = Sunday … 7 = Saturday, like `Calendar`).
    public static func weekday(at date: Date, in timeZone: TimeZone) -> Int {
        calendar(for: timeZone).component(.weekday, from: date)
    }

    /// Offset from UTC in seconds at `date` (DST included).
    public static func utcOffset(at date: Date, in timeZone: TimeZone) -> Int {
        timeZone.secondsFromGMT(for: date)
    }

    /// Offset of `timeZone` relative to `reference` at `date`, in seconds.
    /// Example: Asia/Kolkata relative to Europe/Paris in winter = +16 200 (+4:30).
    public static func offset(of timeZone: TimeZone, relativeTo reference: TimeZone, at date: Date) -> Int {
        timeZone.secondsFromGMT(for: date) - reference.secondsFromGMT(for: date)
    }

    /// How many calendar days `timeZone` is ahead of (positive) or behind (negative) `reference`
    /// at `date`. Used for the "tomorrow / yesterday" markers.
    public static func dayOffset(of timeZone: TimeZone, relativeTo reference: TimeZone, at date: Date) -> Int {
        localDay(at: date, in: timeZone).ordinal - localDay(at: date, in: reference).ordinal
    }

    /// The instant at which the local day containing `date` starts in `timeZone`.
    /// Not always 00:00 (some zones switch DST at midnight).
    public static func startOfDay(containing date: Date, in timeZone: TimeZone) -> Date {
        calendar(for: timeZone).startOfDay(for: date)
    }

    /// Start of the local day that follows the one containing `date`.
    public static func startOfNextDay(after date: Date, in timeZone: TimeZone) -> Date {
        let cal = calendar(for: timeZone)
        let start = cal.startOfDay(for: date)
        // Noon is never skipped by DST transitions, so stepping via noon is robust.
        let noon = cal.date(byAdding: .hour, value: 12, to: start) ?? start.addingTimeInterval(12 * 3600)
        let nextNoon = cal.date(byAdding: .day, value: 1, to: noon) ?? noon.addingTimeInterval(86_400)
        return cal.startOfDay(for: nextNoon)
    }

    /// Real length of the local day containing `date` (23 h, 24 h or 25 h around DST changes).
    public static func lengthOfDay(containing date: Date, in timeZone: TimeZone) -> TimeInterval {
        startOfNextDay(after: date, in: timeZone).timeIntervalSince(startOfDay(containing: date, in: timeZone))
    }

    /// Builds an instant from a wall-clock date in `timeZone`. Nonexistent wall times (inside a
    /// spring-forward gap) are resolved by Foundation to the next valid instant.
    public static func date(
        year: Int, month: Int, day: Int, hour: Int = 0, minute: Int = 0, in timeZone: TimeZone
    ) -> Date? {
        var c = DateComponents()
        c.year = year
        c.month = month
        c.day = day
        c.hour = hour
        c.minute = minute
        return calendar(for: timeZone).date(from: c)
    }

    /// Next daylight-saving transition strictly after `date`, if the zone observes DST.
    public static func nextTransition(after date: Date, in timeZone: TimeZone) -> Date? {
        timeZone.nextDaylightSavingTimeTransition(after: date)
    }

    public static func isDaylightSavingTime(at date: Date, in timeZone: TimeZone) -> Bool {
        timeZone.isDaylightSavingTime(for: date)
    }
}

public extension TimeZone {
    /// A `TimeZone` for a stored IANA identifier, falling back to GMT for unknown identifiers
    /// (e.g. data synced from a device with a newer tz database).
    static func resolving(_ identifier: String) -> TimeZone {
        TimeZone(identifier: identifier) ?? TimeZone(secondsFromGMT: 0)!
    }
}
