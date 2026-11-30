import Foundation

/// Snapping of instants to the timeline grid.
///
/// Every real-world UTC offset in use today is a multiple of 15 minutes (including +5:45
/// Kathmandu and +12:45 Chatham), so snapping the *absolute* instant to multiples of 15 min
/// lands on a quarter hour in every zone simultaneously.
public enum TimeSnapping {
    public static let quarterHour: TimeInterval = 15 * 60

    public static func floor(_ date: Date, step: TimeInterval = quarterHour) -> Date {
        let t = date.timeIntervalSince1970
        return Date(timeIntervalSince1970: (t / step).rounded(.down) * step)
    }

    public static func round(_ date: Date, step: TimeInterval = quarterHour) -> Date {
        let t = date.timeIntervalSince1970
        return Date(timeIntervalSince1970: (t / step).rounded(.toNearestOrAwayFromZero) * step)
    }

    public static func ceil(_ date: Date, step: TimeInterval = quarterHour) -> Date {
        let t = date.timeIntervalSince1970
        return Date(timeIntervalSince1970: (t / step).rounded(.up) * step)
    }

    /// Converts a horizontal drag distance into a number of whole steps.
    /// - Parameters:
    ///   - translation: drag distance in points (positive = finger moved right = earlier time).
    ///   - pointsPerHour: horizontal scale of the timeline.
    public static func steps(forTranslation translation: Double, pointsPerHour: Double, step: TimeInterval = quarterHour) -> Int {
        guard pointsPerHour > 0 else { return 0 }
        let seconds = -translation / pointsPerHour * 3600
        return Int((seconds / step).rounded(.toNearestOrAwayFromZero))
    }

    /// Clamps `date` within `range`.
    public static func clamp(_ date: Date, to range: ClosedRange<Date>) -> Date {
        min(max(date, range.lowerBound), range.upperBound)
    }
}
