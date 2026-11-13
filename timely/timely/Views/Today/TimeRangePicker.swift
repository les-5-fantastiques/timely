//
//  TimeRangePicker.swift
//  timely
//
//  Picks an event's start and end on a graph of the day, like a calendar:
//  the existing events are shown, and the new one can only go in the free time
//  between them, since nothing should overlap. Times snap to 5 minutes.
//
//  - Press, hold and drag on a free spot: draws the new event from there.
//  - Tap a free spot: moves the new event there (same length when it fits).
//  - Drag the top or bottom handle: changes the start or the end.
//

import SwiftUI

/// Free-time math shared by the form and the Day view.
enum FreeTime {
    /// Times go by 5 minutes.
    static let step: TimeInterval = 5 * 60

    /// The nearest multiple of 5 minutes.
    static func snapped(_ date: Date) -> Date {
        Date(timeIntervalSinceReferenceDate: (date.timeIntervalSinceReferenceDate / step).rounded() * step)
    }

    /// The free time around `time`: from the end of the event before to the start
    /// of the event after, within the day. `nil` when `time` is inside an event.
    static func gap(around time: Date, events: [TimelyEvent], day: Date) -> ClosedRange<Date>? {
        let calendar = Calendar.current
        let dayStart = calendar.startOfDay(for: day)
        let dayEnd = calendar.date(byAdding: .day, value: 1, to: dayStart) ?? dayStart
        if events.contains(where: { $0.start <= time && time < $0.end }) { return nil }
        let lower = events.map(\.end).filter { $0 <= time }.max() ?? dayStart
        let upper = events.map(\.start).filter { $0 > time }.min() ?? dayEnd
        return max(lower, dayStart)...min(upper, dayEnd)
    }

    /// The first event the range overlaps, if any.
    static func overlap(start: Date, end: Date, events: [TimelyEvent]) -> TimelyEvent? {
        events.first { $0.start < end && start < $0.end }
    }

    /// The range from `anchor` to `current` (either way), snapped, at least
    /// 5 minutes, and kept inside the free time around `anchor`.
    static func range(from anchor: Date, to current: Date, in gap: ClosedRange<Date>) -> (start: Date, end: Date) {
        var start = snapped(min(anchor, current))
        var end = snapped(max(anchor, current))
        start = max(start, gap.lowerBound)
        end = min(end, gap.upperBound)
        if end.timeIntervalSince(start) < step {
            // At least 5 minutes, toward the free side.
            if start.addingTimeInterval(step) <= gap.upperBound {
                end = start.addingTimeInterval(step)
            } else {
                start = end.addingTimeInterval(-step)
            }
        }
        return (start, end)
    }
}

struct TimeRangePicker: View {
    let day: Date
    /// The day's other events, shown greyed out: the new one can't overlap them.
    let events: [TimelyEvent]
    @Binding var start: Date
    @Binding var end: Date

    private let hourHeight: CGFloat = 72
    private let gutter: CGFloat = 48
    /// Where the press-and-drag started, while drawing.
    @State private var anchor: Date?

