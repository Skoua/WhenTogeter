import Foundation
@testable import TimeCore

let utcZone = TimeZone(identifier: "UTC")!

func tz(_ id: String) -> TimeZone {
    guard let zone = TimeZone(identifier: id) else { fatalError("Unknown zone \(id)") }
    return zone
}

/// Instant from a UTC wall-clock time.
func utc(_ y: Int, _ mo: Int, _ d: Int, _ h: Int = 0, _ mi: Int = 0) -> Date {
    ZoneMath.date(year: y, month: mo, day: d, hour: h, minute: mi, in: utcZone)!
}

/// Instant from a wall-clock time in `zone`.
func local(_ zone: String, _ y: Int, _ mo: Int, _ d: Int, _ h: Int = 0, _ mi: Int = 0) -> Date {
    ZoneMath.date(year: y, month: mo, day: d, hour: h, minute: mi, in: tz(zone))!
}

func place(_ name: String, _ zone: String, hours: WorkingHours = .standard, days: Weekdays = .mondayToFriday) -> Place {
    Place(name: name, timeZoneIdentifier: zone, workingHours: hours, workdays: days)
}

let hour: TimeInterval = 3600
