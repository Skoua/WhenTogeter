import SwiftUI
import WidgetKit
import TimeCore

/// Free widget: small (Home Screen, StandBy) and Lock Screen accessories.
struct ClocksWidget: Widget {
    let kind = "ClocksWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: ClockProvider(appliesHourOffset: false)) { entry in
            ClocksWidgetView(entry: entry)
        }
        .configurationDisplayName("Clocks")
        .description("The current time of your places and who is at work.")
        .supportedFamilies([.systemSmall, .accessoryRectangular, .accessoryInline, .accessoryCircular])
    }
}

struct ClocksWidgetView: View {
    let entry: ClockEntry
    @Environment(\.widgetFamily) private var family

    var body: some View {
        content
            .fontDesign(.rounded)
            .widgetURL(URL(string: "whentogether://now"))
            .containerBackground(for: .widget) {
                switch family {
                case .systemSmall: WidgetBackground()
                default: Color.clear
                }
            }
    }

    @ViewBuilder
    private var content: some View {
        if entry.places.isEmpty {
            EmptyWidgetView()
        } else {
            switch family {
            case .accessoryInline:
                InlineClocks(entry: entry)
            case .accessoryCircular:
                CircularClock(entry: entry)
            case .accessoryRectangular:
                RectangularClocks(entry: entry)
            default:
                SmallClocks(entry: entry)
            }
        }
    }
}

struct SmallClocks: View {
    let entry: ClockEntry

    var body: some View {
        let places = Array(entry.places.prefix(4))
        VStack(alignment: .leading, spacing: 6) {
            ForEach(places) { place in
                ClockRow(place: place, reference: entry.places.first, date: entry.displayDate, style: entry.style, compact: true)
            }
            Spacer(minLength: 0)
        }
    }
}

struct RectangularClocks: View {
    let entry: ClockEntry

    var body: some View {
        VStack(alignment: .leading, spacing: 1) {
            ForEach(Array(entry.places.prefix(3))) { place in
                HStack(spacing: 4) {
                    Image(systemName: place.isWorking(at: entry.displayDate) ? "briefcase.fill" : "circle")
                        .font(.system(size: 8))
                        .widgetAccentable()
                    Text(place.name).lineLimit(1)
                    Spacer(minLength: 2)
                    Text(Formatting.time(entry.displayDate, in: place.timeZone, style: entry.style))
                        .monospacedDigit()
                        .fontWeight(.semibold)
                }
                .font(.system(size: 13))
            }
        }
    }
}

struct InlineClocks: View {
    let entry: ClockEntry

    var body: some View {
        let others = entry.places.count > 1 ? Array(entry.places.dropFirst().prefix(2)) : Array(entry.places.prefix(1))
        Text(others.map { "\($0.name) \(Formatting.time(entry.displayDate, in: $0.timeZone, style: entry.style))" }.joined(separator: " · "))
    }
}

struct CircularClock: View {
    let entry: ClockEntry

    var body: some View {
        let place = entry.places.count > 1 ? entry.places[1] : entry.places[0]
        ZStack {
            AccessoryWidgetBackground()
            VStack(spacing: 0) {
                Text(String(place.name.prefix(3)).uppercased())
                    .font(.system(size: 10, weight: .semibold))
                    .widgetAccentable()
                Text(Formatting.time(entry.displayDate, in: place.timeZone, style: .twentyFourHour))
                    .font(.system(size: 14, weight: .bold).monospacedDigit())
                    .minimumScaleFactor(0.6)
            }
        }
    }
}

/// One place: name, status and local time.
struct ClockRow: View {
    let place: Place
    let reference: Place?
    let date: Date
    let style: ClockStyle
    var compact = false

    @Environment(\.widgetRenderingMode) private var renderingMode

    var body: some View {
        let status = place.status(at: date)
        let dayOffset = reference.map { ZoneMath.dayOffset(of: place.timeZone, relativeTo: $0.timeZone, at: date) } ?? 0
        HStack(spacing: 6) {
            Image(systemName: Palette.symbol(for: status))
                .font(.system(size: compact ? 9 : 11))
                .foregroundStyle(renderingMode == .fullColor ? Palette.color(for: status) : Color.primary)
                .widgetAccentable()
                .frame(width: compact ? 12 : 16)
            if !compact, let flag = CountryFlag.emoji(for: place.countryCode) {
                Text(verbatim: flag).font(.system(size: 18))
            }
            VStack(alignment: .leading, spacing: 0) {
                Text(place.name)
                    .font(compact ? .caption.weight(.semibold) : .subheadline.weight(.semibold))
                    .lineLimit(1)
                if !compact {
                    Text(statusText(status))
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            }
            Spacer(minLength: 2)
            if dayOffset != 0 {
                Text(verbatim: (dayOffset > 0 ? "+" : OffsetText.minus) + String(abs(dayOffset)))
                    .font(.system(size: compact ? 8 : 10, weight: .bold))
                    .foregroundStyle(.secondary)
                    .baselineOffset(compact ? 5 : 6)
            }
            Text(Formatting.time(date, in: place.timeZone, style: style))
                .font(compact ? .callout.weight(.semibold).monospacedDigit() : .title3.weight(.semibold).monospacedDigit())
                .minimumScaleFactor(0.7)
                .lineLimit(1)
        }
    }

    private func statusText(_ status: PlaceStatus) -> LocalizedStringKey {
        switch status {
        case .working: "At work"
        case .awake: "Awake"
        case .asleep: "Night"
        }
    }
}

struct WidgetBackground: View {
    var body: some View {
        Color(uiColor: .systemBackground)
    }
}

struct EmptyWidgetView: View {
    @Environment(\.widgetFamily) private var family

    var body: some View {
        switch family {
        case .accessoryInline:
            Text("Add places in WhenTogether")
        case .accessoryCircular:
            ZStack {
                AccessoryWidgetBackground()
                Image(systemName: "globe")
            }
        default:
            VStack(alignment: .leading, spacing: 4) {
                Image(systemName: "globe.europe.africa.fill")
                    .font(.title2)
                    .foregroundStyle(Color.accentColor)
                Text("Add places in WhenTogether")
                    .font(.caption)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
    }
}
