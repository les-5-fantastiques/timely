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

    /// Starts at the next full hour on the day being looked at (9 AM on other days), for an hour.
    init(day: Date) {
        let calendar = Calendar.current
        let start: Date
        if calendar.isDateInToday(day) {
            let nextHour = calendar.date(byAdding: .hour, value: 1, to: .now) ?? .now
            start = calendar.dateInterval(of: .hour, for: nextHour)?.start ?? nextHour
        } else {
            start = calendar.date(bySettingHour: 9, minute: 0, second: 0, of: day) ?? day
        }
        _start = State(initialValue: start)
        _end = State(initialValue: start.addingTimeInterval(3600))
    }

    private var canSave: Bool {
        !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && end > start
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
                DatePicker("Starts", selection: $start)
                    .onChange(of: start) { old, new in
                        // Keeps the same length when the start moves, like the Calendar app.
                        end = new.addingTimeInterval(end.timeIntervalSince(old))
                    }
                DatePicker("Ends", selection: $end, in: start...)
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
