//
//  SendInviteView.swift
//  timely
//
//  For teachers: fills in an event and shares it as a link (Messages, Mail,
//  AirDrop…). Nothing is added to the teacher's own Calendar. The parents tap
//  the link, then accept it on their iPhone to add it to their Calendar.
//

import SwiftUI

struct SendInviteView: View {
    /// Remembered, so the teacher only types it once.
    @AppStorage("teacherName") private var teacherName = ""
    @State private var title = ""
    @State private var start: Date
    @State private var end: Date
    @State private var location = ""
    @State private var details = ""

    /// Tomorrow at 9 AM for an hour: teachers usually announce things ahead.
    init() {
        let calendar = Calendar.current
        let tomorrow = calendar.date(byAdding: .day, value: 1, to: .now) ?? .now
        let defaultStart = calendar.date(bySettingHour: 9, minute: 0, second: 0, of: tomorrow) ?? tomorrow
        _start = State(initialValue: defaultStart)
        _end = State(initialValue: defaultStart.addingTimeInterval(3600))
    }

    private var invite: TeacherInvite {
        TeacherInvite(title: title, start: start, end: end, location: location,
                      details: details, teacherName: teacherName)
    }

    /// The day of the event; changing it keeps the same times on the new day.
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

    /// Plain text sent with the link, readable even by parents without Timely.
    private var shareMessage: String {
        let when = start.formatted(date: .abbreviated, time: .shortened)
        let name = teacherName.trimmingCharacters(in: .whitespacesAndNewlines)
        let eventTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
        return name.isEmpty
            ? String(localized: "\(eventTitle), \(when). Tap to add it to your calendar with Timely:")
            : String(localized: "\(name): \(eventTitle), \(when). Tap to add it to your calendar with Timely:")
    }

    var body: some View {
        Form {
            Section {
                TextField("Your name, like “Ms. Roy”", text: $teacherName)
                    .textContentType(.name)
            } header: {
                Text("From")
            } footer: {
                Text("The parents see who sent the event.")
            }

            Section {
                TextField("Title, like “Field trip”", text: $title)
                    .submitLabel(.next)
                TextField("Place (optional)", text: $location)
            } footer: {
                Text("The child's watch shows the first two words of the title.")
            }

            Section {
                DatePicker("Day", selection: dayBinding, displayedComponents: .date)
                // The teacher's own events don't matter to the parents' day: nothing is greyed out.
                TimeRangePicker(day: start, events: [], start: $start, end: $end)
                    .listRowInsets(EdgeInsets(top: 8, leading: 8, bottom: 8, trailing: 12))
                DatePicker("Starts", selection: $start, displayedComponents: .hourAndMinute)
                DatePicker("Ends", selection: $end, in: start..., displayedComponents: .hourAndMinute)
            } header: {
                Text("Time")
            }

            Section {
                TextField("Details, like “Bring a lunch and boots.”", text: $details, axis: .vertical)
                    .lineLimit(2...5)
            } header: {
                Text("Details")
            } footer: {
                Text("Read aloud on the child's watch at the 2nd tap.")
            }

            Section {
                if invite.isValid, let url = invite.url {
                    ShareLink(item: url, subject: Text(invite.title), message: Text(shareMessage)) {
                        Label("Send to parents", systemImage: "paperplane.fill")
                    }
                    .buttonStyle(FilledButtonStyle())
                } else {
                    Label("Send to parents", systemImage: "paperplane.fill")
                        .font(.headline)
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, minHeight: 50)
                        .accessibilityHint("Add a title first.")
                }
            } footer: {
                Text("Parents tap the link on their iPhone, then accept it to add the event to their Calendar. They need Timely installed.")
            }
            .listRowInsets(EdgeInsets())
            .listRowBackground(Color.clear)
        }
        .navigationTitle("Send to parents")
        .navigationBarTitleDisplayMode(.inline)
    }
}

#Preview {
    NavigationStack {
        SendInviteView()
    }
}
