//
//  TeacherInvite.swift
//  timely
//
//  An event a teacher sends to the parents as a link, like
//  `timely://invite?title=Field%20trip&start=…&end=…&from=Ms.%20Roy`.
//  The whole event is in the link itself, so there's no server: the teacher
//  shares it (Messages, Mail, AirDrop…), the parents tap it, Timely opens and
//  asks them to accept. Accepting adds it to their Calendar like any other event.
//

import Foundation

struct TeacherInvite: Identifiable, Equatable {
    var title: String
    var start: Date
    var end: Date
    var location: String
    var details: String
    /// Who sent it, shown to the parents ("Ms. Roy").
    var teacherName: String

    static let scheme = "timely"
    static let host = "invite"

    /// The same link gives the same id, so the app can tell an invite was already accepted.
    var id: String { url?.absoluteString ?? "" }

    /// A title and an end after the start: the minimum for a Calendar event.
    var isValid: Bool {
        !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && end > start
    }

    /// The link to share. Dates are whole seconds since 1970, so they mean the
    /// same moment on the parents' phone whatever its time zone.
    var url: URL? {
        var components = URLComponents()
        components.scheme = Self.scheme
        components.host = Self.host
        var items = [
            URLQueryItem(name: "title", value: title.trimmingCharacters(in: .whitespacesAndNewlines)),
            URLQueryItem(name: "start", value: String(Int(start.timeIntervalSince1970))),
            URLQueryItem(name: "end", value: String(Int(end.timeIntervalSince1970)))
        ]
        // Empty fields are left out to keep the link short.
        for (name, value) in [("place", location), ("details", details), ("from", teacherName)] {
            let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
            if !trimmed.isEmpty { items.append(URLQueryItem(name: name, value: trimmed)) }
        }
        components.queryItems = items
        return components.url
    }

    init(title: String, start: Date, end: Date, location: String = "", details: String = "", teacherName: String = "") {
        self.title = title
        self.start = start
        self.end = end
        self.location = location
        self.details = details
        self.teacherName = teacherName
    }

    /// Reads an invite link. `nil` for any other link, or one with a missing title or bad times.
    init?(url: URL) {
        guard url.scheme?.lowercased() == Self.scheme, url.host?.lowercased() == Self.host,
              let items = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems
        else { return nil }

        func value(_ name: String) -> String {
            (items.first { $0.name == name }?.value ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        }
        guard let startSeconds = TimeInterval(value("start")),
              let endSeconds = TimeInterval(value("end"))
        else { return nil }

        self.init(
            title: value("title"),
            start: Date(timeIntervalSince1970: startSeconds),
            end: Date(timeIntervalSince1970: endSeconds),
            location: value("place"),
            details: value("details"),
            teacherName: value("from")
        )
        guard isValid else { return nil }
    }
}
