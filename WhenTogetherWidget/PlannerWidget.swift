import SwiftUI
import WidgetKit
import AppIntents
import TimeCore

/// Pro widget (medium & large): who is at work, with −1 h / +1 h buttons.
struct PlannerWidget: Widget {
    let kind = "PlannerWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: ClockProvider(appliesHourOffset: true)) { entry in
            PlannerWidgetView(entry: entry)
        }
        .configurationDisplayName("Planner")
        .description("Who is at work, and move an hour forward or back. Requires WhenTogether Pro.")
        .supportedFamilies([.systemMedium, .systemLarge])
    }
}

struct PlannerWidgetView: View {
    let entry: ClockEntry
    @Environment(\.widgetFamily) private var family

    var body: some View {
        Group {
            if !entry.snapshot.isPro {
                LockedWidgetView()
            } else if entry.places.isEmpty {
                EmptyWidgetView()
            } else {
                planner
            }
        }
        .fontDesign(.rounded)
        .containerBackground(for: .widget) { WidgetBackground() }
    }

    private var maxRows: Int { family == .systemLarge ? 8 : 3 }

    private var planner: some View {
        let places = Array(entry.places.prefix(maxRows))
        let working = entry.places.filter { $0.isWorking(at: entry.displayDate) }.count
        return VStack(alignment: .leading, spacing: family == .systemLarge ? 8 : 5) {
            HStack(spacing: 6) {
                VStack(alignment: .leading, spacing: 0) {
                    if entry.offsetHours == 0 {
                        Text("Now").font(.caption.weight(.bold)).foregroundStyle(Palette.dayDivider)
                    } else {
                        Text(verbatim: (entry.offsetHours > 0 ? "+" : OffsetText.minus) + "\(abs(entry.offsetHours)) h")
                            .font(.caption.weight(.bold))
                            .foregroundStyle(Color.accentColor)
                    }
                    Text("\(working)/\(entry.places.count) at work")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Button(intent: ShiftHoursIntent(hours: -1)) {
                    Image(systemName: "chevron.left")
                }
                .accessibilityLabel(Text("One hour earlier"))
                if entry.offsetHours != 0 {
                    Button(intent: ShiftHoursIntent(hours: 0)) {
                        Image(systemName: "arrow.uturn.backward")
                    }
                    .accessibilityLabel(Text("Back to now"))
                }
                Button(intent: ShiftHoursIntent(hours: 1)) {
                    Image(systemName: "chevron.right")
                }
                .accessibilityLabel(Text("One hour later"))
            }
            .buttonStyle(.bordered)
            .buttonBorderShape(.circle)
            .controlSize(.small)

            ForEach(places) { place in
                ClockRow(place: place, reference: entry.places.first, date: entry.displayDate, style: entry.style)
            }
            Spacer(minLength: 0)
        }
        .widgetURL(URL(string: "whentogether://now"))
    }
}

struct LockedWidgetView: View {
    var body: some View {
        VStack(spacing: 6) {
            Image(systemName: "lock.fill")
                .font(.title2)
                .foregroundStyle(Color.accentColor)
            Text("WhenTogether Pro")
                .font(.headline)
            Text("Unlock medium and large widgets in the app.")
                .font(.caption)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .widgetURL(URL(string: "whentogether://pro"))
    }
}
