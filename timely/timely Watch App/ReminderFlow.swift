//
//  ReminderFlow.swift
//  timely Watch App
//
//  Option B · two taps = two levels.
//  Reminder arrives → 1 s vibration → icon + 2 words + time, stays until she taps.
//  Tap 1 → reads the title and time. Tap 2 → reads the parents' details.
//  Tap again → stops and goes back to the watch face, which shows the event
//  happening now (or the next one when nothing is happening).
//  With no details, every tap after the first reads the title again, in a loop.
//

import AVFoundation
import Observation
import WatchKit

@Observable
final class ReminderFlow: NSObject {
    enum Step: Equatable {
        /// Watch face with the next event.
        case idle
        /// Icon + 2 words + time, waiting for the first tap.
        case alert(WatchReminder)
        /// Reading the title and time (B2).
        case speakingTitle(WatchReminder)
        /// Reading the parents' details (B3).
        case speakingDetails(WatchReminder)
    }

    private(set) var step: Step = .idle
    private(set) var isSpeaking = false
    private(set) var reminders: [WatchReminder]

    /// Minutes before an event when the watch reminds her.
    var leadTimeMinutes = 10

    private let synthesizer = AVSpeechSynthesizer()
    private var vibrationTask: Task<Void, Never>?
    /// Events already shown, so one reminder never comes back twice.
    private var shownIDs: Set<WatchReminder.ID> = []

    init(reminders: [WatchReminder] = WatchReminder.mock) {
        self.reminders = reminders.sorted { $0.start < $1.start }
        super.init()
        synthesizer.delegate = self
    }

    /// New events from the iPhone. Shows a reminder right away if one is already due.
    func update(reminders: [WatchReminder], leadTimeMinutes: Int) {
        self.reminders = reminders.sorted { $0.start < $1.start }
        self.leadTimeMinutes = leadTimeMinutes
        // So the new reminders also pop up while the app is closed.
        ReminderNotifications.shared.schedule(reminders: self.reminders, leadTimeMinutes: leadTimeMinutes)
        checkForDueReminder(at: .now)
    }

    /// The next event that hasn't started yet.
    func nextReminder(after date: Date) -> WatchReminder? {
        reminders.first { $0.start > date }
    }

    /// Called every minute by the watch face: shows the reminder whose time has come.
    func checkForDueReminder(at date: Date) {
        guard canShowNewReminder else { return }
        let due = reminders.first { !shownIDs.contains($0.id) && isReminderTime(for: $0, at: date) }
        if let due { present(due) }
    }

    /// The event the watch face shows when no reminder is open:
    /// 1. an upcoming event whose reminder time has come,
    /// 2. otherwise the event happening now,
    /// 3. otherwise, when nothing is happening, the next event.
    /// `nil` once the day's events are over.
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
        shownIDs.insert(reminder.id)
        step = .alert(reminder)
        vibrateForOneSecond()
    }

    /// Shows a reminder that arrived as a notification, unless the app already showed it.
    func presentIfNew(_ reminder: WatchReminder) {
        guard canShowNewReminder, !shownIDs.contains(reminder.id) else { return }
        present(reminder)
    }

    /// A new reminder may replace the face, or a reading that has finished:
    /// a reminder without details loops on its title, so it never goes back to the face by itself.
    private var canShowNewReminder: Bool {
        switch step {
        case .idle: true
        case .alert: false
        case .speakingTitle, .speakingDetails: !isSpeaking
        }
    }

    /// One tap moves to the next level; the last tap stops and goes back to the face,
    /// which shows the current event again. Without details, the title is read again each time.
    func tap(at date: Date = .now) {
        switch step {
        case .idle:
            // The face already shows an event: the first tap reads it, like on an alert.
            if let reminder = displayedReminder(at: date) {
                step = .speakingTitle(reminder)
                speak(reminder.titleSpeech)
            }
        case .alert(let reminder):
            step = .speakingTitle(reminder)
            speak(reminder.titleSpeech)
        case .speakingTitle(let reminder):
            if let details = reminder.detailsSpeech {
                step = .speakingDetails(reminder)
                speak(details)
            } else {
                speak(reminder.titleSpeech)
            }
        case .speakingDetails:
            dismiss()
        }
    }

    func dismiss() {
        stopSpeaking()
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

    private func speak(_ text: String) {
        synthesizer.stopSpeaking(at: .immediate)
        let utterance = AVSpeechUtterance(string: text)
        utterance.voice = AVSpeechSynthesisVoice(language: AVSpeechSynthesisVoice.currentLanguageCode())
        // Slightly slower than normal, like the iPhone's "Moderate" speed.
        utterance.rate = AVSpeechUtteranceDefaultSpeechRate * 0.9
        isSpeaking = true
        synthesizer.speak(utterance)
    }

    private func stopSpeaking() {
        synthesizer.stopSpeaking(at: .immediate)
        isSpeaking = false
    }
}

extension ReminderFlow: AVSpeechSynthesizerDelegate {
    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
        Task { @MainActor in self.isSpeaking = false }
    }

    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didCancel utterance: AVSpeechUtterance) {
        Task { @MainActor in self.isSpeaking = false }
    }
}
