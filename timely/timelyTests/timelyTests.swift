//
//  timelyTests.swift
//  timelyTests
//
//  Created by Compte invité on 2026-09-28.
//

import Testing
import UIKit
@testable import timely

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
        ("Meeting", "briefcase")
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
}
