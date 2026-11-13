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

        func rank(_ voice: AVSpeechSynthesisVoice) -> (Int, Int) {
            let quality = switch voice.quality {
            case .premium: 2
            case .enhanced: 1
            default: 0
            }
            return (quality, voice.language == language ? 1 : 0)
        }

        return installed
            .filter { voice in
                voice.language.hasPrefix(baseLanguage)
                    && !voice.voiceTraits.contains(.isNoveltyVoice)
                    && !voice.voiceTraits.contains(.isPersonalVoice)
            }
            .max { rank($0) < rank($1) }
            ?? AVSpeechSynthesisVoice(language: language)
    }
}
