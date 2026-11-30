import Foundation

/// A daily window expressed in local wall-clock minutes. `end <= start` means the window wraps
/// past midnight (night shifts). `start == end` is treated as "all day".
public struct WorkingHours: Hashable, Codable, Sendable {
    public var startMinute: Int
    public var endMinute: Int

    /// - Parameters:
    ///   - startMinute: 0...1439
    ///   - endMinute: 0...1440 (1440 = midnight at the end of the day)
    public init(startMinute: Int, endMinute: Int) {
        self.startMinute = min(max(startMinute, 0), 1439)
        self.endMinute = min(max(endMinute, 0), 1440)
    }

    public init(start: LocalTime, end: LocalTime) {
        self.init(startMinute: start.minuteOfDay, endMinute: end.minuteOfDay)
    }

    /// 09:00–18:00, the app default.
    public static let standard = WorkingHours(startMinute: 9 * 60, endMinute: 18 * 60)
    /// 07:00–23:00: when people are reasonably reachable outside work.
    public static let awake = WorkingHours(startMinute: 7 * 60, endMinute: 23 * 60)

    public var start: LocalTime { LocalTime(hour: startMinute / 60, minute: startMinute % 60) }
    public var end: LocalTime { LocalTime(hour: (endMinute / 60) % 24, minute: endMinute % 60) }

    public var wrapsMidnight: Bool { endMinute < startMinute }

    public var durationMinutes: Int {
        if startMinute == endMinute { return 1440 }
        return wrapsMidnight ? 1440 - startMinute + endMinute : endMinute - startMinute
    }

    public func contains(minuteOfDay m: Int) -> Bool {
        if startMinute == endMinute { return true }
        if wrapsMidnight { return m >= startMinute || m < endMinute }
        return m >= startMinute && m < endMinute
    }

    public func contains(_ time: LocalTime) -> Bool { contains(minuteOfDay: time.minuteOfDay) }
}

/// Days of the week on which working hours apply.
public struct Weekdays: OptionSet, Hashable, Codable, Sendable {
    public let rawValue: Int
    public init(rawValue: Int) { self.rawValue = rawValue }

    public static let sunday = Weekdays(rawValue: 1 << 0)
    public static let monday = Weekdays(rawValue: 1 << 1)
    public static let tuesday = Weekdays(rawValue: 1 << 2)
    public static let wednesday = Weekdays(rawValue: 1 << 3)
    public static let thursday = Weekdays(rawValue: 1 << 4)
    public static let friday = Weekdays(rawValue: 1 << 5)
    public static let saturday = Weekdays(rawValue: 1 << 6)

    public static let mondayToFriday: Weekdays = [.monday, .tuesday, .wednesday, .thursday, .friday]
    public static let sundayToThursday: Weekdays = [.sunday, .monday, .tuesday, .wednesday, .thursday]
    public static let all: Weekdays = [.mondayToFriday, .saturday, .sunday]

    /// `weekday` uses `Calendar` numbering: 1 = Sunday … 7 = Saturday.
    public init(weekday: Int) {
        self.init(rawValue: 1 << ((weekday - 1) % 7))
    }

    public func contains(weekday: Int) -> Bool {
        guard (1...7).contains(weekday) else { return false }
        return contains(Weekdays(weekday: weekday))
    }
}
