//
//  timelyTests.swift
//  timelyTests
//
//  Created by Compte invité on 2026-09-28.
//

import Testing
import UIKit
@testable import timely

@MainActor
struct AutoIconsTests {

    /// A misspelled symbol would show an empty circle on the watch.
    @Test func everySymbolExists() {
        for category in AutoIcons.all {
            for match in category.matches {
                #expect(UIImage(systemName: match.symbol) != nil, "\(match.symbol) in \(category.name)")
            }
        }
    }

    @Test(arguments: [
        ("Soccer game", "soccerball"),
        ("Basketball practice", "basketball"),
        ("Swimming", "figure.pool.swim"),
        ("Natation", "figure.pool.swim"),
        ("Piano lesson", "pianokeys"),
        ("Dentist", "mouth"),
        ("Speech therapy", "bubble.left.and.bubble.right"),
        ("Video games", "gamecontroller"),
        ("School bus", "bus"),
        ("École", "graduationcap"),
        ("Devoirs", "book"),
        ("Petit déjeuner", "cup.and.saucer"),
        ("Birthday party", "birthday.cake"),
        ("Grand-maman", "figure.and.child.holdinghands"),
        ("Bedtime", "bed.double"),
        ("Mr. Ali", "person.fill"),
        ("Mme Tremblay", "person.fill"),
        ("Dr. Roy", "cross.case"),
        ("Meeting", "briefcase"),
        // A specific word beats a general one ("practice", "class", "appointment"…).
        ("Soccer practice", "soccerball"),
        ("Golf lesson", "figure.golf"),
        ("Art class", "paintpalette"),
        ("Math class", "pencil.and.ruler"),
        ("Dentist appointment", "mouth"),
        ("Doctor appointment", "cross.case"),
        ("Pizza party", "party.popper"),
        ("Game night", "puzzlepiece")
    ])
    func titlePicksClosestSymbol(title: String, symbol: String) {
        let icon = AutoIcons.icon(forLabel: title, location: nil, notes: nil)
        guard case .symbol(let name, _) = icon else {
            Issue.record("No icon for \(title)")
            return
        }
        #expect(name == symbol)
    }

    @Test func wholeWordsOnly() {
        // "art" must not match inside "party", nor "car" inside "carrot".
        #expect(AutoIcons.bestMatch(in: "Departure")?.symbol == nil)
        #expect(AutoIcons.bestMatch(in: "Carrots")?.symbol == nil)
        // A name alone, without "Mr." or a role, has no icon.
        #expect(AutoIcons.bestMatch(in: "Ali")?.symbol == nil)
    }

    @Test func titleCountsBeforePlace() {
        let icon = AutoIcons.icon(forLabel: "Piano", location: "School", notes: nil)
        #expect(icon == .symbol(name: "pianokeys", colorHex: Palette.purple.hex))
    }

    @Test func placeIsUsedWhenTitleHasNoWord() {
        let icon = AutoIcons.icon(forLabel: "Ali", location: "Hospital", notes: nil)
        #expect(icon == .symbol(name: "cross.case", colorHex: Palette.magenta.hex))
    }

    /// Short and easy to scan: no keyword twice, none longer than 2 words.
    @Test func keywordsAreUniqueAndShort() {
        let keywords = AutoIcons.all.flatMap(\.allKeywords)
        #expect(Set(keywords).count == keywords.count)
        #expect(keywords.allSatisfy { $0.split(separator: " ").count <= 2 })
        #expect(AutoIcons.generalKeywords.isSubset(of: Set(keywords)))
    }
}

@MainActor
struct IconChoiceTests {
    private func event(_ id: String, _ title: String) -> TimelyEvent {
        TimelyEvent(id: id, start: .now, end: .now.addingTimeInterval(1800), label: title,
                    location: nil, extraText: nil, colorHex: TimelyEvent.noIconColorHex,
                    symbolName: nil, imageFileName: nil)
    }

    private func icon(of id: String, in store: TimelyStore) -> IconSource? {
        store.events.first { $0.id == id }?.iconSource
    }

    @Test func pickedIconAppliesToSameTitle() {
        let store = TimelyStore(events: [event("a", "École"), event("b", "ecole "), event("c", "Piano")],
                                rules: [], calendarAccess: .granted)
        let star = IconSource.symbol(name: "star", colorHex: Palette.red.hex)
        store.setIcon(star, forEventID: "a")
        #expect(icon(of: "a", in: store) == star)
        #expect(icon(of: "b", in: store) == star)
        #expect(icon(of: "c", in: store) != star)
    }

    @Test func iconPickedForTheEventBeatsTheTitleChoice() {
        let store = TimelyStore(events: [event("a", "Piano"), event("b", "Piano")],
                                rules: [], calendarAccess: .granted)
        let star = IconSource.symbol(name: "star", colorHex: Palette.red.hex)
        let moon = IconSource.symbol(name: "moon", colorHex: Palette.cyan.hex)
        store.setIcon(star, forEventID: "a")
        store.setIcon(moon, forEventID: "b")
        #expect(icon(of: "a", in: store) == star)
        #expect(icon(of: "b", in: store) == moon)
    }

    @Test func rulesMatchWholeWordsWithPlurals() {
        let paint = IconSource.symbol(name: "paintbrush", colorHex: Palette.orange.hex)
        let rule = IconRule(name: "Art", keywords: ["art"], icon: paint)
        let store = TimelyStore(events: [event("party", "Pizza party"), event("arts", "Arts and crafts")],
                                rules: [rule], calendarAccess: .granted)
        #expect(icon(of: "party", in: store) != paint)
        #expect(icon(of: "arts", in: store) == paint)
    }

    /// Swapping the soccer ball for a photo on one event puts the photo on every
    /// soccer event; picking the soccer ball again gives it back.
    @Test func photoReplacingAnIconIsUsedEverywhere() {
        let store = TimelyStore(events: [event("game", "Soccer game"), event("practice", "Soccer practice")],
                                rules: [], calendarAccess: .granted)
        guard case .symbol(let symbol, _) = icon(of: "practice", in: store) else {
            Issue.record("Soccer practice should get an automatic icon")
            return
        }
        let photo = IconSource.photo(fileName: "ball.jpg", colorHex: Palette.green.hex)
        store.setIcon(photo, forEventID: "game")
        #expect(icon(of: "practice", in: store) == photo)
        #expect(store.symbolPhotos[symbol] == photo)

        store.removeSymbolPhoto(for: symbol)
        #expect(icon(of: "practice", in: store) != photo)
        // The event where the photo was picked keeps it.
        #expect(icon(of: "game", in: store) == photo)
    }

    /// Customizing an automatic icon from the Icons tab: same words, her photo.
    @Test func customAutomaticIconKeepsTheWords() {
        let store = TimelyStore(events: [event("swim", "Swimming lesson")], rules: [], calendarAccess: .granted)
        let photo = IconSource.photo(fileName: "pool.jpg", colorHex: Palette.cyan.hex)
        store.setCustomIcon(photo, for: "figure.pool.swim")
        #expect(icon(of: "swim", in: store) == photo)

        // The same icon in its usual color again is no customization at all.
        let green = AutoIcons.category(forSymbol: "figure.pool.swim")?.color.hex ?? ""
        store.setCustomIcon(.symbol(name: "figure.pool.swim", colorHex: green), for: "figure.pool.swim")
        #expect(store.symbolPhotos["figure.pool.swim"] == nil)
        #expect(icon(of: "swim", in: store) == .symbol(name: "figure.pool.swim", colorHex: green))
    }
}
