//
//  SpeechPreview.swift
//  timely
//
//  Lets the parents hear on the iPhone how the watch voice sounds.
//

import AVFoundation

@Observable
final class SpeechPreview {
    private let synthesizer = AVSpeechSynthesizer()

    /// Natural voices for the device language, best quality first.
    /// Siri voices are not available to apps, so Premium and Enhanced voices are the most human ones.
    private(set) var voices: [AVSpeechSynthesisVoice] = []
    /// Voices the parents recorded themselves in Settings > Accessibility > Personal Voice.
    private(set) var personalVoices: [AVSpeechSynthesisVoice] = []
    private(set) var personalVoiceStatus = AVSpeechSynthesizer.personalVoiceAuthorizationStatus

    init() {
        reloadVoices()
        observeVoiceChanges()
    }

    /// False when only the basic voice is installed, so the app can suggest downloading a better one.
    var hasNaturalVoice: Bool {
        voices.contains { $0.quality == .enhanced || $0.quality == .premium }
    }

    /// The voice the parents picked, or the most natural one when they haven't picked
    /// or their voice is gone (deleted, or Personal Voice access turned off).
    func voice(for identifier: String?) -> AVSpeechSynthesisVoice? {
        if let identifier, let picked = (personalVoices + voices).first(where: { $0.identifier == identifier }) {
            return picked
        }
        return voices.first ?? AVSpeechSynthesisVoice(language: AVSpeechSynthesisVoice.currentLanguageCode())
    }

    /// Asks once for access to the parents' Personal Voice.
    func requestPersonalVoiceAccess() async {
        personalVoiceStatus = await withCheckedContinuation { continuation in
            AVSpeechSynthesizer.requestPersonalVoiceAuthorization { status in
                continuation.resume(returning: status)
            }
        }
        reloadVoices()
    }

    func play(_ text: String, speed: VoiceSpeed, voiceIdentifier: String?) {
        synthesizer.stopSpeaking(at: .immediate)
        try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .spokenAudio, options: .duckOthers)
        try? AVAudioSession.sharedInstance().setActive(true)

        let voice = voice(for: voiceIdentifier)
        // One utterance per sentence, with a short breath in between, sounds less robotic
        // than one long string read in a single go.
        let sentences = Self.sentences(in: text)
        for (index, sentence) in sentences.enumerated() {
            let utterance = AVSpeechUtterance(string: sentence)
            utterance.voice = voice
            utterance.rate = speed.speechRate
            // Slightly warmer, like a friend talking. Same as on the watch.
            utterance.pitchMultiplier = 1.08
            utterance.postUtteranceDelay = index < sentences.count - 1 ? 0.25 : 0
            synthesizer.speak(utterance)
        }
    }

    private static func sentences(in text: String) -> [String] {
        var result: [String] = []
        text.enumerateSubstrings(in: text.startIndex..., options: .bySentences) { substring, _, _, _ in
            if let sentence = substring?.trimmingCharacters(in: .whitespacesAndNewlines), !sentence.isEmpty {
                result.append(sentence)
            }
        }
        return result.isEmpty ? [text] : result
    }

    /// Refreshes the lists when a voice is downloaded or a Personal Voice is created.
    private func observeVoiceChanges() {
        Task { [weak self] in
            for await _ in NotificationCenter.default.notifications(named: AVSpeechSynthesizer.availableVoicesDidChangeNotification) {
                self?.reloadVoices()
            }
        }
    }

    private func reloadVoices() {
        let language = AVSpeechSynthesisVoice.currentLanguageCode()
        let baseLanguage = language.split(separator: "-").first.map(String.init) ?? language
        let all = AVSpeechSynthesisVoice.speechVoices()

        // A Personal Voice speaks in the language it was recorded in, so it isn't filtered by language.
        personalVoices = all.filter { $0.voiceTraits.contains(.isPersonalVoice) }

        func rank(_ voice: AVSpeechSynthesisVoice) -> (Int, Int) {
            let quality: Int
            switch voice.quality {
            case .premium: quality = 2
            case .enhanced: quality = 1
            default: quality = 0
            }
            // Prefer the exact regional accent (en-CA over en-US) at the same quality.
            let sameRegion = voice.language == language ? 1 : 0
            return (quality, sameRegion)
        }

        voices = all
            .filter { voice in
                !voice.voiceTraits.contains(.isNoveltyVoice)
                    && !voice.voiceTraits.contains(.isPersonalVoice)
                    && voice.language.hasPrefix(baseLanguage)
            }
            .sorted { rank($0) > rank($1) }
    }
}

extension AVSpeechSynthesisVoice {
    /// "Ava (Premium)" so the parents can tell the more human voices apart.
    var displayName: String {
        switch quality {
        case .premium: return String(localized: "\(name) (Premium)")
        case .enhanced: return String(localized: "\(name) (Enhanced)")
        default: return name
        }
    }
}

extension VoiceSpeed {
    var speechRate: Float {
        switch self {
        case .slow: return AVSpeechUtteranceDefaultSpeechRate * 0.75
        case .moderate: return AVSpeechUtteranceDefaultSpeechRate * 0.9
        case .normal: return AVSpeechUtteranceDefaultSpeechRate
        }
    }
}
