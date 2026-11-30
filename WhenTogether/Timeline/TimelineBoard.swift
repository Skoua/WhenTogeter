import SwiftUI
import TimeCore

/// The multi-row timeline. A transparent horizontal `ScrollView` provides native scrolling,
/// momentum and quarter-hour snapping; the rows are drawn in a `Canvas` for the visible window
/// only, so every row stays perfectly aligned on the same instant whatever the zone.
struct TimelineBoard: View {
    let places: [Place]
    /// Instant shown in the headers (now when following, the cursor otherwise).
    let instant: Date
    let style: ClockStyle
    var onEdit: (Place) -> Void = { _ in }
    var onMakeReference: (Place) -> Void = { _ in }
    var onDelete: (Place) -> Void = { _ in }
    var isPreview = false

    @Environment(AppModel.self) private var model
    @State private var position = ScrollPosition(edge: .leading)
    @State private var offsetX: CGFloat = 0
    @State private var viewportWidth: CGFloat = 0
    @State private var phase: ScrollPhase = .idle
    @State private var quarterTick = 0
    @State private var cache = StripCache()

    static let pointsPerHour: CGFloat = 56
    static let headerHeight: CGFloat = 54
    static let stripHeight: CGFloat = 40
    static let rowSpacing: CGFloat = 14
    static var rowHeight: CGFloat { headerHeight + stripHeight + rowSpacing }

    private var pph: CGFloat { Self.pointsPerHour }
    private var contentWidth: CGFloat {
        CGFloat(model.rangeEnd.timeIntervalSince(model.rangeStart) / 3600) * pph
    }
    private var totalHeight: CGFloat {
        CGFloat(places.count) * Self.rowHeight - Self.rowSpacing
    }

    private func contentX(for date: Date) -> CGFloat {
        CGFloat(date.timeIntervalSince(model.rangeStart) / 3600) * pph
    }

    private func date(atContentX x: CGFloat) -> Date {
        model.rangeStart.addingTimeInterval(Double(x / pph) * 3600)
    }

    var body: some View {
        GeometryReader { geo in
            ScrollView(.vertical) {
                ZStack(alignment: .topLeading) {
                    canvas(width: geo.size.width)
                    scroller
                    headers
                }
                .frame(width: geo.size.width, height: totalHeight, alignment: .topLeading)
                .padding(.vertical, 12)
            }
            .onChange(of: geo.size.width, initial: true) { _, width in
                viewportWidth = width
                scrollToCursor(animated: false)
            }
        }
        .onChange(of: model.scrollRequest) { scrollToCursor(animated: model.scrollAnimated) }
        .onChange(of: model.rangeStart) { scrollToCursor(animated: false) }
        .sensoryFeedback(.selection, trigger: quarterTick)
    }

    // MARK: Scrolling

