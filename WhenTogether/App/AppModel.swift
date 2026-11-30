import Foundation
import Observation
import TimeCore

/// UI state of the planner: the instant under the cursor, the scrollable range, sheets and
/// a shared-link preview.
@Observable
@MainActor
final class AppModel {
    enum Sheet: Identifiable, Equatable {
        case addPlace
        case managePlaces
        case settings
        case paywall(ProFeature?)
        case suggest
        case datePicker

        var id: String {
            switch self {
            case .addPlace: "addPlace"
            case .managePlaces: "managePlaces"
            case .settings: "settings"
            case .paywall: "paywall"
            case .suggest: "suggest"
            case .datePicker: "datePicker"
            }
        }
    }

    /// The scrollable timeline covers this many days around its anchor.
    static let daysBefore = 30
    static let daysAfter = 90

    /// Instant under the cursor when the user has scrolled (snapped to 15 min).
    private(set) var cursor: Date
    /// When true the cursor tracks the current time.
    private(set) var followsNow = true
    /// Start of the scrollable range (hour-aligned).
    private(set) var rangeStart: Date
    /// Incremented when the timeline must scroll programmatically to `cursor`.
    private(set) var scrollRequest = 0
    var scrollAnimated = false

    var sheet: Sheet?
    /// Cities and instant received through a share link, shown instead of the user's places.
    var sharedPreview: ShareState?
    /// Short confirmation message ("Copied").
    var toast: String?

    init(now: Date = Date()) {
        cursor = now
        rangeStart = Self.rangeStart(around: now)
    }

    var rangeEnd: Date {
        rangeStart.addingTimeInterval(Double(Self.daysBefore + Self.daysAfter) * 86_400)
    }

    /// Instant to display: now when following, the cursor otherwise.
    func displayedInstant(now: Date) -> Date { followsNow ? now : cursor }

    func goToNow(animated: Bool = true) {
        let now = Date()
        followsNow = true
        reanchorIfNeeded(for: now)
        cursor = now
        requestScroll(animated: animated)
    }

    /// Keeps the cursor on "now" as minutes pass, without leaving follow mode.
    func tick(now: Date) {
        guard followsNow, abs(now.timeIntervalSince(cursor)) >= 30 else { return }
        cursor = now
        requestScroll(animated: false)
    }

    func jump(to date: Date, animated: Bool = true) {
        followsNow = false
        reanchorIfNeeded(for: date)
        cursor = TimeSnapping.round(date)
        requestScroll(animated: animated)
    }

    func shiftDays(_ days: Int, now: Date, calendarZone: TimeZone) {
        let base = displayedInstant(now: now)
        let calendar = ZoneMath.calendar(for: calendarZone)
        let target = calendar.date(byAdding: .day, value: days, to: base) ?? base.addingTimeInterval(Double(days) * 86_400)
        jump(to: target)
    }

    /// Called by the timeline while the user drags.
    func userScrolled(to date: Date) {
        if followsNow { followsNow = false }
        let snapped = TimeSnapping.round(date)
        // Observation notifies on every assignment, so only write actual changes.
        if snapped != cursor { cursor = snapped }
    }

    func handle(url: URL) {
        if let state = ShareLinkCodec.decode(url) {
            sheet = nil
            sharedPreview = state
            jump(to: state.instant, animated: false)
            return
        }
        guard url.scheme == ShareLinkCodec.customScheme else { return }
        switch url.host ?? "" {
        case "now": sharedPreview = nil; goToNow()
        case "pro": sheet = .paywall(nil)
        default: break
        }
    }

    func showToast(_ message: String) {
        toast = message
        Task { [weak self] in
            try? await Task.sleep(for: .seconds(1.6))
            if self?.toast == message { self?.toast = nil }
        }
    }

    private func requestScroll(animated: Bool) {
        scrollAnimated = animated
        scrollRequest &+= 1
    }

    private func reanchorIfNeeded(for date: Date) {
        let margin: TimeInterval = 2 * 86_400
        if date < rangeStart.addingTimeInterval(margin) || date > rangeEnd.addingTimeInterval(-margin) {
            rangeStart = Self.rangeStart(around: date)
        }
    }

    private static func rangeStart(around date: Date) -> Date {
        TimeSnapping.floor(date.addingTimeInterval(-Double(daysBefore) * 86_400), step: 3600)
    }
}
