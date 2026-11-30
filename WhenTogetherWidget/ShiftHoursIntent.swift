import AppIntents
import WidgetKit
import TimeCore

/// −1 h / +1 h / reset buttons of the Planner widget. The offset expires after 15 minutes of
/// inactivity so the widget returns to the live time by itself.
struct ShiftHoursIntent: AppIntent {
    static let title: LocalizedStringResource = "Shift widget time"
    static let isDiscoverable = false

    /// Hours to add; 0 resets to the current time.
    @Parameter(title: "Hours", default: 1)
    var hours: Int

    init() {}

    init(hours: Int) {
        self.hours = hours
    }

    func perform() async throws -> some IntentResult {
        let now = Date()
        let current = SharedStore.loadHourOffset()
        SharedStore.save(hours == 0 ? .zero : current.adjusted(by: hours, at: now))
        return .result()
    }
}
