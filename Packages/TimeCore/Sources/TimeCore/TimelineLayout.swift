import Foundation

/// One hour cell of a timeline row, in the row's own time zone.
public struct HourCell: Hashable, Sendable {
    public var start: Date
    public var end: Date
    /// Local wall-clock time at `start` (minute is 0 except around exotic DST shifts).
    public var localStart: LocalTime
    public var day: LocalDay
    /// First cell of a new local calendar day (local midnight, or 01:00 when midnight is skipped).
    public var isStartOfDay: Bool
    public var phase: DayPhase

    public var duration: TimeInterval { end.timeIntervalSince(start) }
}

public enum TimelineLayout {
    /// Hour cells covering `[from, to)` in `timeZone`. Boundaries follow local wall-clock hours,
    /// so a 23-hour DST day yields 23 cells and a 25-hour day yields 25.
    public static func hourCells(in timeZone: TimeZone, from: Date, to: Date) -> [HourCell] {
        guard to > from else { return [] }
        let cal = ZoneMath.calendar(for: timeZone)

        func local(_ d: Date) -> (LocalTime, LocalDay) {
            let c = cal.dateComponents([.year, .month, .day, .hour, .minute, .second], from: d)
            return (
                LocalTime(hour: c.hour ?? 0, minute: c.minute ?? 0),
                LocalDay(year: c.year ?? 1970, month: c.month ?? 1, day: c.day ?? 1)
            )
        }

        // Align the first boundary on the local hour at or before `from`.
        let first: Date = {
            let whole = Date(timeIntervalSince1970: from.timeIntervalSince1970.rounded(.down))
            let c = cal.dateComponents([.minute, .second], from: whole)
            return whole.addingTimeInterval(-Double((c.minute ?? 0) * 60 + (c.second ?? 0)))
        }()

        var cells: [HourCell] = []
        var cursor = first
        var previousDay: LocalDay? = {
            let (_, d) = local(first.addingTimeInterval(-1))
            return d
        }()
        var guardCount = 0
        while cursor < to && guardCount < 24 * 400 {
            guardCount += 1
            var next = cursor.addingTimeInterval(3600)
            let (nextTime, _) = local(next)
            if nextTime.minute != 0 {
                // Half-hour DST shifts (e.g. Australia/Lord_Howe): realign on a local hour,
                // backwards if that lands on an hour, otherwise forwards.
                let back = next.addingTimeInterval(-Double(nextTime.minute) * 60)
                let forward = next.addingTimeInterval(Double(60 - nextTime.minute) * 60)
                if back > cursor && local(back).0.minute == 0 {
                    next = back
                } else if local(forward).0.minute == 0 {
                    next = forward
                }
            }
            let (time, day) = local(cursor)
            cells.append(HourCell(
                start: cursor,
                end: next,
                localStart: time,
                day: day,
                isStartOfDay: day != previousDay,
                phase: DayPhase(hour: time.hour)
            ))
            previousDay = day
            cursor = next
        }
        return cells
    }

    /// Horizontal position of `date` relative to the cursor instant.
    public static func x(for date: Date, cursor: Date, cursorX: Double, pointsPerHour: Double) -> Double {
        cursorX + date.timeIntervalSince(cursor) / 3600 * pointsPerHour
    }

    /// Inverse of `x(for:…)`.
    public static func date(atX x: Double, cursor: Date, cursorX: Double, pointsPerHour: Double) -> Date {
        cursor.addingTimeInterval((x - cursorX) / pointsPerHour * 3600)
    }
}
