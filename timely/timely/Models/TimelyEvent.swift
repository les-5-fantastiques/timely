//
//  TimelyEvent.swift
//  timely
//
//  Shared model (owned by Person A). Do not change the stored properties
//  without going through Person A first.
//

import Foundation

struct TimelyEvent: Codable, Identifiable {
    let id: String
    let start: Date
    let end: Date
    let label: String          // 2 mots max
    let location: String?      // lieu court, lu au 1er toucher
    let extraText: String?     // phrase des parents, lue au 2e toucher
    let colorHex: String
    let symbolName: String?
    let imageFileName: String?
}

// MARK: - Display helpers (read-only, derived from the stored properties)

extension TimelyEvent {
    /// Color stored on events that have no icon yet.
    static let noIconColorHex = "#FFFFFF"

    /// The icon the watch will show, or `nil` when the event has no icon yet.
    var iconSource: IconSource? {
        if let imageFileName {
            return .photo(fileName: imageFileName, colorHex: colorHex)
        }
        if let symbolName {
            return .symbol(name: symbolName, colorHex: colorHex)
        }
        return nil
    }

    var hasIcon: Bool { iconSource != nil }

    /// True when the parents wrote a sentence in the event's Notes.
    var hasParentNote: Bool {
        !(extraText ?? "").trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    /// Returns a copy of the event with a new icon (or no icon).
    func withIcon(_ icon: IconSource?) -> TimelyEvent {
        var symbol: String?
        var image: String?
        switch icon {
        case .symbol(let name, _): symbol = name
        case .photo(let fileName, _): image = fileName
        case nil: break
        }
        return TimelyEvent(
            id: id,
            start: start,
            end: end,
            label: label,
            location: location,
            extraText: extraText,
            colorHex: icon?.colorHex ?? Self.noIconColorHex,
            symbolName: symbol,
            imageFileName: image
        )
    }
}
