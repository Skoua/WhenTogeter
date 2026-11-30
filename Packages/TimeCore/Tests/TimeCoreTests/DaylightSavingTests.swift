import Foundation
import Testing
@testable import TimeCore

@Suite("Daylight saving transitions")
struct DaylightSavingTests {
    // MARK: United States — 2nd Sunday of March, 1st Sunday of November

    @Test func usSpringForwardIs23Hours() {
        let ny = tz("America/New_York")
        #expect(ZoneMath.lengthOfDay(containing: local("America/New_York", 2026, 3, 8, 12), in: ny) == 23 * hour)
        #expect(ZoneMath.lengthOfDay(containing: local("America/New_York", 2026, 3, 7, 12), in: ny) == 24 * hour)
    }

    @Test func usFallBackIs25Hours() {
        let ny = tz("America/New_York")
        #expect(ZoneMath.lengthOfDay(containing: local("America/New_York", 2026, 11, 1, 12), in: ny) == 25 * hour)
        #expect(ZoneMath.lengthOfDay(containing: local("America/New_York", 2026, 11, 2, 12), in: ny) == 24 * hour)
    }

    @Test func usLocalClockJumpsFrom2To3() {
        let ny = tz("America/New_York")
        #expect(ZoneMath.localTime(at: utc(2026, 3, 8, 6, 59), in: ny) == LocalTime(hour: 1, minute: 59))
        #expect(ZoneMath.localTime(at: utc(2026, 3, 8, 7, 0), in: ny) == LocalTime(hour: 3, minute: 0))
        #expect(ZoneMath.utcOffset(at: utc(2026, 3, 8, 6, 59), in: ny) == -5 * 3600)
        #expect(ZoneMath.utcOffset(at: utc(2026, 3, 8, 7, 0), in: ny) == -4 * 3600)
        #expect(ZoneMath.nextTransition(after: utc(2026, 1, 1), in: ny) == utc(2026, 3, 8, 7))
        #expect(ZoneMath.nextTransition(after: utc(2026, 6, 1), in: ny) == utc(2026, 11, 1, 6))
    }

    @Test func usHourCellsSkipAndRepeat() {
        let ny = tz("America/New_York")
        let spring = TimelineLayout.hourCells(
            in: ny,
            from: ZoneMath.startOfDay(containing: local("America/New_York", 2026, 3, 8, 12), in: ny),
            to: ZoneMath.startOfNextDay(after: local("America/New_York", 2026, 3, 8, 12), in: ny)
        )
        #expect(spring.count == 23)
        #expect(spring.map(\.localStart.hour) == [0, 1] + Array(3...23))
        #expect(spring.allSatisfy { $0.duration == hour })

        let fall = TimelineLayout.hourCells(
            in: ny,
            from: ZoneMath.startOfDay(containing: local("America/New_York", 2026, 11, 1, 12), in: ny),
            to: ZoneMath.startOfNextDay(after: local("America/New_York", 2026, 11, 1, 12), in: ny)
        )
        #expect(fall.count == 25)
        #expect(fall.map(\.localStart.hour) == [0, 1, 1] + Array(2...23))
    }

    // MARK: European Union — last Sunday of March / October, 01:00 UTC

    @Test func euTransitions() {
        let paris = tz("Europe/Paris")
        #expect(ZoneMath.lengthOfDay(containing: local("Europe/Paris", 2026, 3, 29, 12), in: paris) == 23 * hour)
        #expect(ZoneMath.lengthOfDay(containing: local("Europe/Paris", 2026, 10, 25, 12), in: paris) == 25 * hour)
        #expect(ZoneMath.localTime(at: utc(2026, 3, 29, 0, 59), in: paris) == LocalTime(hour: 1, minute: 59))
        #expect(ZoneMath.localTime(at: utc(2026, 3, 29, 1, 0), in: paris) == LocalTime(hour: 3, minute: 0))
        #expect(ZoneMath.localTime(at: utc(2026, 10, 25, 0, 59), in: paris) == LocalTime(hour: 2, minute: 59))
        #expect(ZoneMath.localTime(at: utc(2026, 10, 25, 1, 0), in: paris) == LocalTime(hour: 2, minute: 0))
        // Same instant for every EU zone (UTC-based rule).
        let london = tz("Europe/London")
        #expect(ZoneMath.nextTransition(after: utc(2026, 1, 1), in: london) == utc(2026, 3, 29, 1))
        #expect(ZoneMath.nextTransition(after: utc(2026, 1, 1), in: paris) == utc(2026, 3, 29, 1))
    }

    @Test func euHourCells() {
        let paris = tz("Europe/Paris")
        let day = local("Europe/Paris", 2026, 3, 29, 12)
        let cells = TimelineLayout.hourCells(
            in: paris,
            from: ZoneMath.startOfDay(containing: day, in: paris),
            to: ZoneMath.startOfNextDay(after: day, in: paris)
        )
        #expect(cells.map(\.localStart.hour) == [0, 1] + Array(3...23))
        let octDay = local("Europe/Paris", 2026, 10, 25, 12)
        let octCells = TimelineLayout.hourCells(
            in: paris,
            from: ZoneMath.startOfDay(containing: octDay, in: paris),
            to: ZoneMath.startOfNextDay(after: octDay, in: paris)
        )
        #expect(octCells.map(\.localStart.hour) == [0, 1, 2, 2] + Array(3...23))
    }

