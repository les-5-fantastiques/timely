//
//  EventDetailView.swift
//  timely
//
//  Change the icon of one specific event. Changes apply right away,
//  "Done" goes back to Today.
//

import SwiftUI

struct EventDetailView: View {
    let eventID: TimelyEvent.ID

    @Environment(TimelyStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    /// The details being typed; saved to the Calendar when the field loses focus or the screen closes.
    @State private var detailsDraft = ""
    @FocusState private var isEditingDetails: Bool
    @State private var saveError: String?

    private var event: TimelyEvent? {
        store.events.first { $0.id == eventID }
    }

    var body: some View {
        Group {
            if let event {
                ScrollView {
                    VStack(alignment: .leading, spacing: 14) {
                        header(for: event)
                        WatchPreviewCard(source: event.iconSource, label: event.label)
                        detailsCard
                        IconSourceEditor(source: iconBinding)
                    }
                    .padding(.horizontal)
                    .padding(.bottom)
                }
                .scrollDismissesKeyboard(.interactively)
            } else {
                ContentUnavailableView("This event is gone", systemImage: "calendar.badge.minus")
            }
        }
        .background { Color(.systemGroupedBackground).ignoresSafeArea() }
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button("Done") {
                    if saveDetails() { dismiss() }
                }
                .fontWeight(.semibold)
            }
        }
        .onAppear { detailsDraft = event?.extraText ?? "" }
        .onChange(of: isEditingDetails) { _, isEditing in
            if !isEditing { saveDetails() }
        }
        // Going back with the back button or a swipe also saves.
        .onDisappear { saveDetails() }
        .alert("Couldn't save the details", isPresented: Binding(
            get: { saveError != nil },
            set: { if !$0 { saveError = nil } }
        )) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(saveError ?? "")
        }
    }

    private func header(for event: TimelyEvent) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(event.label)
                .font(.largeTitle.bold())
                .accessibilityAddTraits(.isHeader)
            Text(subtitle(for: event))
                .font(.subheadline)
                .foregroundStyle(Palette.secondaryText)
        }
    }

    /// The sentence the watch reads on the 2nd tap. It's the event's Notes in the Calendar.
    private var detailsCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label("Details", systemImage: "text.bubble.fill")
                .font(.headline)
            Text("Read aloud on the watch at the 2nd tap. Saved in the event's notes in Calendar.")
                .font(.footnote)
                .foregroundStyle(Palette.secondaryText)
            TextField("Add details, like “Everybody's wearing pink.”", text: $detailsDraft, axis: .vertical)
                .lineLimit(2...6)
                .focused($isEditingDetails)
                .submitLabel(.done)
                .padding(10)
                .background {
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(Color(.tertiarySystemGroupedBackground))
                }
            if !detailsDraft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                Button(role: .destructive) {
                    detailsDraft = ""
                    isEditingDetails = false
                    saveDetails()
                } label: {
                    Label("Remove details", systemImage: "trash")
                        .font(.subheadline.weight(.semibold))
                }
            }
        }
        .card()
    }

    /// Saves the draft if it changed. Returns `false` when the Calendar refused it.
    @discardableResult
    private func saveDetails() -> Bool {
        guard let event else { return true }
        let draft = detailsDraft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard draft != (event.extraText ?? "") else { return true }
        do {
            try store.setDetails(draft, forEventID: eventID)
            return true
        } catch {
            saveError = error.localizedDescription
            return false
        }
    }

    private func subtitle(for event: TimelyEvent) -> String {
        let time = event.start.formatted(date: .omitted, time: .shortened)
        guard let location = event.location, !location.isEmpty else { return time }
        return "\(time) · \(location)"
    }

    private var iconBinding: Binding<IconSource?> {
        Binding(
            get: { event?.iconSource },
            set: { store.setIcon($0, forEventID: eventID) }
        )
    }
}

#Preview {
    NavigationStack {
        EventDetailView(eventID: "match-gatineau")
    }
    .environment(TimelyStore.mock())
}
