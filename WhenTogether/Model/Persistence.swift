import Foundation
import SwiftData
import SwiftUI
import TimeCore

enum Persistence {
    /// SwiftData store mirrored to the user's private CloudKit database (no account, no server).
    /// `.automatic` uses the first iCloud container of the entitlements; without iCloud
    /// (simulator signed out, entitlements not configured) it silently stays local.
    @MainActor
    static func makeContainer(inMemory: Bool = false) -> ModelContainer {
        let schema = Schema([PlaceRecord.self])
        if inMemory {
            let config = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true, cloudKitDatabase: .none)
            return try! ModelContainer(for: schema, configurations: config)
        }
        do {
            let config = ModelConfiguration(schema: schema, cloudKitDatabase: .automatic)
            return try ModelContainer(for: schema, configurations: config)
        } catch {
            do {
                let local = ModelConfiguration(schema: schema, cloudKitDatabase: .none)
                return try ModelContainer(for: schema, configurations: local)
            } catch {
                fatalError("Unable to open the data store: \(error)")
            }
        }
    }
}

/// Place mutations shared by several screens.
@MainActor
enum PlaceActions {
    static var defaultWorkingHours: WorkingHours {
        let defaults = AppGroup.defaults
        let start = defaults.object(forKey: SharedKeys.defaultWorkStart) as? Int ?? WorkingHours.standard.startMinute
        let end = defaults.object(forKey: SharedKeys.defaultWorkEnd) as? Int ?? WorkingHours.standard.endMinute
        return WorkingHours(startMinute: start, endMinute: end)
    }

    @discardableResult
    static func add(_ city: City, existing: [PlaceRecord], in context: ModelContext) -> PlaceRecord {
        let language = Locale.current.language.languageCode?.identifier
        let record = PlaceRecord(
            cityID: city.id,
            cityName: city.localizedName(languageCode: language),
            timeZoneIdentifier: city.timeZoneIdentifier,
            countryCode: city.countryCode,
            region: city.region ?? "",
            latitude: city.latitude,
            longitude: city.longitude,
            sortIndex: (existing.map(\.sortIndex).max() ?? -1) + 1,
            workingHours: defaultWorkingHours
        )
        context.insert(record)
        return record
    }

    @discardableResult
    static func add(_ shared: SharedCity, existing: [PlaceRecord], in context: ModelContext) -> PlaceRecord {
        let record = PlaceRecord(
            cityID: shared.cityID ?? 0,
            cityName: shared.name,
            timeZoneIdentifier: shared.timeZoneIdentifier,
            countryCode: "",
            sortIndex: (existing.map(\.sortIndex).max() ?? -1) + 1,
            workingHours: defaultWorkingHours
        )
        context.insert(record)
        return record
    }

    static func delete(_ record: PlaceRecord, in context: ModelContext) {
        context.delete(record)
    }

    static func move(_ records: [PlaceRecord], from source: IndexSet, to destination: Int) {
        var ordered = records
        ordered.move(fromOffsets: source, toOffset: destination)
        for (index, record) in ordered.enumerated() where record.sortIndex != index {
            record.sortIndex = index
        }
    }
}
