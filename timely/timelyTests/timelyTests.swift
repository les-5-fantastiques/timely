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

/// Picking a new event's times: 5-minute steps, never over another event.
@MainActor
struct FreeTimeTests {
    private let day = Calendar.current.startOfDay(for: .now)

    private func at(_ hour: Int, _ minute: Int = 0) -> Date {
        day.addingTimeInterval(Double(hour * 3600 + minute * 60))
    }

    private func event(_ id: String, from start: Date, to end: Date) -> TimelyEvent {
        TimelyEvent(id: id, start: start, end: end, label: id, location: nil, extraText: nil,
                    colorHex: TimelyEvent.noIconColorHex, symbolName: nil, imageFileName: nil)
    }

    @Test func timesSnapToFiveMinutes() {
        #expect(FreeTime.snapped(at(9, 2)) == at(9, 0))
        #expect(FreeTime.snapped(at(9, 3)) == at(9, 5))
        #expect(FreeTime.snapped(at(9, 58)) == at(10, 0))
    }

    @Test func gapStopsAtTheEventsAround() {
        let events = [event("school", from: at(8), to: at(12)), event("soccer", from: at(15), to: at(16))]
        #expect(FreeTime.gap(around: at(13), events: events, day: day) == at(12)...at(15))
        // Inside an event there's no free time.
        #expect(FreeTime.gap(around: at(9), events: events, day: day) == nil)
    }

    @Test func drawnRangeStaysInTheGap() {
        let gap = at(12)...at(15)
        // Dragging past the next event stops at its start.
        let range = FreeTime.range(from: at(13, 2), to: at(16, 30), in: gap)
        #expect(range.start == at(13, 0))
        #expect(range.end == at(15, 0))
        // Dragging upward works too, and a tiny drag still gives 5 minutes.
        let up = FreeTime.range(from: at(14), to: at(13, 31), in: gap)
        #expect(up.start == at(13, 30) && up.end == at(14))
        let tiny = FreeTime.range(from: at(14), to: at(14, 1), in: gap)
        #expect(tiny.end.timeIntervalSince(tiny.start) == 5 * 60)
    }

    @Test func overlapIsFound() {
        let events = [event("dentist", from: at(10), to: at(11))]
        #expect(FreeTime.overlap(start: at(10, 30), end: at(12), events: events)?.id == "dentist")
        // Touching is fine: one ends when the next starts.
        #expect(FreeTime.overlap(start: at(11), end: at(12), events: events) == nil)
    }
}

@MainActor
struct TeacherInviteTests {

    private let invite = TeacherInvite(
        title: "Field trip",
        start: Date(timeIntervalSince1970: 1_800_000_000),
        end: Date(timeIntervalSince1970: 1_800_007_200),
        location: "Science museum",
        details: "Bring a lunch & boots? Yes!",
        teacherName: "Ms. Roy"
    )

    /// What the teacher sends is exactly what the parents get, special characters included.
    @Test func linkRoundTrip() throws {
        let url = try #require(invite.url)
        #expect(url.scheme == "timely")
        #expect(TeacherInvite(url: url) == invite)
    }

    @Test func emptyFieldsAreLeftOut() throws {
        let short = TeacherInvite(title: "Picture day", start: invite.start, end: invite.end)
        let url = try #require(short.url)
        #expect(!url.absoluteString.contains("place"))
        #expect(TeacherInvite(url: url) == short)
    }

    @Test(arguments: [
        "https://example.com/invite?title=A&start=1&end=2",
        "timely://other?title=A&start=1&end=2",
        "timely://invite?start=1&end=2",
        "timely://invite?title=A&start=2&end=1",
        "timely://invite?title=A&start=x&end=2"
    ])
    func rejectsBadLinks(_ link: String) throws {
        #expect(TeacherInvite(url: try #require(URL(string: link))) == nil)
    }

    @Test func acceptAddsTheEventOnce() async throws {
        let store = TimelyStore.mock()
        #expect(!store.hasAccepted(invite))
        try await store.acceptInvite(invite)
        #expect(store.hasAccepted(invite))
        #expect(store.events(on: invite.start).contains { $0.label == "Field trip" && $0.location == "Science museum" })
    }
}
