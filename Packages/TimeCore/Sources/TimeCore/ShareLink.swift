import Foundation

/// A city carried by a share link. Only the public city name is shared, never the custom label.
public struct SharedCity: Hashable, Codable, Sendable {
    public var name: String
    public var timeZoneIdentifier: String
    /// GeoNames id when the city comes from the catalog.
    public var cityID: Int?

    public init(name: String, timeZoneIdentifier: String, cityID: Int? = nil) {
        self.name = name
        self.timeZoneIdentifier = timeZoneIdentifier
        self.cityID = cityID
    }
}

/// What a share link encodes: a list of cities and the selected instant.
public struct ShareState: Hashable, Codable, Sendable {
    public var instant: Date
    public var cities: [SharedCity]

    public init(instant: Date, cities: [SharedCity]) {
        self.instant = instant
        self.cities = cities
    }
}

/// Encodes/decodes share links.
///
/// Format (v1):
///
///     https://whentogether.app/s?v=1&t=1764511200&p=Europe/Paris~Paris~2988507&p=America/New_York~New%20York~5128581
///     whentogether://s?v=1&t=…&p=…
///
/// * `t`: Unix time in seconds (UTC, minute precision).
/// * `p`: one per city, `<IANA id>~<name>[~<GeoNames id>]`, each component percent-encoded with a
///   strict alphabet so that `~` is always a separator.
public enum ShareLinkCodec {
    public static let customScheme = "whentogether"
    public static let universalHost = "whentogether.app"
    public static let path = "s"
    public static let maxCities = 24
    public static let maxNameLength = 80

    public enum Style: Sendable {
        case universal
        case customScheme
    }

    private static let asciiAlphanumerics = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789"
    private static let nameAllowed = CharacterSet(charactersIn: asciiAlphanumerics + "-._")
    private static let zoneAllowed = CharacterSet(charactersIn: asciiAlphanumerics + "-._/")

    public static func url(for state: ShareState, style: Style = .universal) -> URL {
        var c = URLComponents()
        switch style {
        case .universal:
            c.scheme = "https"
            c.host = universalHost
            c.path = "/" + path
        case .customScheme:
            c.scheme = customScheme
            c.host = path
        }
        var items = [
            URLQueryItem(name: "v", value: "1"),
            URLQueryItem(name: "t", value: String(Int(state.instant.timeIntervalSince1970.rounded(.down)) / 60 * 60)),
        ]
        for city in state.cities.prefix(maxCities) {
            var parts = [
                city.timeZoneIdentifier.addingPercentEncoding(withAllowedCharacters: zoneAllowed) ?? "",
                String(city.name.prefix(maxNameLength)).addingPercentEncoding(withAllowedCharacters: nameAllowed) ?? "",
            ]
            if let id = city.cityID { parts.append(String(id)) }
            items.append(URLQueryItem(name: "p", value: parts.joined(separator: "~")))
        }
        c.percentEncodedQueryItems = items
        return c.url!
    }

    /// Returns `nil` when the URL is not a share link or carries no valid city.
    /// Unknown time zone identifiers are skipped rather than failing the whole link.
    public static func decode(_ url: URL) -> ShareState? {
        guard let c = URLComponents(url: url, resolvingAgainstBaseURL: false) else { return nil }
        let scheme = c.scheme?.lowercased()
        let isCustom = scheme == customScheme && (c.host == path || c.path == "/" + path || c.path == path)
        let isUniversal = (scheme == "https" || scheme == "http")
            && (c.host?.lowercased() == universalHost || c.host?.lowercased() == "www." + universalHost)
            && c.path == "/" + path
        guard isCustom || isUniversal else { return nil }

        let items = c.percentEncodedQueryItems ?? []
        if let v = items.first(where: { $0.name == "v" })?.value, v != "1" { return nil }
        guard let tString = items.first(where: { $0.name == "t" })?.value, let t = Int(tString) else { return nil }

        var cities: [SharedCity] = []
        for item in items where item.name == "p" {
            guard cities.count < maxCities, let value = item.value else { continue }
            let parts = value.split(separator: "~", omittingEmptySubsequences: false).map(String.init)
            guard parts.count >= 2,
                  let zone = parts[0].removingPercentEncoding,
                  TimeZone(identifier: zone) != nil,
                  let name = parts[1].removingPercentEncoding?.trimmingCharacters(in: .whitespacesAndNewlines),
                  !name.isEmpty
            else { continue }
            let id = parts.count >= 3 ? Int(parts[2]) : nil
            cities.append(SharedCity(name: String(name.prefix(maxNameLength)), timeZoneIdentifier: zone, cityID: id))
        }
        guard !cities.isEmpty else { return nil }
        return ShareState(instant: Date(timeIntervalSince1970: TimeInterval(t)), cities: cities)
    }
}
