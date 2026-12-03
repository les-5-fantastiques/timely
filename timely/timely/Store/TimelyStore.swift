//
//  TimelyStore.swift
//  timely
//
//  Mock version of the store Person A delivers. The iPhone UI only reads
//  this state and calls these functions; it never touches EventKit or
//  WatchConnectivity directly. When Person A's real store is ready, it
//  replaces the bodies below while keeping the same public surface.
//

import EventKit
import Foundation
import Observation

enum CalendarAccess {
    case notDetermined
    case granted
    case denied
}

/// When the watch speaks.
enum VoiceMode: String, CaseIterable, Codable, Identifiable {
    case off
    case onTap
    case automatic

    var id: String { rawValue }
}

/// What happens when she taps and holds the watch. Same raw values on the watch.
enum HoldMode: String, CaseIterable, Identifiable {
    /// Reads the details again and again while she holds, stops when she lets go.
    case whileHolding
    /// Reads the details once, to the end, even after she lets go.
    case readAll

    var id: String { rawValue }
}

enum VoiceSpeed: String, CaseIterable, Codable, Identifiable {
    case slow
    case moderate
    case normal

    var id: String { rawValue }
}

@Observable
final class TimelyStore {
    /// Events of `selectedDate`, with the icons the watch will show.
    private(set) var events: [TimelyEvent] = []
    private(set) var rules: [IconRule]
    private(set) var calendarAccess: CalendarAccess
    /// The day being checked, always at midnight.
    private(set) var selectedDate: Date = Calendar.current.startOfDay(for: .now)

    /// When the watch speaks. Saved on the iPhone.
    private(set) var voiceMode = UserDefaults.standard.string(forKey: "voiceMode").flatMap(VoiceMode.init(rawValue:)) ?? .onTap
    /// Voice speed, on the iPhone preview and on the watch. Saved on the iPhone.
    private(set) var voiceSpeed = UserDefaults.standard.string(forKey: "voiceSpeed").flatMap(VoiceSpeed.init(rawValue:)) ?? .moderate
    /// `AVSpeechSynthesisVoice.identifier` the parents picked, or `nil` to use the most natural voice installed.
    /// Sent to the watch too; when the watch doesn't have that voice, it uses its most natural one.
    private(set) var voiceIdentifier = UserDefaults.standard.string(forKey: "voiceIdentifier")
    /// Saved on the iPhone.
    private(set) var vibrationEnabled = UserDefaults.standard.object(forKey: "vibrationEnabled") as? Bool ?? true
    /// Minutes before an event when the watch reminds her. Saved on the iPhone.
    private(set) var leadTimeMinutes = UserDefaults.standard.object(forKey: "leadTimeMinutes") as? Int ?? 5
    /// What tap and hold does on the watch. Saved on the iPhone.
    private(set) var holdMode = UserDefaults.standard.string(forKey: "holdMode").flatMap(HoldMode.init(rawValue:)) ?? .whileHolding

    private(set) var lastSync: Date?
    private(set) var isSyncing = false
    /// Why the last sync didn't reach the watch, shown in Settings; `nil` when it worked.
    private(set) var watchSyncProblem: String?

    /// `nil` for previews, which use fixed mock events instead of the Calendar.
    private let eventStore: EKEventStore?
    /// Events as they come from the source, before rules and overrides are applied.
    /// With the Calendar this only holds `selectedDate`; with mock data it holds every day.
    private var sourceEvents: [TimelyEvent]
    /// Icons the parents picked for one specific event. A `nil` value means
    /// "no icon on purpose", so it is kept apart from "no override".
    private var iconOverrides: [TimelyEvent.ID: IconSource?] = [:]
    /// The last icon picked for each title (see `titleKey`), applied to every
    /// event with that title, including future occurrences of repeating events.
    private var titleIcons: [String: IconSource?] = [:]
    /// The parents' own version of one of the app's icons, by SF Symbol name: usually
    /// a photo (a real soccer ball instead of the soccer ball icon), or another icon
    /// or color. Every event that would get that icon gets their version instead.
    /// Set from an event's icon editor or from the Automatic icons screen.
    private(set) var symbolPhotos: [String: IconSource] = [:]

