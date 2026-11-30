import Foundation
import TimeCore

/// Storage shared between the app and the widget extension (App Group).
enum AppGroup {
    /// Must match the App Group declared in both targets' entitlements.
    static let identifier = "group.com.skoua.whentogether"

    static var defaults: UserDefaults {
        UserDefaults(suiteName: identifier) ?? .standard
    }

    /// Shared container, or Application Support when the App Group isn't provisioned
    /// (e.g. a fresh clone before signing is configured).
    static var containerURL: URL {
        if let url = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: identifier) {
            return url
        }
        let fallback = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        try? FileManager.default.createDirectory(at: fallback, withIntermediateDirectories: true)
        return fallback
    }
}

/// UserDefaults keys (App Group suite).
enum SharedKeys {
    static let clockPreference = "clockPreference"
    static let appearance = "appearance"
    static let defaultWorkStart = "defaultWorkStart"
    static let defaultWorkEnd = "defaultWorkEnd"
    static let isProCache = "isProCache"
    static let widgetHourOffset = "widgetHourOffset"
}

/// Reads and writes what the widgets display.
enum SharedStore {
    static var snapshotURL: URL {
        AppGroup.containerURL.appendingPathComponent(WidgetSnapshot.fileName)
    }

    static func loadSnapshot() -> WidgetSnapshot {
        guard let data = try? Data(contentsOf: snapshotURL),
              let snapshot = try? WidgetSnapshot.decode(data)
        else { return .empty }
        return snapshot
    }

    static func save(_ snapshot: WidgetSnapshot) {
        guard let data = try? snapshot.encoded() else { return }
        try? data.write(to: snapshotURL, options: .atomic)
    }

    static func loadHourOffset() -> WidgetHourOffset {
        guard let data = AppGroup.defaults.data(forKey: SharedKeys.widgetHourOffset),
              let offset = try? JSONDecoder().decode(WidgetHourOffset.self, from: data)
        else { return .zero }
        return offset
    }

    static func save(_ offset: WidgetHourOffset) {
        guard let data = try? JSONEncoder().encode(offset) else { return }
        AppGroup.defaults.set(data, forKey: SharedKeys.widgetHourOffset)
    }
}
