//
//  WatchVoice.swift
//  timely Watch App
//
//  The voice settings the parents chose on the iPhone, applied on the watch.
//  Picks the voice they chose when the watch has it, otherwise the most
//  natural voice installed on the watch for her language: Premium first,
//  then Enhanced, then the basic one.
//

import AVFoundation

struct WatchVoice: Equatable {
    /// Same raw values as the iPhone's `VoiceSpeed`: "slow", "moderate", "normal".
    var speed = "moderate"
    /// The iPhone voice's identifier, or `nil` for the most natural one.
    var identifier: String?

    var rate: Float {
        switch speed {
        case "slow": AVSpeechUtteranceDefaultSpeechRate * 0.75
        case "normal": AVSpeechUtteranceDefaultSpeechRate
        default: AVSpeechUtteranceDefaultSpeechRate * 0.9
        }
    }

    var voice: AVSpeechSynthesisVoice? {
        let installed = AVSpeechSynthesisVoice.speechVoices()
        if let identifier, let chosen = installed.first(where: { $0.identifier == identifier }) {
            return chosen
        }
        return Self.mostNatural(in: installed)
    }

    /// The best quality voice for the watch's language, the exact accent first (en-CA over en-US).
    private static func mostNatural(in installed: [AVSpeechSynthesisVoice]) -> AVSpeechSynthesisVoice? {
        let language = AVSpeechSynthesisVoice.currentLanguageCode()
        let baseLanguage = language.split(separator: "-").first.map(String.init) ?? language

        func rank(_ voice: AVSpeechSynthesisVoice) -> (Int, Int, Int, Int) {
            let quality = switch voice.quality {
            case .premium: 2
            case .enhanced: 1
            default: 0
            }
            // Apple's regular voices ("com.apple.voice.…") before the older, more robotic
            // families on the watch (Eloquence's Eddy or Flo, the classic Fred or Kathy).
            let isRegularVoice = voice.identifier.hasPrefix("com.apple.voice.") ? 1 : 0
            // Among those, "compact" sounds better than "super-compact".
            let notSuperCompact = voice.identifier.contains("super-compact") ? 0 : 1
            return (quality, isRegularVoice, notSuperCompact, voice.language == language ? 1 : 0)
        }

        let candidates = installed.filter { voice in
            voice.language.hasPrefix(baseLanguage)
                && !voice.voiceTraits.contains(.isNoveltyVoice)
                && !voice.voiceTraits.contains(.isPersonalVoice)
        }
        debugLog("voices on the watch for \(language): " + candidates.map { "\($0.name) (\($0.quality.rawValue)) \($0.identifier)" }.joined(separator: " | "))
        return candidates.max { rank($0) < rank($1) }
            ?? AVSpeechSynthesisVoice(language: language)
    }
}
