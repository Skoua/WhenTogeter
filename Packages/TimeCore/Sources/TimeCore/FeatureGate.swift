import Foundation

/// Features reserved to WhenTogether Pro.
public enum ProFeature: String, CaseIterable, Sendable {
    case unlimitedPlaces
    case groups
    case largeWidgets
    case interactiveWidgets
    case slotSuggestions
    case calendarEvents
    case shareLinks
}

/// Free vs Pro rules, in one place.
public struct FeatureGate: Equatable, Sendable {
    public static let freePlaceLimit = 4

    public var isPro: Bool

    public init(isPro: Bool) { self.isPro = isPro }

    public func allows(_ feature: ProFeature) -> Bool { isPro }

    public func canAddPlace(currentCount: Int) -> Bool {
        isPro || currentCount < Self.freePlaceLimit
    }

    /// How many more places can be added (nil = unlimited).
    public func remainingPlaces(currentCount: Int) -> Int? {
        isPro ? nil : max(0, Self.freePlaceLimit - currentCount)
    }
}
