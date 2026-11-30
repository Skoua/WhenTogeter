import SwiftUI
import UIKit
import TimeCore

/// "Suggest a time": pick a duration and a day, get the 3 best slots.
struct SuggestSlotView: View {
    let places: [Place]
    let initialDay: Date
    let style: ClockStyle

    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var duration = 60
    @State private var day: Date = .now
    @State private var eventDraft: EventDraft?

    private static let durations = [15, 30, 45, 60, 90, 120]

    private var reference: TimeZone { places.first?.timeZone ?? .current }

    private var suggestions: [SlotSuggestion] {
        SlotSuggester(places: places)
            .suggestions(forDayContaining: day, in: reference, duration: TimeInterval(duration * 60))
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Picker("Duration", selection: $duration) {
                        ForEach(Self.durations, id: \.self) { minutes in
                            Text(Duration.seconds(minutes * 60).formatted(.units(allowed: [.hours, .minutes], width: .abbreviated)))
                                .tag(minutes)
                        }
                    }
                    DatePicker("Day", selection: $day, displayedComponents: .date)
                        .environment(\.timeZone, reference)
                } footer: {
                    Text("Ranked by the number of people in working hours, then awake (7:00–23:00), then the comfort margin.")
                }

                let results = suggestions
                if results.isEmpty {
                    Section {
                        Text("Add at least two places to get suggestions.")
                            .foregroundStyle(.secondary)
                    }
                }
                ForEach(Array(results.enumerated()), id: \.element.start) { index, slot in
                    Section {
                        SuggestionCard(rank: index + 1, slot: slot, places: places, style: style)
                        HStack {
                            Button {
                                copy(slot)
                            } label: {
                                Label("Copy", systemImage: "doc.on.doc")
                            }
                            Spacer()
                            Button {
                                eventDraft = EventDraft(slot: slot, places: places, style: style)
                            } label: {
                                Label("Calendar", systemImage: "calendar.badge.plus")
                            }
                            Spacer()
                            Button {
                                model.jump(to: slot.start)
                                dismiss()
                            } label: {
                                Label("Show", systemImage: "eye")
                            }
                        }
                        .buttonStyle(.borderless)
                        .labelStyle(.titleAndIcon)
                        .font(.subheadline)
                    }
                }
            }
            .navigationTitle("Suggest a time")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
            .onAppear { day = initialDay }
            .sheet(item: $eventDraft) { draft in
                EventEditor(draft: draft) { eventDraft = nil }
                    .ignoresSafeArea()
            }
        }
    }

    private func copy(_ slot: SlotSuggestion) {
        let line = SlotText.line(start: slot.start, places: places, style: style)
        UIPasteboard.general.string = Formatting.shortDate(slot.start, in: reference) + " · " + line
        model.showToast(String(localized: "Copied"))
    }
}

struct SuggestionCard: View {
    let rank: Int
    let slot: SlotSuggestion
    let places: [Place]
    let style: ClockStyle

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline) {
                Text(verbatim: "#\(rank)")
                    .font(.headline)
                    .foregroundStyle(.secondary)
                if let reference = places.first {
                    Text(Formatting.time(slot.start, in: reference.timeZone, style: style) + "–" + Formatting.time(slot.end, in: reference.timeZone, style: style))
                        .font(.title3.weight(.semibold).monospacedDigit())
                }
                Spacer()
                Text("\(slot.workingCount)/\(places.count) at work")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(Palette.working)
            }
            ForEach(places.indices, id: \.self) { index in
                let place = places[index]
                let status = index < slot.statuses.count ? slot.statuses[index] : .asleep
                HStack(spacing: 8) {
                    Image(systemName: Palette.symbol(for: status))
                        .foregroundStyle(Palette.color(for: status))
                        .frame(width: 20)
                    Text(place.name).lineLimit(1)
                    Spacer()
                    let offset = ZoneMath.dayOffset(of: place.timeZone, relativeTo: places[0].timeZone, at: slot.start)
                    if offset != 0 { DayBadge(offset: offset) }
                    Text(Formatting.time(slot.start, in: place.timeZone, style: style))
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                }
                .font(.subheadline)
            }
        }
        .padding(.vertical, 4)
    }
}
