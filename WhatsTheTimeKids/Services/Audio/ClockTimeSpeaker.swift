//
//  ClockTimeSpeaker.swift
//  WhatsTheTimeKids
//
//  Created by Beer_Koala on 07.12.2026.
//

import AVFoundation
import Observation

/// Reads clock times aloud with the iOS voices on the device: no network, no AI.
/// The best installed voice for the language is used, so an Enhanced or Premium
/// voice downloaded in iOS Settings → Accessibility → Spoken Content sounds better.
@MainActor @Observable
final class ClockTimeSpeaker: NSObject, AVSpeechSynthesizerDelegate {
    /// One synthesizer for the app; views are recreated often.
    static let shared = ClockTimeSpeaker()

    /// The time being read aloud, so its button can show that it is speaking.
    private(set) var speakingTime: ClockTime?

    @ObservationIgnored private let synthesizer = AVSpeechSynthesizer()
    @ObservationIgnored private var currentUtterance: ObjectIdentifier?

    override init() {
        super.init()
        synthesizer.delegate = self
    }

    func speak(_ time: ClockTime, language: LearningLanguage) {
        if synthesizer.isSpeaking { synthesizer.stopSpeaking(at: .immediate) }
        // Playback is heard even with the ring switch on silent: the child
        // tapped the speaker and expects to hear it. Other audio is ducked.
        let session = AVAudioSession.sharedInstance()
        try? session.setCategory(.playback, mode: .spokenAudio, options: [.duckOthers])
        try? session.setActive(true)

        let utterance = AVSpeechUtterance(string: time.readAloudText(language: language))
        utterance.voice = Self.bestVoice(for: language)
        utterance.rate = AVSpeechUtteranceDefaultSpeechRate * 0.9
        currentUtterance = ObjectIdentifier(utterance)
        speakingTime = time
        synthesizer.speak(utterance)
    }

    func stop() {
        guard synthesizer.isSpeaking || speakingTime != nil else { return }
        synthesizer.stopSpeaking(at: .immediate)
        endSpeaking()
    }

    static func bestVoice(for language: LearningLanguage) -> AVSpeechSynthesisVoice? {
        let candidates = AVSpeechSynthesisVoice.speechVoices().filter {
            $0.language.hasPrefix(language.rawValue)
                && !$0.voiceTraits.contains(.isNoveltyVoice)
                && !$0.voiceTraits.contains(.isPersonalVoice)
        }
        func rank(_ voice: AVSpeechSynthesisVoice) -> Int {
            let quality = switch voice.quality {
            case .premium: 3
            case .enhanced: 2
            default: 1
            }
            // Prefer the main regional variant (de-DE, en-US, ru-RU) within a quality.
            return quality * 2 + (voice.language == language.speechLocaleIdentifier ? 1 : 0)
        }
        return candidates.max { rank($0) < rank($1) }
            ?? AVSpeechSynthesisVoice(language: language.speechLocaleIdentifier)
    }

    /// A cancelled utterance that was replaced by a newer one must not end the newer one.
    private func finish(_ utterance: ObjectIdentifier) {
        guard utterance == currentUtterance else { return }
        endSpeaking()
    }

    private func endSpeaking() {
        currentUtterance = nil
        speakingTime = nil
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }

    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
        let id = ObjectIdentifier(utterance)
        Task { @MainActor in self.finish(id) }
    }

    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didCancel utterance: AVSpeechUtterance) {
        let id = ObjectIdentifier(utterance)
        Task { @MainActor in self.finish(id) }
    }
}
