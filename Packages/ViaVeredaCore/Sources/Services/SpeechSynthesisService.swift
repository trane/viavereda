import AVFoundation

// MARK: - SpeechSynthesisService Protocol

/// Service for text-to-speech synthesis, primarily for Brazilian Portuguese.
/// All implementations are MainActor-isolated since AVSpeechSynthesizer requires main thread access.
@MainActor
public protocol SpeechSynthesisService: Sendable {
    /// Whether speech is currently playing.
    var isSpeaking: Bool { get }

    /// Speaks the given text in Brazilian Portuguese.
    /// Fire-and-forget: does not block, returns immediately.
    /// - Parameter text: The Portuguese text to speak.
    func speak(_ text: String)

    /// Stops any currently playing speech.
    func stop()

    /// Whether the enhanced (high-quality) Brazilian Portuguese voice is installed.
    var hasEnhancedVoice: Bool { get }
}

// MARK: - AVSpeechSynthesisService Implementation

/// Default implementation using AVSpeechSynthesizer.
/// MainActor-isolated because AVSpeechSynthesizer must be used from the main thread.
@MainActor
public final class AVSpeechSynthesisService: NSObject, SpeechSynthesisService {
    private let synthesizer = AVSpeechSynthesizer()
    private let speechRate: Float = 0.45  // Slightly slower than normal (0.5)
    private let language = "pt-BR"

    // Track speaking state since synthesizer.isSpeaking may not update synchronously
    private var _isSpeaking = false

    public override init() {
        super.init()
        synthesizer.delegate = self
        configureAudioSession()
    }

    public var isSpeaking: Bool {
        _isSpeaking
    }

    public func speak(_ text: String) {
        // Stop any existing speech
        if synthesizer.isSpeaking {
            synthesizer.stopSpeaking(at: .immediate)
        }

        let utterance = AVSpeechUtterance(string: text)
        utterance.voice = preferredVoice
        utterance.rate = speechRate
        utterance.pitchMultiplier = 1.0

        _isSpeaking = true
        synthesizer.speak(utterance)
    }

    public func stop() {
        if synthesizer.isSpeaking {
            synthesizer.stopSpeaking(at: .immediate)
        }
        _isSpeaking = false
    }

    public var hasEnhancedVoice: Bool {
        AVSpeechSynthesisVoice.speechVoices()
            .contains { $0.language == language && $0.quality == .enhanced }
    }

    // MARK: - Private

    /// Returns the highest quality available Brazilian Portuguese voice.
    private var preferredVoice: AVSpeechSynthesisVoice? {
        AVSpeechSynthesisVoice.speechVoices()
            .filter { $0.language == language }
            .sorted { $0.quality.rawValue > $1.quality.rawValue }
            .first
    }

    private func configureAudioSession() {
        #if os(iOS)
        do {
            try AVAudioSession.sharedInstance().setCategory(.playback, mode: .default)
            try AVAudioSession.sharedInstance().setActive(true)
        } catch {
            print("Failed to configure audio session: \(error)")
        }
        #endif
    }
}

// MARK: - AVSpeechSynthesizerDelegate

extension AVSpeechSynthesisService: AVSpeechSynthesizerDelegate {
    public nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
        Task { @MainActor in
            _isSpeaking = false
        }
    }

    public nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didCancel utterance: AVSpeechUtterance) {
        Task { @MainActor in
            _isSpeaking = false
        }
    }
}