    private var scroller: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            Color.clear
                .frame(width: contentWidth, height: totalHeight)
                .contentShape(Rectangle())
                .onTapGesture { location in
                    model.jump(to: date(atContentX: location.x))
                }
        }
        .scrollPosition($position)
        .scrollTargetBehavior(QuarterHourSnapping(pointsPerStep: pph / 4))
        .onScrollPhaseChange { _, newPhase in phase = newPhase }
        .onScrollGeometryChange(for: CGFloat.self, of: { $0.contentOffset.x }) { _, newOffset in
            offsetX = newOffset
            guard phase.isUserDriven, viewportWidth > 0 else { return }
            let center = newOffset + viewportWidth / 2
            model.userScrolled(to: date(atContentX: center))
            let tick = Int((center / (pph / 4)).rounded())
            if tick != quarterTick { quarterTick = tick }
        }
        .frame(height: totalHeight)
        .accessibilityElement()
        .accessibilityLabel(Text("Timeline"))
        .accessibilityHint(Text("Swipe left or right with three fingers to change the time."))
        .accessibilityAdjustableAction { direction in
            let step: TimeInterval = direction == .increment ? 900 : -900
            model.jump(to: model.displayedInstant(now: Date()).addingTimeInterval(step), animated: false)
        }
    }

    private func scrollToCursor(animated: Bool) {
        guard viewportWidth > 0 else { return }
        let target = min(max(contentX(for: model.cursor) - viewportWidth / 2, 0), max(contentWidth - viewportWidth, 0))
        if animated {
            withAnimation(.snappy) { position.scrollTo(x: target) }
        } else {
            position.scrollTo(x: target)
            offsetX = target
        }
    }

    // MARK: Drawing

    private func canvas(width: CGFloat) -> some View {
        let visibleStart = date(atContentX: offsetX - pph)
        let visibleEnd = date(atContentX: offsetX + width + pph)
        let rows = places.map { cache.cells(for: $0, from: visibleStart, to: visibleEnd, style: style) }
        let overlap = cache.overlap(for: places, from: visibleStart, to: visibleEnd)
        let rangeStart = model.rangeStart
        let offset = offsetX
        let scale = self.pph
        let now = Date()
        let showsNowMarker = !model.followsNow

        let stripH = Self.stripHeight
        let rowH = Self.rowHeight
        let headerH = Self.headerHeight

        return Canvas { context, size in
            func x(_ d: Date) -> CGFloat {
                CGFloat(d.timeIntervalSince(rangeStart) / 3600) * scale - offset
            }

            // Rows
            for (index, cells) in rows.enumerated() {
                let y = CGFloat(index) * rowH + headerH
                let rowRect = CGRect(x: 0, y: y, width: size.width, height: stripH)
                context.drawLayer { layer in
                    layer.clip(to: Path(roundedRect: rowRect, cornerRadius: 12))
                    var sun = layer.resolve(Image(systemName: "sun.max.fill"))
                    sun.shading = .color(Palette.sun)
                    var moon = layer.resolve(Image(systemName: "moon.stars.fill"))
                    moon.shading = .color(Palette.moon)
                    for cell in cells {
                        let x0 = x(cell.start), x1 = x(cell.end)
                        guard x1 >= 0, x0 <= size.width else { continue }
                        let rect = CGRect(x: x0, y: y, width: x1 - x0, height: stripH)
                        layer.fill(Path(rect), with: .color(Palette.background(forHour: cell.hour)))
                        layer.fill(Path(CGRect(x: x0, y: y, width: 0.5, height: stripH)),
                                   with: .color(Palette.foreground(forHour: cell.hour).opacity(0.12)))
                        for span in cell.workingSpans {
                            let sx0 = x(span.start), sx1 = x(span.end)
                            layer.fill(Path(CGRect(x: sx0, y: y + stripH - 5, width: sx1 - sx0, height: 5)),
                                       with: .color(Palette.working))
                        }
                        if cell.isStartOfDay {
                            layer.fill(Path(CGRect(x: x0, y: y, width: 2, height: stripH)), with: .color(Palette.dayDivider))
                        }
                        let text = Text(cell.label)
                            .font(.system(size: cell.isStartOfDay ? 11 : 13, weight: cell.isStartOfDay ? .bold : .medium, design: .rounded).monospacedDigit())
                            .foregroundStyle(cell.isStartOfDay ? Palette.dayDivider : Palette.foreground(forHour: cell.hour))
                        layer.draw(text, at: CGPoint(x: (x0 + x1) / 2, y: y + stripH / 2 - 2), anchor: .center)
                        // A little sun at noon and a moon at midnight.
                        if cell.hour == 12 || cell.isStartOfDay {
                            let icon = CGRect(x: x1 - 13, y: y + 3, width: 10, height: 10)
                            layer.draw(cell.hour == 12 ? sun : moon, in: icon)
                        }
                    }
                    if showsNowMarker {
                        let nx = x(now)
                        if nx >= 0 && nx <= size.width {
                            var dash = Path()
                            dash.move(to: CGPoint(x: nx, y: y))
                            dash.addLine(to: CGPoint(x: nx, y: y + stripH))
                            layer.stroke(dash, with: .color(Palette.dayDivider.opacity(0.8)), style: StrokeStyle(lineWidth: 1, dash: [3, 3]))
                        }
                    }
                }
            }

            guard !rows.isEmpty else { return }
            let top = headerH - 4
            let bottom = CGFloat(rows.count - 1) * rowH + headerH + stripH + 4

            // Overlap band: everyone is in working hours.
            for interval in overlap {
                let x0 = x(interval.start), x1 = x(interval.end)
                guard x1 >= 0, x0 <= size.width else { continue }
                let band = Path(roundedRect: CGRect(x: x0, y: top, width: x1 - x0, height: bottom - top), cornerRadius: 8)
                context.fill(band, with: .color(Palette.overlap.opacity(0.14)))
                context.stroke(band, with: .color(Palette.overlap.opacity(0.75)), lineWidth: 1.5)
            }

            // Cursor
            let cx = size.width / 2
            context.fill(Path(roundedRect: CGRect(x: cx - 1.5, y: top - 6, width: 3, height: bottom - top + 12), cornerRadius: 1.5),
                         with: .color(.accentColor))
            context.fill(Path(ellipseIn: CGRect(x: cx - 7, y: top - 13, width: 14, height: 14)), with: .color(.white))
            context.fill(Path(ellipseIn: CGRect(x: cx - 5, y: top - 11, width: 10, height: 10)), with: .color(.accentColor))
        }
        .frame(width: width, height: totalHeight)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    // MARK: Headers

    private var headers: some View {
        VStack(alignment: .leading, spacing: Self.stripHeight + Self.rowSpacing) {
            ForEach(places) { place in
                PlaceHeader(
                    place: place,
                    reference: places.first,
                    instant: instant,
                    style: style,
                    isPreview: isPreview,
                    onEdit: { onEdit(place) },
                    onMakeReference: { onMakeReference(place) },
                    onDelete: { onDelete(place) }
                )
                .frame(height: Self.headerHeight, alignment: .top)
            }
        }
        .padding(.horizontal, 4)
    }
}

/// Snaps the scroll target so that the centre of the viewport lands on a quarter hour.
struct QuarterHourSnapping: ScrollTargetBehavior {
    var pointsPerStep: CGFloat

    func updateTarget(_ target: inout ScrollTarget, context: TargetContext) {
        let half = context.containerSize.width / 2
        let center = target.rect.minX + half
        let snapped = (center / pointsPerStep).rounded() * pointsPerStep
        let maxOffset = max(context.contentSize.width - context.containerSize.width, 0)
        target.rect.origin.x = min(max(snapped - half, 0), maxOffset)
    }
}

extension ScrollPhase {
    var isUserDriven: Bool {
        switch self {
        case .tracking, .interacting, .decelerating: true
        default: false
        }
    }
}
