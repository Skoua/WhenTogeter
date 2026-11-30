import Combine
import SwiftUI
import SwiftData
import UIKit
import WidgetKit
import TimeCore

/// Hosts the planner, applies the theme, handles deep links and keeps the widgets in sync.
struct RootView: View {
    @Environment(AppModel.self) private var model
    @Environment(ProStore.self) private var store
    @Query(sort: \PlaceRecord.sortIndex) private var records: [PlaceRecord]
    @AppStorage(SharedKeys.appearance, store: AppGroup.defaults) private var appearance: Appearance = .system
    @AppStorage(SharedKeys.clockPreference, store: AppGroup.defaults) private var clockPreference: ClockPreference = .system

    private struct WidgetState: Equatable {
        var places: [Place]
        var clock: ClockStyle?
        var isPro: Bool
    }

    private var widgetState: WidgetState {
        WidgetState(places: records.map(\.place), clock: clockPreference.explicitStyle, isPro: store.isPro)
    }

    var body: some View {
        PlannerScreen()
            .fontDesign(.rounded)
            .preferredColorScheme(appearance.colorScheme)
            .onOpenURL { model.handle(url: $0) }
            .onContinueUserActivity(NSUserActivityTypeBrowsingWeb) { activity in
                if let url = activity.webpageURL { model.handle(url: url) }
            }
            .onChange(of: widgetState, initial: true) { _, state in
                SharedStore.save(WidgetSnapshot(places: state.places, clockStyle: state.clock, isPro: state.isPro))
                WidgetCenter.shared.reloadAllTimelines()
            }
            .onReceive(NotificationCenter.default.publisher(for: UIApplication.significantTimeChangeNotification)) { _ in
                timeDidChange()
            }
            .onReceive(NotificationCenter.default.publisher(for: .NSSystemTimeZoneDidChange)) { _ in
                timeDidChange()
            }
    }

    /// Midnight, DST switch, manual clock or time zone change.
    private func timeDidChange() {
        WidgetCenter.shared.reloadAllTimelines()
        if model.followsNow { model.goToNow() }
    }
}

enum Appearance: String, CaseIterable, Identifiable {
    case system, light, dark

    var id: String { rawValue }

    var colorScheme: ColorScheme? {
        switch self {
        case .system: nil
        case .light: .light
        case .dark: .dark
        }
    }
}
