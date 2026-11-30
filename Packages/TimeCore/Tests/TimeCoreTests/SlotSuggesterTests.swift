import Foundation
import Testing
@testable import TimeCore

@Suite("Proposer un créneau")
struct SlotSuggesterTests {
    let paris = place("Paris", "Europe/Paris")
    let newYork = place("New York", "America/New_York")
    let mumbai = place("Mumbai", "Asia/Kolkata")
    let london = place("London", "Europe/London")

    /// Tuesday 13 January 2026.
    var tuesday: Date { local("Europe/Paris", 2026, 1, 13, 12) }

    @Test func parisNewYorkMumbai() {
        let suggester = SlotSuggester(places: [paris, newYork, mumbai])
        let slots = suggester.suggestions(forDayContaining: tuesday, in: paris.timeZone, duration: hour)
        #expect(slots.count == 3)
        // Nobody can have all three at work; best is Paris + New York at work, Mumbai awake.
        for s in slots {
            #expect(s.workingCount == 2)
            #expect(s.awakeCount == 3)
            #expect(s.statuses == [.working, .working, .awake])
        }
        // Most comfortable first: 16:00 Paris (1 h after NY starts, 1 h before Paris ends).
        #expect(slots.map { ZoneMath.localTime(at: $0.start, in: paris.timeZone) } == [
            LocalTime(hour: 16, minute: 0), LocalTime(hour: 15, minute: 0), LocalTime(hour: 17, minute: 0),
        ])
        #expect(slots[0].comfortMinutes == 60)
        #expect(SlotText.line(start: slots[0].start, places: [paris, newYork, mumbai], style: .twentyFourHour)
                == "16:00 Paris / 10:00 New York / 20:30 Mumbai")
        #expect(SlotText.line(start: slots[0].start, end: slots[0].end, places: [paris, newYork], style: .twelveHour)
                == "4:00 PM–5:00 PM Paris / 10:00 AM–11:00 AM New York")
    }

    @Test func suggestionsDoNotOverlap() {
        let suggester = SlotSuggester(places: [paris, london])
        let slots = suggester.suggestions(forDayContaining: tuesday, in: paris.timeZone, duration: 90 * 60)
        #expect(slots.count == 3)
        for (i, a) in slots.enumerated() {
            #expect(a.workingCount == 2)
            // London 09:00–18:00 = Paris 10:00–19:00 → overlap 10:00–18:00 Paris.
            let start = ZoneMath.localTime(at: a.start, in: paris.timeZone)
            let end = ZoneMath.localTime(at: a.end, in: paris.timeZone)
            #expect(start >= LocalTime(hour: 10, minute: 0))
            #expect(end <= LocalTime(hour: 18, minute: 0))
            for b in slots[(i + 1)...] {
                #expect(abs(a.start.timeIntervalSince(b.start)) >= 90 * 60)
            }
        }
    }

    @Test func weekendHasNoWorkingSlots() {
        let saturday = local("Europe/Paris", 2026, 1, 17, 12)
        let slots = SlotSuggester(places: [paris, london]).suggestions(forDayContaining: saturday, in: paris.timeZone, duration: hour)
        #expect(slots.allSatisfy { $0.workingCount == 0 && $0.awakeCount == 2 })
    }

    @Test func customWorkweek() {
        // Dubai works Monday–Friday since 2022, but a Sunday–Thursday team is common in the region.
        let riyadh = place("Riyadh", "Asia/Riyadh", days: .sundayToThursday)
        let sunday = local("Asia/Riyadh", 2026, 1, 18, 11)
        #expect(riyadh.isWorking(at: sunday))
        #expect(!riyadh.isWorking(at: local("Asia/Riyadh", 2026, 1, 16, 11)))
    }

    @Test func scoreOfSingleSlot() {
        let s = SlotSuggester(places: [paris, newYork, mumbai]).evaluate(start: local("Europe/Paris", 2026, 1, 13, 6), duration: hour)
        #expect(s.statuses == [.asleep, .asleep, .working])
        #expect(s.workingCount == 1)
        #expect(s.awakeCount == 1)
    }

    /// A 30-minute slot is acceptable even when a 1-hour one isn't.
    @Test func durationMatters() {
        let suggester = SlotSuggester(places: [paris, mumbai])
        let start = local("Europe/Paris", 2026, 1, 13, 13)
        #expect(suggester.evaluate(start: start, duration: 30 * 60).workingCount == 2)
        #expect(suggester.evaluate(start: start, duration: hour).workingCount == 1)
    }

    @Test func dstDayOnlyProposesExistingTimes() {
        let paris = tz("Europe/Paris")
        let day = local("Europe/Paris", 2026, 3, 29, 12)
        let slots = SlotSuggester(places: [self.paris, newYork], minimumSeparation: 0)
            .suggestions(forDayContaining: day, in: paris, duration: 15 * 60, limit: 200)
        #expect(slots.count == 23 * 4)
        #expect(slots.allSatisfy { ZoneMath.localDay(at: $0.start, in: paris) == LocalDay(year: 2026, month: 3, day: 29) })
        #expect(!slots.contains { ZoneMath.localTime(at: $0.start, in: paris).hour == 2 })
    }

    @Test func emptyInputs() {
        #expect(SlotSuggester(places: []).suggestions(forDayContaining: tuesday, in: utcZone, duration: hour).isEmpty)
        #expect(SlotSuggester(places: [paris]).suggestions(forDayContaining: tuesday, in: utcZone, duration: 0).isEmpty)
    }
}

