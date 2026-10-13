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

    /// The most natural voice installed for the device language.
    /// Siri voices are not available to apps, so this picks a Premium or
    /// Enhanced voice when one is downloaded, and the default voice otherwise.
    let voice: AVSpeechSynthesisVoice? = SpeechPreview.bestVoice()

    /// False when only the basic voice is installed, so the app can suggest downloading a better one.
    var hasNaturalVoice: Bool {
        guard let voice else { return false }
        return voice.quality == .enhanced || voice.quality == .premium
    }

    func play(_ text: String, speed: VoiceSpeed) {
        synthesizer.stopSpeaking(at: .immediate)
        try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .spokenAudio, options: .duckOthers)
        try? AVAudioSession.sharedInstance().setActive(true)

        // One utterance per sentence, with a short breath in between, sounds less robotic
        // than one long string read in a single go.
        let sentences = Self.sentences(in: text)
        for (index, sentence) in sentences.enumerated() {
            let utterance = AVSpeechUtterance(string: sentence)
            utterance.voice = voice
            utterance.rate = speed.speechRate
            utterance.pitchMultiplier = 1.0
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

    private static func bestVoice() -> AVSpeechSynthesisVoice? {
        let language = AVSpeechSynthesisVoice.currentLanguageCode()
        let baseLanguage = language.split(separator: "-").first.map(String.init) ?? language
        let candidates = AVSpeechSynthesisVoice.speechVoices().filter { voice in
            !voice.voiceTraits.contains(.isNoveltyVoice)
                && !voice.voiceTraits.contains(.isPersonalVoice)
                && voice.language.hasPrefix(baseLanguage)
        }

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

        return candidates.max { rank($0) < rank($1) } ?? AVSpeechSynthesisVoice(language: language)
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
