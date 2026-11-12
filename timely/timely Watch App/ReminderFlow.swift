//
//  ReminderFlow.swift
//  timely Watch App
//
//  Reminder arrives → 1 s vibration → icon + 2 words + time, stays until she taps.
//
//  Tap: reads the title and time. Next tap: reads the parents' details. Next tap:
//  back to the start (the title), and so on. With no details, every tap reads the title.
//
//  Tap and hold, as the parents chose in the iPhone settings (`HoldMode`):
//  - "While holding": reads the details again and again while her finger stays
//    down, and stops talking as soon as she lets go (the title when there are no details).
//  - "Read everything": reads the title then the details to the end, even after
//    she lets go.
//

import AVFoundation
import Observation
import WatchKit

/// What tap and hold does. Same raw values as on the iPhone.
enum HoldMode: String {
    case whileHolding
    case readAll
}

@Observable
final class ReminderFlow: NSObject {
    enum Step: Equatable {
        /// Watch face with the current or next event.
        case idle
        /// Icon + 2 words + time, waiting for the first tap.
        case alert(WatchReminder)
        /// Read the title and time; the next tap reads the details.
        case speakingTitle(WatchReminder)
        /// Read the parents' details; the next tap goes back to the title.
        case speakingDetails(WatchReminder)
    }

    private(set) var step: Step = .idle
    private(set) var isSpeaking = false
    private(set) var reminders: [WatchReminder]

    /// Minutes before an event when the watch reminds her.
    var leadTimeMinutes = 5
    var holdMode: HoldMode = .whileHolding

    private let synthesizer = AVSpeechSynthesizer()
    /// The sentence being read. Callbacks for any older one are ignored, so a
    /// stopped sentence can't mark the new one as finished.
    private var currentUtterance: AVSpeechUtterance?
    private var vibrationTask: Task<Void, Never>?
    /// Events already shown, so one reminder never comes back twice.
    private var shownIDs: Set<WatchReminder.ID> = []
    /// Her finger is down in "While holding" mode: the sentence repeats until she lets go.
    private var isHolding = false
    /// Her last tap or hold. A new reminder waits a little so it never cuts her off.
    private var lastInteraction: Date = .distantPast

    init(reminders: [WatchReminder] = WatchReminder.mock) {
        self.reminders = reminders.sorted { $0.start < $1.start }
        super.init()
        synthesizer.delegate = self
    }

    /// New events and settings from the iPhone. Shows a reminder right away if one is already due.
    func update(reminders: [WatchReminder], leadTimeMinutes: Int, holdMode: HoldMode) {
        self.reminders = reminders.sorted { $0.start < $1.start }
        self.leadTimeMinutes = leadTimeMinutes
        self.holdMode = holdMode
        // So the new reminders also pop up while the app is closed.
        ReminderNotifications.shared.schedule(reminders: self.reminders, leadTimeMinutes: leadTimeMinutes)
        checkForDueReminder(at: .now)
    }

    // MARK: What to show

    /// The next event of the day that hasn't started yet.
    func nextReminder(after date: Date) -> WatchReminder? {
        reminders.first { $0.start > date && Calendar.current.isDate($0.start, inSameDayAs: date) }
    }

    /// Shows the reminder whose time has come (called every few seconds while the app is open).
    func checkForDueReminder(at date: Date) {
        guard canShowNewReminder(at: date) else { return }
        let due = reminders.first { !shownIDs.contains($0.id) && isReminderTime(for: $0, at: date) }
        if let due { present(due) }
    }

    /// The event the watch face shows when no reminder is open:
    /// 1. an upcoming event whose reminder time has come,
    /// 2. otherwise the event happening now,
    /// 3. otherwise, when nothing is happening, the next event of the day.
    /// `nil` once the day's events are over. The iPhone sends the next days too,
    /// for the notifications, but the face only shows today.
    func displayedReminder(at date: Date) -> WatchReminder? {
        if let due = reminders.first(where: { isReminderTime(for: $0, at: date) }) {
            return due
        }
        // When events overlap, the one that started last is the one she's in.
        if let current = reminders.last(where: { $0.start <= date && date < $0.end }) {
            return current
        }
        return nextReminder(after: date)
    }

    /// Between "lead time before the start" and the start.
    private func isReminderTime(for reminder: WatchReminder, at date: Date) -> Bool {
        let remindAt = reminder.start.addingTimeInterval(-Double(leadTimeMinutes) * 60)
        return remindAt <= date && date < reminder.start
    }

    /// Vibrates for about 1 second, then shows the icon, the 2 words and the time.
    func present(_ reminder: WatchReminder) {
        stopSpeaking()
        isHolding = false
        shownIDs.insert(reminder.id)
        step = .alert(reminder)
        vibrateForOneSecond()
    }

