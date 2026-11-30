import Foundation
import Testing
@testable import TimeCore

@Suite("Share links")
struct ShareLinkTests {
    let state = ShareState(
        instant: Date(timeIntervalSince1970: 1_768_312_800),
        cities: [
            SharedCity(name: "Paris", timeZoneIdentifier: "Europe/Paris", cityID: 2_988_507),
            SharedCity(name: "New York", timeZoneIdentifier: "America/New_York", cityID: 5_128_581),
            SharedCity(name: "Saint-Denis (Réunion) ~ 50% & co", timeZoneIdentifier: "Indian/Reunion"),
            SharedCity(name: "Port-au-Prince", timeZoneIdentifier: "America/Port-au-Prince"),
            SharedCity(name: "Buenos Aires", timeZoneIdentifier: "America/Argentina/Buenos_Aires"),
        ]
    )

    @Test func universalRoundTrip() throws {
        let url = ShareLinkCodec.url(for: state)
        #expect(url.scheme == "https")
        #expect(url.host == "whentogether.app")
        #expect(url.path == "/s")
        #expect(try #require(ShareLinkCodec.decode(url)) == state)
    }

    @Test func customSchemeRoundTrip() throws {
        let url = ShareLinkCodec.url(for: state, style: .customScheme)
        #expect(url.absoluteString.hasPrefix("whentogether://s?"))
        #expect(try #require(ShareLinkCodec.decode(url)) == state)
    }

    @Test func exactFormat() {
        let simple = ShareState(instant: Date(timeIntervalSince1970: 1_768_312_800),
                                cities: [SharedCity(name: "New York", timeZoneIdentifier: "America/New_York", cityID: 5_128_581)])
        #expect(ShareLinkCodec.url(for: simple).absoluteString
                == "https://whentogether.app/s?v=1&t=1768312800&p=America/New_York~New%20York~5128581")
    }

    @Test func instantIsTruncatedToTheMinute() throws {
        let s = ShareState(instant: Date(timeIntervalSince1970: 1_768_312_859.7), cities: state.cities)
        #expect(try #require(ShareLinkCodec.decode(ShareLinkCodec.url(for: s))).instant == Date(timeIntervalSince1970: 1_768_312_800))
    }

    @Test func handWrittenLinks() throws {
        let url = try #require(URL(string: "whentogether://s?t=1768312800&p=Asia/Kathmandu~Kathmandu&p=Not/AZone~Nowhere&p=Asia/Kolkata~Mumbai~1275339"))
        let decoded = try #require(ShareLinkCodec.decode(url))
        #expect(decoded.cities == [
            SharedCity(name: "Kathmandu", timeZoneIdentifier: "Asia/Kathmandu"),
            SharedCity(name: "Mumbai", timeZoneIdentifier: "Asia/Kolkata", cityID: 1_275_339),
        ])
    }

    @Test(arguments: [
        "https://example.com/s?t=1768312800&p=Europe/Paris~Paris",
        "https://whentogether.app/other?t=1768312800&p=Europe/Paris~Paris",
        "https://whentogether.app/s?p=Europe/Paris~Paris",
        "https://whentogether.app/s?t=1768312800",
        "https://whentogether.app/s?t=1768312800&p=Bad/Zone~X",
        "https://whentogether.app/s?v=9&t=1768312800&p=Europe/Paris~Paris",
        "whentogether://settings",
    ])
    func rejectsInvalidLinks(_ string: String) throws {
        #expect(ShareLinkCodec.decode(try #require(URL(string: string))) == nil)
    }

    @Test func citiesAreCapped() throws {
        let many = ShareState(instant: Date(timeIntervalSince1970: 0),
                              cities: Array(repeating: SharedCity(name: "Paris", timeZoneIdentifier: "Europe/Paris"), count: 40))
        #expect(try #require(ShareLinkCodec.decode(ShareLinkCodec.url(for: many))).cities.count == ShareLinkCodec.maxCities)
    }
}
