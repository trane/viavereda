# High-Quality Speech Synthesis - Implementation Plan

**Date:** 2026-01-20
**Idea:** `docs/ideas/2026-01-20-high-quality-speech-synthesis.md`
**Scope:** Phase 1 (Basic Implementation)

---

## Overview

Enable natural-sounding Brazilian Portuguese pronunciation in vocabulary practice using iOS `AVSpeechSynthesizer`. Users can tap a speaker button to hear Portuguese words and example sentences.

## Goals

1. Add `SpeechSynthesisService` to ViaVeredaCore
2. Add `SpeakButton` component to ViaVeredaUI
3. Integrate speaker button into `VocabCardView`
4. Auto-speak Portuguese answer after user submits (on reveal)

## Non-Goals (Phase 2+)

- Settings UI for speech rate, auto-speak toggle
- Voice quality indicator/guidance to download enhanced voice
- ConjugationCardView integration
- Speech rate customization

---

## Implementation Steps

### Step 1: Create SpeechSynthesisService in ViaVeredaCore

**File:** `Packages/ViaVeredaCore/Sources/Services/SpeechSynthesisService.swift`

```swift
import AVFoundation

// MARK: - SpeechSynthesisService Protocol

/// Service for text-to-speech synthesis, primarily for Brazilian Portuguese.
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
public final class AVSpeechSynthesisService: NSObject, SpeechSynthesisService, @unchecked Sendable {
    private let synthesizer = AVSpeechSynthesizer()
    private let speechRate: Float = 0.45  // Slightly slower than normal (0.5)
    private let language = "pt-BR"

    // Track speaking state since synthesizer.isSpeaking may not update synchronously
    private var _isSpeaking = false
    private let lock = NSLock()

    public override init() {
        super.init()
        synthesizer.delegate = self
        configureAudioSession()
    }

    public var isSpeaking: Bool {
        lock.lock()
        defer { lock.unlock() }
        return _isSpeaking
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

        lock.lock()
        _isSpeaking = true
        lock.unlock()

        synthesizer.speak(utterance)
    }

    public func stop() {
        if synthesizer.isSpeaking {
            synthesizer.stopSpeaking(at: .immediate)
        }
        lock.lock()
        _isSpeaking = false
        lock.unlock()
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
        do {
            try AVAudioSession.sharedInstance().setCategory(.playback, mode: .default)
            try AVAudioSession.sharedInstance().setActive(true)
        } catch {
            print("Failed to configure audio session: \(error)")
        }
    }
}

// MARK: - AVSpeechSynthesizerDelegate

extension AVSpeechSynthesisService: AVSpeechSynthesizerDelegate {
    public func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
        lock.lock()
        _isSpeaking = false
        lock.unlock()
    }

    public func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didCancel utterance: AVSpeechUtterance) {
        lock.lock()
        _isSpeaking = false
        lock.unlock()
    }
}
```

### Step 2: Create SpeakButton Component in ViaVeredaUI

**File:** `Packages/ViaVeredaUI/Sources/Components/SpeakButton.swift`

```swift
import SwiftUI

/// A speaker button that indicates whether speech is playing.
///
/// Usage:
/// ```swift
/// SpeakButton(isSpeaking: viewModel.isSpeaking) {
///     viewModel.speakCurrentWord()
/// }
/// ```
public struct SpeakButton: View {
    @Environment(\.theme) var theme

    let isSpeaking: Bool
    let action: () -> Void

    public init(isSpeaking: Bool, action: @escaping () -> Void) {
        self.isSpeaking = isSpeaking
        self.action = action
    }

    public var body: some View {
        Button(action: action) {
            Image(systemName: isSpeaking ? "speaker.wave.3.fill" : "speaker.wave.2")
                .font(.system(size: 20, weight: .medium))
                .foregroundStyle(theme.primary)
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(isSpeaking ? "Stop speaking" : "Speak word")
        .accessibilityIdentifier("speakButton")
    }
}

// MARK: - Preview

#Preview("Speak Button - Idle") {
    SpeakButton(isSpeaking: false, action: {})
        .padding()
        .background(Color.gray.opacity(0.2))
}

#Preview("Speak Button - Speaking") {
    SpeakButton(isSpeaking: true, action: {})
        .padding()
        .background(Color.gray.opacity(0.2))
}
```

### Step 3: Add Service to AppDependencies

**File:** `ViaVeredaApp/Sources/App/AppDependencies.swift`

Add the following changes:

```swift
// Add import at top
import AVFoundation  // For speech service

// Add property in AppDependencies class
public let speechService: SpeechSynthesisService

// In init(), add initialization
self.speechService = AVSpeechSynthesisService()

