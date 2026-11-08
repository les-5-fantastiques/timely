//
//  Palette.swift
//  timely
//
//  The limited set of icons and vivid colors approved by the team.
//  Glyphs are drawn in black on these colors for strong contrast.
//

import SwiftUI

struct PaletteColor: Identifiable, Hashable {
    let hex: String
    let name: String

    var id: String { hex }
    var color: Color { Color(hex: hex) }
}

enum Palette {
    static let green = PaletteColor(hex: "#2EE05A", name: "Green")
    static let cyan = PaletteColor(hex: "#1FD3F0", name: "Blue")
    static let magenta = PaletteColor(hex: "#FF3EC8", name: "Pink")
    static let yellow = PaletteColor(hex: "#FFD60A", name: "Yellow")
    static let orange = PaletteColor(hex: "#FF9500", name: "Orange")
    static let purple = PaletteColor(hex: "#B54DFF", name: "Purple")
    static let red = PaletteColor(hex: "#FF453A", name: "Red")

    static let all: [PaletteColor] = [green, cyan, magenta, yellow, orange, purple, red]

    static func isInPalette(_ hex: String) -> Bool {
        all.contains { $0.hex.caseInsensitiveCompare(hex) == .orderedSame }
    }

    /// Any color outside the palette was picked on the color wheel.
    static func name(forHex hex: String) -> String {
        all.first { $0.hex.caseInsensitiveCompare(hex) == .orderedSame }?.name
            ?? String(localized: "Custom color")
    }

    /// Blue used for blue text, icons and selection outlines.
    /// Darker in light mode and lighter in dark mode so blue text keeps at least 4.5:1 contrast.
    static let action = Color(UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(Color(hex: "#409CFF"))
            : UIColor(Color(hex: "#0062CC"))
    })
    /// Fill of the big blue buttons. White text on it is 5.8:1 in both modes.
    static let actionFill = Color(hex: "#0062CC")
    /// Grey for secondary lines. The system `.secondary` is only ~3.4:1 on white.
    static let secondaryText = Color(UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(Color(hex: "#AEAEB2"))
            : UIColor(Color(hex: "#5E5E63"))
    })
    /// Yellow used by the "event has no icon" banner.
    static let warning = Color(hex: "#FFD60A")
}

struct IconChoice: Identifiable, Hashable {
    let symbol: String
    let name: String
    let defaultColor: PaletteColor
    /// Other SF Symbols with the same meaning, offered by the "+" badge.
    var variants: [String] = []

    var id: String { symbol }

    /// The main symbol first, then its variants.
    var allSymbols: [String] { [symbol] + variants }

    func contains(_ symbol: String?) -> Bool {
        guard let symbol else { return false }
        return allSymbols.contains(symbol)
    }
}

enum IconCatalog {
    static let all: [IconChoice] = [
        IconChoice(symbol: "soccerball", name: "Sport", defaultColor: Palette.green, variants: [
            "basketball", "tennisball", "baseball", "football", "volleyball",
            "figure.soccer", "figure.run", "figure.pool.swim", "bicycle", "trophy"
        ]),
        IconChoice(symbol: "graduationcap", name: "School", defaultColor: Palette.cyan, variants: [
            "backpack", "studentdesk", "pencil.and.ruler", "ruler", "building.columns"
        ]),
        IconChoice(symbol: "cross.case", name: "Doctor", defaultColor: Palette.magenta, variants: [
            "stethoscope", "cross", "heart.text.square", "staroflife", "mouth", "eye", "ear"
        ]),
        IconChoice(symbol: "fork.knife", name: "Food", defaultColor: Palette.orange, variants: [
            "cup.and.saucer", "mug", "takeoutbag.and.cup.and.straw", "carrot",
            "birthday.cake", "frying.pan", "popcorn", "fish"
        ]),
        IconChoice(symbol: "bus", name: "Bus", defaultColor: Palette.yellow, variants: [
            "bus.doubledecker", "car", "tram", "train.side.front.car",
            "airplane", "sailboat", "scooter", "figure.walk"
        ]),
        IconChoice(symbol: "music.note", name: "Music", defaultColor: Palette.purple, variants: [
            "music.note.list", "music.quarternote.3", "guitars", "pianokeys",
            "music.mic", "headphones", "metronome"
        ]),
        IconChoice(symbol: "book", name: "Homework", defaultColor: Palette.purple, variants: [
            "text.book.closed", "books.vertical", "character.book.closed", "pencil",
            "pencil.and.outline", "doc.text", "list.clipboard", "laptopcomputer"
        ]),
        IconChoice(symbol: "house", name: "Home", defaultColor: Palette.red, variants: [
            "house.lodge", "building.2", "bed.double", "sofa", "bathtub", "shower",
            "tent", "figure.and.child.holdinghands"
        ]),
        IconChoice(symbol: "pills", name: "Medicine", defaultColor: Palette.magenta, variants: [
            "pill", "cross.vial", "syringe", "bandage", "medical.thermometer",
            "ivfluid.bag", "facemask", "drop", "heart"
        ])
    ]

    /// The preset an SF Symbol belongs to, main symbol or variant.
    /// Each symbol appears in only one preset.
    static func choice(forSymbol symbol: String) -> IconChoice? {
        all.first { $0.contains(symbol) }
    }

    static func name(forSymbol symbol: String) -> String {
        // Automatic icons may use symbols outside the presets: they take their category's name.
        choice(forSymbol: symbol)?.name ?? AutoIcons.category(forSymbol: symbol)?.name ?? ""
    }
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