    private var dayStart: Date { Calendar.current.startOfDay(for: day) }

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                ZStack(alignment: .topLeading) {
                    hourLines
                    GeometryReader { geometry in
                        let width = geometry.size.width - gutter
                        ForEach(events) { event in
                            existingBlock(event)
                                .frame(width: width - 4, height: max(y(event.end) - y(event.start), 18) - 2)
                                .offset(x: gutter, y: y(event.start) + 1)
                        }
                        selection(width: width)
                    }
                }
                .frame(height: hourHeight * 24)
                .contentShape(.rect)
                .coordinateSpace(.named("timeline"))
                .onTapGesture(coordinateSpace: .named("timeline")) { location in
                    moveSelection(to: time(at: location.y))
                }
                .gesture(drawGesture)
            }
            .frame(height: 380)
            .onAppear {
                let hour = max(0, Calendar.current.component(.hour, from: start) - 1)
                proxy.scrollTo(hour, anchor: .top)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("Time on the day"))
        .accessibilityValue(Text((start..<max(end, start)).formatted(.interval.hour().minute())))
        .accessibilityHint(Text("Use the Starts and Ends pickers below to change it"))
    }

    // MARK: Drawing

    private var hourLines: some View {
        VStack(spacing: 0) {
            ForEach(0..<24, id: \.self) { hour in
                HStack(alignment: .top, spacing: 6) {
                    Text((Calendar.current.date(bySettingHour: hour, minute: 0, second: 0, of: day) ?? day)
                        .formatted(.dateTime.hour()))
                        .font(.caption2.weight(.semibold))
                        .monospacedDigit()
                        .foregroundStyle(Palette.secondaryText)
                        .frame(width: gutter - 6, alignment: .trailing)
                        .offset(y: -6)
                    Rectangle()
                        .fill(Color(.separator))
                        .frame(height: 1)
                }
                .frame(height: hourHeight, alignment: .top)
                .id(hour)
            }
        }
    }

    private func existingBlock(_ event: TimelyEvent) -> some View {
        HStack(spacing: 6) {
            EventIconView(source: event.iconSource, size: 20)
            Text(event.label)
                .font(.caption.weight(.semibold))
                .lineLimit(1)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 6)
        .frame(maxHeight: .infinity, alignment: .top)
        .padding(.top, 2)
        .background {
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(Color(.systemGray5))
        }
        .foregroundStyle(Palette.secondaryText)
        .allowsHitTesting(false)
    }

    private func selection(width: CGFloat) -> some View {
        let isOverlapping = FreeTime.overlap(start: start, end: end, events: events) != nil
        let color: Color = isOverlapping ? .red : Palette.action
        let top = y(start)
        let height = max(y(end) - top, 6)
        return ZStack(alignment: .topLeading) {
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(color.opacity(0.25))
                .overlay {
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .strokeBorder(color, lineWidth: 2)
                }
                .overlay(alignment: .topLeading) {
                    Text((start..<max(end, start)).formatted(.interval.hour().minute()))
                        .font(.caption.weight(.bold))
                        .monospacedDigit()
                        .foregroundStyle(color)
                        .padding(.horizontal, 8)
                        .padding(.top, 4)
                        .opacity(height >= 22 ? 1 : 0)
                }
                .frame(width: width - 4, height: height)
            // The handles change the start and the end.
            handle(color: color, isStart: true)
                .position(x: width - 28, y: 0)
            handle(color: color, isStart: false)
                .position(x: 24, y: height)
        }
        .frame(width: width - 4, height: height, alignment: .topLeading)
        .offset(x: gutter, y: top)
    }

    private func handle(color: Color, isStart: Bool) -> some View {
        Circle()
            .fill(.white)
            .overlay { Circle().strokeBorder(color, lineWidth: 2) }
            .frame(width: 14, height: 14)
            // A bigger invisible area, easy to grab with a finger.
            .frame(width: 44, height: 44)
            .contentShape(.rect)
            .highPriorityGesture(
                DragGesture(minimumDistance: 0, coordinateSpace: .named("timeline"))
                    .onChanged { value in
                        guard let gap = FreeTime.gap(around: start.addingTimeInterval(1), events: events, day: day) else { return }
                        let time = FreeTime.snapped(time(at: value.location.y))
                        if isStart {
                            start = min(max(time, gap.lowerBound), end.addingTimeInterval(-FreeTime.step))
                        } else {
                            end = max(min(time, gap.upperBound), start.addingTimeInterval(FreeTime.step))
                        }
                    }
            )
    }

    // MARK: Gestures

    /// Press and hold, then drag: draws the new event inside the free time where it started.
    private var drawGesture: some Gesture {
        LongPressGesture(minimumDuration: 0.3)
            .sequenced(before: DragGesture(minimumDistance: 0, coordinateSpace: .named("timeline")))
            .onChanged { value in
                guard case .second(true, let drag?) = value else { return }
                let anchorTime = anchor ?? time(at: drag.startLocation.y)
                guard let gap = FreeTime.gap(around: anchorTime, events: events, day: day) else { return }
                if anchor == nil {
                    anchor = anchorTime
                    UIImpactFeedbackGenerator(style: .medium).impactOccurred()
                }
                let range = FreeTime.range(from: anchorTime, to: time(at: drag.location.y), in: gap)
                start = range.start
                end = range.end
            }
            .onEnded { _ in anchor = nil }
    }

    /// Moves the new event to a tapped free spot, keeping its length when it fits.
    private func moveSelection(to time: Date) {
        let newStart = FreeTime.snapped(time)
        guard let gap = FreeTime.gap(around: newStart, events: events, day: day) else { return }
        let length = max(end.timeIntervalSince(start), FreeTime.step)
        let range = FreeTime.range(from: newStart, to: newStart.addingTimeInterval(length), in: gap)
        start = range.start
        end = range.end
    }

    // MARK: Positions

    private func y(_ date: Date) -> CGFloat {
        let hours = date.timeIntervalSince(dayStart) / 3600
        return CGFloat(min(max(hours, 0), 24)) * hourHeight
    }

    private func time(at y: CGFloat) -> Date {
        let hours = min(max(Double(y / hourHeight), 0), 24)
        return dayStart.addingTimeInterval(hours * 3600)
    }
}
