import SwiftUI
import SwiftData
import UIKit
import TimeCore

/// Main screen: date bar, overlap summary and the timeline.
struct PlannerScreen: View {
    @Environment(AppModel.self) private var model
    @Environment(ProStore.self) private var store
    @Environment(\.modelContext) private var context
    @Query(sort: \PlaceRecord.sortIndex) private var records: [PlaceRecord]
    @AppStorage(SharedKeys.clockPreference, store: AppGroup.defaults) private var clockPreference: ClockPreference = .system

    private var gate: FeatureGate { FeatureGate(isPro: store.isPro) }
    private var style: ClockStyle { clockPreference.resolved }

    /// Rows currently displayed: the shared-link preview, or the user's places.
    private var places: [Place] {
        if let preview = model.sharedPreview {
            let hours = PlaceActions.defaultWorkingHours
            return preview.cities.enumerated().map { index, city in
                Place(
                    id: UUID(uuidString: String(format: "00000000-0000-0000-0000-%012d", index)) ?? UUID(),
                    name: city.name,
                    timeZoneIdentifier: city.timeZoneIdentifier,
                    workingHours: hours
                )
            }
        }
        return records.map(\.place)
    }

    var body: some View {
        @Bindable var model = model
        NavigationStack {
            TimelineView(.everyMinute) { timeline in
                let instant = model.displayedInstant(now: timeline.date)
                VStack(spacing: 0) {
                    if let preview = model.sharedPreview {
                        SharedPreviewBanner(
                            count: preview.cities.count,
                            onSave: { savePreview() },
                            onClose: { model.sharedPreview = nil; model.goToNow() }
                        )
                    }
                    DateBar(
                        instant: instant,
                        reference: places.first,
                        followsNow: model.followsNow,
                        onShift: { model.shiftDays($0, now: Date(), calendarZone: referenceZone) },
                        onPick: { model.sheet = .datePicker },
                        onNow: { model.goToNow() }
                    )
                    if places.isEmpty {
                        emptyState
                    } else {
                        OverlapSummary(places: places, day: instant, style: style) { model.jump(to: $0) }
                        TimelineBoard(
                            places: places,
                            instant: instant,
                            style: style,
                            onEdit: { _ in model.sheet = .managePlaces },
                            onMakeReference: { makeReference($0) },
                            onDelete: { delete($0) },
                            isPreview: model.sharedPreview != nil
                        )
                    }
                }
                .onChange(of: timeline.date) { _, now in model.tick(now: now) }
            }
            .navigationTitle("WhenTogether")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { toolbar }
            .sheet(item: $model.sheet) { sheet in
                sheetContent(sheet)
            }
            .overlay(alignment: .bottom) {
                if let toast = model.toast {
                    Text(toast)
                        .font(.subheadline.weight(.semibold))
                        .padding(.horizontal, 16)
                        .padding(.vertical, 10)
                        .background(.thinMaterial, in: Capsule())
                        .padding(.bottom, 24)
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                }
            }
            .animation(.snappy, value: model.toast)
        }
    }

    private var referenceZone: TimeZone { places.first?.timeZone ?? .current }

    // MARK: Toolbar

    @ToolbarContentBuilder
    private var toolbar: some ToolbarContent {
        ToolbarItem(placement: .topBarLeading) {
            Button { model.sheet = .managePlaces } label: {
                Label("Places", systemImage: "list.bullet")
            }
        }
        ToolbarItemGroup(placement: .topBarTrailing) {
            Menu {
                Button {
                    if gate.allows(.slotSuggestions) { model.sheet = .suggest } else { model.sheet = .paywall(.slotSuggestions) }
                } label: {
                    Label(gate.isPro ? LocalizedStringKey("Suggest a time") : LocalizedStringKey("Suggest a time (Pro)"), systemImage: "wand.and.stars")
                }
                .disabled(places.count < 2)

                Button(action: copyTimes) {
                    Label("Copy times", systemImage: "doc.on.doc")
                }
                .disabled(places.isEmpty)

                if gate.allows(.shareLinks) {
                    ShareLink(item: shareURL) {
                        Label("Share link", systemImage: "link")
                    }
                    .disabled(places.isEmpty)
                } else {
                    Button { model.sheet = .paywall(.shareLinks) } label: {
                        Label("Share link (Pro)", systemImage: "link")
                    }
                }

                Button { model.sheet = .datePicker } label: {
                    Label("Go to date", systemImage: "calendar")
                }

                Divider()

                Button { model.sheet = .settings } label: {
                    Label("Settings", systemImage: "gearshape")
                }
            } label: {
                Label("More", systemImage: "ellipsis.circle")
            }

            Button(action: addTapped) {
                Label("Add a place", systemImage: "plus")
            }
        }
    }

