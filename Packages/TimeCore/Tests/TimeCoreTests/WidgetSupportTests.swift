import Foundation
import Testing
@testable import TimeCore

@Suite("Widget support")
struct WidgetSupportTests {
    @Test func entriesAreMinuteAligned() {
        let now = utc(2026, 1, 15, 10, 7).addingTimeInterval(42)
        let dates = WidgetTimelinePlanner.entryDates(from: now, minutes: 60)
        #expect(dates.count == 60)
        #expect(dates.first == utc(2026, 1, 15, 10, 7))
        #expect(dates.last == utc(2026, 1, 15, 11, 6))
        #expect(dates.allSatisfy { Int($0.timeIntervalSince1970) % 60 == 0 })
    }

    @Test func entriesCoverDSTTransition() {
        let paris = tz("Europe/Paris")
        let dates = WidgetTimelinePlanner.entryDates(from: utc(2026, 3, 29, 0, 30), minutes: 60, timeZones: [paris])
        #expect(dates.contains(utc(2026, 3, 29, 1)))
        let times = dates.map { ZoneMath.localTime(at: $0, in: paris) }
        #expect(times.contains(LocalTime(hour: 1, minute: 59)))
        #expect(times.contains(LocalTime(hour: 3, minute: 0)))
        #expect(!times.contains { $0.hour == 2 })
    }

    @Test func extraDatesAreInserted() {
        let now = utc(2026, 1, 15, 10, 0)
        let expiry = now.addingTimeInterval(15 * 60 + 30)
        #expect(WidgetTimelinePlanner.entryDates(from: now, minutes: 60, extraDates: [expiry]).contains(expiry))
    }

    @Test func hourOffsetExpires() {
        let t0 = utc(2026, 1, 15, 10)
        var offset = WidgetHourOffset.zero.adjusted(by: 1, at: t0)
        #expect(offset.effectiveHours(at: t0) == 1)
        offset = offset.adjusted(by: 1, at: t0.addingTimeInterval(60))
        #expect(offset.effectiveHours(at: t0.addingTimeInterval(120)) == 2)
        #expect(offset.effectiveHours(at: t0.addingTimeInterval(60 + WidgetHourOffset.expiry)) == 0)
        // Adjusting after expiry starts again from zero.
        let later = offset.adjusted(by: -1, at: t0.addingTimeInterval(3600))
        #expect(later.hours == -1)
        #expect(WidgetHourOffset(hours: 70, updatedAt: t0).adjusted(by: 5, at: t0).hours == WidgetHourOffset.range.upperBound)
    }

    @Test func snapshotRoundTrip() throws {
        let snapshot = WidgetSnapshot(
            places: [place("Paris", "Europe/Paris"), place("Night", "Asia/Kathmandu", hours: WorkingHours(startMinute: 1320, endMinute: 360))],
            clockStyle: .twelveHour, isPro: true, generatedAt: utc(2026, 1, 1)
        )
        #expect(try WidgetSnapshot.decode(snapshot.encoded()) == snapshot)
    }

    @Test func featureGate() {
        let free = FeatureGate(isPro: false)
        #expect(free.canAddPlace(currentCount: 3))
        #expect(!free.canAddPlace(currentCount: 4))
        #expect(free.remainingPlaces(currentCount: 1) == 3)
        #expect(!free.allows(.slotSuggestions))
        let pro = FeatureGate(isPro: true)
        #expect(pro.canAddPlace(currentCount: 400))
        #expect(pro.remainingPlaces(currentCount: 10) == nil)
        #expect(ProFeature.allCases.allSatisfy(pro.allows))
    }

    @Test func clockFormatting() {
        #expect(ClockFormatting.string(LocalTime(hour: 0, minute: 5), style: .twelveHour) == "12:05 AM")
        #expect(ClockFormatting.string(LocalTime(hour: 12, minute: 0), style: .twelveHour) == "12:00 PM")
        #expect(ClockFormatting.string(LocalTime(hour: 9, minute: 30), style: .twentyFourHour) == "09:30")
        #expect(ClockFormatting.hourLabel(LocalTime(hour: 15, minute: 0), style: .twelveHour) == "3p")
        #expect(ClockFormatting.hourLabel(LocalTime(hour: 15, minute: 0), style: .twentyFourHour) == "15")
        #expect(ClockFormatting.hourLabel(LocalTime(hour: 5, minute: 45), style: .twentyFourHour) == "05:45")
    }
}

@Suite("Country flags")
struct CountryFlagTests {
    @Test func flags() {
        #expect(CountryFlag.emoji(for: "FR") == "🇫🇷")
        #expect(CountryFlag.emoji(for: "us") == "🇺🇸")
        #expect(CountryFlag.emoji(for: "") == nil)
        #expect(CountryFlag.emoji(for: "FRA") == nil)
        #expect(CountryFlag.emoji(for: "X1") == nil)
    }
}
