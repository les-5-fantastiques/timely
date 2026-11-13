//
//  DayTimelineView.swift
//  timely
//
//  The day as blocks on an hour scale, like a calendar: each event's block is
//  as tall as the event is long, with its icon and name. Events at the same time
//  sit side by side. A red line shows the current time on today.
//

import SwiftUI

struct DayTimelineView: View {
    let events: [TimelyEvent]
    let day: Date
    /// Press, hold and drag on a free spot draws a new event (5-minute steps, never
    /// over another event); called with its times when the finger lifts.
    var onDrawNewEvent: ((Date, Date) -> Void)? = nil

    /// Height of one hour on screen: tall enough for a 30-minute event to show its icon.
    private let hourHeight: CGFloat = 100
    /// Room on the left for the hour labels.
    private let gutter: CGFloat = 52

    /// The new event being drawn, and where the drag started.
    @State private var draft: (start: Date, end: Date)?
    @State private var anchor: Date?

    var body: some View {
        let hours = hourRange
        TimelineView(.everyMinute) { context in
            ZStack(alignment: .topLeading) {
                hourScale(hours)
                GeometryReader { geometry in
                    if let draft {
                        draftBlock(draft, hours: hours, width: geometry.size.width - gutter)
                    }
                    let columnsWidth = geometry.size.width - gutter
                    ForEach(Self.placed(events)) { item in
                        let top = y(for: item.start, hours: hours)
                        let height = max(y(for: item.end, hours: hours) - top, 30)
                        let width = columnsWidth / CGFloat(item.columns)
                        NavigationLink(value: item.event.id) {
                            EventBlock(event: item.event, height: height)
                        }
                        .buttonStyle(.plain)
                        .frame(width: width - 4, height: height - 2)
                        .offset(x: gutter + width * CGFloat(item.column), y: top + 1)
                    }
                    // Only when now is within the hours shown, so it never sticks to an edge.
                    if Calendar.current.isDate(context.date, inSameDayAs: day),
                       hours.contains(Calendar.current.component(.hour, from: context.date)) {
                        nowLine(at: y(for: context.date, hours: hours), width: geometry.size.width)
                    }
                }
            }
            .frame(height: hourHeight * CGFloat(hours.count))
            .contentShape(.rect)
            .coordinateSpace(.named("day"))
            .gesture(drawGesture(hours: hours), isEnabled: onDrawNewEvent != nil)
        }
        .padding(.top, 8)
    }

    // MARK: Drawing a new event

    /// Press and hold (so scrolling still works), then drag: the new event follows
    /// the finger, snapped to 5 minutes and kept inside the free time where it started.
    private func drawGesture(hours: Range<Int>) -> some Gesture {
        LongPressGesture(minimumDuration: 0.3)
            .sequenced(before: DragGesture(minimumDistance: 0, coordinateSpace: .named("day")))
            .onChanged { value in
                guard case .second(true, let drag?) = value else { return }
                let anchorTime = anchor ?? time(at: drag.startLocation.y, hours: hours)
                guard let gap = FreeTime.gap(around: anchorTime, events: events, day: day) else { return }
                if anchor == nil {
                    anchor = anchorTime
                    UIImpactFeedbackGenerator(style: .medium).impactOccurred()
                }
                // At least 30 minutes while just holding, so a long press alone gives a usable event.
                let current = time(at: drag.location.y, hours: hours)
                let target = abs(current.timeIntervalSince(anchorTime)) < FreeTime.step
                    ? anchorTime.addingTimeInterval(30 * 60) : current
                draft = FreeTime.range(from: anchorTime, to: target, in: gap)
            }
            .onEnded { _ in
                if let draft { onDrawNewEvent?(draft.start, draft.end) }
                draft = nil
                anchor = nil
            }
    }

    private func draftBlock(_ draft: (start: Date, end: Date), hours: Range<Int>, width: CGFloat) -> some View {
        let top = y(for: draft.start, hours: hours)
        let height = max(y(for: draft.end, hours: hours) - top, 8)
        return RoundedRectangle(cornerRadius: 10, style: .continuous)
            .fill(Palette.action.opacity(0.2))
            .overlay {
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .strokeBorder(Palette.action, style: StrokeStyle(lineWidth: 2, dash: [6, 4]))
            }
            .overlay(alignment: .topLeading) {
                Text((draft.start..<draft.end).formatted(.interval.hour().minute()))
                    .font(.subheadline.weight(.bold))
                    .monospacedDigit()
                    .foregroundStyle(Palette.action)
                    .padding(8)
            }
            .frame(width: width - 4, height: height)
            .offset(x: gutter, y: top)
            .allowsHitTesting(false)
    }

    /// The time of the day at a height of the scale.
    private func time(at y: CGFloat, hours: Range<Int>) -> Date {
        let dayStart = Calendar.current.startOfDay(for: day)
        let fromTop = min(max(Double(y / hourHeight), 0), Double(hours.count))
        return dayStart.addingTimeInterval((Double(hours.lowerBound) + fromTop) * 3600)
    }

    // MARK: Scale

    /// Only the hours that matter: from 1 hour before the first event to 1 hour
    /// after the last one ends, never before midnight or after the end of the day.
    private var hourRange: Range<Int> {
        let calendar = Calendar.current
        let dayStart = calendar.startOfDay(for: day)
        let startHours = events.map { max(0, Int($0.start.timeIntervalSince(dayStart) / 3600)) }
        let endHours = events.map { min(24, Int(($0.end.timeIntervalSince(dayStart) / 3600).rounded(.up))) }
        let first = max(0, (startHours.min() ?? 8) - 1)
        let last = min(24, (endHours.max() ?? 9) + 1)
        return first..<max(last, first + 1)
    }

