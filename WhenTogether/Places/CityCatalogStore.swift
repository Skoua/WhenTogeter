import Foundation
import Observation
import TimeCore

/// Loads the bundled city catalog (GeoNames-derived) off the main thread, once.
@Observable
@MainActor
final class CityCatalogStore {
    private(set) var catalog: CityCatalog?
    /// Localized country names by ISO code, for searching "allemagne" / "germany".
    private(set) var countryNames: [String: String] = [:]

    func load() async {
        guard catalog == nil else { return }
        let loaded = await Task.detached(priority: .userInitiated) { () -> CityCatalog? in
            guard let url = Bundle.main.url(forResource: "cities", withExtension: "json"),
                  let data = try? Data(contentsOf: url)
            else { return nil }
            return try? CityCatalog(data: data)
        }.value
        var names: [String: String] = [:]
        for region in Locale.Region.isoRegions {
            let code = region.identifier
            if let name = Locale.current.localizedString(forRegionCode: code) { names[code] = name }
        }
        countryNames = names
        catalog = loaded
    }

    func search(_ query: String) -> [City] {
        catalog?.search(query, countryNames: countryNames, limit: 60) ?? []
    }

    /// Largest cities, shown before typing.
    var popular: [City] {
        Array((catalog?.cities ?? []).prefix(30))
    }

    /// Best catalog match for the device's time zone (largest city in that zone), or a
    /// synthetic entry named after the zone.
    var deviceZoneCity: City {
        let tz = TimeZone.current
        if let city = catalog?.cities.first(where: { $0.timeZoneIdentifier == tz.identifier }) {
            return city
        }
        let name = tz.identifier.split(separator: "/").last.map { $0.replacingOccurrences(of: "_", with: " ") } ?? tz.identifier
        return City(id: 0, name: name, countryCode: "", timeZoneIdentifier: tz.identifier, latitude: 0, longitude: 0, population: 0)
    }

    var attribution: String {
        catalog?.attribution ?? GeoNamesImporter.attribution
    }
}
