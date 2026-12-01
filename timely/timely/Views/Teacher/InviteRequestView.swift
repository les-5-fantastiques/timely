//
//  InviteRequestView.swift
//  timely
//
//  Opens when the parents tap a teacher's link: shows the event and lets them
//  accept it (added to their Calendar, then to the watch) or decline it.
//

import SwiftUI

struct InviteRequestView: View {
    @Environment(TimelyStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    let invite: TeacherInvite

    @State private var isAdding = false
    @State private var errorMessage: String?
    /// The parents' event at the same time, if any. Loaded once, it reads the Calendar.
    @State private var overlappingEvent: TimelyEvent?

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    Label {
                        Text(invite.teacherName.isEmpty ? "A teacher sent you an event" : "\(invite.teacherName) sent you an event")
                    } icon: {
                        Image(systemName: "graduationcap.fill")
                    }
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Palette.secondaryText)

                    eventCard

                    if !invite.details.isEmpty {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("Details")
                                .font(.headline)
                            Text(invite.details)
                            Text("Read aloud on the watch at the 2nd tap.")
                                .font(.footnote)
                                .foregroundStyle(Palette.secondaryText)
                        }
                        .card()
                    }

                    if store.hasAccepted(invite) {
                        notice("You already added this event to your Calendar.", systemImage: "checkmark.circle.fill")
                    } else if let overlappingEvent {
                        notice("This is at the same time as “\(overlappingEvent.label)”.", systemImage: "exclamationmark.triangle.fill")
                    }

                    buttons
                        .padding(.top, 8)
                }
                .padding()
            }
            .background { Color(.systemGroupedBackground).ignoresSafeArea() }
            .navigationTitle("New event")
            .navigationBarTitleDisplayMode(.inline)
            .task {
                overlappingEvent = FreeTime.overlap(start: invite.start, end: invite.end, events: store.events(on: invite.start))
            }
            .alert("Couldn't add the event", isPresented: Binding(
                get: { errorMessage != nil },
                set: { if !$0 { errorMessage = nil } }
            )) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(errorMessage ?? "")
            }
        }
    }

    private var eventCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(invite.title)
                .font(.title2.bold())
            Label(invite.start.formatted(date: .complete, time: .omitted), systemImage: "calendar")
            Label(
                "\(invite.start.formatted(date: .omitted, time: .shortened)) – \(invite.end.formatted(date: .omitted, time: .shortened))",
                systemImage: "clock"
            )
            if !invite.location.isEmpty {
                Label(invite.location, systemImage: "mappin.and.ellipse")
            }
        }
        .card()
        .accessibilityElement(children: .combine)
    }

    private var buttons: some View {
        VStack(spacing: 10) {
            Button {
                accept()
            } label: {
                if isAdding {
                    ProgressView().tint(.white)
                } else {
                    Label("Add to my Calendar", systemImage: "calendar.badge.plus")
                }
            }
            .buttonStyle(FilledButtonStyle())
            .disabled(isAdding)

            Button("Decline") { dismiss() }
                .buttonStyle(OutlinedButtonStyle())
                .disabled(isAdding)
        }
    }

    private func notice(_ text: LocalizedStringKey, systemImage: String) -> some View {
        Label(text, systemImage: systemImage)
            .font(.subheadline)
            .foregroundStyle(Palette.secondaryText)
            .card()
    }

    private func accept() {
        isAdding = true
        Task {
            defer { isAdding = false }
            do {
                try await store.acceptInvite(invite)
                dismiss()
            } catch {
                errorMessage = error.localizedDescription
            }
        }
    }
}

#Preview {
    InviteRequestView(invite: TeacherInvite(
        title: "Field trip",
        start: .now.addingTimeInterval(86_400),
        end: .now.addingTimeInterval(86_400 + 7_200),
        location: "Science museum",
        details: "Bring a lunch and boots.",
        teacherName: "Ms. Roy"
    ))
    .environment(TimelyStore.mock())
}
