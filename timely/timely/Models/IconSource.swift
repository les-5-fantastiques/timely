//
//  IconSource.swift
//  timely
//
//  Shared model (owned by Person A).
//

import Foundation

/// What is drawn for an event: a simple SF Symbol on a colored circle,
/// or a photo with a colored ring.
enum IconSource: Codable, Hashable {
    case symbol(name: String, colorHex: String)
    case photo(fileName: String, colorHex: String)

    var colorHex: String {
        switch self {
        case .symbol(_, let colorHex), .photo(_, let colorHex):
            return colorHex
        }
    }

    func withColor(_ hex: String) -> IconSource {
        switch self {
        case .symbol(let name, _): return .symbol(name: name, colorHex: hex)
        case .photo(let fileName, _): return .photo(fileName: fileName, colorHex: hex)
        }
    }
}
