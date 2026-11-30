import SwiftUI
import TimeCore

/// Fixed (non-scrolling) header above each timeline row.
struct PlaceHeader: View {
    let place: Place
    let reference: Place?
    let instant: Date
    let style: ClockStyle
    var isPreview = false
    var onEdit: () -> Void = {}
    var onMakeReference: () -> Void = {}
    var onDelete: () -> Void = {}

    private var tz: TimeZone { place.timeZone }
    private var status: PlaceStatus { place.status(at: instant) }
    private var dayOffset: Int {
        guard let reference else { return 0 }
        return ZoneMath.dayOffset(of: tz, relativeTo: reference.timeZone, at: instant)
    }

    private var subtitle: String {
        var parts: [String] = []
        if place.name != place.cityName { parts.append(place.cityName) }
        let country = Formatting.country(place.countryCode)
        if !country.isEmpty { parts.append(country) }
        parts.append(Formatting.offset(of: place, reference: reference, at: instant))
        return parts.joined(separator: " · ")
    }

    var body: some View {
        HStack(alignment: .center, spacing: 10) {
            avatar
                .allowsHitTesting(false)

            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Text(place.name)
                        .font(.headline)
                        .lineLimit(1)
                    if place.id == reference?.id {
                        Image(systemName: "house.fill")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                            .accessibilityLabel(Text("Reference"))
                    }
                }
                Text(subtitle)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            .allowsHitTesting(false)

            Spacer(minLength: 4)

            VStack(alignment: .trailing, spacing: 2) {
                Text(timeText)
                    .font(.title3.weight(.semibold).monospacedDigit())
                    .contentTransition(.numericText())
                    .animation(.snappy, value: timeText)
                HStack(spacing: 4) {
                    if dayOffset != 0 { DayBadge(offset: dayOffset) }
                    Text(Formatting.shortDate(instant, in: tz))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .allowsHitTesting(false)

            if !isPreview {
                Menu {
                    Button(action: onEdit) { Label("Edit", systemImage: "pencil") }
                    if place.id != reference?.id {
                        Button(action: onMakeReference) { Label("Use as reference", systemImage: "house") }
                    }
                    Button(role: .destructive, action: onDelete) { Label("Delete", systemImage: "trash") }
                } label: {
                    Image(systemName: "ellipsis")
                        .font(.subheadline.weight(.semibold))
                        .frame(width: 28, height: 32)
                        .contentShape(Rectangle())
                }
                .accessibilityLabel(Text("Options for \(place.name)"))
            }
        }
        .padding(.horizontal, 12)
    }

    private var timeText: String { Formatting.time(instant, in: tz, style: style) }

    /// Country flag in a bubble tinted by availability, with a status badge that bounces
    /// when the person starts or stops working.
    private var avatar: some View {
        ZStack(alignment: .bottomTrailing) {
            Circle()
                .fill(Palette.color(for: status).opacity(0.18))
                .frame(width: 36, height: 36)
                .overlay {
                    if let flag = CountryFlag.emoji(for: place.countryCode) {
                        Text(verbatim: flag).font(.system(size: 20))
                    } else {
                        Image(systemName: "globe").foregroundStyle(.secondary)
                    }
                }
            Image(systemName: Palette.symbol(for: status))
                .font(.system(size: 8, weight: .bold))
                .foregroundStyle(.white)
                .frame(width: 16, height: 16)
                .background(Palette.color(for: status), in: Circle())
                .contentTransition(.symbolEffect(.replace))
                .symbolEffect(.bounce, value: status)
                .offset(x: 3, y: 3)
        }
        .animation(.snappy, value: status)
        .accessibilityElement()
        .accessibilityLabel(statusText)
    }

    private var statusText: Text {
        switch status {
        case .working: Text("Working hours")
        case .awake: Text("Awake")
        case .asleep: Text("Night")
        }
    }
}

/// "Tomorrow" / "Yesterday" / "+2 d" marker.
struct DayBadge: View {
    let offset: Int

    private var signedOffset: String {
        (offset > 0 ? "+" : OffsetText.minus) + String(abs(offset))
    }

    var body: some View {
        Group {
            switch offset {
            case 1: Text("Tomorrow")
            case -1: Text("Yesterday")
            default: Text("\(signedOffset) d")
            }
        }
        .font(.caption2.weight(.bold))
        .padding(.horizontal, 5)
        .padding(.vertical, 1)
        .background(Palette.dayDivider.opacity(0.15), in: Capsule())
        .foregroundStyle(Palette.dayDivider)
    }
}