    /// Mock store with fixed events (previews). Nothing is saved.
    init(events: [TimelyEvent], rules: [IconRule], calendarAccess: CalendarAccess) {
        self.eventStore = nil
        self.sourceEvents = events
        self.rules = rules
        self.calendarAccess = calendarAccess
        rebuildEvents()
    }

    /// Store that reads the real Calendar. The parents' rules and icon choices
    /// saved on the device replace `rules` when there are any.
    init(eventStore: EKEventStore, rules: [IconRule]) {
        self.eventStore = eventStore
        self.sourceEvents = []
        let saved = SavedIcons.load()
        self.rules = saved?.rules ?? rules
        self.titleIcons = saved?.titleIcons ?? [:]
        self.iconOverrides = saved?.eventIcons ?? [:]
        self.symbolPhotos = saved?.symbolPhotos ?? [:]
        self.calendarAccess = Self.currentCalendarAccess()
        reloadFromCalendar()
        observeCalendarChanges()
    }

    // MARK: Calendar

    func requestCalendarAccess() async {
        guard let eventStore else {
            calendarAccess = .granted
            return
        }
        _ = try? await eventStore.requestFullAccessToEvents()
        calendarAccess = Self.currentCalendarAccess()
        reloadFromCalendar()
    }

    private static func currentCalendarAccess() -> CalendarAccess {
        switch EKEventStore.authorizationStatus(for: .event) {
        case .fullAccess: return .granted
        case .notDetermined: return .notDetermined
        default: return .denied
        }
    }

    /// Reloads when an event is added, edited or deleted in the Calendar.
    private func observeCalendarChanges() {
        Task { [weak self] in
            for await _ in NotificationCenter.default.notifications(named: .EKEventStoreChanged) {
                self?.reloadFromCalendar()
            }
        }
    }

    private func reloadFromCalendar() {
        guard let eventStore, calendarAccess == .granted else { return }
        let dayStart = selectedDate
        let dayEnd = Calendar.current.date(byAdding: .day, value: 1, to: dayStart) ?? dayStart
        let predicate = eventStore.predicateForEvents(withStart: dayStart, end: dayEnd, calendars: nil)
        sourceEvents = eventStore.events(matching: predicate)
            .filter { $0.status != .canceled }
            .map { TimelyEvent(calendarEvent: $0) }
        rebuildEvents()
    }

    // MARK: Dates

    /// Shows the events of another day.
    func showDate(_ date: Date) {
        selectedDate = Calendar.current.startOfDay(for: date)
        if eventStore != nil {
            reloadFromCalendar()
        } else {
            rebuildEvents()
        }
    }

    func showDay(offset days: Int) {
        guard let date = Calendar.current.date(byAdding: .day, value: days, to: selectedDate) else { return }
        showDate(date)
    }

    // MARK: Events

    /// Adds an event from the app. It's saved in the Calendar (the default calendar for
    /// new events), so it also shows in the Calendar app; changes made there come back here.
    /// Then shows its day. The icon is picked automatically like for any other event.
    func addEvent(title: String, start: Date, end: Date, location: String, details: String) throws {
        let title = title.trimmingCharacters(in: .whitespacesAndNewlines)
        let location = location.trimmingCharacters(in: .whitespacesAndNewlines)
        let details = details.trimmingCharacters(in: .whitespacesAndNewlines)

        if let eventStore {
            guard let calendar = eventStore.defaultCalendarForNewEvents,
                  calendar.allowsContentModifications
            else { throw AddEventError.noWritableCalendar }
            let event = EKEvent(eventStore: eventStore)
            event.calendar = calendar
            event.title = title
            event.startDate = start
            event.endDate = end
            event.location = location.isEmpty ? nil : location
            event.notes = details.isEmpty ? nil : details
            try eventStore.save(event, span: .thisEvent, commit: true)
        } else {
            // Previews: no Calendar, the event only lives in memory.
            sourceEvents.append(TimelyEvent(
                id: UUID().uuidString, start: start, end: end, label: title,
                location: location.isEmpty ? nil : location,
                extraText: details.isEmpty ? nil : details,
                colorHex: TimelyEvent.noIconColorHex, symbolName: nil, imageFileName: nil
            ))
        }
        showDate(start)
    }

    enum AddEventError: LocalizedError {
        case noWritableCalendar

        var errorDescription: String? {
            String(localized: "There's no calendar Timely can add events to. Check the default calendar in Settings > Apps > Calendar.")
        }
    }

    // MARK: Teacher invites

