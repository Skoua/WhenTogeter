import Foundation
import Testing
@testable import TimeCore

@Suite("Non-integer offsets and zones without DST")
struct TimeZoneOffsetTests {
    @Test(arguments: [
        ("Asia/Kolkata", 19_800, 19_800, "+5:30"),
        ("Asia/Kathmandu", 20_700, 20_700, "+5:45"),
        ("Asia/Yangon", 23_400, 23_400, "+6:30"),
        ("Australia/Adelaide", 37_800, 34_200, "+10:30"),
        ("America/St_Johns", -12_600, -9_000, "−3:30"),
    ])
    func fractionalOffsets(zone: String, january: Int, july: Int, text: String) {
        let z = tz(zone)
        #expect(ZoneMath.utcOffset(at: utc(2026, 1, 15, 12), in: z) == january)
        #expect(ZoneMath.utcOffset(at: utc(2026, 7, 15, 12), in: z) == july)
        #expect(OffsetText.compact(seconds: january) == text)
    }

    @Test func localTimesAtNoonUTC() {
        let noon = utc(2026, 1, 15, 12)
        #expect(ZoneMath.localTime(at: noon, in: tz("Asia/Kolkata")) == LocalTime(hour: 17, minute: 30))
        #expect(ZoneMath.localTime(at: noon, in: tz("Asia/Kathmandu")) == LocalTime(hour: 17, minute: 45))
        #expect(ZoneMath.localTime(at: noon, in: tz("Asia/Yangon")) == LocalTime(hour: 18, minute: 30))
        #expect(ZoneMath.localTime(at: noon, in: tz("Australia/Adelaide")) == LocalTime(hour: 22, minute: 30))
        #expect(ZoneMath.localTime(at: noon, in: tz("America/St_Johns")) == LocalTime(hour: 8, minute: 30))
    }

    @Test func relativeOffsets() {
        let paris = tz("Europe/Paris")
        #expect(ZoneMath.offset(of: tz("Asia/Kolkata"), relativeTo: paris, at: utc(2026, 1, 15)) == 4 * 3600 + 1800)
        #expect(ZoneMath.offset(of: tz("Asia/Kolkata"), relativeTo: paris, at: utc(2026, 7, 15)) == 3 * 3600 + 1800)
        #expect(OffsetText.compact(seconds: ZoneMath.offset(of: tz("Asia/Kathmandu"), relativeTo: paris, at: utc(2026, 1, 15))) == "+4:45")
        #expect(OffsetText.compact(seconds: ZoneMath.offset(of: tz("America/St_Johns"), relativeTo: paris, at: utc(2026, 7, 15))) == "−4:30")
        #expect(OffsetText.compact(seconds: 0) == "0")
        #expect(OffsetText.compact(seconds: -9 * 3600) == "−9")
        #expect(OffsetText.utc(seconds: 19_800) == "UTC+5:30")
    }

    /// Snapping the absolute instant to 15 min lands on a quarter hour in every zone.
    @Test func quarterHourSnappingWorksEverywhere() {
        let zones = ["Asia/Kolkata", "Asia/Kathmandu", "Asia/Yangon", "Australia/Adelaide",
                     "America/St_Johns", "Pacific/Chatham", "Europe/Paris", "America/Phoenix"].map(tz)
        var date = utc(2026, 1, 1, 0, 7)
        for _ in 0..<200 {
            date = date.addingTimeInterval(7 * 3600 + 13 * 60 + 17)
            let snapped = TimeSnapping.round(date)
            for z in zones {
                #expect(ZoneMath.localTime(at: snapped, in: z).minute % 15 == 0)
            }
        }
    }

    @Test func hourCellsInKathmanduAreLocalHours() {
        let ktm = tz("Asia/Kathmandu")
        let cells = TimelineLayout.hourCells(in: ktm, from: utc(2026, 1, 15), to: utc(2026, 1, 16))
        #expect(cells.allSatisfy { $0.localStart.minute == 0 })
        // First boundary is the local hour at or before 00:00 UTC (= 05:45 local) → 05:00 local.
        #expect(cells.first?.start == utc(2026, 1, 14, 23, 15))
        #expect(cells.count == 25)
    }

    @Test(arguments: ["America/Phoenix", "Pacific/Honolulu"])
    func zonesWithoutDST(zone: String) {
        let z = tz(zone)
        let january = ZoneMath.utcOffset(at: utc(2026, 1, 15), in: z)
        let july = ZoneMath.utcOffset(at: utc(2026, 7, 15), in: z)
        #expect(january == july)
        #expect(ZoneMath.nextTransition(after: utc(2026, 1, 1), in: z) == nil)
        #expect(!ZoneMath.isDaylightSavingTime(at: utc(2026, 7, 15), in: z))
        // US switch days are ordinary 24 h days there.
        #expect(ZoneMath.lengthOfDay(containing: local(zone, 2026, 3, 8, 12), in: z) == 24 * hour)
        #expect(ZoneMath.lengthOfDay(containing: local(zone, 2026, 11, 1, 12), in: z) == 24 * hour)
    }

    @Test func phoenixVersusLosAngeles() {
        let phx = tz("America/Phoenix"), la = tz("America/Los_Angeles")
        #expect(ZoneMath.utcOffset(at: utc(2026, 1, 15), in: phx) == -7 * 3600)
        #expect(ZoneMath.utcOffset(at: utc(2026, 1, 15), in: tz("Pacific/Honolulu")) == -10 * 3600)
        #expect(ZoneMath.offset(of: phx, relativeTo: la, at: utc(2026, 1, 15)) == 3600)
        #expect(ZoneMath.offset(of: phx, relativeTo: la, at: utc(2026, 7, 15)) == 0)
    }
}