    private func hourScale(_ hours: Range<Int>) -> some View {
        VStack(spacing: 0) {
            ForEach(Array(hours), id: \.self) { hour in
                HStack(alignment: .top, spacing: 6) {
                    Text(hourLabel(hour))
                        .font(.caption.weight(.semibold))
                        .monospacedDigit()
                        .foregroundStyle(Palette.secondaryText)
                        .frame(width: gutter - 6, alignment: .trailing)
                        // Centered on the line, like the Calendar app.
                        .offset(y: -7)
                    Rectangle()
                        .fill(Color(.separator))
                        .frame(height: 1)
                }
                .frame(height: hourHeight, alignment: .top)
                .id(Self.hourID(hour))
            }
        }
        .accessibilityHidden(true)
    }

    /// Lets the Today screen scroll to an hour of the scale.
    static func hourID(_ hour: Int) -> String {
        "timeline-hour-\(hour)"
    }

    /// Where to open the scale: an hour before now on today, otherwise the first event's hour.
    static func startHour(for events: [TimelyEvent], day: Date) -> Int {
        let calendar = Calendar.current
        if calendar.isDateInToday(day) {
            return max(0, calendar.component(.hour, from: .now) - 1)
        }
        return events.map { calendar.component(.hour, from: $0.start) }.min() ?? 7
    }

    private func hourLabel(_ hour: Int) -> String {
        let date = Calendar.current.date(bySettingHour: hour % 24, minute: 0, second: 0, of: day) ?? day
        return date.formatted(.dateTime.hour())
    }

    private func nowLine(at y: CGFloat, width: CGFloat) -> some View {
        HStack(spacing: 0) {
            Circle()
                .fill(.red)
                .frame(width: 10, height: 10)
            Rectangle()
                .fill(.red)
                .frame(height: 2)
        }
        .frame(width: width - gutter + 5)
        .offset(x: gutter - 5, y: y - 5)
        .accessibilityHidden(true)
    }

    /// Vertical position of a time of the day, clamped to the scale.
    private func y(for date: Date, hours: Range<Int>) -> CGFloat {
        let dayStart = Calendar.current.startOfDay(for: day)
        let hoursFromTop = date.timeIntervalSince(dayStart) / 3600 - Double(hours.lowerBound)
        let clamped = min(max(hoursFromTop, 0), Double(hours.count))
        return CGFloat(clamped) * hourHeight
    }

    // MARK: Overlapping events

    struct PlacedEvent: Identifiable {
        let event: TimelyEvent
        let start: Date
        let end: Date
        /// Which column it sits in, out of `columns` side by side.
        var column: Int
        var columns: Int

        var id: TimelyEvent.ID { event.id }
    }

    /// Events that overlap share the width: each one gets the first free column
    /// of its group, and every event of a group gets the group's column count.
    static func placed(_ events: [TimelyEvent]) -> [PlacedEvent] {
        let sorted = events.sorted { ($0.start, $0.end) < ($1.start, $1.end) }
        var result: [PlacedEvent] = []
        var group: [PlacedEvent] = []
        var groupEnd = Date.distantPast
        var columnEnds: [Date] = []

        func closeGroup() {
            let count = max(columnEnds.count, 1)
            result += group.map { var item = $0; item.columns = count; return item }
            group = []
            columnEnds = []
        }

        for event in sorted {
            // A zero-length event still gets a visible slot.
            let end = max(event.end, event.start.addingTimeInterval(15 * 60))
            if event.start >= groupEnd { closeGroup() }
            let column = columnEnds.firstIndex { $0 <= event.start } ?? columnEnds.count
            if column == columnEnds.count { columnEnds.append(end) } else { columnEnds[column] = end }
            group.append(PlacedEvent(event: event, start: event.start, end: end, column: column, columns: 1))
            groupEnd = max(groupEnd, end)
        }
        closeGroup()
        return result
    }
}

/// One event on the scale: its icon and name, plus its times when there's room.
private struct EventBlock: View {
    let event: TimelyEvent
    let height: CGFloat

    private var color: Color {
        event.hasIcon ? Color(hex: event.colorHex) : Color(.systemGray3)
    }

    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            // The icon on every block that has room for it, like on the watch.
            if height >= 34 {
                EventIconView(source: event.iconSource, size: min(44, height - 10))
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(event.label)
                    .font(.subheadline.weight(.bold))
                    .lineLimit(height >= 70 ? 2 : 1)
                if height >= 44 {
                    Text(timeRange)
                        .font(.caption)
                        .monospacedDigit()
                        .foregroundStyle(Palette.secondaryText)
                        .lineLimit(1)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.vertical, height >= 34 ? 5 : 3)
        .padding(.leading, 10)
        .padding(.trailing, 6)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background {
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(color.opacity(0.25))
        }
        // The event's color as a bar on the left, like the Calendar app.
        .overlay(alignment: .leading) {
            UnevenRoundedRectangle(topLeadingRadius: 10, bottomLeadingRadius: 10, style: .continuous)
                .fill(color)
                .frame(width: 5)
        }
        .clipShape(.rect(cornerRadius: 10, style: .continuous))
        .contentShape(.rect)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("\(event.label), \(timeRange)"))
        .accessibilityHint(Text("Opens this event"))
    }

    private var timeRange: String {
        (event.start..<max(event.end, event.start)).formatted(.interval.hour().minute())
    }
}

#Preview {
    NavigationStack {
        ScrollView {
            DayTimelineView(events: TimelyStore.mockEvents, day: .now)
                .padding(.horizontal)
        }
    }
    .environment(TimelyStore.mock())
}