// Update makeVocabPracticeSessionViewModel to include speech service
public func makeVocabPracticeSessionViewModel() -> VocabPracticeSessionViewModel {
    VocabPracticeSessionViewModel(
        sessionCoordinator: DefaultVocabSessionCoordinator(),
        answerValidator: DefaultVocabAnswerValidator(),
        practiceRepository: practiceRepository,
        statsRepository: statsRepository,
        statsCalculator: statsCalculator,
        speechService: speechService  // Add this parameter
    )
}
```

### Step 4: Update VocabPracticeSessionViewModel

**File:** `ViaVeredaApp/Sources/Features/Practice/VocabPracticeSessionViewModel.swift`

Add speech service support:

```swift
// Add property
private let speechService: SpeechSynthesisService

// Update init to accept speech service
public init(
    sessionCoordinator: VocabSessionCoordinator,
    answerValidator: VocabAnswerValidator,
    practiceRepository: PracticeRepository,
    statsRepository: StatsRepository,
    statsCalculator: StatsCalculator,
    speechService: SpeechSynthesisService
) {
    self.sessionCoordinator = sessionCoordinator
    self.answerValidator = answerValidator
    self.practiceRepository = practiceRepository
    self.statsRepository = statsRepository
    self.statsCalculator = statsCalculator
    self.speechService = speechService
}

// Add computed property for isSpeaking state
var isSpeaking: Bool {
    speechService.isSpeaking
}

// Add method to speak Portuguese text
func speak(_ text: String) {
    speechService.speak(text)
}

// Add method to speak current card's Portuguese word
func speakCurrentWord() {
    guard let card = currentCard else { return }
    speechService.speak(card.baseWord)
}

// Add method to stop speech
func stopSpeaking() {
    speechService.stop()
}
```

Update `submitAnswer` to auto-speak on reveal (after the state transition):

```swift
// In submitAnswer(), after setting state to .showingResult or .multiContextShowingResult:
// For PT→EN direction, speak the Portuguese word after answer is submitted
if direction == .ptToEn {
    speechService.speak(card.baseWord)
}
// For EN→PT direction, speak the correct Portuguese answer
if direction == .enToPt {
    speechService.speak(card.portuguese)
}
```

### Step 5: Update VocabCardView with Speaker Button

**File:** `ViaVeredaApp/Sources/Features/Practice/VocabCardView.swift`

Add speaker button and speech callbacks:

```swift
// Add to VocabCardView properties
let isSpeaking: Bool
let onSpeak: (String) -> Void

// Update init to include new parameters
// (This requires updating all call sites)

// Add speaker button in body, in VocabCardHeaderView:
struct VocabCardHeaderView: View {
    @Environment(\.theme) var theme

    let cefrLevel: CEFRLevel
    let direction: VocabReviewDirection
    let portugueseText: String
    let isSpeaking: Bool
    let onSpeak: () -> Void

    var body: some View {
        HStack {
            Text(cefrLevel.rawValue.uppercased())
                .font(.caption.weight(.semibold))
                .foregroundStyle(theme.primary)
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .glassTag()

            Spacer()

            // Speaker button - only show for PT→EN direction (Portuguese on top)
            if direction == .ptToEn {
                SpeakButton(isSpeaking: isSpeaking) {
                    onSpeak()
                }
            }
        }
        .accessibilityIdentifier("vocabCardHeader")
    }
}
```

### Step 6: Update PracticeSessionView

**File:** `ViaVeredaApp/Sources/Features/Practice/PracticeSessionView.swift`

Update VocabCardView instantiation to pass speech callbacks:

```swift
// Where VocabCardView is instantiated, add the new parameters:
VocabCardView(
    card: card,
    direction: direction,
    hudState: hudState,
    userAnswer: userAnswer,
    isSpeaking: viewModel.isSpeaking,
    onSubmitAnswer: { answer in
        Task { await viewModel.submitAnswer(answer) }
    },
    onContinue: {
        Task { await viewModel.continueToNext() }
    },
    onSpeak: { text in
        viewModel.speak(text)
    }
)
```

---

## Files to Create

| File | Purpose |
|------|---------|
| `Packages/ViaVeredaCore/Sources/Services/SpeechSynthesisService.swift` | Service protocol and implementation |
| `Packages/ViaVeredaUI/Sources/Components/SpeakButton.swift` | Reusable speaker button component |

## Files to Modify

| File | Change |
|------|--------|
| `ViaVeredaApp/Sources/App/AppDependencies.swift` | Add `speechService` property and factory |
| `ViaVeredaApp/Sources/Features/Practice/VocabPracticeSessionViewModel.swift` | Add speech service, speak methods |
| `ViaVeredaApp/Sources/Features/Practice/VocabCardView.swift` | Add speaker button, speech callbacks |
| `ViaVeredaApp/Sources/Features/Practice/PracticeSessionView.swift` | Pass speech callbacks to VocabCardView |

---

## Test Plan

### Unit Tests: SpeechSynthesisService

**File:** `Packages/ViaVeredaCore/Tests/ViaVeredaCoreTests/Services/SpeechSynthesisServiceTests.swift`

```swift
import Testing
import AVFoundation
@testable import ViaVeredaCore

