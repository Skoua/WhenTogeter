import SwiftUI
import WidgetKit

@main
struct WhenTogetherWidgetBundle: WidgetBundle {
    var body: some Widget {
        ClocksWidget()
        PlannerWidget()
    }
}