@Suite("Overlap")
struct OverlapTests {
    @Test func parisNewYorkOverlap() {
        let paris = place("Paris", "Europe/Paris"), ny = place("New York", "America/New_York")
        let day = local("Europe/Paris", 2026, 1, 13)
        let intervals = OverlapCalculator.overlap(for: [paris, ny], from: day, to: day.addingTimeInterval(24 * hour))
        #expect(intervals == [DateInterval(start: local("Europe/Paris", 2026, 1, 13, 15), end: local("Europe/Paris", 2026, 1, 13, 18))])
    }

    @Test func noOverlap() {
        let paris = place("Paris", "Europe/Paris"), sydney = place("Sydney", "Australia/Sydney")
        let day = local("Europe/Paris", 2026, 1, 13)
        #expect(OverlapCalculator.overlap(for: [paris, sydney], from: day, to: day.addingTimeInterval(24 * hour)).isEmpty)
    }

    @Test func kathmanduQuarterHourOverlap() {
        let paris = place("Paris", "Europe/Paris"), ktm = place("Kathmandu", "Asia/Kathmandu")
        let day = local("Europe/Paris", 2026, 1, 13)
        let intervals = OverlapCalculator.overlap(for: [paris, ktm], from: day, to: day.addingTimeInterval(24 * hour))
        // Kathmandu 18:00 = 13:15 Paris.
        #expect(intervals == [DateInterval(start: local("Europe/Paris", 2026, 1, 13, 9), end: local("Europe/Paris", 2026, 1, 13, 13, 15))])
    }

    @Test func workingCounts() {
        let paris = place("Paris", "Europe/Paris"), ny = place("New York", "America/New_York")
        let t = local("Europe/Paris", 2026, 1, 13, 10)
        let counts = OverlapCalculator.workingCounts(for: [paris, ny], from: t, to: t.addingTimeInterval(6 * hour), step: hour)
        #expect(counts.map(\.count) == [1, 1, 1, 1, 1, 2])
    }

    @Test func nightShiftWrapsMidnight() {
        let night = WorkingHours(startMinute: 22 * 60, endMinute: 6 * 60)
        #expect(night.wrapsMidnight)
        #expect(night.durationMinutes == 8 * 60)
        #expect(night.contains(LocalTime(hour: 23, minute: 0)))
        #expect(night.contains(LocalTime(hour: 5, minute: 45)))
        #expect(!night.contains(LocalTime(hour: 6, minute: 0)))
        // Friday-night shift still counts on Saturday 02:00.
        let worker = place("Night", "Europe/Paris", hours: night)
        #expect(worker.isWorking(at: local("Europe/Paris", 2026, 1, 17, 2)))
        #expect(!worker.isWorking(at: local("Europe/Paris", 2026, 1, 18, 2)))
        #expect(WorkingHours(startMinute: 0, endMinute: 1440).contains(LocalTime(hour: 23, minute: 59)))
        #expect(WorkingHours.standard.durationMinutes == 540)
    }
}
