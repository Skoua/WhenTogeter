import SwiftUI
import UIKit
import TimeCore

/// Colours shared by the app and the widgets (light/dark aware).
enum Palette {
    static let day = Color(light: 0xFFF1CC, dark: 0x4D4223)
    static let twilight = Color(light: 0xDCE4F5, dark: 0x2B3452)
    static let night = Color(light: 0x34406E, dark: 0x161C35)
    static let working = Color(light: 0x2FA55A, dark: 0x40C46E)
    static let awake = Color(light: 0xE8A13A, dark: 0xF0B254)
    static let asleep = Color(light: 0x7A83A8, dark: 0x8C95BA)
    static let overlap = Color(light: 0x2FA55A, dark: 0x40C46E)
    static let dayDivider = Color(light: 0xE5484D, dark: 0xFF6369)

    static func background(for phase: DayPhase) -> Color {
        switch phase {
        case .day: day
        case .twilight: twilight
        case .night: night
        }
    }

    static func foreground(for phase: DayPhase) -> Color {
        switch phase {
        case .night: Color(light: 0xF2F4FF, dark: 0xC9CFEA)
        case .day, .twilight: Color(light: 0x1C1C1E, dark: 0xF2F2F7)
        }
    }

    static func color(for status: PlaceStatus) -> Color {
        switch status {
        case .working: working
        case .awake: awake
        case .asleep: asleep
        }
    }

    static func symbol(for status: PlaceStatus) -> String {
        switch status {
        case .working: "briefcase.fill"
        case .awake: "sun.max.fill"
        case .asleep: "moon.zzz.fill"
        }
    }
}

extension Color {
    /// Dynamic colour from two 0xRRGGBB values.
    init(light: UInt32, dark: UInt32) {
        self.init(uiColor: UIColor { traits in
            UIColor(rgb: traits.userInterfaceStyle == .dark ? dark : light)
        })
    }
}

extension UIColor {
    convenience init(rgb: UInt32) {
        self.init(
            red: CGFloat((rgb >> 16) & 0xFF) / 255,
            green: CGFloat((rgb >> 8) & 0xFF) / 255,
            blue: CGFloat(rgb & 0xFF) / 255,
            alpha: 1
        )
    }
}
