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
                        IconSourceEditor(source: iconBinding)
                    }
                    .padding(.horizontal)
                    .padding(.bottom)
                }
            } else {
                ContentUnavailableView("This event is gone", systemImage: "calendar.badge.minus")
            }
        }
        .background { Color(.systemGroupedBackground).ignoresSafeArea() }
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button("Done") { dismiss() }
                    .fontWeight(.semibold)
            }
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
            if let note = event.extraText, event.hasParentNote {
                Label {
                    Text("“\(note)”")
                } icon: {
                    Image(systemName: "text.bubble.fill")
                        .foregroundStyle(Palette.action)
                }
                .font(.subheadline)
                .padding(.top, 4)
                .accessibilityLabel(Text("Your note: \(note)"))
            }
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
