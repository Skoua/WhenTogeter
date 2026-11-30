import Foundation
import Testing
@testable import TimeCore

@Suite("Date changes in the timeline")
struct DateChangeTests {
    @Test func tomorrowAndYesterdayMarkers() {
        let paris = tz("Europe/Paris")
        // 14:00 UTC: 15:00 Paris (15th), 01:00 Sydney (16th)
        #expect(ZoneMath.dayOffset(of: tz("Australia/Sydney"), relativeTo: paris, at: utc(2026, 1, 15, 14)) == 1)
        // 05:00 UTC: 06:00 Paris (15th), 19:00 Honolulu (14th)
        #expect(ZoneMath.dayOffset(of: tz("Pacific/Honolulu"), relativeTo: paris, at: utc(2026, 1, 15, 5)) == -1)
        #expect(ZoneMath.dayOffset(of: tz("America/New_York"), relativeTo: paris, at: utc(2026, 1, 15, 12)) == 0)
    }

    /// Kiritimati (+14) and Pago Pago (−11) are 25 h apart: two calendar days at times.
    @Test func twoDayDifference() {
        let kiritimati = tz("Pacific/Kiritimati"), pago = tz("Pacific/Pago_Pago")
        #expect(ZoneMath.dayOffset(of: kiritimati, relativeTo: pago, at: utc(2026, 1, 15, 10, 30)) == 2)
        #expect(ZoneMath.dayOffset(of: pago, relativeTo: kiritimati, at: utc(2026, 1, 15, 10, 30)) == -2)
    }

    @Test func dayOffsetAcrossMonthAndYearBoundaries() {
        // 31 Dec 2026 20:00 UTC → 1 Jan 2027 07:00 in Sydney.
        #expect(ZoneMath.dayOffset(of: tz("Australia/Sydney"), relativeTo: utcZone, at: utc(2026, 12, 31, 20)) == 1)
        #expect(ZoneMath.localDay(at: utc(2026, 12, 31, 20), in: tz("Australia/Sydney")) == LocalDay(year: 2027, month: 1, day: 1))
        #expect(LocalDay(year: 2027, month: 1, day: 1).ordinal - LocalDay(year: 2026, month: 12, day: 31).ordinal == 1)
        #expect(LocalDay(year: 1970, month: 1, day: 1).ordinal == 0)
        #expect(LocalDay(year: 2024, month: 3, day: 1).ordinal - LocalDay(year: 2024, month: 2, day: 28).ordinal == 2)
    }

    @Test func hourCellsMarkStartOfDay() {
        let tokyo = tz("Asia/Tokyo")
        let cells = TimelineLayout.hourCells(in: tokyo, from: utc(2026, 1, 15, 10), to: utc(2026, 1, 16, 10))
        let starts = cells.filter(\.isStartOfDay)
        #expect(starts.count == 1)
        #expect(starts.first?.localStart == LocalTime(hour: 0, minute: 0))
        #expect(starts.first?.day == LocalDay(year: 2026, month: 1, day: 16))
        #expect(cells.first?.isStartOfDay == false)
    }

    /// Where DST starts at midnight, the day begins at 01:00 and must still be flagged.
    @Test func dayStartWhenMidnightIsSkipped() {
        // Chile (America/Santiago) springs forward at 24:00 → 01:00 on the first Sunday of September.
        let santiago = tz("America/Santiago")
        let cells = TimelineLayout.hourCells(in: santiago, from: utc(2026, 9, 5, 12), to: utc(2026, 9, 7, 12))
        let starts = cells.filter(\.isStartOfDay)
        #expect(starts.count == 2)
        #expect(starts.allSatisfy { $0.localStart.hour <= 1 })
    }

    @Test func slotTextMarksOtherDays() {
        let places = [place("London", "Europe/London"), place("Kiritimati", "Pacific/Kiritimati"), place("Pago Pago", "Pacific/Pago_Pago")]
        let text = SlotText.line(start: utc(2026, 1, 15, 10, 30), places: places, style: .twentyFourHour)
        #expect(text == "10:30 London / 00:30 Kiritimati (+1) / 23:30 Pago Pago (−1)")
        let paris = [place("Paris", "Europe/Paris"), place("Sydney", "Australia/Sydney")]
        #expect(SlotText.line(start: utc(2026, 1, 15, 14), places: paris, style: .twentyFourHour) == "15:00 Paris / 01:00 Sydney (+1)")
    }

    @Test func positionMapping() {
        let cursor = utc(2026, 1, 15, 12)
        let x = TimelineLayout.x(for: utc(2026, 1, 15, 14, 30), cursor: cursor, cursorX: 100, pointsPerHour: 40)
        #expect(x == 200)
        #expect(TimelineLayout.date(atX: 200, cursor: cursor, cursorX: 100, pointsPerHour: 40) == utc(2026, 1, 15, 14, 30))
        #expect(TimeSnapping.steps(forTranslation: -40, pointsPerHour: 40) == 4)
        #expect(TimeSnapping.steps(forTranslation: 25, pointsPerHour: 40) == -3)
    }
}
