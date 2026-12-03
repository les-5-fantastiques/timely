//
//  ReminderFlow.swift
//  timely Watch App
//
//  Three stages, in a loop:
//  1. The reminder arrives: one big vibration, then the icon + 2 words, silent.
//  2. Tap: reads the title and time.
//  3. Tap: reads the parents' details.
//  Tap again: stops talking and goes back to stage 1, and so on.
//  With no details there's no stage 3: the tap after the title goes back to stage 1.
//
//  Tap and hold only works on stage 3 (elsewhere it counts as a tap), as the
//  parents chose in the iPhone settings (`HoldMode`):
//  - "While holding": reads the details again and again while her finger stays
//    down, and stops talking as soon as she lets go.
//  - "Read to the end": reads the details once, to the end, even after she lets go.
//  Both only read the details (the event's Notes in Calendar), never the title.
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
        /// Stage 1: icon + 2 words, silent, waiting for a tap.
        case alert(WatchReminder)
        /// Stage 2: reads the title and time; the next tap reads the details.
        case speakingTitle(WatchReminder)
        /// Stage 3: reads the parents' details; the next tap goes back to stage 1.
        case speakingDetails(WatchReminder)
    }

    private(set) var step: Step = .idle
    private(set) var isSpeaking = false
    private(set) var reminders: [WatchReminder]

    /// Minutes before an event when the watch reminds her.
    var leadTimeMinutes = 5
    var holdMode: HoldMode = .whileHolding
    /// The voice and speed the parents chose on the iPhone.
    var voice = WatchVoice()

    /// Replaced when the app comes back on screen (see `appBecameActive`).
    private var synthesizer = AVSpeechSynthesizer()
    /// The sentence being read. Callbacks for any older one are ignored, so a
    /// stopped sentence can't mark the new one as finished.
    private var currentUtterance: AVSpeechUtterance?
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
    func update(reminders: [WatchReminder], leadTimeMinutes: Int, holdMode: HoldMode, voice: WatchVoice) {
        self.reminders = reminders.sorted { $0.start < $1.start }
        self.leadTimeMinutes = leadTimeMinutes
        self.holdMode = holdMode
        self.voice = voice
        debugLog("update: \(self.reminders.count) events, lead \(leadTimeMinutes) min, step \(step)")
        refreshReminderOnScreen()
        withdrawEarlyReminder(at: .now)
        // So the new reminders also pop up while the app is closed.
        ReminderNotifications.shared.schedule(reminders: self.reminders, leadTimeMinutes: leadTimeMinutes)
        checkForDueReminder(at: .now)
    }

    /// The event of the open reminder screen, `nil` on the watch face.
    private var openReminder: WatchReminder? {
        switch step {
        case .idle: nil
        case .alert(let reminder), .speakingTitle(let reminder), .speakingDetails(let reminder): reminder
        }
    }

    /// An open reminder screen keeps its own copy of the event: swap in the new
    /// version (new icon, title, time or details), or go back to the face when
    /// the event was deleted. The stage and any reading stay as they are.
    private func refreshReminderOnScreen() {
        guard let shown = openReminder else { return }
        guard let fresh = reminders.first(where: { $0.id == shown.id }) else {
            dismiss()
            return
        }
        guard fresh != shown else { return }
        switch step {
        case .idle: break
        case .alert: step = .alert(fresh)
        case .speakingTitle: step = .speakingTitle(fresh)
        case .speakingDetails: step = .speakingDetails(fresh)
        }
    }

    /// The reminder time got shorter (e.g. 15 → 5 min): a reminder shown early goes
    /// back to waiting and comes again at the new time. Never while she's listening.
    private func withdrawEarlyReminder(at date: Date) {
        guard let open = openReminder, !isSpeaking, !isHolding,
              date < open.start, !isReminderTime(for: open, at: date)
        else { return }
        debugLog("withdraw early reminder: \(open.label)")
        shownIDs.remove(open.id)
        dismiss()
    }

    // MARK: What to show

    /// The next event of the day that hasn't started yet.
    func nextReminder(after date: Date) -> WatchReminder? {
        reminders.first { $0.start > date && Calendar.current.isDate($0.start, inSameDayAs: date) }
    }

    /// Shows the reminder whose time has come (called every few seconds while the app is open).
    func checkForDueReminder(at date: Date) {
        recoverFromSilentStop(at: date)
        // An open reminder whose event is over goes back to the face (with the next event).
        if let open = openReminder, open.end <= date, !isSpeaking, !isHolding {
            debugLog("event over, back to face: \(open.label)")
            dismiss()
        }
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
            // A long event (a school day, a trip) holds shorter ones: show the next
            // one inside it instead, so the face doesn't stay on the long one all day.
            if let next = nextReminder(after: date), next.end <= current.end {
                return next
            }
            return current
        }
        return nextReminder(after: date)
    }

    /// Between "lead time before the start" and the start.
    private func isReminderTime(for reminder: WatchReminder, at date: Date) -> Bool {
        let remindAt = reminder.start.addingTimeInterval(-Double(leadTimeMinutes) * 60)
        return remindAt <= date && date < reminder.start
    }

    /// One big vibration, then shows the icon and the 2 words (stage 1).
    func present(_ reminder: WatchReminder) {
        debugLog("present reminder: \(reminder.label)")
        stopSpeaking()
        isHolding = false
        lastInteraction = .now
        shownIDs.insert(reminder.id)
        step = .alert(reminder)
        vibrateOnce()
    }

    /// Shows a reminder that arrived as a notification, unless the app already showed it.
    func presentIfNew(_ reminder: WatchReminder) {
        guard canShowNewReminder(at: .now), !shownIDs.contains(reminder.id) else { return }
        present(reminder)
    }

    /// A new reminder replaces the face right away, but never cuts her off:
    /// not while the watch talks or her finger is down, and not within 30 seconds
    /// of her last tap or of the last reminder arriving. It shows right after.
    private func canShowNewReminder(at date: Date) -> Bool {
        switch step {
        case .idle:
            true
        case .alert, .speakingTitle, .speakingDetails:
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

    /// Stage 1 → 2 (title) → 3 (details) → back to 1. Without details: 1 → 2 → 1.
    /// A stage stays on screen after its reading ends, until her next fast tap.
    func tap(at date: Date = .now) {
        debugLog("tap on \(step), speaking: \(isSpeaking)")
        lastInteraction = date
        isHolding = false

        switch step {
        case .idle:
            // The face already shows the event's icon and words, like stage 1: read it.
            guard let reminder = displayedReminder(at: date) else { return }
            // She's on it now: it must not arrive again later as a new reminder
            // and send her back to stage 1.
            shownIDs.insert(reminder.id)
            step = .speakingTitle(reminder)
            speak(reminder.titleSpeech)
        case .alert(let reminder):
            step = .speakingTitle(reminder)
            speak(reminder.titleSpeech)
        case .speakingTitle(let reminder):
            if let details = reminder.detailsSpeech {
                step = .speakingDetails(reminder)
                speak(details)
            } else {
                backToStart(reminder)
            }
        case .speakingDetails(let reminder):
            backToStart(reminder)
        }
    }

    /// Stage 1 again: quiet icon and words, no new vibration.
    private func backToStart(_ reminder: WatchReminder) {
        stopSpeaking()
        step = .alert(reminder)
    }

    /// Her finger has stayed down long enough to count as a hold. Only on the
    /// details (stage 3); anywhere else it counts as a tap.
    func holdBegan(at date: Date = .now) {
        guard case .speakingDetails(let reminder) = step, let details = reminder.detailsSpeech else {
            tap(at: date)
            return
        }
        lastInteraction = date

        switch holdMode {
        case .whileHolding:
            // The details, again and again until she lets go.
            isHolding = true
            speak(details)
        case .readAll:
            // The details once, to the end, even after she lets go.
            isHolding = false
            speak(details)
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
        step = .idle
    }

    // MARK: Vibration

    /// One big vibration: the strongest built-in haptic, the one the watch plays
    /// for its own notifications. watchOS doesn't let apps make longer ones.
    private func vibrateOnce() {
        WKInterfaceDevice.current().play(.notification)
    }

    // MARK: Voice

    /// What is being read, so a hold can say it again.
    private var currentText = ""

    /// Reads like a friend talking: one sentence at a time with a short breath
    /// in between, and a slightly warmer pitch, in the parents' voice and speed
    /// (or the most natural voice on the watch).
    private func speak(_ text: String, afterPause pause: TimeInterval = 0) {
        synthesizer.stopSpeaking(at: .immediate)
        activateAudio()
        currentText = text
        let sentences = Self.sentences(in: text)
        let chosenVoice = voice.voice
        var last: AVSpeechUtterance?
        for (index, sentence) in sentences.enumerated() {
            let utterance = AVSpeechUtterance(string: sentence)
            utterance.voice = chosenVoice
            utterance.rate = voice.rate
            utterance.pitchMultiplier = 1.08
            utterance.preUtteranceDelay = index == 0 ? pause : 0
            utterance.postUtteranceDelay = index < sentences.count - 1 ? 0.3 : 0
            synthesizer.speak(utterance)
            last = utterance
        }
        // The reading is over when its last sentence ends.
        currentUtterance = last
        isSpeaking = true
        speechStartedAt = .now
        debugLog("speak (\(sentences.count) sentences, voice \(chosenVoice?.identifier ?? "default")): \(text)")
    }

    /// When the current reading started, so a stuck one can be told apart from one just starting.
    private var speechStartedAt: Date = .distantPast

    /// The voice can stop without ever saying it finished (wrist lowered, another
    /// sound took over, the voice failed to start). The watch would then think it's
    /// still talking forever: no new reminder would show and taps would seem broken.
    private func recoverFromSilentStop(at date: Date) {
        guard isSpeaking, !synthesizer.isSpeaking, date.timeIntervalSince(speechStartedAt) > 3 else { return }
        debugLog("speech stopped without finishing: reset")
        currentUtterance = nil
        isSpeaking = false
    }

    /// Back on screen after the screen slept: a fresh voice engine, because one that
    /// was cut off by the screen going dark can stay silent for good.
    func appBecameActive() {
        guard !isSpeaking else { return }
        synthesizer.delegate = nil
        synthesizer = AVSpeechSynthesizer()
        synthesizer.delegate = self
        debugLog("fresh voice engine")
    }

    /// The app left the screen (wrist lowered, another app): stop talking cleanly,
    /// so it's never left half-finished.
    func appWentToBackground() {
        guard isSpeaking else { return }
        debugLog("app left the screen while speaking: stop")
        isHolding = false
        stopSpeaking()
    }

    /// Without this, watchOS treats the voice as a background sound: it's muted
    /// in Silent Mode and can stay silent. Spoken audio plays on the watch speaker.
    /// It stays on between readings: switching it off and on again could leave the
    /// voice silent.
    private func activateAudio() {
        let session = AVAudioSession.sharedInstance()
        do {
            try session.setCategory(.playback, mode: .spokenAudio, policy: .default)
            try session.setActive(true)
        } catch {
            debugLog("audio session failed: \(error)")
        }
        let outputs = session.currentRoute.outputs.map(\.portType.rawValue).joined(separator: ", ")
        debugLog("audio: volume \(session.outputVolume), out \(outputs)")
    }

    /// Titles that end with a period but don't end the sentence ("Dr. Roy", "Mr. Ali").
    private static let abbreviations: Set<String> = [
        "dr.", "mr.", "mrs.", "ms.", "mme.", "mlle.", "m.", "st.", "ste.", "prof.", "jr.", "sr.", "mt."
    ]

    private static func sentences(in text: String) -> [String] {
        var result: [String] = []
        text.enumerateSubstrings(in: text.startIndex..., options: .bySentences) { substring, _, _, _ in
            guard let sentence = substring?.trimmingCharacters(in: .whitespacesAndNewlines), !sentence.isEmpty else { return }
            // "…, Dr." + "Roy." is one sentence: read it in one go, without the breath in between.
            if let previous = result.last,
               let lastWord = previous.split(separator: " ").last?.lowercased(),
               abbreviations.contains(lastWord) {
                result[result.count - 1] = previous + " " + sentence
            } else {
                result.append(sentence)
            }
        }
        return result.isEmpty ? [text] : result
    }

    private func stopSpeaking() {
        currentUtterance = nil
        synthesizer.stopSpeaking(at: .immediate)
        isSpeaking = false
    }

    /// The reading ended by itself: say it again while she holds, otherwise stop.
    fileprivate func didFinish(_ utterance: AVSpeechUtterance) {
        guard utterance === currentUtterance else { return }
        debugLog("speech finished")
        if isHolding {
            speak(currentText, afterPause: 0.6)
        } else {
            currentUtterance = nil
            isSpeaking = false
        }
    }
}

/// Temporary, Debug builds only: what the watch decides, to follow a test from the Mac's console.
nonisolated func debugLog(_ message: @autoclosure () -> String) {
    #if DEBUG
    print("[Timely \(Date.now.formatted(date: .omitted, time: .standard))] \(message())")
    #endif
}

extension ReminderFlow: AVSpeechSynthesizerDelegate {
    /// Debug only: tells apart "the voice never started" from "it played but wasn't heard".
    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didStart utterance: AVSpeechUtterance) {
        debugLog("speech started")
    }

    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
        nonisolated(unsafe) let finished = utterance
        Task { @MainActor in self.didFinish(finished) }
    }
}