    @ViewBuilder
    private func sheetContent(_ sheet: AppModel.Sheet) -> some View {
        switch sheet {
        case .addPlace:
            CitySearchView { city in
                PlaceActions.add(city, existing: records, in: context)
                model.sheet = nil
            }
        case .managePlaces:
            ManagePlacesView()
        case .settings:
            SettingsView()
        case .paywall(let feature):
            PaywallView(highlightedFeature: feature)
        case .suggest:
            SuggestSlotView(places: places, initialDay: model.displayedInstant(now: Date()), style: style)
        case .datePicker:
            DateJumpView(initial: model.displayedInstant(now: Date()), timeZone: referenceZone) { date in
                model.jump(to: date)
            }
            .presentationDetents([.medium, .large])
        }
    }

    // MARK: Actions

    private var emptyState: some View {
        ContentUnavailableView {
            Label("No places yet", systemImage: "globe.europe.africa")
                .symbolEffect(.pulse)
        } description: {
            Text("Add the cities of the people you work with, then slide the timeline to find a time that suits everyone.")
        } actions: {
            Button("Add a place", action: addTapped)
                .buttonStyle(.borderedProminent)
        }
        .frame(maxHeight: .infinity)
    }

    private func addTapped() {
        if gate.canAddPlace(currentCount: records.count) {
            model.sheet = .addPlace
        } else {
            model.sheet = .paywall(.unlimitedPlaces)
        }
    }

    private func copyTimes() {
        let instant = model.displayedInstant(now: Date())
        let line = SlotText.line(start: instant, places: places, style: style)
        UIPasteboard.general.string = Formatting.shortDate(instant, in: referenceZone) + " · " + line
        model.showToast(String(localized: "Copied"))
    }

    private var shareURL: URL {
        let instant = model.displayedInstant(now: Date())
        let cities = model.sharedPreview?.cities ?? records.map(\.sharedCity)
        return ShareLinkCodec.url(for: ShareState(instant: instant, cities: cities))
    }

    private func makeReference(_ place: Place) {
        guard let index = records.firstIndex(where: { $0.placeID == place.id }) else { return }
        PlaceActions.move(records, from: IndexSet(integer: index), to: 0)
    }

    private func delete(_ place: Place) {
        guard let record = records.first(where: { $0.placeID == place.id }) else { return }
        PlaceActions.delete(record, in: context)
    }

    private func savePreview() {
        guard let preview = model.sharedPreview else { return }
        var current = records
        for city in preview.cities {
            let exists = current.contains { $0.timeZoneIdentifier == city.timeZoneIdentifier && $0.cityName == city.name }
            if exists { continue }
            guard gate.canAddPlace(currentCount: current.count) else {
                model.sharedPreview = nil
                model.sheet = .paywall(.unlimitedPlaces)
                return
            }
            current.append(PlaceActions.add(city, existing: current, in: context))
        }
        model.sharedPreview = nil
        model.showToast(String(localized: "Places saved"))
    }
}

/// Day navigation and "Now" button.
struct DateBar: View {
    let instant: Date
    let reference: Place?
    let followsNow: Bool
    let onShift: (Int) -> Void
    let onPick: () -> Void
    let onNow: () -> Void

