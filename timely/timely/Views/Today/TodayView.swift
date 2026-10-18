//
//  TodayView.swift
//  timely
//
//  Today's events exactly as the watch receives them.
//

import SwiftUI

struct TodayView: View {
    @Environment(TimelyStore.self) private var store
    @State private var path: [TimelyEvent.ID] = []

    private var eventsWithoutIcon: [TimelyEvent] {
        store.events.filter { !$0.hasIcon }
    }

    private var isShowingToday: Bool {
        Calendar.current.isDateInToday(store.selectedDate)
    }

    private var title: String {
        let calendar = Calendar.current
        if calendar.isDateInToday(store.selectedDate) { return String(localized: "Today") }
        if calendar.isDateInTomorrow(store.selectedDate) { return String(localized: "Tomorrow") }
        if calendar.isDateInYesterday(store.selectedDate) { return String(localized: "Yesterday") }
        return store.selectedDate.formatted(.dateTime.weekday(.wide))
    }

    var body: some View {
        NavigationStack(path: $path) {
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    if store.calendarAccess == .granted {
                        DateBar()
                    } else {
                        Text(store.selectedDate.formatted(.dateTime.weekday(.wide).month(.wide).day()))
                            .font(.subheadline)
                            .foregroundStyle(Palette.secondaryText)
                    }

                    content
                }
                .padding(.horizontal)
                .padding(.bottom)
            }
            .background { Color(.systemGroupedBackground).ignoresSafeArea() }
            .navigationTitle(title)
            .toolbar {
                if !isShowingToday && store.calendarAccess == .granted {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button("Today") { store.showDate(.now) }
                    }
                }
            }
            .navigationDestination(for: TimelyEvent.ID.self) { id in
                EventDetailView(eventID: id)
            }
        }
    }

    @ViewBuilder
    private var content: some View {
        switch store.calendarAccess {
        case .denied:
            CalendarDeniedView()
        case .notDetermined:
            CalendarRequestView()
        case .granted:
            if store.events.isEmpty {
                ContentUnavailableView {
                    Label(isShowingToday ? "No events today" : "No events this day", systemImage: "calendar")
                } description: {
                    Text("Events you add in the Calendar will show up here.")
                }
                .padding(.top, 40)
            } else {
                if let firstMissing = eventsWithoutIcon.first {
                    MissingIconBanner(count: eventsWithoutIcon.count) {
                        path.append(firstMissing.id)
                    }
                }
                ForEach(store.events) { event in
                    NavigationLink(value: event.id) {
                        EventRow(event: event)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }
}

// MARK: - Date bar

/// Previous day, a date picker for any day, next day.
private struct DateBar: View {
    @Environment(TimelyStore.self) private var store

    var body: some View {
        HStack(spacing: 8) {
            Button {
                store.showDay(offset: -1)
            } label: {
                Image(systemName: "chevron.left")
                    .font(.headline)
                    .frame(width: 44, height: 44)
                    .contentShape(.rect)
            }
            .accessibilityLabel(Text("Previous day"))

            DatePicker(
                "Date",
                selection: Binding(
                    get: { store.selectedDate },
                    set: { store.showDate($0) }
                ),
                displayedComponents: .date
            )
            .labelsHidden()
            .frame(maxWidth: .infinity)

            Button {
                store.showDay(offset: 1)
            } label: {
                Image(systemName: "chevron.right")
                    .font(.headline)
                    .frame(width: 44, height: 44)
                    .contentShape(.rect)
            }
            .accessibilityLabel(Text("Next day"))
        }
        .tint(Palette.action)
        .padding(.horizontal, 4)
        .background {
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(Color(.secondarySystemGroupedBackground))
        }
    }
}

// MARK: - Row

struct EventRow: View {
    let event: TimelyEvent

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        // Stack vertically at accessibility text sizes so nothing gets cut.
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 10))
            : AnyLayout(HStackLayout(spacing: 14))

        layout {
            EventIconView(source: event.iconSource, size: 52)

            VStack(alignment: .leading, spacing: 3) {
                Text(event.label)
                    .font(.headline)
                if let location = event.location, !location.isEmpty {
                    Label(location, systemImage: "mappin.and.ellipse")
                        .font(.subheadline)
                        .foregroundStyle(Palette.secondaryText)
                        .labelStyle(.titleAndIcon)
                }
                if !event.hasIcon {
                    Text("No icon yet")
                        .font(.subheadline)
                        .foregroundStyle(Palette.secondaryText)
                }
                if event.hasParentNote {
                    Label("Your note", systemImage: "text.bubble.fill")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(Palette.action)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            Text(event.start, format: .dateTime.hour().minute())
                .font(.title2.bold())
                .monospacedDigit()
        }
        .card()
        .contentShape(.rect)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityText)
        .accessibilityHint(Text("Opens the icon for this event"))
    }

    private var accessibilityText: Text {
        var parts = [
            event.label,
            event.start.formatted(date: .omitted, time: .shortened),
            event.iconSource.accessibilityDescription
        ]
        if let location = event.location, !location.isEmpty {
            parts.append(location)
        }
        if event.hasParentNote {
            parts.append(String(localized: "Has your note"))
        }
        return Text(parts.joined(separator: ", "))
    }
}

// MARK: - Banner

private struct MissingIconBanner: View {
    let count: Int
    let onChoose: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: "questionmark")
                .font(.headline.weight(.heavy))
                .foregroundStyle(Palette.warning)
                .frame(width: 32, height: 32)
                .background { Circle().fill(.black) }
                .accessibilityHidden(true)

            Text("^[\(count) event](inflect: true) has no icon")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.black)
                .frame(maxWidth: .infinity, alignment: .leading)

            Button("Choose", action: onChoose)
                .font(.subheadline.weight(.bold))
                .foregroundStyle(.white)
                .padding(.horizontal, 16)
                .frame(minHeight: 44)
                .background { Capsule().fill(.black) }
        }
        .padding(12)
        .background {
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(Palette.warning)
        }
    }
}