    /// Between the US and EU switches, New York is only 5 h behind Paris.
    @Test func parisNewYorkGapChangesDuringMismatchedWeeks() {
        let paris = tz("Europe/Paris"), ny = tz("America/New_York")
        #expect(ZoneMath.offset(of: ny, relativeTo: paris, at: utc(2026, 1, 15, 12)) == -6 * 3600)
        #expect(ZoneMath.offset(of: ny, relativeTo: paris, at: utc(2026, 3, 15, 12)) == -5 * 3600)
        #expect(ZoneMath.offset(of: ny, relativeTo: paris, at: utc(2026, 4, 15, 12)) == -6 * 3600)
        #expect(ZoneMath.offset(of: ny, relativeTo: paris, at: utc(2026, 10, 28, 12)) == -5 * 3600)
        #expect(ZoneMath.offset(of: ny, relativeTo: paris, at: utc(2026, 11, 2, 12)) == -6 * 3600)
    }

    // MARK: Australia — 1st Sunday of April (end), 1st Sunday of October (start)

    @Test func australiaTransitions() {
        let sydney = tz("Australia/Sydney")
        #expect(ZoneMath.lengthOfDay(containing: local("Australia/Sydney", 2026, 4, 5, 12), in: sydney) == 25 * hour)
        #expect(ZoneMath.lengthOfDay(containing: local("Australia/Sydney", 2026, 10, 4, 12), in: sydney) == 23 * hour)
        #expect(ZoneMath.utcOffset(at: utc(2026, 1, 15), in: sydney) == 11 * 3600)
        #expect(ZoneMath.utcOffset(at: utc(2026, 7, 15), in: sydney) == 10 * 3600)
        #expect(ZoneMath.nextTransition(after: utc(2026, 1, 1), in: sydney) == utc(2026, 4, 4, 16))
        #expect(ZoneMath.nextTransition(after: utc(2026, 6, 1), in: sydney) == utc(2026, 10, 3, 16))

        // Sydney − London: 11 h in January, 9 h in July (opposite hemispheres).
        let london = tz("Europe/London")
        #expect(ZoneMath.offset(of: sydney, relativeTo: london, at: utc(2026, 1, 15)) == 11 * 3600)
        #expect(ZoneMath.offset(of: sydney, relativeTo: london, at: utc(2026, 7, 15)) == 9 * 3600)
    }

    @Test func adelaideHalfHourWithDST() {
        let adelaide = tz("Australia/Adelaide")
        #expect(ZoneMath.utcOffset(at: utc(2026, 1, 15), in: adelaide) == 10 * 3600 + 1800)
        #expect(ZoneMath.utcOffset(at: utc(2026, 7, 15), in: adelaide) == 9 * 3600 + 1800)
        #expect(ZoneMath.lengthOfDay(containing: local("Australia/Adelaide", 2026, 4, 5, 12), in: adelaide) == 25 * hour)
        #expect(ZoneMath.lengthOfDay(containing: local("Australia/Adelaide", 2026, 10, 4, 12), in: adelaide) == 23 * hour)
        #expect(ZoneMath.nextTransition(after: utc(2026, 1, 1), in: adelaide) == utc(2026, 4, 4, 16, 30))
    }

    /// Lord Howe shifts by 30 minutes; cells must stay aligned on local hours and never loop.
    @Test func lordHoweHalfHourShift() {
        let lh = tz("Australia/Lord_Howe")
        let day = local("Australia/Lord_Howe", 2026, 10, 4, 12)
        let cells = TimelineLayout.hourCells(
            in: lh,
            from: ZoneMath.startOfDay(containing: day, in: lh),
            to: ZoneMath.startOfNextDay(after: day, in: lh)
        )
        #expect(cells.allSatisfy { $0.localStart.minute == 0 })
        #expect(cells.count == 23)
        #expect(ZoneMath.lengthOfDay(containing: day, in: lh) == 23.5 * hour)
        #expect(cells.reduce(0) { $0 + $1.duration } == 23.5 * hour)

        let april = local("Australia/Lord_Howe", 2026, 4, 5, 12)
        let aprilCells = TimelineLayout.hourCells(
            in: lh,
            from: ZoneMath.startOfDay(containing: april, in: lh),
            to: ZoneMath.startOfNextDay(after: april, in: lh)
        )
        #expect(aprilCells.allSatisfy { $0.localStart.minute == 0 })
        #expect(aprilCells.reduce(0) { $0 + $1.duration } == 24.5 * hour)
    }

    /// Working hours follow local wall time across the switch.
    @Test func workingHoursFollowLocalTimeAcrossDST() {
        let nyPlace = place("New York", "America/New_York")
        // Monday after the US switch: 09:00 EDT = 13:00 UTC (it was 14:00 UTC the week before).
        #expect(nyPlace.isWorking(at: utc(2026, 3, 9, 13, 0)))
        #expect(!nyPlace.isWorking(at: utc(2026, 3, 9, 12, 45)))
        #expect(nyPlace.isWorking(at: utc(2026, 3, 2, 14, 0)))
        #expect(!nyPlace.isWorking(at: utc(2026, 3, 2, 13, 45)))
    }
}