    /// Links of the invites already accepted, so opening one twice doesn't add it twice by mistake.
    private(set) var acceptedInviteIDs = Set(UserDefaults.standard.stringArray(forKey: "acceptedInviteIDs") ?? [])

    func hasAccepted(_ invite: TeacherInvite) -> Bool {
        acceptedInviteIDs.contains(invite.id)
    }

    /// Adds an event a teacher sent to the parents' Calendar, like one added with +.
    /// Asks for Calendar access first when it hasn't been given yet (the link can be
    /// opened before onboarding is done).
    func acceptInvite(_ invite: TeacherInvite) async throws {
        if calendarAccess != .granted {
            await requestCalendarAccess()
        }
        guard calendarAccess == .granted else { throw InviteError.noCalendarAccess }
        try addEvent(title: invite.title, start: invite.start, end: invite.end,
                     location: invite.location, details: invite.details)
        acceptedInviteIDs.insert(invite.id)
        if eventStore != nil {
            UserDefaults.standard.set(Array(acceptedInviteIDs), forKey: "acceptedInviteIDs")
        }
    }

    enum InviteError: LocalizedError {
        case noCalendarAccess

        var errorDescription: String? {
            String(localized: "Timely needs access to your Calendar to add this event. Turn it on in Settings > Apps > Timely > Calendars.")
        }
    }

    /// Changes the icon of one event, and of every other event with the same title.
    /// Swapping one of the app's icons for a photo also saves that photo for the icon
    /// (see `symbolPhotos`); picking an icon again gives that icon back everywhere.
    func setIcon(_ icon: IconSource?, forEventID id: TimelyEvent.ID) {
        let previous = events.first { $0.id == id }?.iconSource
        switch (previous, icon) {
        case (.symbol(let symbol, _), .photo?):
            symbolPhotos[symbol] = icon
        case (.photo?, .photo?):
            // A photo that already replaced an icon, swapped for another photo: keep it for that icon.
            if let symbol = symbolPhotos.first(where: { $0.value == previous })?.key {
                symbolPhotos[symbol] = icon
            }
        case (_, .symbol(let symbol, _)?):
            symbolPhotos[symbol] = nil
        default:
            break
        }
        iconOverrides[id] = .some(icon)
        if let event = sourceEvents.first(where: { $0.id == id }) {
            titleIcons[Self.titleKey(event.label)] = .some(icon)
        }
        saveIcons()
        rebuildEvents()
    }

