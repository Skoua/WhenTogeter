import SwiftUI
import EventKit
import EventKitUI
import TimeCore

/// Data for a calendar event created from a suggestion.
struct EventDraft: Identifiable {
    let id = UUID()
    var title: String
    var start: Date
    var end: Date
    var notes: String

    init(slot: SlotSuggestion, places: [Place], style: ClockStyle) {
        title = String(localized: "Meeting")
        start = slot.start
        end = slot.end
        notes = SlotText.line(start: slot.start, end: slot.end, places: places, style: style)
    }
}

/// System event editor. On iOS 17+ `EKEventEditViewController` runs out of process and needs
/// no calendar permission: the user reviews the event and chooses the calendar.
struct EventEditor: UIViewControllerRepresentable {
    let draft: EventDraft
    let onFinish: @MainActor () -> Void

    func makeCoordinator() -> Coordinator { Coordinator(onFinish: onFinish) }

    func makeUIViewController(context: Context) -> EKEventEditViewController {
        let store = EKEventStore()
        let event = EKEvent(eventStore: store)
        event.title = draft.title
        event.startDate = draft.start
        event.endDate = draft.end
        event.notes = draft.notes
        let controller = EKEventEditViewController()
        controller.eventStore = store
        controller.event = event
        controller.editViewDelegate = context.coordinator
        return controller
    }

    func updateUIViewController(_ controller: EKEventEditViewController, context: Context) {}

    final class Coordinator: NSObject, EKEventEditViewDelegate {
        let onFinish: @MainActor () -> Void

        init(onFinish: @escaping @MainActor () -> Void) {
            self.onFinish = onFinish
        }

        func eventEditViewController(_ controller: EKEventEditViewController, didCompleteWith action: EKEventEditViewAction) {
            MainActor.assumeIsolated {
                onFinish()
            }
        }
    }
}
