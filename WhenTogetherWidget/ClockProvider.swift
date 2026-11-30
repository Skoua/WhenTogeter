import Foundation
import WidgetKit
import TimeCore

struct ClockEntry: TimelineEntry {
    let date: Date
    let snapshot: WidgetSnapshot
    /// Hours added by the interactive widget's buttons (0 = live).
    let offsetHours: Int

    /// Instant displayed by the widget.
    var displayDate: Date { date.addingTimeInterval(Double(offsetHours) * 3600) }
    var style: ClockStyle { snapshot.clockStyle ?? ClockPreference.systemStyle }
    var places: [Place] { snapshot.places }
}

/// One entry per minute for the next hour (plus DST transitions and the hour-offset expiry).
/// Local times are computed at render time from absolute instants through `TimeZone`, so a DST
/// switch or a midnight rollover inside the timeline is always displayed correctly. The app also
/// reloads timelines whenever places, settings, the system clock or the time zone change.
struct ClockProvider: TimelineProvider {
    /// Only the interactive Planner widget honours the ±1 h offset.
    var appliesHourOffset: Bool

    func placeholder(in context: Context) -> ClockEntry {
        ClockEntry(date: Date(), snapshot: .preview, offsetHours: 0)
    }

    func getSnapshot(in context: Context, completion: @escaping (ClockEntry) -> Void) {
        let stored = SharedStore.loadSnapshot()
        let snapshot = context.isPreview && stored.places.isEmpty ? .preview : stored
        let now = Date()
        completion(ClockEntry(date: now, snapshot: snapshot, offsetHours: offset().effectiveHours(at: now)))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<ClockEntry>) -> Void) {
        let now = Date()
        let snapshot = SharedStore.loadSnapshot()
        let offset = offset()
        let dates = WidgetTimelinePlanner.entryDates(
            from: now,
            minutes: 60,
            timeZones: snapshot.places.map(\.timeZone),
            extraDates: offset.hours == 0 ? [] : [offset.expiresAt]
        )
        let entries = dates.map { ClockEntry(date: $0, snapshot: snapshot, offsetHours: offset.effectiveHours(at: $0)) }
        completion(Timeline(entries: entries, policy: .atEnd))
    }

    private func offset() -> WidgetHourOffset {
        appliesHourOffset ? SharedStore.loadHourOffset() : .zero
    }
}

extension WidgetSnapshot {
    /// Shown in the widget gallery before the user has added places.
    static let preview = WidgetSnapshot(
        places: [
            Place(name: "Paris", timeZoneIdentifier: "Europe/Paris", countryCode: "FR"),
            Place(name: "New York", timeZoneIdentifier: "America/New_York", countryCode: "US"),
            Place(name: "Mumbai", timeZoneIdentifier: "Asia/Kolkata", countryCode: "IN"),
            Place(name: "Sydney", timeZoneIdentifier: "Australia/Sydney", countryCode: "AU"),
        ],
        clockStyle: nil,
        isPro: true
    )
}