    /// Same title, ignoring case, accents and surrounding spaces: "École" and "ecole " match.
    private static func titleKey(_ title: String) -> String {
        AutoIcons.normalize(title).trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// Adds, changes or removes (empty text) the details read on the 2nd tap.
    /// They are the event's Notes, so they're saved in the Calendar too.
    func setDetails(_ text: String, forEventID id: TimelyEvent.ID) throws {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        let details = trimmed.isEmpty ? nil : trimmed

        if let eventStore {
            guard let calendarEvent = calendarEvent(withID: id, in: eventStore) else {
                throw DetailsError.eventNotFound
            }
            guard calendarEvent.calendar?.allowsContentModifications == true else {
                throw DetailsError.readOnlyCalendar
            }
            calendarEvent.notes = details
            try eventStore.save(calendarEvent, span: .thisEvent, commit: true)
        }

        // Updates the screen and the watch right away; the Calendar change notification reloads it again.
        guard let index = sourceEvents.firstIndex(where: { $0.id == id }) else { return }
        sourceEvents[index] = sourceEvents[index].withDetails(details)
        rebuildEvents()
    }

    /// Finds the Calendar event of `selectedDate` behind a `TimelyEvent` id
    /// (repeating events have one id per occurrence).
    private func calendarEvent(withID id: TimelyEvent.ID, in eventStore: EKEventStore) -> EKEvent? {
        let dayStart = selectedDate
        let dayEnd = Calendar.current.date(byAdding: .day, value: 1, to: dayStart) ?? dayStart
        let predicate = eventStore.predicateForEvents(withStart: dayStart, end: dayEnd, calendars: nil)
        return eventStore.events(matching: predicate).first { TimelyEvent(calendarEvent: $0).id == id }
    }

    enum DetailsError: LocalizedError {
        case eventNotFound
        case readOnlyCalendar

        var errorDescription: String? {
            switch self {
            case .eventNotFound:
                String(localized: "This event isn't in the Calendar anymore.")
            case .readOnlyCalendar:
                String(localized: "This event's calendar can't be changed, so its details can't be edited here.")
            }
        }
    }

    /// The icon comes from, in order: the parents' choice for this event,
    /// their choice for an event with the same title, the icon already on the
    /// event, the first rule whose word is in the event, then the closest
    /// built-in automatic icon (`AutoIcons`).
    private func rebuildEvents() {
        events = sourceEvents
            .filter { Calendar.current.isDate($0.start, inSameDayAs: selectedDate) }
            .map(withResolvedIcon)
            .sorted { $0.start < $1.start }
        sendUpcomingToWatch()
    }

    /// The event with its icon, picked in the order described on `rebuildEvents`.
    private func withResolvedIcon(_ event: TimelyEvent) -> TimelyEvent {
        // An icon picked for this very event stays exactly as picked.
        if let override = iconOverrides[event.id] {
            return event.withIcon(override)
        }
        if let titleIcon = titleIcons[Self.titleKey(event.label)] {
            return event.withIcon(withSymbolPhoto(titleIcon))
        }
        guard !event.hasIcon else { return event.withIcon(withSymbolPhoto(event.iconSource)) }
        if let rule = matchingRule(for: event) {
            return event.withIcon(withSymbolPhoto(rule.icon))
        }
        if let automatic = AutoIcons.icon(forLabel: event.label, location: event.location, notes: event.extraText) {
            return event.withIcon(withSymbolPhoto(automatic))
        }
        return event
    }

    /// One of the app's icons, or the parents' photo when they replaced it.
    private func withSymbolPhoto(_ icon: IconSource?) -> IconSource? {
        guard case .symbol(let symbol, _) = icon, let photo = symbolPhotos[symbol] else { return icon }
        return photo
    }

    /// Gives one of the app's icons back instead of the parents' photo.
    func removeSymbolPhoto(for symbol: String) {
        setCustomIcon(nil, for: symbol)
    }

    /// The parents' own version of one of the app's icons (`nil` gives the icon back).
    /// The keywords that pick the icon stay the same.
    func setCustomIcon(_ icon: IconSource?, for symbol: String) {
        // The very same icon in its usual color again isn't a customization
        // (the same icon in another color is).
        if case .symbol(let name, let colorHex) = icon, name == symbol,
           colorHex.caseInsensitiveCompare(AutoIcons.category(forSymbol: symbol)?.color.hex ?? "") == .orderedSame {
            symbolPhotos[symbol] = nil
        } else {
            symbolPhotos[symbol] = icon
        }
        saveIcons()
        rebuildEvents()
    }

    /// Every photo the parents have used, each once, so one can be reused in a tap.
    var usedPhotos: [String] {
        let sources = Array(symbolPhotos.values)
            + titleIcons.values.compactMap { $0 }
            + iconOverrides.values.compactMap { $0 }
            + rules.map(\.icon)
        var seen: Set<String> = []
        return sources.compactMap { source -> String? in
            guard case .photo(let fileName, _) = source, seen.insert(fileName).inserted,
                  FileManager.default.fileExists(atPath: imageURL(for: fileName).path(percentEncoded: false))
            else { return nil }
            return fileName
        }
        // A stable order, so the photos don't move around between visits.
        .sorted()
    }

    private func matchingRule(for event: TimelyEvent) -> IconRule? {
        let text = AutoIcons.normalize(
            [event.label, event.location, event.extraText]
                .compactMap { $0 }
                .joined(separator: " ")
        )
        // Whole words with plurals, like AutoIcons: "ecole" matches "École",
        // "game" matches "Games", "art" doesn't match "party".
        return rules.first { rule in
            rule.keywords.contains { AutoIcons.contains(text, keyword: $0) }
        }
    }

    // MARK: Rules

    func addRule(_ rule: IconRule) {
        rules.append(rule)
        saveIcons()
        rebuildEvents()
    }

    func updateRule(_ rule: IconRule) {
        guard let index = rules.firstIndex(where: { $0.id == rule.id }) else { return }
        rules[index] = rule
        saveIcons()
        rebuildEvents()
    }

    func deleteRule(_ rule: IconRule) {
        rules.removeAll { $0.id == rule.id }
        saveIcons()
        rebuildEvents()
    }

    // MARK: Saving

    /// The rules and the icons the parents picked, kept on the device across launches.
    private struct SavedIcons: Codable {
        var rules: [IconRule]
        var titleIcons: [String: IconSource?]
        var eventIcons: [TimelyEvent.ID: IconSource?]
        /// Optional so files saved before this existed still load.
        var symbolPhotos: [String: IconSource]?

        static let url = URL.applicationSupportDirectory.appending(path: "IconChoices.json")

        static func load() -> SavedIcons? {
            guard let data = try? Data(contentsOf: url) else { return nil }
            return try? JSONDecoder().decode(SavedIcons.self, from: data)
        }
    }

    /// Previews (mock store) never save.
    private func saveIcons() {
        guard eventStore != nil else { return }
        let saved = SavedIcons(rules: rules, titleIcons: titleIcons, eventIcons: iconOverrides, symbolPhotos: symbolPhotos)
        do {
            try FileManager.default.createDirectory(at: .applicationSupportDirectory, withIntermediateDirectories: true)
            try JSONEncoder().encode(saved).write(to: SavedIcons.url, options: .atomic)
        } catch {
            // Not saved this time; the next change tries again.
        }
    }

    // MARK: Photos

    /// Saves an already cropped and downsized JPEG and returns its file name.
    func savePhoto(_ jpegData: Data) throws -> String {
        let fileName = "\(UUID().uuidString).jpg"
        try FileManager.default.createDirectory(at: Self.photosDirectory, withIntermediateDirectories: true)
        try jpegData.write(to: imageURL(for: fileName), options: .atomic)
        return fileName
    }

    func imageURL(for fileName: String) -> URL {
        Self.photosDirectory.appending(path: fileName)
    }

    private static var photosDirectory: URL {
        URL.applicationSupportDirectory.appending(path: "Photos", directoryHint: .isDirectory)
    }

    // MARK: Settings

    func setVoiceEnabled(_ enabled: Bool) {
        setVoiceMode(enabled ? .onTap : .off)
    }

    func setVoiceMode(_ mode: VoiceMode) {
        voiceMode = mode
        UserDefaults.standard.set(mode.rawValue, forKey: "voiceMode")
    }

    func setVoiceSpeed(_ speed: VoiceSpeed) {
        voiceSpeed = speed
        UserDefaults.standard.set(speed.rawValue, forKey: "voiceSpeed")
        sendUpcomingToWatch()
    }

    func setVoice(identifier: String?) {
        voiceIdentifier = identifier
        UserDefaults.standard.set(identifier, forKey: "voiceIdentifier")
        sendUpcomingToWatch()
    }

    func setVibrationEnabled(_ enabled: Bool) {
        vibrationEnabled = enabled
        UserDefaults.standard.set(enabled, forKey: "vibrationEnabled")
    }

    func setLeadTime(minutes: Int) {
        leadTimeMinutes = minutes
        UserDefaults.standard.set(minutes, forKey: "leadTimeMinutes")
        sendUpcomingToWatch()
    }

    func setHoldMode(_ mode: HoldMode) {
        holdMode = mode
        UserDefaults.standard.set(mode.rawValue, forKey: "holdMode")
        sendUpcomingToWatch()
    }

    // MARK: Watch

    func syncNow() async {
        isSyncing = true
        await WatchSync.shared.waitUntilActivated()
        sendUpcomingToWatch(force: true)
        // Keeps the spinner visible long enough for the parents to see something happened.
        try? await Task.sleep(for: .seconds(1))
        isSyncing = false
    }

    /// How many days ahead the watch gets, so its reminders keep coming even
    /// when the parents don't open the app every day.
    private static let daysSentToWatch = 7

    /// Sends the next days' events (with their icons), the settings and the
    /// photos they use. Previews (mock store) never send unless asked.
    private func sendUpcomingToWatch(force: Bool = false) {
        guard force || eventStore != nil else { return }
        let upcoming = upcomingEvents()
        do {
            try WatchSync.shared.send(
                events: upcoming,
                settings: [
                    "leadTimeMinutes": leadTimeMinutes,
                    "holdMode": holdMode.rawValue,
                    "voiceSpeed": voiceSpeed.rawValue,
                    // Empty means "most natural": a property list can't hold nil.
                    "voiceIdentifier": voiceIdentifier ?? ""
                ]
            )
            // Sync now sends every photo again, in case one got lost on the way.
            WatchSync.shared.sendPhotos(named: upcoming.compactMap(\.imageFileName), from: Self.photosDirectory, resendAll: force)
            watchSyncProblem = WatchSync.shared.problem
            if watchSyncProblem == nil { lastSync = .now }
        } catch {
            // No paired watch, or the watch app isn't installed yet: sent again when that changes.
            watchSyncProblem = WatchSync.shared.problem ?? error.localizedDescription
        }
    }

    /// From the start of today to `daysSentToWatch` days later, whatever day the parents are looking at.
    private func upcomingEvents() -> [TimelyEvent] {
        guard let eventStore, calendarAccess == .granted else {
            // Previews: the mock events already have their icons.
            return events
        }
        let start = Calendar.current.startOfDay(for: .now)
        let end = Calendar.current.date(byAdding: .day, value: Self.daysSentToWatch, to: start) ?? start
        let predicate = eventStore.predicateForEvents(withStart: start, end: end, calendars: nil)
        return eventStore.events(matching: predicate)
            // Same as the day on the iPhone: no all-day events, they'd fill the watch face all day.
            .filter { $0.status != .canceled && !$0.isAllDay }
            .map { withResolvedIcon(TimelyEvent(calendarEvent: $0)) }
            .sorted { $0.start < $1.start }
    }

    /// The events of any day, with their icons, for picking a free time when adding
    /// an event (the form's day can differ from the one on screen).
    func events(on day: Date) -> [TimelyEvent] {
        let calendar = Calendar.current
        guard let eventStore, calendarAccess == .granted else {
            // Previews: everything is already in memory.
            return sourceEvents
                .filter { calendar.isDate($0.start, inSameDayAs: day) }
                .map(withResolvedIcon)
                .sorted { $0.start < $1.start }
        }
        let start = calendar.startOfDay(for: day)
        let end = calendar.date(byAdding: .day, value: 1, to: start) ?? start
        let predicate = eventStore.predicateForEvents(withStart: start, end: end, calendars: nil)
        return eventStore.events(matching: predicate)
            .filter { $0.status != .canceled && !$0.isAllDay }
            .map { withResolvedIcon(TimelyEvent(calendarEvent: $0)) }
            .sorted { $0.start < $1.start }
    }

    // MARK: Testing

    #if DEBUG
    /// Adds a few events to the Calendar, starting soon, so the watch reminders can be tried right away.
    /// Only in Debug builds. Besides this, the app only writes the events' Notes (`setDetails`).
    func addTestEvents() throws {
        guard let eventStore, calendarAccess == .granted else { return }
        guard let calendar = eventStore.defaultCalendarForNewEvents else { return }
        // A new set replaces the last one, so old test events don't overlap the new ones.
        try removeTestEvents()

        // Whole minutes, so the reminder time lines up with the watch face's minute ticks.
        let base = Calendar.current.dateInterval(of: .minute, for: .now)?.start ?? .now
        for sample in Self.testSamples {
            let event = EKEvent(eventStore: eventStore)
            event.calendar = calendar
            event.title = sample.title
            event.location = sample.location
            event.notes = sample.notes
            event.startDate = base.addingTimeInterval(Double(sample.minutes) * 60)
            event.endDate = event.startDate.addingTimeInterval(Double(Self.testEventMinutes) * 60)
            try eventStore.save(event, span: .thisEvent, commit: false)
        }
        try eventStore.commit()
        showDate(.now)
    }

    /// How long each test event lasts: they follow each other with no gap.
    static let testEventMinutes = 5

    /// Back to back, 5 minutes each, so the watch moves from one event to the next every 5 minutes.
    private static let testSamples: [(minutes: Int, title: String, location: String?, notes: String?)] = [
        (10, "Soccer game", "Gatineau park", "Everybody's wearing pink."),
        (15, "Math class", "Room 12", nil),
        (20, "Dentist", "Dr. Roy", "Bring your retainer."),
        (25, "Homework", nil, "Math page 12."),
        (30, "Mr. Ali", "Office", "He has your book.")
    ]

    /// Removes earlier test events (same titles, within two months either way),
    /// so a new set starts from a clean Calendar. Only for testing builds.
    func removeTestEvents() throws {
        guard let eventStore, calendarAccess == .granted else { return }
        let titles = Set(Self.testSamples.map(\.title))
        let start = Calendar.current.date(byAdding: .day, value: -60, to: .now) ?? .now
        let end = Calendar.current.date(byAdding: .day, value: 60, to: .now) ?? .now
        let predicate = eventStore.predicateForEvents(withStart: start, end: end, calendars: nil)
        for event in eventStore.events(matching: predicate)
        where titles.contains(event.title ?? "") && event.calendar?.allowsContentModifications == true {
            try eventStore.remove(event, span: .thisEvent, commit: false)
        }
        try eventStore.commit()
    }
    #endif
}

// MARK: - Calendar → TimelyEvent

extension TimelyEvent {
    /// Returns a copy of the event with new details (or none).
    func withDetails(_ details: String?) -> TimelyEvent {
        TimelyEvent(
            id: id,
            start: start,
            end: end,
            label: label,
            location: location,
            extraText: details,
            colorHex: colorHex,
            symbolName: symbolName,
            imageFileName: imageFileName
        )
    }

