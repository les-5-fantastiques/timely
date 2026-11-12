//
//  WatchReminder.swift
//  timely Watch App
//
//  What the watch needs to show one event. Same fields and keys as the
//  iPhone's `TimelyEvent`, so the JSON sent over WatchConnectivity decodes as-is.
//

import SwiftUI

struct WatchReminder: Codable, Identifiable, Equatable {
    let id: String
    let start: Date
    let end: Date
    let label: String          // 2 words max
    let location: String?      // short place, read on the 1st tap
    let extraText: String?     // the parents' sentence, read on the 2nd tap
    let colorHex: String
    let symbolName: String?
    let imageFileName: String?
}

extension WatchReminder {
    /// At most two words, so the title stays big and readable on the screen.
    var shortTitle: String {
        titleWords.joined(separator: " ")
    }

    /// The (at most) two words of the title, shown one per line on the watch.
    var titleWords: [String] {
        label.split(whereSeparator: \.isWhitespace).prefix(2).map(String.init)
    }

    var timeText: String {
        start.formatted(date: .omitted, time: .shortened)
    }

    /// Read on the 1st tap: "Soccer at 5:00 PM, Gatineau park."
    var titleSpeech: String {
        let time = start.formatted(date: .omitted, time: .shortened)
        if let location, !location.isEmpty {
            return String(localized: "\(label) at \(time), \(location).")
        }
        return String(localized: "\(label) at \(time).")
    }

    /// Read on the 2nd tap, or `nil` when the parents wrote nothing.
    var detailsSpeech: String? {
        let text = (extraText ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        return text.isEmpty ? nil : text
    }
}

// MARK: - Mock data (until the iPhone sends real events)

extension WatchReminder {
    /// A test day built around the moment the app launches, so every case can be tried right away
    /// (with the default 5 minute reminder):
    /// - now → +15 min: "Math class" is happening, the face shows it.
    /// - +10 min: the reminder for "Homework" arrives; it follows right after, so it's only shown from then on.
    /// - +15 → +35 min: "Homework" is happening.
    /// - +35 → +50 min: nothing is happening, the face shows the next event, "Dentist".
    /// - then "Soccer game" and "Grandma" (a photo icon), each after a gap.
    static let mock: [WatchReminder] = {
        // Whole minutes, so the times line up with the watch face's minute ticks.
        let base = Calendar.current.dateInterval(of: .minute, for: .now)?.start ?? .now
        func at(_ minutes: Int) -> Date { base.addingTimeInterval(Double(minutes) * 60) }

        return [
            WatchReminder(id: "test-breakfast", start: at(-40), end: at(-20),
                          label: "Breakfast", location: "Kitchen", extraText: nil,
                          colorHex: "#FF9F0A", symbolName: "fork.knife", imageFileName: nil),
            WatchReminder(id: "test-math", start: at(-5), end: at(15),
                          label: "Math class", location: "Room 12", extraText: nil,
                          colorHex: "#1FD3F0", symbolName: "graduationcap", imageFileName: nil),
            WatchReminder(id: "test-homework", start: at(15), end: at(35),
                          label: "Homework", location: nil, extraText: "Math page 12.",
                          colorHex: "#B67CFF", symbolName: "book", imageFileName: nil),
            WatchReminder(id: "test-dentist", start: at(50), end: at(80),
                          label: "Dentist", location: "Dr. Roy", extraText: "Bring your retainer.",
                          colorHex: "#FF4FD8", symbolName: "cross.case", imageFileName: nil),
            WatchReminder(id: "test-soccer", start: at(100), end: at(160),
                          label: "Soccer game", location: "Gatineau park", extraText: "Everybody's wearing pink.",
                          colorHex: "#2EE05A", symbolName: "soccerball", imageFileName: nil),
            WatchReminder(id: "test-grandma", start: at(180), end: at(210),
                          label: "Grandma", location: "Her house", extraText: "She made cookies.",
                          colorHex: "#FFD60A", symbolName: nil, imageFileName: "grandma.jpg")
        ]
    }()
}

extension Color {
    /// Creates a color from a "#RRGGBB" string.
    init(hex: String) {
        let cleaned = hex.trimmingCharacters(in: CharacterSet(charactersIn: "# "))
        var value: UInt64 = 0
        Scanner(string: cleaned).scanHexInt64(&value)
        self.init(
            red: Double((value >> 16) & 0xFF) / 255,
            green: Double((value >> 8) & 0xFF) / 255,
            blue: Double(value & 0xFF) / 255
        )
    }
}
