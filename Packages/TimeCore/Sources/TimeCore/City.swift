import Foundation

/// An entry of the bundled city catalog (GeoNames-derived).
public struct City: Identifiable, Hashable, Codable, Sendable {
    /// GeoNames id.
    public var id: Int
    public var name: String
    /// ISO 3166-1 alpha-2 country code.
    public var countryCode: String
    public var timeZoneIdentifier: String
    public var latitude: Double
    public var longitude: Double
    public var population: Int
    /// Short administrative region for disambiguation (US state, AU state, CA province).
    public var region: String?
    /// Localized names keyed by language code, e.g. ["fr": "Londres"].
    public var names: [String: String]?

    enum CodingKeys: String, CodingKey {
        case id, name
        case countryCode = "cc"
        case timeZoneIdentifier = "tz"
        case latitude = "lat"
        case longitude = "lon"
        case population = "pop"
        case region, names
    }

    public init(
        id: Int, name: String, countryCode: String, timeZoneIdentifier: String,
        latitude: Double, longitude: Double, population: Int,
        region: String? = nil, names: [String: String]? = nil
    ) {
        self.id = id
        self.name = name
        self.countryCode = countryCode
        self.timeZoneIdentifier = timeZoneIdentifier
        self.latitude = latitude
        self.longitude = longitude
        self.population = population
        self.region = region
        self.names = names
    }

    /// Name in `languageCode` when the catalog has one, otherwise the GeoNames name.
    public func localizedName(languageCode: String?) -> String {
        guard let languageCode, let n = names?[languageCode], !n.isEmpty else { return name }
        return n
    }
}

/// File format of `cities.json`.
public struct CityCatalogFile: Codable, Sendable {
    public var version: Int
    public var source: String
    public var license: String
    public var attribution: String
    public var cities: [City]

    public init(version: Int = 1, source: String, license: String, attribution: String, cities: [City]) {
        self.version = version
        self.source = source
        self.license = license
        self.attribution = attribution
        self.cities = cities
    }
}

/// Search over the city catalog. Matching is case- and diacritic-insensitive
/// ("sao" finds "São Paulo", "zurich" finds "Zürich") and also covers localized names,
/// the country (code and localized name), the region and the time zone identifier.
public struct CityCatalog: Sendable {
    public let cities: [City]
    public let attribution: String
    private let index: [Entry]
    private let byID: [Int: Int]

    private struct Entry: Sendable {
        var names: [String]
        var words: [String]
        var zone: String
    }

    public init(cities: [City], attribution: String = "Données de lieux © GeoNames") {
        // Keep only cities whose zone the running system knows.
        let valid = cities.filter { TimeZone(identifier: $0.timeZoneIdentifier) != nil }
        self.cities = valid
        self.attribution = attribution
        var byID: [Int: Int] = [:]
        var index: [Entry] = []
        index.reserveCapacity(valid.count)
        for (i, city) in valid.enumerated() {
            byID[city.id] = i
            let names = ([city.name] + (city.names.map { Array($0.values) } ?? [])).map(Self.fold)
            var words = names.flatMap(Self.words)
            words.append(Self.fold(city.countryCode))
            if let r = city.region { words.append(Self.fold(r)) }
            index.append(Entry(names: names, words: words, zone: Self.fold(city.timeZoneIdentifier.replacingOccurrences(of: "_", with: " "))))
        }
        self.index = index
        self.byID = byID
    }

    public init(data: Data) throws {
        let file = try JSONDecoder().decode(CityCatalogFile.self, from: data)
        self.init(cities: file.cities, attribution: file.attribution)
    }

    public func city(id: Int) -> City? { byID[id].map { cities[$0] } }

    /// Adds cities (e.g. from a GeoNames import), replacing duplicates by id.
    public func merging(_ other: [City]) -> CityCatalog {
        var dict = Dictionary(cities.map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })
        for c in other { dict[c.id] = c }
        return CityCatalog(cities: dict.values.sorted { $0.population > $1.population }, attribution: attribution)
    }

    /// - Parameters:
    ///   - query: free text.
    ///   - countryNames: localized country names by country code (from `Locale`), so that
    ///     "allemagne" or "germany" find German cities.
    public func search(_ query: String, countryNames: [String: String] = [:], limit: Int = 50) -> [City] {
        let q = Self.fold(query).trimmingCharacters(in: .whitespacesAndNewlines)
        guard !q.isEmpty else { return [] }
        let tokens = Self.words(q)
        let foldedCountries = countryNames.mapValues { Self.words(Self.fold($0)) }

        var scored: [(tier: Int, index: Int)] = []
        for (i, entry) in index.enumerated() {
            let city = cities[i]
            var tier: Int?
            if entry.names.contains(q) {
                tier = 0
            } else if entry.names.contains(where: { $0.hasPrefix(q) }) {
                tier = 1
            } else {
                let words = entry.words + (foldedCountries[city.countryCode] ?? [])
                if !tokens.isEmpty && tokens.allSatisfy({ t in words.contains { $0.hasPrefix(t) } }) {
                    tier = 2
                } else if entry.names.contains(where: { $0.contains(q) }) {
                    tier = 3
                } else if q.count >= 3 && entry.zone.contains(q) {
                    tier = 4
                }
            }
            if let tier { scored.append((tier, i)) }
        }
        scored.sort { a, b in
            if a.tier != b.tier { return a.tier < b.tier }
            return cities[a.index].population > cities[b.index].population
        }
        return scored.prefix(limit).map { cities[$0.index] }
    }

    static func fold(_ s: String) -> String {
        s.folding(options: [.caseInsensitive, .diacriticInsensitive, .widthInsensitive], locale: Locale(identifier: "en_US_POSIX"))
            .replacingOccurrences(of: "œ", with: "oe")
            .replacingOccurrences(of: "æ", with: "ae")
            .replacingOccurrences(of: "ß", with: "ss")
    }

    static func words(_ s: String) -> [String] {
        s.split(whereSeparator: { !$0.isLetter && !$0.isNumber }).map(String.init)
    }
}
