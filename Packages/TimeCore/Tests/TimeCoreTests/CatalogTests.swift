import Foundation
import Testing
@testable import TimeCore

@Suite("City catalog")
struct CatalogTests {
    let catalog = CityCatalog(cities: [
        City(id: 2_643_743, name: "London", countryCode: "GB", timeZoneIdentifier: "Europe/London", latitude: 51.5, longitude: -0.12, population: 8_961_989, names: ["fr": "Londres"]),
        City(id: 6_058_560, name: "London", countryCode: "CA", timeZoneIdentifier: "America/Toronto", latitude: 42.98, longitude: -81.23, population: 346_765, region: "ON"),
        City(id: 3_448_439, name: "São Paulo", countryCode: "BR", timeZoneIdentifier: "America/Sao_Paulo", latitude: -23.5, longitude: -46.6, population: 10_021_295),
        City(id: 5_128_581, name: "New York City", countryCode: "US", timeZoneIdentifier: "America/New_York", latitude: 40.7, longitude: -74, population: 8_175_133, region: "NY", names: ["fr": "New York"]),
        City(id: 2_657_896, name: "Zürich", countryCode: "CH", timeZoneIdentifier: "Europe/Zurich", latitude: 47.37, longitude: 8.55, population: 341_730, names: ["fr": "Zurich"]),
        City(id: 2_950_159, name: "Berlin", countryCode: "DE", timeZoneIdentifier: "Europe/Berlin", latitude: 52.5, longitude: 13.4, population: 3_426_354),
        City(id: 1_275_004, name: "Kolkata", countryCode: "IN", timeZoneIdentifier: "Asia/Kolkata", latitude: 22.57, longitude: 88.36, population: 4_631_392, names: ["fr": "Calcutta"]),
        City(id: 1, name: "Atlantis", countryCode: "XX", timeZoneIdentifier: "Atlantis/Nowhere", latitude: 0, longitude: 0, population: 1),
    ])

    @Test func dropsUnknownZones() {
        #expect(catalog.cities.count == 7)
        #expect(catalog.city(id: 1) == nil)
    }

    @Test func diacriticInsensitive() {
        #expect(catalog.search("sao").first?.name == "São Paulo")
        #expect(catalog.search("ZURICH").first?.name == "Zürich")
    }

    @Test func localizedNames() {
        #expect(catalog.search("londres").map(\.id) == [2_643_743])
        #expect(catalog.search("calcutta").first?.name == "Kolkata")
        #expect(catalog.city(id: 2_643_743)?.localizedName(languageCode: "fr") == "Londres")
        #expect(catalog.city(id: 2_643_743)?.localizedName(languageCode: "de") == "London")
    }

    @Test func rankingPrefersExactThenPopulation() {
        #expect(catalog.search("london").map(\.countryCode) == ["GB", "CA"])
        #expect(catalog.search("new york").first?.id == 5_128_581)
        #expect(catalog.search("london on").map(\.countryCode) == ["CA"])
    }

    @Test func countryNamesAndZones() {
        #expect(catalog.search("allemagne", countryNames: ["DE": "Allemagne"]).map(\.name) == ["Berlin"])
        #expect(catalog.search("america/sao").first?.name == "São Paulo")
        #expect(catalog.search("   ").isEmpty)
    }

    @Test func mergingImportedCities() {
        let merged = catalog.merging([City(id: 2_988_507, name: "Paris", countryCode: "FR", timeZoneIdentifier: "Europe/Paris", latitude: 48.85, longitude: 2.35, population: 2_138_551)])
        #expect(merged.cities.count == 8)
        #expect(merged.search("paris").first?.id == 2_988_507)
    }

    @Test func decodesFileFormat() throws {
        let json = """
        {"version":1,"source":"GeoNames cities15000","license":"CC BY 4.0","attribution":"Données de lieux © GeoNames",
         "cities":[{"id":2988507,"name":"Paris","cc":"FR","tz":"Europe/Paris","lat":48.8534,"lon":2.3488,"pop":2138551}]}
        """
        let c = try CityCatalog(data: Data(json.utf8))
        #expect(c.cities.first?.timeZoneIdentifier == "Europe/Paris")
        #expect(c.attribution == "Données de lieux © GeoNames")
    }

    /// Validates the catalog bundled with the app.
    @Test func bundledCatalogIsValid() throws {
        let url = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("WhenTogether/Resources/cities.json")
        let data = try Data(contentsOf: url)
        let file = try JSONDecoder().decode(CityCatalogFile.self, from: data)
        #expect(file.cities.count >= 450)
        #expect(file.attribution.contains("GeoNames"))
        #expect(file.cities.allSatisfy { TimeZone(identifier: $0.timeZoneIdentifier) != nil })
        #expect(Set(file.cities.map(\.id)).count == file.cities.count)
        let zones = Set(file.cities.map(\.timeZoneIdentifier))
        for required in ["Europe/Paris", "America/New_York", "Asia/Kolkata", "Asia/Kathmandu", "Asia/Yangon",
                         "Australia/Adelaide", "America/St_Johns", "America/Phoenix", "Pacific/Honolulu", "Australia/Sydney"] {
            #expect(zones.contains(required), "missing \(required)")
        }
        let catalog = CityCatalog(cities: file.cities)
        #expect(catalog.search("paris").first?.countryCode == "FR")
        #expect(catalog.search("londres").first?.countryCode == "GB")
    }
}

@Suite("GeoNames import")
struct GeoNamesImporterTests {
    let sample = """
    2988507\tParis\tParis\tLutece,Paris\t48.85341\t2.3488\tP\tPPLC\tFR\t\t11\t75\t751\t75056\t2138551\t\t42\tEurope/Paris\t2024-06-10
    5308655\tPhoenix\tPhoenix\tPHX\t33.44838\t-112.07404\tP\tPPLA\tUS\t\tAZ\t013\t\t\t1608139\t331\t336\tAmerica/Phoenix\t2022-06-19
    1\tTiny\tTiny\t\t0\t0\tP\tPPL\tFR\t\t11\t\t\t\t120\t\t\tEurope/Paris\t2024-01-01
    2\tFuture\tFuture\t\t0\t0\tP\tPPL\tXX\t\t\t\t\t\t50000\t\t\tMars/Olympus_Mons\t2024-01-01
    # comment
    garbage line
    """

    @Test func parsesRows() {
        let cities = GeoNamesImporter.parse(sample)
        #expect(cities.map(\.name) == ["Paris", "Phoenix"])
        #expect(cities[1].region == "AZ")
        #expect(cities[1].timeZoneIdentifier == "America/Phoenix")
        #expect(cities[0].population == 2_138_551)
        #expect(abs(cities[0].latitude - 48.85341) < 0.000_01)
    }

    @Test func populationThreshold() {
        #expect(GeoNamesImporter.parse(sample, options: .init(minimumPopulation: 100)).count == 3)
        #expect(GeoNamesImporter.parse(sample, options: .init(minimumPopulation: 100, requireKnownTimeZone: false)).count == 4)
    }
}
