import Foundation

/// A candidate meeting time with its score.
public struct SlotSuggestion: Hashable, Sendable {
    public var start: Date
    public var end: Date
    /// Status of each place over the whole slot, in the order of the input places.
    public var statuses: [PlaceStatus]
    /// Smallest distance (minutes) between the slot and the edge of someone's window.
    /// Larger is more comfortable (not at the very start/end of someone's day).
    public var comfortMinutes: Int

    public var workingCount: Int { statuses.filter { $0 == .working }.count }
    /// Places that are at least awake (working counts as awake).
    public var awakeCount: Int { statuses.filter { $0 >= .awake }.count }
    public var duration: TimeInterval { end.timeIntervalSince(start) }
}

/// "Proposer un créneau": ranks every quarter-hour start of a day.
///
/// Score, in order: number of places in working hours for the whole slot, then number of places
/// awake for the whole slot, then comfort (distance from the edge of the windows), then earliest.
public struct SlotSuggester: Sendable {
    public var places: [Place]
    public var awakeHours: WorkingHours
    public var step: TimeInterval
    /// Two suggestions never start closer than max(duration, minimumSeparation).
    public var minimumSeparation: TimeInterval

    public init(
        places: [Place],
        awakeHours: WorkingHours = .awake,
        step: TimeInterval = TimeSnapping.quarterHour,
        minimumSeparation: TimeInterval = 3600
    ) {
        self.places = places
        self.awakeHours = awakeHours
        self.step = step
        self.minimumSeparation = minimumSeparation
    }

    /// Best `limit` slots starting during the local day containing `day` in `timeZone`.
    public func suggestions(
        forDayContaining day: Date,
        in timeZone: TimeZone,
        duration: TimeInterval,
        limit: Int = 3
    ) -> [SlotSuggestion] {
        guard !places.isEmpty, duration > 0, limit > 0 else { return [] }
        let dayStart = ZoneMath.startOfDay(containing: day, in: timeZone)
        let dayEnd = ZoneMath.startOfNextDay(after: day, in: timeZone)
        var candidates: [SlotSuggestion] = []
        var t = TimeSnapping.ceil(dayStart, step: step)
        while t < dayEnd {
            candidates.append(evaluate(start: t, duration: duration))
            t = t.addingTimeInterval(step)
        }
        let ranked = candidates.sorted(by: Self.isBetter)
        let separation = max(duration, minimumSeparation)
        var picked: [SlotSuggestion] = []
        for c in ranked where picked.count < limit {
            if picked.allSatisfy({ abs($0.start.timeIntervalSince(c.start)) >= separation }) {
                picked.append(c)
            }
        }
        return picked
    }

    /// Scores a single slot.
    public func evaluate(start: Date, duration: TimeInterval) -> SlotSuggestion {
        let end = start.addingTimeInterval(duration)
        let sampleTimes = Self.samples(start: start, end: end, step: step)
        var statuses: [PlaceStatus] = []
        var comfort = Int.max
        for place in places {
            let status = sampleTimes.map { place.status(at: $0, awakeHours: awakeHours) }.min() ?? .asleep
            statuses.append(status)
            if status != .asleep {
                comfort = min(comfort, margin(for: place, status: status, start: start, end: end))
            }
        }
        return SlotSuggestion(start: start, end: end, statuses: statuses, comfortMinutes: comfort == .max ? 0 : comfort)
    }

    /// Minutes the place stays in the same (or better) status before `start` and after `end`;
    /// the smaller of the two, capped at 4 h.
    private func margin(for place: Place, status: PlaceStatus, start: Date, end: Date) -> Int {
        let cap = Int(4 * 3600 / step)
        var before = 0
        while before < cap, place.status(at: start.addingTimeInterval(-Double(before + 1) * step), awakeHours: awakeHours) >= status {
            before += 1
        }
        var after = 0
        while after < cap, place.status(at: end.addingTimeInterval(Double(after) * step), awakeHours: awakeHours) >= status {
            after += 1
        }
        return Int(Double(min(before, after)) * step / 60)
    }

    static func samples(start: Date, end: Date, step: TimeInterval) -> [Date] {
        var out: [Date] = []
        var t = start
        while t < end {
            out.append(t)
            t = t.addingTimeInterval(step)
        }
        return out
    }

    static func isBetter(_ a: SlotSuggestion, _ b: SlotSuggestion) -> Bool {
        if a.workingCount != b.workingCount { return a.workingCount > b.workingCount }
        if a.awakeCount != b.awakeCount { return a.awakeCount > b.awakeCount }
        if a.comfortMinutes != b.comfortMinutes { return a.comfortMinutes > b.comfortMinutes }
        return a.start < b.start
    }
}