@Suite("SpeechSynthesisService Tests")
struct SpeechSynthesisServiceTests {

    @Test("Service initializes without error")
    func serviceInitializes() {
        let service = AVSpeechSynthesisService()
        #expect(service.isSpeaking == false)
    }

    @Test("hasEnhancedVoice returns boolean")
    func hasEnhancedVoiceReturnsBoolean() {
        let service = AVSpeechSynthesisService()
        // Just verify it returns a valid boolean (don't assume voice is installed)
        let result = service.hasEnhancedVoice
        #expect(result == true || result == false)
    }

    @Test("speak sets isSpeaking to true")
    func speakSetsIsSpeaking() async throws {
        let service = AVSpeechSynthesisService()
        service.speak("Olá")

        // Give synthesizer time to start
        try await Task.sleep(nanoseconds: 100_000_000) // 0.1 seconds

        #expect(service.isSpeaking == true)

        // Clean up
        service.stop()
    }

    @Test("stop sets isSpeaking to false")
    func stopSetsIsSpeakingFalse() async throws {
        let service = AVSpeechSynthesisService()
        service.speak("Olá, como você está?")

        try await Task.sleep(nanoseconds: 100_000_000)
        service.stop()

        #expect(service.isSpeaking == false)
    }

    @Test("speak with empty string does not crash")
    func speakEmptyString() {
        let service = AVSpeechSynthesisService()
        service.speak("")
        // Should not crash
        service.stop()
    }

    @Test("calling speak twice stops previous speech")
    func speakTwiceStopsPrevious() async throws {
        let service = AVSpeechSynthesisService()
        service.speak("Primeira frase muito longa para testar")

        try await Task.sleep(nanoseconds: 50_000_000)

        service.speak("Segunda")

        // Service should still be speaking (the second one)
        try await Task.sleep(nanoseconds: 50_000_000)
        #expect(service.isSpeaking == true)

        service.stop()
    }
}
```

### UI Tests: SpeakButton Component

**File:** `Packages/ViaVeredaUI/Tests/SpeakButtonTests.swift`

```swift
import Testing
import SwiftUI
import ViewInspector
@testable import ViaVeredaUI

@Suite("SpeakButton Tests")
struct SpeakButtonTests {

    @Test("SpeakButton displays idle icon when not speaking")
    func displayIdleIcon() throws {
        let sut = SpeakButton(isSpeaking: false, action: {})

        let button = try sut.inspect().button()
        let image = try button.labelView().image()
        let systemName = try image.actualImage().name()

        #expect(systemName == "speaker.wave.2")
    }

    @Test("SpeakButton displays active icon when speaking")
    func displayActiveIcon() throws {
        let sut = SpeakButton(isSpeaking: true, action: {})

        let button = try sut.inspect().button()
        let image = try button.labelView().image()
        let systemName = try image.actualImage().name()

        #expect(systemName == "speaker.wave.3.fill")
    }

    @Test("SpeakButton triggers action on tap")
    func triggersAction() throws {
        var tapped = false
        let sut = SpeakButton(isSpeaking: false, action: { tapped = true })

        try sut.inspect().button().tap()

        #expect(tapped == true)
    }

    @Test("SpeakButton has correct accessibility identifier")
    func accessibilityIdentifier() throws {
        let sut = SpeakButton(isSpeaking: false, action: {})

        let identifier = try sut.inspect().button().accessibilityIdentifier()

        #expect(identifier == "speakButton")
    }

    @Test("SpeakButton has idle accessibility label when not speaking")
    func idleAccessibilityLabel() throws {
        let sut = SpeakButton(isSpeaking: false, action: {})

        let label = try sut.inspect().button().accessibilityLabel().string()

        #expect(label == "Speak word")
    }

    @Test("SpeakButton has active accessibility label when speaking")
    func activeAccessibilityLabel() throws {
        let sut = SpeakButton(isSpeaking: true, action: {})

        let label = try sut.inspect().button().accessibilityLabel().string()

        #expect(label == "Stop speaking")
    }
}
```

### Integration Tests: VocabCardView with Speech

**File:** `ViaVeredaApp/Tests/UnitTests/VocabCardViewSpeechTests.swift`

```swift
import Testing
import SwiftUI
import ViewInspector
@testable import ViaVeredaApp
@testable import ViaVeredaCore
@testable import ViaVeredaUI

@Suite("VocabCardView Speech Integration Tests")
struct VocabCardViewSpeechTests {