// MARK: - Calendar access states

private struct CalendarDeniedView: View {
    @Environment(\.openURL) private var openURL

    var body: some View {
        VStack(spacing: 14) {
            Image(systemName: "calendar.badge.exclamationmark")
                .font(.system(size: 44))
                .foregroundStyle(Palette.secondaryText)
                .accessibilityHidden(true)
            Text("Timely can't see the Calendar")
                .font(.title3.bold())
                .multilineTextAlignment(.center)
            Text("To show today's events, allow Timely to use the Calendar in Settings.")
                .font(.body)
                .foregroundStyle(Palette.secondaryText)
                .multilineTextAlignment(.center)
            Button {
                if let url = URL(string: UIApplication.openSettingsURLString) {
                    openURL(url)
                }
            } label: {
                Label("Open Settings", systemImage: "gear")
            }
            .buttonStyle(FilledButtonStyle())
        }
        .frame(maxWidth: .infinity)
        .card(padding: 24)
        .padding(.top, 20)
    }
}

private struct CalendarRequestView: View {
    @Environment(TimelyStore.self) private var store

    var body: some View {
        VStack(spacing: 14) {
            Image(systemName: "calendar")
                .font(.system(size: 44))
                .foregroundStyle(Palette.action)
                .accessibilityHidden(true)
            Text("Timely needs the Calendar to show today's events.")
                .font(.body)
                .multilineTextAlignment(.center)
            Button("Allow Calendar") {
                Task { await store.requestCalendarAccess() }
            }
            .buttonStyle(FilledButtonStyle())
        }
        .frame(maxWidth: .infinity)
        .card(padding: 24)
        .padding(.top, 20)
    }
}

#Preview("Today") {
    TodayView()
        .environment(TimelyStore.mock())
}

#Preview("Empty") {
    TodayView()
        .environment(TimelyStore(events: [], rules: [], calendarAccess: .granted))
}

#Preview("Denied") {
    TodayView()
        .environment(TimelyStore.mock(calendarAccess: .denied))
}
