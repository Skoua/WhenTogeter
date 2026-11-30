import Foundation

/// Finds the intervals where every place is inside its working hours.
public enum OverlapCalculator {
    /// Intervals within `[from, to)` where all `places` are working, sampled on a `step` grid
    /// aligned to absolute quarter hours. Adjacent samples are merged.
    public static func overlap(
        for places: [Place],
        from: Date,
        to: Date,
        step: TimeInterval = TimeSnapping.quarterHour
    ) -> [DateInterval] {
        guard !places.isEmpty, to > from else { return [] }
        return merge(samples(from: from, to: to, step: step).filter { t in
            places.allSatisfy { $0.isWorking(at: t) }
        }, step: step, clampTo: from...to)
    }

    /// Number of places working for each sample on the grid (used for partial-overlap shading).
    public static func workingCounts(
        for places: [Place],
        from: Date,
        to: Date,
        step: TimeInterval = TimeSnapping.quarterHour
    ) -> [(start: Date, count: Int)] {
        samples(from: from, to: to, step: step).map { t in
            (t, places.reduce(0) { $0 + ($1.isWorking(at: t) ? 1 : 0) })
        }
    }

    static func samples(from: Date, to: Date, step: TimeInterval) -> [Date] {
        var out: [Date] = []
        var t = TimeSnapping.floor(from, step: step)
        while t < to {
            out.append(t)
            t = t.addingTimeInterval(step)
        }
        return out
    }

    static func merge(_ starts: [Date], step: TimeInterval, clampTo range: ClosedRange<Date>) -> [DateInterval] {
        var result: [DateInterval] = []
        for s in starts {
            let e = s.addingTimeInterval(step)
            if let last = result.last, last.end == s {
                result[result.count - 1] = DateInterval(start: last.start, end: e)
            } else {
                result.append(DateInterval(start: s, end: e))
            }
        }
        return result.map {
            DateInterval(start: max($0.start, range.lowerBound), end: min($0.end, range.upperBound))
        }.filter { $0.duration > 0 }
    }
}
