//
//  AddEventView.swift
//  timely
//
//  Adds an event from the app. It's saved in the iPhone's Calendar, so it also
//  shows in the Calendar app, gets its icon automatically and goes to the watch.
//

import SwiftUI

struct AddEventView: View {
    @Environment(TimelyStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    @State private var title = ""
    @State private var start: Date
    @State private var end: Date
    @State private var location = ""
    @State private var details = ""
    @State private var saveError: String?
    @FocusState private var isTitleFocused: Bool
    /// The other events of the chosen day: the new one goes in the free time between them.
    @State private var dayEvents: [TimelyEvent] = []
    /// True when the times came from a drag on the Day view: they're kept as drawn.
    private let hasChosenTimes: Bool

    /// With `start` and `end` from a drag on the Day view; otherwise at the next
    /// full hour on the day being looked at (9 AM on other days), for an hour,
    /// moved to the first free time when that's taken.
    init(day: Date, start: Date? = nil, end: Date? = nil) {
        let calendar = Calendar.current
        let defaultStart: Date
        if calendar.isDateInToday(day) {
            let nextHour = calendar.date(byAdding: .hour, value: 1, to: .now) ?? .now
            defaultStart = calendar.dateInterval(of: .hour, for: nextHour)?.start ?? nextHour
        } else {
            defaultStart = calendar.date(bySettingHour: 9, minute: 0, second: 0, of: day) ?? day
        }
        let chosenStart = start ?? defaultStart
        _start = State(initialValue: chosenStart)
        _end = State(initialValue: end ?? chosenStart.addingTimeInterval(3600))
        hasChosenTimes = start != nil && end != nil
    }

    /// The event the times overlap, if any: nothing should overlap.
    private var overlappingEvent: TimelyEvent? {
        FreeTime.overlap(start: start, end: end, events: dayEvents)
    }

    private var canSave: Bool {
        !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && end > start && overlappingEvent == nil
    }

    /// The day of the new event; changing it keeps the same times on the new day.
    private var dayBinding: Binding<Date> {
        Binding(
            get: { start },
            set: { newDay in
                let calendar = Calendar.current
                let offset = start.timeIntervalSince(calendar.startOfDay(for: start))
                let length = end.timeIntervalSince(start)
                start = calendar.startOfDay(for: newDay).addingTimeInterval(offset)
                end = start.addingTimeInterval(length)
            }
        )
    }

    /// Moves the default times to the first free time of at least 5 minutes, when they're taken.
    private func moveToFreeTime() {
        guard overlappingEvent != nil else { return }
        let length = end.timeIntervalSince(start)
        // Slides forward past the events in the way, to the first free 5 minutes.
        var candidate = start
        while let blocking = FreeTime.overlap(start: candidate, end: candidate.addingTimeInterval(FreeTime.step), events: dayEvents) {
            candidate = blocking.end
        }
        guard let gap = FreeTime.gap(around: candidate, events: dayEvents, day: candidate) else { return }
        let range = FreeTime.range(from: candidate, to: candidate.addingTimeInterval(length), in: gap)
        start = range.start
        end = range.end
    }

    var body: some View {
        Form {
            Section {
                TextField("Title, like “Soccer game”", text: $title)
                    .focused($isTitleFocused)
                    .submitLabel(.next)
                TextField("Place (optional)", text: $location)
            } footer: {
                Text("The watch shows the first two words of the title.")
            }

            Section {
                DatePicker("Day", selection: dayBinding, displayedComponents: .date)
                TimeRangePicker(day: start, events: dayEvents, start: $start, end: $end)
                    .listRowInsets(EdgeInsets(top: 8, leading: 8, bottom: 8, trailing: 12))
                // Exact times, also for VoiceOver.
                DatePicker("Starts", selection: $start, displayedComponents: .hourAndMinute)
                DatePicker("Ends", selection: $end, in: start..., displayedComponents: .hourAndMinute)
            } header: {
                Text("Time")
            } footer: {
                if let overlappingEvent {
                    Text("This overlaps “\(overlappingEvent.label)”. Pick a free time between the events.")
                        .foregroundStyle(.red)
                } else {
                    Text("Press, hold and drag on a free spot to draw the event. Tap a free spot to move it, or drag its handles. Times go by 5 minutes.")
                }
            }
            .onChange(of: Calendar.current.startOfDay(for: start), initial: true) { _, day in
                dayEvents = store.events(on: day)
                if !hasChosenTimes { moveToFreeTime() }
            }

            Section {
                TextField("Details, like “Everybody's wearing pink.”", text: $details, axis: .vertical)
                    .lineLimit(2...5)
            } header: {
                Text("Details")
            } footer: {
                Text("Read aloud on the watch at the 2nd tap. Saved in the event's notes in Calendar.")
            }
        }
        .navigationTitle("New event")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("Cancel") { dismiss() }
            }
            ToolbarItem(placement: .confirmationAction) {
                Button("Add") { save() }
                    .fontWeight(.semibold)
                    .disabled(!canSave)
            }
        }
        .onAppear { isTitleFocused = true }
        .alert("Couldn't add the event", isPresented: Binding(
            get: { saveError != nil },
            set: { if !$0 { saveError = nil } }
        )) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(saveError ?? "")
        }
    }

    private func save() {
        do {
            try store.addEvent(title: title, start: start, end: end, location: location, details: details)
            dismiss()
        } catch {
            saveError = error.localizedDescription
        }
    }
}

#Preview {
    NavigationStack {
        AddEventView(day: .now)
    }
    .environment(TimelyStore.mock())
}