    func makeTestCard() -> VocabCard {
        VocabCard(
            id: "casa-001",
            baseWord: "casa",
            gender: .feminine,
            cefrLevel: .a1,
            meanings: [
                VocabMeaning(english: "house", cefrLevel: .a1),
                VocabMeaning(english: "home", cefrLevel: .a1)
            ]
        )
    }

    @Test("Speaker button visible in PT→EN direction")
    func speakerButtonVisiblePtToEn() throws {
        var spokeName: String?
        let sut = VocabCardView(
            card: makeTestCard(),
            direction: .ptToEn,
            hudState: .typing,
            userAnswer: "",
            isSpeaking: false,
            onSubmitAnswer: { _ in },
            onContinue: {},
            onSpeak: { text in spokeName = text }
        )

        // Find the speak button by accessibility identifier
        let speakButton = try sut.inspect().find(viewWithAccessibilityIdentifier: "speakButton")
        #expect(speakButton != nil)
    }

    @Test("Speaker button hidden in EN→PT direction")
    func speakerButtonHiddenEnToPt() throws {
        let sut = VocabCardView(
            card: makeTestCard(),
            direction: .enToPt,
            hudState: .typing,
            userAnswer: "",
            isSpeaking: false,
            onSubmitAnswer: { _ in },
            onContinue: {},
            onSpeak: { _ in }
        )

        // Speaker button should not be found
        let result = try? sut.inspect().find(viewWithAccessibilityIdentifier: "speakButton")
        #expect(result == nil)
    }

    @Test("Tapping speaker button calls onSpeak with Portuguese word")
    func tapSpeakerCallsOnSpeak() throws {
        var spokenText: String?
        let card = makeTestCard()
        let sut = VocabCardView(
            card: card,
            direction: .ptToEn,
            hudState: .typing,
            userAnswer: "",
            isSpeaking: false,
            onSubmitAnswer: { _ in },
            onContinue: {},
            onSpeak: { text in spokenText = text }
        )

        let speakButton = try sut.inspect().find(viewWithAccessibilityIdentifier: "speakButton")
        try speakButton.button().tap()

        #expect(spokenText == card.portuguese) // "a casa"
    }
}
```

---

## Acceptance Criteria

### Core Functionality
- [ ] `SpeechSynthesisService` speaks Brazilian Portuguese text
- [ ] Service automatically selects highest quality available voice
- [ ] Service tracks `isSpeaking` state correctly
- [ ] Calling `speak()` while already speaking stops previous speech

### UI Integration
- [ ] Speaker button appears on VocabCardView header (PT→EN direction only)
- [ ] Button icon changes when speech is playing
- [ ] Tapping button speaks the Portuguese word
- [ ] Tapping button while speaking stops speech

### Auto-Speak Behavior
- [ ] Portuguese word is automatically spoken when answer is revealed (PT→EN)
- [ ] Portuguese answer is automatically spoken when answer is revealed (EN→PT)

### Tests
- [ ] All unit tests for SpeechSynthesisService pass
- [ ] All UI tests for SpeakButton pass
- [ ] All integration tests for VocabCardView speech pass
- [ ] Existing VocabCardView tests still pass

### Manual Testing
- [ ] App builds without errors
- [ ] Speaker button is visible and functional on vocabulary practice cards
- [ ] Speech plays with natural Brazilian Portuguese pronunciation
- [ ] No crashes when tapping speaker button rapidly
- [ ] Speech stops when new speech is requested

---

## Run Commands

```bash
# Run all Core tests
swift test --package-path Packages/ViaVeredaCore 2>&1 | xcsift -f toon

# Run all UI tests
swift test --package-path Packages/ViaVeredaUI 2>&1 | xcsift -f toon

# Run app tests (requires simulator)
xcodebuild test -workspace viavereda.xcworkspace -scheme ViaVeredaApp -destination 'platform=iOS Simulator,name=iPhone 14 Pro' 2>&1 | xcsift -f toon

# Clean up simulators after testing
xcrun simctl shutdown all && xcrun simctl delete unavailable
```

---

## Implementation Order

1. **Step 1:** Create `SpeechSynthesisService` in ViaVeredaCore
2. **Step 2:** Create `SpeakButton` in ViaVeredaUI
3. **Step 3:** Add service to AppDependencies
4. **Step 4:** Update VocabPracticeSessionViewModel with speech methods
5. **Step 5:** Update VocabCardView with speaker button
6. **Step 6:** Update PracticeSessionView to pass callbacks
7. **Step 7:** Write and run tests
8. **Step 8:** Manual testing on device/simulator

---

## Future Enhancements (Phase 2+)

- Settings toggle: "Auto-speak on card reveal"
- Settings slider: Speech rate (0.3 - 0.6)
- Settings info: Voice quality indicator with download instructions
- ConjugationCardView integration
- Speak example sentences
- Speech rate per content type (word vs sentence)