    /// Shows a reminder that arrived as a notification, unless the app already showed it.
    func presentIfNew(_ reminder: WatchReminder) {
        guard canShowNewReminder(at: .now), !shownIDs.contains(reminder.id) else { return }
        present(reminder)
    }

    /// A new reminder replaces the face right away, but never cuts her off:
    /// not while an alert waits for her, not while the watch talks or her finger
    /// is down, and not within 30 seconds of her last tap. It shows right after.
    private func canShowNewReminder(at date: Date) -> Bool {
        switch step {
        case .idle:
            true
        case .alert:
            false
        case .speakingTitle, .speakingDetails:
            !isSpeaking && !isHolding && date.timeIntervalSince(lastInteraction) > 30
        }
    }

    // MARK: Tap and hold

    /// The reminder on screen: the open one, or the one the face shows.
    private func reminderOnScreen(at date: Date) -> WatchReminder? {
        switch step {
        case .idle: displayedReminder(at: date)
        case .alert(let reminder), .speakingTitle(let reminder), .speakingDetails(let reminder): reminder
        }
    }

    /// Title → details → title → details… Without details, always the title.
    func tap(at date: Date = .now) {
        lastInteraction = date
        isHolding = false
        guard let reminder = reminderOnScreen(at: date) else { return }

        if case .speakingTitle = step, let details = reminder.detailsSpeech {
            step = .speakingDetails(reminder)
            speak(details)
        } else {
            // From the face, the alert, after the details, or with no details: the start.
            step = .speakingTitle(reminder)
            speak(reminder.titleSpeech)
        }
    }

    /// Her finger has stayed down long enough to count as a hold.
    func holdBegan(at date: Date = .now) {
        lastInteraction = date
        guard let reminder = reminderOnScreen(at: date) else { return }

        switch holdMode {
        case .whileHolding:
            // The details, again and again until she lets go (the title when there are none).
            isHolding = true
            if let details = reminder.detailsSpeech {
                step = .speakingDetails(reminder)
                speak(details)
            } else {
                step = .speakingTitle(reminder)
                speak(reminder.titleSpeech)
            }
        case .readAll:
            // Everything once, to the end, even after she lets go.
            isHolding = false
            step = reminder.detailsSpeech == nil ? .speakingTitle(reminder) : .speakingDetails(reminder)
            speak([reminder.titleSpeech, reminder.detailsSpeech].compactMap { $0 }.joined(separator: " "))
        }
    }

    /// Her finger lifted after a hold.
    func holdEnded(at date: Date = .now) {
        lastInteraction = date
        guard isHolding else { return }
        isHolding = false
        stopSpeaking()
    }

    func dismiss() {
        stopSpeaking()
        isHolding = false
        vibrationTask?.cancel()
        step = .idle
    }

    // MARK: Vibration

    /// WatchKit only plays short haptics, so four strong pulses back to back
    /// make one vibration of about 1 second. Apple asks for at least 100 ms between them.
    private func vibrateForOneSecond() {
        vibrationTask?.cancel()
        vibrationTask = Task { @MainActor in
            for _ in 0..<4 {
                guard !Task.isCancelled else { return }
                WKInterfaceDevice.current().play(.notification)
                try? await Task.sleep(for: .milliseconds(250))
            }
        }
    }

    // MARK: Voice

    private func speak(_ text: String, afterPause pause: TimeInterval = 0) {
        synthesizer.stopSpeaking(at: .immediate)
        let utterance = AVSpeechUtterance(string: text)
        utterance.voice = AVSpeechSynthesisVoice(language: AVSpeechSynthesisVoice.currentLanguageCode())
        // Slightly slower than normal, like the iPhone's "Moderate" speed.
        utterance.rate = AVSpeechUtteranceDefaultSpeechRate * 0.9
        utterance.preUtteranceDelay = pause
        currentUtterance = utterance
        isSpeaking = true
        synthesizer.speak(utterance)
    }

    private func stopSpeaking() {
        currentUtterance = nil
        synthesizer.stopSpeaking(at: .immediate)
        isSpeaking = false
    }

    /// The current sentence ended by itself: say it again while she holds, otherwise stop.
    fileprivate func didFinish(_ utterance: AVSpeechUtterance) {
        guard utterance === currentUtterance else { return }
        if isHolding {
            speak(utterance.speechString, afterPause: 0.6)
        } else {
            currentUtterance = nil
            isSpeaking = false
        }
    }
}

extension ReminderFlow: AVSpeechSynthesizerDelegate {
    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
        nonisolated(unsafe) let finished = utterance
        Task { @MainActor in self.didFinish(finished) }
    }
}
