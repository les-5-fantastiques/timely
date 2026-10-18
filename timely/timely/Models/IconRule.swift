//
//  IconRule.swift
//  timely
//
//  Shared model (owned by Person A).
//

import Foundation

/// "If one of these words is in the Calendar event, show this icon."
struct IconRule: Codable, Identifiable, Hashable {
    var id: UUID = UUID()
    /// Short name shown to the parents, e.g. "Sport".
    var name: String
    /// Words to look for in the Calendar, e.g. ["match", "game", "soccer"].
    var keywords: [String]
    var icon: IconSource
}