    /// Builds an event without an icon; rules and the parents' choices add it later.
    init(calendarEvent event: EKEvent) {
        // Each occurrence of a repeating event gets its own id so its icon can differ.
        var id = event.calendarItemIdentifier
        if event.hasRecurrenceRules, let occurrence = event.occurrenceDate {
            id += "@\(Int(occurrence.timeIntervalSince1970))"
        }
        let location = event.location?
            .components(separatedBy: .newlines).first?
            .trimmingCharacters(in: .whitespaces)
        let notes = event.notes?.trimmingCharacters(in: .whitespacesAndNewlines)

        self.init(
            id: id,
            start: event.startDate,
            end: event.endDate,
            label: event.title ?? "",
            location: location?.isEmpty == false ? location : nil,
            extraText: notes?.isEmpty == false ? notes : nil,
            colorHex: TimelyEvent.noIconColorHex,
            symbolName: nil,
            imageFileName: nil
        )
    }
}

// MARK: - Mock data

extension TimelyStore {
    static func mock(calendarAccess: CalendarAccess = .granted) -> TimelyStore {
        TimelyStore(events: mockEvents, rules: mockRules, calendarAccess: calendarAccess)
    }

    /// Reads the real Calendar. Rules start from the default set until the parents change them.
    static func live() -> TimelyStore {
        TimelyStore(eventStore: EKEventStore(), rules: mockRules)
    }

