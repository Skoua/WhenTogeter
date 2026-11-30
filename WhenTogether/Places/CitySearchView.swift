import SwiftUI
import TimeCore

/// City search over the bundled catalog.
struct CitySearchView: View {
    let onSelect: (City) -> Void

    @Environment(CityCatalogStore.self) private var catalog
    @Environment(\.dismiss) private var dismiss
    @AppStorage(SharedKeys.clockPreference, store: AppGroup.defaults) private var clockPreference: ClockPreference = .system
    @State private var query = ""

    private var results: [City] {
        query.trimmingCharacters(in: .whitespaces).isEmpty ? [] : catalog.search(query)
    }

    var body: some View {
        NavigationStack {
            List {
                if query.trimmingCharacters(in: .whitespaces).isEmpty {
                    Section {
                        Button {
                            onSelect(catalog.deviceZoneCity)
                        } label: {
                            Label("My current time zone", systemImage: "location")
                        }
                    }
                    Section("Popular") {
                        ForEach(catalog.popular) { city in
                            row(city)
                        }
                    }
                } else if results.isEmpty {
                    ContentUnavailableView.search(text: query)
                        .listRowBackground(Color.clear)
                } else {
                    ForEach(results) { city in
                        row(city)
                    }
                }
                Section {
                    Text(catalog.attribution)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
            .searchable(text: $query, placement: .navigationBarDrawer(displayMode: .always), prompt: Text("City, country or time zone"))
            .autocorrectionDisabled()
            .navigationTitle("Add a place")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
            }
            .overlay {
                if catalog.catalog == nil { ProgressView() }
            }
            .task { await catalog.load() }
        }
    }

    private func row(_ city: City) -> some View {
        let language = Locale.current.language.languageCode?.identifier
        let tz = TimeZone.resolving(city.timeZoneIdentifier)
        let now = Date()
        return Button {
            onSelect(city)
        } label: {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(city.localizedName(languageCode: language))
                        .foregroundStyle(.primary)
                    Text([city.region, Formatting.country(city.countryCode)].compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: ", "))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 2) {
                    Text(Formatting.time(now, in: tz, style: clockPreference.resolved))
                        .monospacedDigit()
                        .foregroundStyle(.primary)
                    Text(OffsetText.utc(seconds: tz.secondsFromGMT(for: now)))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
        }
    }
}
