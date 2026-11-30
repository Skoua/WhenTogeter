import SwiftUI
import SwiftData
import TimeCore

struct SettingsView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @Environment(ProStore.self) private var store
    @Environment(AppModel.self) private var model
    @Query(sort: \PlaceRecord.sortIndex) private var records: [PlaceRecord]

    @AppStorage(SharedKeys.clockPreference, store: AppGroup.defaults) private var clockPreference: ClockPreference = .system
    @AppStorage(SharedKeys.appearance, store: AppGroup.defaults) private var appearance: Appearance = .system
    @AppStorage(SharedKeys.defaultWorkStart, store: AppGroup.defaults) private var workStart = WorkingHours.standard.startMinute
    @AppStorage(SharedKeys.defaultWorkEnd, store: AppGroup.defaults) private var workEnd = WorkingHours.standard.endMinute
    @State private var confirmApplyAll = false

    var body: some View {
        NavigationStack {
            Form {
                Section("Display") {
                    Picker("Time format", selection: $clockPreference) {
                        Text("System").tag(ClockPreference.system)
                        Text("24-hour").tag(ClockPreference.twentyFourHour)
                        Text("12-hour").tag(ClockPreference.twelveHour)
                    }
                    Picker("Theme", selection: $appearance) {
                        Text("Automatic").tag(Appearance.system)
                        Text("Light").tag(Appearance.light)
                        Text("Dark").tag(Appearance.dark)
                    }
                }

                Section {
                    QuarterHourPicker(title: "Start", minutes: $workStart, range: 0...1425, style: clockPreference.resolved)
                    QuarterHourPicker(title: "End", minutes: $workEnd, range: 15...1440, style: clockPreference.resolved)
                    Button("Apply to all places") { confirmApplyAll = true }
                        .disabled(records.isEmpty)
                } header: {
                    Text("Default working hours")
                } footer: {
                    Text("Used for new places. Each place can have its own hours.")
                }

                Section("WhenTogether Pro") {
                    if store.isPro {
                        Label("Pro is active", systemImage: "checkmark.seal.fill")
                            .foregroundStyle(Palette.working)
                    } else {
                        Button {
                            model.sheet = .paywall(nil)
                        } label: {
                            Label("Discover Pro", systemImage: "sparkles")
                        }
                    }
                    Button {
                        Task { await store.restore() }
                    } label: {
                        if store.isRestoring { ProgressView() } else { Text("Restore Purchases") }
                    }
                    .disabled(store.isRestoring)
                }

                Section("Privacy") {
                    Label("No ads, no tracking, no account, no server.", systemImage: "hand.raised.fill")
                    Label("Your places sync through your private iCloud database.", systemImage: "icloud")
                }

                Section("About") {
                    LabeledContent("Version", value: Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.0")
                    Link(destination: URL(string: "https://www.geonames.org")!) {
                        Text("Place data © GeoNames (CC BY 4.0)")
                    }
                    Text("Time zone rules come from the system's IANA database and update with iOS.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
            .confirmationDialog("Apply these working hours to all your places?", isPresented: $confirmApplyAll, titleVisibility: .visible) {
                Button("Apply to all places") {
                    let hours = WorkingHours(startMinute: workStart, endMinute: workEnd)
                    for record in records { record.workingHours = hours }
                }
            }
            .alert(
                Text(store.message ?? ""),
                isPresented: Binding(get: { store.message != nil }, set: { if !$0 { store.message = nil } })
            ) {
                Button("OK") { store.message = nil }
            }
        }
    }
}