    var body: some View {
        let tz = reference?.timeZone ?? .current
        HStack(spacing: 4) {
            Button { onShift(-1) } label: {
                Image(systemName: "chevron.left").frame(width: 32, height: 32)
            }
            .accessibilityLabel(Text("Previous day"))

            Button(action: onPick) {
                VStack(spacing: 0) {
                    Text(Formatting.longDate(instant, in: tz))
                        .font(.subheadline.weight(.semibold))
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                    if let reference {
                        Text(reference.name)
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                }
                .frame(maxWidth: .infinity)
            }
            .tint(Color.primary)

            Button { onShift(1) } label: {
                Image(systemName: "chevron.right").frame(width: 32, height: 32)
            }
            .accessibilityLabel(Text("Next day"))

            Button(action: onNow) {
                HStack(spacing: 4) {
                    if followsNow {
                        Circle().fill(Palette.dayDivider).frame(width: 6, height: 6)
                    }
                    Text("Now")
                }
            }
            .buttonStyle(.bordered)
            .buttonBorderShape(.capsule)
            .disabled(followsNow)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 6)
    }
}

/// Common working hours on the displayed day, in the reference zone.
struct OverlapSummary: View {
    let places: [Place]
    let day: Date
    let style: ClockStyle
    let onSelect: (Date) -> Void

    var body: some View {
        let tz = places.first?.timeZone ?? .current
        let start = ZoneMath.startOfDay(containing: day, in: tz)
        let end = ZoneMath.startOfNextDay(after: day, in: tz)
        let intervals = places.count > 1 ? OverlapCalculator.overlap(for: places, from: start, to: end) : []
        let everyoneFree = intervals.contains { $0.start <= day && day < $0.end }

        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 6) {
                if places.count < 2 {
                    Label("Add another place to see common hours", systemImage: "person.2")
                        .foregroundStyle(.secondary)
                } else if intervals.isEmpty {
                    Label("No common working hours this day", systemImage: "moon.zzz")
                        .foregroundStyle(.secondary)
                } else {
                    if everyoneFree {
                        Label("Everyone's free!", systemImage: "sparkles")
                            .fontWeight(.semibold)
                            .foregroundStyle(.white)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .background(Palette.overlap, in: Capsule())
                            .symbolEffect(.bounce, value: everyoneFree)
                            .transition(.scale.combined(with: .opacity))
                    } else {
                        Image(systemName: "checkmark.circle.fill").foregroundStyle(Palette.overlap)
                    }
                    ForEach(intervals, id: \.start) { interval in
                        Button {
                            onSelect(interval.start)
                        } label: {
                            Text(Formatting.time(interval.start, in: tz, style: style) + "–" + Formatting.time(interval.end, in: tz, style: style))
                                .monospacedDigit()
                        }
                        .buttonStyle(.bordered)
                        .buttonBorderShape(.capsule)
                        .tint(Palette.overlap)
                        .controlSize(.small)
                    }
                }
            }
            .font(.caption)
            .padding(.horizontal, 12)
            .animation(.spring(duration: 0.35, bounce: 0.4), value: everyoneFree)
        }
        .frame(height: 34)
        .sensoryFeedback(.success, trigger: everyoneFree) { old, new in !old && new }
    }
}

/// Banner shown while previewing a shared link.
struct SharedPreviewBanner: View {
    let count: Int
    let onSave: () -> Void
    let onClose: () -> Void

    var body: some View {
        HStack {
            Image(systemName: "link")
            Text("Shared link · \(count) places")
                .font(.subheadline.weight(.medium))
            Spacer()
            Button("Save", action: onSave)
                .buttonStyle(.borderedProminent)
                .controlSize(.small)
            Button(action: onClose) {
                Image(systemName: "xmark.circle.fill")
                    .foregroundStyle(.secondary)
            }
            .accessibilityLabel(Text("Close"))
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(Color.accentColor.opacity(0.12))
    }
}

/// Jump to any date and time.
struct DateJumpView: View {
    let initial: Date
    let timeZone: TimeZone
    let onPick: (Date) -> Void
    @State private var date: Date = .now
    @Environment(\.dismiss) private var dismiss

    private var zoneName: String {
        timeZone.identifier.replacingOccurrences(of: "_", with: " ")
    }

    var body: some View {
        NavigationStack {
            Form {
                DatePicker("Date", selection: $date, displayedComponents: [.date, .hourAndMinute])
                    .datePickerStyle(.graphical)
                    .environment(\.timeZone, timeZone)
                Text("Times are in \(zoneName).")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
            .navigationTitle("Go to date")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Go") {
                        onPick(date)
                        dismiss()
                    }
                }
            }
            .onAppear { date = initial }
        }
    }
}
