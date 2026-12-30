import AVFoundation

/// Reads the stories aloud with the best English voice on the phone. It also plays when the ring switch is on silent.
@MainActor
final class Voice: NSObject {
    var onEnd: ((_ id: Int, _ finished: Bool) -> Void)?
    private let synthesizer = AVSpeechSynthesizer()
    private var ids: [ObjectIdentifier: Int] = [:]

    override init() {
        super.init()
        synthesizer.delegate = self
    }

    func speak(_ text: String, id: Int, rate: Double) {
        stop()
        try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .spokenAudio, options: .duckOthers)
        try? AVAudioSession.sharedInstance().setActive(true)
        let utterance = AVSpeechUtterance(string: text)
        utterance.voice = Self.bestVoice()
        utterance.rate = min(max(AVSpeechUtteranceDefaultSpeechRate * Float(rate), AVSpeechUtteranceMinimumSpeechRate), AVSpeechUtteranceMaximumSpeechRate)
        ids[ObjectIdentifier(utterance)] = id
        synthesizer.speak(utterance)
    }

    func stop() {
        if synthesizer.isSpeaking { synthesizer.stopSpeaking(at: .immediate) }
    }

    /// The person's own language setting decides the accent. Premium and enhanced voices win when they are on the phone.
    private static func bestVoice() -> AVSpeechSynthesisVoice? {
        let current = AVSpeechSynthesisVoice.currentLanguageCode()
        let language = current.hasPrefix("en") ? current : "en-US"
        let voices = AVSpeechSynthesisVoice.speechVoices().filter { $0.language == language && !$0.voiceTraits.contains(.isNoveltyVoice) }
        let best = voices.max { $0.quality.rawValue < $1.quality.rawValue }
        return best.flatMap { $0.quality == .default ? nil : $0 } ?? AVSpeechSynthesisVoice(language: language)
    }

    private func end(_ key: ObjectIdentifier, finished: Bool) {
        guard let id = ids.removeValue(forKey: key) else { return }
        onEnd?(id, finished)
        if ids.isEmpty { try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation) }
    }
}

extension Voice: AVSpeechSynthesizerDelegate {
    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
        let key = ObjectIdentifier(utterance)
        Task { @MainActor in self.end(key, finished: true) }
    }

    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didCancel utterance: AVSpeechUtterance) {
        let key = ObjectIdentifier(utterance)
        Task { @MainActor in self.end(key, finished: false) }
    }
}
