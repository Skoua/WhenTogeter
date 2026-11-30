import Foundation

/// Data the app writes to the App Group container for the widgets. Widgets never open the
/// SwiftData/CloudKit store: they only read this small, versioned JSON snapshot.
public struct WidgetSnapshot: Codable, Equatable, Sendable {
    public static let fileName = "widget-snapshot.json"
    public static let currentVersion = 1

    public var version: Int
    public var places: [Place]
    /// `nil` = follow the system setting.
    public var clockStyle: ClockStyle?
    public var isPro: Bool
    public var generatedAt: Date

    public init(places: [Place], clockStyle: ClockStyle?, isPro: Bool, generatedAt: Date = Date()) {
        self.version = Self.currentVersion
        self.places = places
        self.clockStyle = clockStyle
        self.isPro = isPro
        self.generatedAt = generatedAt
    }

    public static let empty = WidgetSnapshot(places: [], clockStyle: nil, isPro: false, generatedAt: Date(timeIntervalSince1970: 0))

    public func encoded() throws -> Data {
        let e = JSONEncoder()
        e.dateEncodingStrategy = .secondsSince1970
        e.outputFormatting = [.sortedKeys]
        return try e.encode(self)
    }

    public static func decode(_ data: Data) throws -> WidgetSnapshot {
        let d = JSONDecoder()
        d.dateDecodingStrategy = .secondsSince1970
        return try d.decode(WidgetSnapshot.self, from: data)
    }
}

/// Hour offset applied by the interactive widget's −1 h / +1 h buttons. It expires after a
/// period of inactivity so that the widget goes back to showing "now" on its own.
public struct WidgetHourOffset: Codable, Equatable, Sendable {
    public static let range = -72...72
    public static let expiry: TimeInterval = 15 * 60

    public var hours: Int
    public var updatedAt: Date

    public init(hours: Int = 0, updatedAt: Date = Date(timeIntervalSince1970: 0)) {
        self.hours = hours
        self.updatedAt = updatedAt
    }

    public static let zero = WidgetHourOffset()

    public var expiresAt: Date { updatedAt.addingTimeInterval(Self.expiry) }

    public func effectiveHours(at now: Date) -> Int {
        now >= expiresAt || now < updatedAt.addingTimeInterval(-60) ? 0 : hours
    }

    public func adjusted(by delta: Int, at now: Date) -> WidgetHourOffset {
        let base = effectiveHours(at: now)
        let new = min(max(base + delta, Self.range.lowerBound), Self.range.upperBound)
        return WidgetHourOffset(hours: new, updatedAt: now)
    }
}

/// Plans widget timeline entries.
///
/// One entry per minute (WidgetKit entries are cheap; reloads are what's budgeted), starting at
/// the current minute. Because every instant is converted through `TimeZone` at render time,
/// entries that fall after a DST transition automatically show the new local time, and an
/// explicit entry is inserted at each transition and at the offset expiry.
public enum WidgetTimelinePlanner {
    public static func entryDates(
        from now: Date,
        minutes: Int = 60,
        timeZones: [TimeZone] = [],
        extraDates: [Date] = []
    ) -> [Date] {
        let start = Date(timeIntervalSince1970: (now.timeIntervalSince1970 / 60).rounded(.down) * 60)
        let end = start.addingTimeInterval(Double(minutes) * 60)
        var dates = Set((0..<max(minutes, 1)).map { start.addingTimeInterval(Double($0) * 60) })
        for tz in timeZones {
            if let t = tz.nextDaylightSavingTimeTransition(after: start), t < end { dates.insert(t) }
        }
        for d in extraDates where d > start && d < end { dates.insert(d) }
        return dates.sorted()
    }
}
