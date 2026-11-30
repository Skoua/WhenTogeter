import Foundation
import SwiftData
import TimeCore

/// Persisted place, synced through the user's private CloudKit database.
///
/// CloudKit rules: every attribute has a default value, no unique constraints,
/// no required relationships.
@Model
final class PlaceRecord {
    var placeID: UUID = UUID()
    /// GeoNames id (0 when unknown).
    var cityID: Int = 0
    var cityName: String = ""
    /// Optional custom label ("Maman à Sydney").
    var customLabel: String = ""
    var timeZoneIdentifier: String = "UTC"
    var countryCode: String = ""
    var region: String = ""
    var latitude: Double = 0
    var longitude: Double = 0
    var sortIndex: Int = 0
    var workStartMinute: Int = 540
    var workEndMinute: Int = 1080
    /// `Weekdays` bit mask (Monday–Friday by default).
    var workdaysMask: Int = Weekdays.mondayToFriday.rawValue
    var createdAt: Date = Date()

    init(
        cityID: Int,
        cityName: String,
        timeZoneIdentifier: String,
        countryCode: String,
        region: String = "",
        latitude: Double = 0,
        longitude: Double = 0,
        sortIndex: Int,
        workingHours: WorkingHours
    ) {
        self.placeID = UUID()
        self.cityID = cityID
        self.cityName = cityName
        self.timeZoneIdentifier = timeZoneIdentifier
        self.countryCode = countryCode
        self.region = region
        self.latitude = latitude
        self.longitude = longitude
        self.sortIndex = sortIndex
        self.workStartMinute = workingHours.startMinute
        self.workEndMinute = workingHours.endMinute
        self.workdaysMask = Weekdays.mondayToFriday.rawValue
        self.createdAt = Date()
    }

    var displayName: String { customLabel.isEmpty ? cityName : customLabel }

    var workingHours: WorkingHours {
        get { WorkingHours(startMinute: workStartMinute, endMinute: workEndMinute) }
        set {
            workStartMinute = newValue.startMinute
            workEndMinute = newValue.endMinute
        }
    }

    var workdays: Weekdays {
        get { Weekdays(rawValue: workdaysMask) }
        set { workdaysMask = newValue.rawValue }
    }

    var timeZone: TimeZone { .resolving(timeZoneIdentifier) }

    /// Value used by every TimeCore computation.
    var place: Place {
        Place(
            id: placeID,
            name: displayName,
            cityName: cityName,
            timeZoneIdentifier: timeZoneIdentifier,
            countryCode: countryCode,
            workingHours: workingHours,
            workdays: workdays
        )
    }

    var sharedCity: SharedCity {
        SharedCity(name: cityName, timeZoneIdentifier: timeZoneIdentifier, cityID: cityID == 0 ? nil : cityID)
    }
}
