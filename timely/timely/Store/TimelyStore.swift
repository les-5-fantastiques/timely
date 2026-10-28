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

    private(set) var voiceMode: VoiceMode = .onTap
    private(set) var voiceSpeed: VoiceSpeed = .moderate
    /// `AVSpeechSynthesisVoice.identifier` the parents picked, or `nil` to use the most natural voice installed.
    private(set) var voiceIdentifier: String?
    private(set) var vibrationEnabled = true
    /// Minutes before an event when the watch reminds her.
    private(set) var leadTimeMinutes = 10

    private(set) var lastSync: Date?
    private(set) var isSyncing = false

    /// `nil` for previews, which use fixed mock events instead of the Calendar.
    private let eventStore: EKEventStore?
    /// Events as they come from the source, before rules and overrides are applied.
    /// With the Calendar this only holds `selectedDate`; with mock data it holds every day.
    private var sourceEvents: [TimelyEvent]
    /// Icons the parents picked for one specific event. A `nil` value means
    /// "no icon on purpose", so it is kept apart from "no override".
    private var iconOverrides: [TimelyEvent.ID: IconSource?] = [:]

    /// Mock store with fixed events (previews).
    init(events: [TimelyEvent], rules: [IconRule], calendarAccess: CalendarAccess) {
        self.eventStore = nil
        self.sourceEvents = events
        self.rules = rules
        self.calendarAccess = calendarAccess
        rebuildEvents()
    }

    /// Store that reads the real Calendar.
    init(eventStore: EKEventStore, rules: [IconRule]) {
        self.eventStore = eventStore
        self.sourceEvents = []
        self.rules = rules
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

    /// Changes the icon of one specific event (not the rule).
    func setIcon(_ icon: IconSource?, forEventID id: TimelyEvent.ID) {
        iconOverrides[id] = .some(icon)
        rebuildEvents()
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
    /// the icon already on the event, the first rule whose word is in the event,
    /// then the closest built-in automatic icon (`AutoIcons`).
    private func rebuildEvents() {
        events = sourceEvents
            .filter { Calendar.current.isDate($0.start, inSameDayAs: selectedDate) }
            .map { event in
                if let override = iconOverrides[event.id] {
                    return event.withIcon(override)
                }
                guard !event.hasIcon else { return event }
                if let rule = matchingRule(for: event) {
                    return event.withIcon(rule.icon)
                }
                if let automatic = AutoIcons.icon(forLabel: event.label, location: event.location, notes: event.extraText) {
                    return event.withIcon(automatic)
                }
                return event
            }
            .sorted { $0.start < $1.start }
        sendTodayToWatch()
    }

    private func matchingRule(for event: TimelyEvent) -> IconRule? {
        let text = [event.label, event.location, event.extraText]
            .compactMap { $0 }
            .joined(separator: " ")
        // "ecole" matches "École", "Soccer" matches "soccer".
        return rules.first { rule in
            rule.keywords.contains { keyword in
                text.range(of: keyword, options: [.caseInsensitive, .diacriticInsensitive]) != nil
            }
        }
    }

    // MARK: Rules

    func addRule(_ rule: IconRule) {
        rules.append(rule)
        rebuildEvents()
    }

    func updateRule(_ rule: IconRule) {
        guard let index = rules.firstIndex(where: { $0.id == rule.id }) else { return }
        rules[index] = rule
        rebuildEvents()
    }

    func deleteRule(_ rule: IconRule) {
        rules.removeAll { $0.id == rule.id }
        rebuildEvents()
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
        voiceMode = enabled ? .onTap : .off
    }

    func setVoiceMode(_ mode: VoiceMode) {
        voiceMode = mode
    }

    func setVoiceSpeed(_ speed: VoiceSpeed) {
        voiceSpeed = speed
    }

    func setVoice(identifier: String?) {
        voiceIdentifier = identifier
    }

    func setVibrationEnabled(_ enabled: Bool) {
        vibrationEnabled = enabled
    }

    func setLeadTime(minutes: Int) {
        leadTimeMinutes = minutes
        sendTodayToWatch()
    }

    // MARK: Watch

    func syncNow() async {
        isSyncing = true
        sendTodayToWatch(force: true)
        // Keeps the spinner visible long enough for the parents to see something happened.
        try? await Task.sleep(for: .seconds(1))
        isSyncing = false
    }

    /// The watch only reminds about today, so other days the parents look at aren't sent.
    /// Previews (mock store) never send unless asked.
    private func sendTodayToWatch(force: Bool = false) {
        guard force || eventStore != nil else { return }
        guard Calendar.current.isDateInToday(selectedDate) else { return }
        do {
            try WatchSync.shared.send(events: events, leadTimeMinutes: leadTimeMinutes)
            lastSync = .now
        } catch {
            // No paired watch, or the watch app isn't installed yet: try again on the next change.
        }
    }

    // MARK: Testing

    /// Adds a few events to the Calendar, starting soon, so the watch reminders can be tried right away.
    /// Each one uses a word from the icon rules, except "Mr. Ali" which has no icon yet.
    func addTestEvents() throws {
        guard let eventStore, calendarAccess == .granted else { return }
        guard let calendar = eventStore.defaultCalendarForNewEvents else { return }

        let samples: [(minutes: Int, title: String, location: String?, notes: String?)] = [
            (12, "Soccer game", "Gatineau park", "Everybody's wearing pink."),
            (15, "Math class", "Room 12", nil),
            (20, "Dentist", "Dr. Roy", "Bring your retainer."),
            (25, "Homework", nil, "Math page 12."),
            (30, "Mr. Ali", "Office", "He has your book.")
        ]
        // Whole minutes, so the reminder time lines up with the watch face's minute ticks.
        let base = Calendar.current.dateInterval(of: .minute, for: .now)?.start ?? .now
        for sample in samples {
            let event = EKEvent(eventStore: eventStore)
            event.calendar = calendar
            event.title = sample.title
            event.location = sample.location
            event.notes = sample.notes
            event.startDate = base.addingTimeInterval(Double(sample.minutes) * 60)
            event.endDate = event.startDate.addingTimeInterval(30 * 60)
            try eventStore.save(event, span: .thisEvent, commit: false)
        }
        try eventStore.commit()
        showDate(.now)
    }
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

    /// Reads the real Calendar. Rules start from the default set until they are saved.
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