    private static func today(_ hour: Int, _ minute: Int) -> Date {
        Calendar.current.date(bySettingHour: hour, minute: minute, second: 0, of: .now) ?? .now
    }

    static let mockEvents: [TimelyEvent] = [
        TimelyEvent(
            id: "math-class",
            start: today(8, 30),
            end: today(9, 30),
            label: "School",
            location: "Room 12",
            extraText: nil,
            colorHex: Palette.cyan.hex,
            symbolName: "graduationcap",
            imageFileName: nil
        ),
        TimelyEvent(
            id: "meeting-mr-ali",
            start: today(10, 0),
            end: today(10, 30),
            label: "Mr. Ali",
            location: "Office",
            extraText: nil,
            colorHex: TimelyEvent.noIconColorHex,
            symbolName: nil,
            imageFileName: nil
        ),
        TimelyEvent(
            id: "match-gatineau",
            start: today(17, 0),
            end: today(18, 30),
            label: "Soccer",
            location: "Gatineau park",
            extraText: "Everybody's wearing pink.",
            colorHex: Palette.green.hex,
            symbolName: "soccerball",
            imageFileName: nil
        )
    ]

    static let mockRules: [IconRule] = [
        IconRule(name: "Sport", keywords: ["match", "game", "soccer", "practice"],
                 icon: .symbol(name: "soccerball", colorHex: Palette.green.hex)),
        IconRule(name: "School", keywords: ["school", "class", "cours", "école"],
                 icon: .symbol(name: "graduationcap", colorHex: Palette.cyan.hex)),
        IconRule(name: "Doctor", keywords: ["doctor", "dentist", "orthodontist"],
                 icon: .symbol(name: "cross.case", colorHex: Palette.magenta.hex)),
        IconRule(name: "Homework", keywords: ["homework", "devoir", "study"],
                 icon: .symbol(name: "book", colorHex: Palette.purple.hex))
    ]
}
