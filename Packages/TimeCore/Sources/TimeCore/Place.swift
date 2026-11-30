import Foundation

/// A row of the timeline: a named location bound to an IANA time zone, with its working hours.
/// This is the pure value type used by all calculations; persistence lives in the app.
public struct Place: Identifiable, Hashable, Codable, Sendable {
    public var id: UUID
    /// Display name (custom label such as "Maman à Sydney", or the city name).
    public var name: String
    /// City name, kept separately from the custom label (used in copied text and share links).
    public var cityName: String
    public var timeZoneIdentifier: String
    public var countryCode: String
    public var workingHours: WorkingHours
    public var workdays: Weekdays

    public init(
        id: UUID = UUID(),
        name: String,
        cityName: String? = nil,
        timeZoneIdentifier: String,
        countryCode: String = "",
        workingHours: WorkingHours = .standard,
        workdays: Weekdays = .mondayToFriday
    ) {
        self.id = id
        self.name = name
        self.cityName = cityName ?? name
        self.timeZoneIdentifier = timeZoneIdentifier
        self.countryCode = countryCode
        self.workingHours = workingHours
        self.workdays = workdays
    }

    public var timeZone: TimeZone { .resolving(timeZoneIdentifier) }

    public func localTime(at date: Date) -> LocalTime { ZoneMath.localTime(at: date, in: timeZone) }

    /// True when `date` falls inside working hours on a working day (local time).
    public func isWorking(at date: Date) -> Bool {
        let tz = timeZone
        let time = ZoneMath.localTime(at: date, in: tz)
        guard workingHours.contains(time) else { return false }
        // For windows that wrap midnight, the shift belongs to the day it started on.
        var day = date
        if workingHours.wrapsMidnight && time.minuteOfDay < workingHours.endMinute {
            day = date.addingTimeInterval(-Double(time.minuteOfDay + 1) * 60)
        }
        return workdays.contains(weekday: ZoneMath.weekday(at: day, in: tz))
    }

    public func isAwake(at date: Date, awakeHours: WorkingHours = .awake) -> Bool {
        awakeHours.contains(localTime(at: date))
    }

    public func status(at date: Date, awakeHours: WorkingHours = .awake) -> PlaceStatus {
        if isWorking(at: date) { return .working }
        if isAwake(at: date, awakeHours: awakeHours) { return .awake }
        return .asleep
    }
}

/// Availability of a person at a given instant.
public enum PlaceStatus: Int, Hashable, Codable, Sendable, Comparable {
    case asleep = 0
    case awake = 1
    case working = 2

    public static func < (lhs: PlaceStatus, rhs: PlaceStatus) -> Bool { lhs.rawValue < rhs.rawValue }
}

/// Coarse period of the local day, used for day/night colouring.
public enum DayPhase: String, Hashable, Codable, Sendable, CaseIterable {
    case night      // 22:00–06:00
    case twilight   // 06:00–08:00 and 18:00–22:00
    case day        // 08:00–18:00

    public init(hour: Int) {
        switch hour {
        case 8..<18: self = .day
        case 6..<8, 18..<22: self = .twilight
        default: self = .night
        }
    }

    public init(at date: Date, in timeZone: TimeZone) {
        self.init(hour: ZoneMath.localTime(at: date, in: timeZone).hour)
    }
}
