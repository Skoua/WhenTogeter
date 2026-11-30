import Foundation

/// Parser for the official GeoNames dump format (`cities15000.txt`, tab-separated, 19 columns).
/// Licence: CC BY 4.0 — the app must display "Données de lieux © GeoNames".
///
/// Columns used: 0 geonameid, 1 name, 4 latitude, 5 longitude, 8 country code,
/// 10 admin1 code, 14 population, 17 timezone.
public enum GeoNamesImporter {
    public static let attribution = "Données de lieux © GeoNames"

    public struct Options: Sendable {
        public var minimumPopulation: Int
        /// Drop rows whose time zone the running system doesn't know.
        public var requireKnownTimeZone: Bool

        public init(minimumPopulation: Int = 15_000, requireKnownTimeZone: Bool = true) {
            self.minimumPopulation = minimumPopulation
            self.requireKnownTimeZone = requireKnownTimeZone
        }
    }

    public static func parse(_ text: String, options: Options = Options()) -> [City] {
        var result: [City] = []
        text.enumerateLines { line, _ in
            if let city = parseLine(line, options: options) { result.append(city) }
        }
        return result
    }

    public static func parseLine(_ line: String, options: Options = Options()) -> City? {
        guard !line.isEmpty, !line.hasPrefix("#") else { return nil }
        let f = line.split(separator: "\t", omittingEmptySubsequences: false)
        guard f.count >= 18,
              let id = Int(f[0]),
              let lat = Double(f[4]),
              let lon = Double(f[5])
        else { return nil }
        let population = Int(f[14]) ?? 0
        let tz = String(f[17])
        guard population >= options.minimumPopulation, !tz.isEmpty else { return nil }
        if options.requireKnownTimeZone && TimeZone(identifier: tz) == nil { return nil }
        let cc = String(f[8])
        let admin = String(f[10])
        let region: String? = (cc == "US" && admin.count == 2) ? admin : nil
        return City(
            id: id, name: String(f[1]), countryCode: cc, timeZoneIdentifier: tz,
            latitude: lat, longitude: lon, population: population, region: region
        )
    }
}
