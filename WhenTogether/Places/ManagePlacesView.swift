import SwiftUI
import SwiftData
import TimeCore

/// Reorder, rename, edit working hours and delete places.
struct ManagePlacesView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Environment(ProStore.self) private var store
    @Query(sort: \PlaceRecord.sortIndex) private var records: [PlaceRecord]
    @AppStorage(SharedKeys.clockPreference, store: AppGroup.defaults) private var clockPreference: ClockPreference = .system

    var body: some View {
        NavigationStack {
            List {
                Section {
                    ForEach(records) { record in
                        NavigationLink {
                            EditPlaceView(record: record)
                        } label: {
                            PlaceListRow(record: record, isReference: record.persistentModelID == records.first?.persistentModelID, style: clockPreference.resolved)
                        }
                    }
                    .onMove { PlaceActions.move(records, from: $0, to: $1) }
                    .onDelete { offsets in
                        for index in offsets { PlaceActions.delete(records[index], in: context) }
                    }
                } footer: {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("The first place is the reference: offsets and day changes are shown relative to it.")
                        if !store.isPro {
                            Text("Free version: \(records.count)/\(FeatureGate.freePlaceLimit) places used.")
                        }
                    }
                }
            }
            .overlay {
                if records.isEmpty {
                    ContentUnavailableView("No places yet", systemImage: "globe.europe.africa")
                }
            }
            .navigationTitle("Places")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) { EditButton() }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }
}

struct PlaceListRow: View {
    let record: PlaceRecord
    let isReference: Bool
    let style: ClockStyle

    var body: some View {
        let place = record.place
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 4) {
                    Text(record.displayName).font(.body)
                    if isReference {
                        Image(systemName: "house.fill").font(.caption2).foregroundStyle(.secondary)
                    }
                }
                Text(record.customLabel.isEmpty ? record.timeZoneIdentifier : "\(record.cityName) · \(record.timeZoneIdentifier)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            VStack(alignment: .trailing, spacing: 2) {
                Text(Formatting.time(Date(), in: place.timeZone, style: style)).monospacedDigit()
                Text(ClockFormatting.string(place.workingHours.start, style: style) + "–" + ClockFormatting.string(place.workingHours.end, style: style))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .monospacedDigit()
            }
        }
    }
}

/// Edit one place: custom label, working hours and working days.
struct EditPlaceView: View {
    @Bindable var record: PlaceRecord
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @AppStorage(SharedKeys.clockPreference, store: AppGroup.defaults) private var clockPreference: ClockPreference = .system
    @State private var pendingDeletion = false

    var body: some View {
        Form {
            Section {
                TextField("Custom label (e.g. Mum in Sydney)", text: $record.customLabel)
                LabeledContent("City", value: record.cityName)
                LabeledContent("Time zone", value: record.timeZoneIdentifier.replacingOccurrences(of: "_", with: " "))
            }
            Section("Working hours") {
                QuarterHourPicker(title: "Start", minutes: $record.workStartMinute, range: 0...1425, style: clockPreference.resolved)
                QuarterHourPicker(title: "End", minutes: $record.workEndMinute, range: 15...1440, style: clockPreference.resolved)
                WeekdayPicker(mask: $record.workdaysMask)
            }
            Section {
                Button("Delete this place", role: .destructive) {
                    // Pop first: the view must not read a deleted model while animating out.
                    pendingDeletion = true
                    dismiss()
                }
            }
        }
        .navigationTitle(record.displayName)
        .navigationBarTitleDisplayMode(.inline)
        .onDisappear {
            if pendingDeletion { PlaceActions.delete(record, in: context) }
        }
    }
}

/// Picker of quarter hours (minutes since midnight; 1440 = midnight at the end of the day).
struct QuarterHourPicker: View {
    let title: LocalizedStringKey
    @Binding var minutes: Int
    let range: ClosedRange<Int>
    let style: ClockStyle

    var body: some View {
        Picker(title, selection: $minutes) {
            ForEach(Array(stride(from: range.lowerBound, through: range.upperBound, by: 15)), id: \.self) { value in
                Text(label(value)).tag(value)
            }
        }
    }

    private func label(_ value: Int) -> String {
        ClockFormatting.string(LocalTime(hour: (value / 60) % 24, minute: value % 60), style: style)
    }
}

/// Seven toggles, starting on the locale's first weekday.
struct WeekdayPicker: View {
    @Binding var mask: Int

    var body: some View {
        let calendar = Calendar.current
        let symbols = calendar.veryShortStandaloneWeekdaySymbols
        let fullSymbols = calendar.standaloneWeekdaySymbols
        let order = (0..<7).map { (calendar.firstWeekday - 1 + $0) % 7 + 1 }
        HStack {
            ForEach(order, id: \.self) { weekday in
                let selected = Weekdays(rawValue: mask).contains(weekday: weekday)
                Button {
                    var days = Weekdays(rawValue: mask)
                    if selected { days.remove(Weekdays(weekday: weekday)) } else { days.insert(Weekdays(weekday: weekday)) }
                    mask = days.rawValue
                } label: {
                    Text(symbols[weekday - 1])
                        .font(.subheadline.weight(.semibold))
                        .frame(maxWidth: .infinity, minHeight: 32)
                        .background(selected ? Color.accentColor : Color.secondary.opacity(0.15), in: Circle())
                        .foregroundStyle(selected ? Color.white : Color.primary)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text(fullSymbols[weekday - 1]))
                .accessibilityAddTraits(selected ? .isSelected : [])
            }
        }
        .padding(.vertical, 4)
    }
}
