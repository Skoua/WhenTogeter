import Foundation
import TimeCore

/// Pre-computed hour cell, ready to draw.
struct StripCell: Sendable {
    var start: Date
    var end: Date
    var label: String
    /// Local hour at the start of the cell.
    var hour: Int
    var phase: DayPhase
    var isStartOfDay: Bool
    /// Sub-intervals of the cell during which the place is in working hours.
    var workingSpans: [DateInterval]
}

/// Memoizes hour cells and overlap intervals in fixed chunks of absolute time, so that
/// scrolling only formats/recomputes what newly enters the screen.
@MainActor
final class StripCache {
    static let chunk: TimeInterval = 6 * 3600

    private var cells: [String: [StripCell]] = [:]
    private var overlaps: [String: [DateInterval]] = [:]

    func cells(for place: Place, from: Date, to: Date, style: ClockStyle) -> [StripCell] {
        trimIfNeeded()
        var result: [StripCell] = []
        for index in chunkIndices(from: from, to: to) {
            let key = "\(place.hashValue)|\(style.rawValue)|\(index)"
            if let cached = cells[key] {
                result += cached
            } else {
                let computed = Self.computeCells(for: place, chunk: index, style: style)
                cells[key] = computed
                result += computed
            }
        }
        return result
    }

    func overlap(for places: [Place], from: Date, to: Date) -> [DateInterval] {
        guard places.count > 1 else { return [] }
        trimIfNeeded()
        let signature = places.map(\.hashValue).description
        var intervals: [DateInterval] = []
        for index in chunkIndices(from: from, to: to) {
            let key = "\(signature)|\(index)"
            let chunkStart = Date(timeIntervalSince1970: Double(index) * Self.chunk)
            let value = overlaps[key] ?? OverlapCalculator.overlap(
                for: places, from: chunkStart, to: chunkStart.addingTimeInterval(Self.chunk)
            )
            overlaps[key] = value
            for interval in value {
                if let last = intervals.last, last.end == interval.start {
                    intervals[intervals.count - 1] = DateInterval(start: last.start, end: interval.end)
                } else {
                    intervals.append(interval)
                }
            }
        }
        return intervals
    }

    private func chunkIndices(from: Date, to: Date) -> ClosedRange<Int> {
        let a = Int((from.timeIntervalSince1970 / Self.chunk).rounded(.down))
        let b = Int((to.timeIntervalSince1970 / Self.chunk).rounded(.down))
        return a...max(a, b)
    }

    private func trimIfNeeded() {
        if cells.count > 4000 { cells.removeAll(keepingCapacity: true) }
        if overlaps.count > 1000 { overlaps.removeAll(keepingCapacity: true) }
    }

    private static func computeCells(for place: Place, chunk index: Int, style: ClockStyle) -> [StripCell] {
        let tz = place.timeZone
        let start = Date(timeIntervalSince1970: Double(index) * chunk)
        let end = start.addingTimeInterval(chunk)
        return TimelineLayout.hourCells(in: tz, from: start, to: end)
            // A cell straddling the chunk boundary belongs to the chunk where it starts
            // (callers request one hour of margin on each side of the viewport).
            .filter { $0.start >= start }
            .map { cell in
                var spans: [DateInterval] = []
                var t = cell.start
                while t < cell.end {
                    let next = min(t.addingTimeInterval(TimeSnapping.quarterHour), cell.end)
                    if place.isWorking(at: t) {
                        if let last = spans.last, last.end == t {
                            spans[spans.count - 1] = DateInterval(start: last.start, end: next)
                        } else {
                            spans.append(DateInterval(start: t, end: next))
                        }
                    }
                    t = next
                }
                let label = cell.isStartOfDay
                    ? Formatting.dayMonth(cell.start, in: tz)
                    : ClockFormatting.hourLabel(cell.localStart, style: style)
                return StripCell(
                    start: cell.start, end: cell.end, label: label, hour: cell.localStart.hour, phase: cell.phase,
                    isStartOfDay: cell.isStartOfDay, workingSpans: spans
                )
            }
    }
}
