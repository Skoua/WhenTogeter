import Foundation
import TimeCore

/// User setting for the clock format.
enum ClockPreference: String, CaseIterable, Identifiable, Sendable {
    case system
    case twentyFourHour
    case twelveHour

    var id: String { rawValue }

    /// Style to use right now (resolving "system" from the current locale).
    var resolved: ClockStyle {
        switch self {
        case .system: Self.systemStyle
        case .twentyFourHour: .twentyFourHour
        case .twelveHour: .twelveHour
        }
    }

    /// `nil` when following the system (the widget resolves it itself).
    var explicitStyle: ClockStyle? {
        switch self {
        case .system: nil
        case .twentyFourHour: .twentyFourHour
        case .twelveHour: .twelveHour
        }
    }

    /// 12 h when the locale's preferred hour format ("j") uses an AM/PM marker.
    static var systemStyle: ClockStyle {
        let format = DateFormatter.dateFormat(fromTemplate: "j", options: 0, locale: .autoupdatingCurrent) ?? "HH"
        return format.contains("a") ? .twelveHour : .twentyFourHour
    }
}
