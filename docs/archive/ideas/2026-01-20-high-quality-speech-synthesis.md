# High-Quality Speech Synthesis for Via Vereda

**Date:** 2026-01-20
**Status:** Research Complete
**Goal:** Enable natural-sounding Brazilian Portuguese pronunciation using iOS text-to-speech

## Executive Summary

iOS provides high-quality text-to-speech via `AVSpeechSynthesizer` with multiple voice quality tiers. For Brazilian Portuguese, the enhanced "Luciana" voice offers natural, Siri-like pronunciation. However, enhanced voices require user action to download (~100MB each) through Settings—apps cannot programmatically trigger this. The implementation strategy requires graceful fallback to default voices with in-app guidance for downloading enhanced versions.

## Target Use Cases

1. **Vocabulary Practice** - Speak the Portuguese word when card appears
2. **Example Sentences** - Speak full example sentences for pronunciation modeling
3. **Conjugation Practice** - Speak conjugated verb forms and sentences

## Technical Findings

### AVSpeechSynthesizer API

The core API is mature and stable:

```swift
import AVFoundation

let synthesizer = AVSpeechSynthesizer()
let utterance = AVSpeechUtterance(string: "Olá, como você está?")
utterance.voice = AVSpeechSynthesisVoice(language: "pt-BR")
utterance.rate = 0.5  // 0.1 to 1.0
utterance.pitchMultiplier = 1.0  // 0.5 to 2.0
synthesizer.speak(utterance)
```

### Voice Quality Tiers

| Tier | Quality | Download Required | Size |
|------|---------|-------------------|------|
| Default | Basic | No | Built-in |
| Enhanced | High | Yes (user action) | ~100MB |
| Premium | Highest | Yes (user action) | ~100MB |

### Brazilian Portuguese Voices

- **Language code:** `pt-BR`
- **Primary voice:** Luciana
- **Enhanced version:** Luciana (Enhanced) - significantly better quality
- **Detection:** Can check if enhanced is installed, but not if available for download

### Critical Limitation

**No API exists to:**
- Programmatically check if downloadable voices are available
- Prompt users to install voices
- Open Settings to the voice download page

The system falls back to the default voice if enhanced is unavailable. Users must manually navigate to: `Settings > Accessibility > Live Speech > Voices`

### Voice Detection Code

```swift
func hasEnhancedBrazilianPortugueseVoice() -> Bool {
    AVSpeechSynthesisVoice.speechVoices()
        .contains { $0.language == "pt-BR" && $0.quality == .enhanced }
}

func preferredBrazilianPortugueseVoice() -> AVSpeechSynthesisVoice? {
    let voices = AVSpeechSynthesisVoice.speechVoices()
        .filter { $0.language == "pt-BR" }
        .sorted { $0.quality.rawValue > $1.quality.rawValue }
    return voices.first
}
```

## Implementation Considerations

### Rate Settings for Language Learning

| Context | Suggested Rate | Rationale |
|---------|----------------|-----------|
| Single words | 0.5 (normal) | Allow absorption |
| Example sentences | 0.4 (slower) | Clarity for learners |
| Repeat playback | User preference | Adjustable in settings |

### Audio Session Configuration

```swift
// Required for speech to work with other audio
try AVAudioSession.sharedInstance().setCategory(.playback, mode: .default)
try AVAudioSession.sharedInstance().setActive(true)
```

### Async/Await Integration

```swift
extension AVSpeechSynthesizer {
    func speakAsync(_ utterance: AVSpeechUtterance) async {
        await withCheckedContinuation { continuation in
            // Use delegate to track completion
        }
    }
}
```

## Voice Installation UX

### Onboarding/Settings Guidance

Since we can't programmatically trigger downloads, provide clear instructions:

```
For the best pronunciation quality, download the enhanced Luciana voice:

1. Open Settings
2. Go to Accessibility > Live Speech > Voices
3. Tap Portuguese (Brazil)
4. Download "Luciana (Enhanced)"

The app will automatically use the enhanced voice once installed.
```

### Runtime Feedback

- Show a subtle indicator when using default vs enhanced voice
- Offer a "Learn More" link in Settings explaining voice quality
- Gracefully fall back without breaking the experience

## Proposed Architecture

### Service Layer (ViaVeredaCore)

```swift
// Sources/Services/SpeechSynthesisService.swift

public protocol SpeechSynthesisService: Sendable {
    var isSpeaking: Bool { get }

    func speak(_ text: String, language: String) async
    func stop()

    func availableVoices(for language: String) -> [AVSpeechSynthesisVoice]
    func hasEnhancedVoice(for language: String) -> Bool
}

public final class AVSpeechSynthesisServiceImpl: SpeechSynthesisService {
    private let synthesizer = AVSpeechSynthesizer()

    public var isSpeaking: Bool {
        synthesizer.isSpeaking
    }

    public func speak(_ text: String, language: String) async {
        let utterance = AVSpeechUtterance(string: text)
        utterance.voice = preferredVoice(for: language)
        utterance.rate = 0.45

        synthesizer.speak(utterance)
    }

    private func preferredVoice(for language: String) -> AVSpeechSynthesisVoice? {
        AVSpeechSynthesisVoice.speechVoices()
            .filter { $0.language == language }
            .sorted { $0.quality.rawValue > $1.quality.rawValue }
            .first
    }
}
```

### Integration Points

| View | Trigger | Text to Speak |
|------|---------|---------------|
| `VocabCardView` | Card appears | Portuguese word |
| `VocabCardView` | Example revealed | Example sentence |
| `ConjugationCardView` | Card appears | Conjugated form |
| Settings | Test button | Sample phrase |

### UI Component (ViaVeredaUI)

```swift
// Speaker button for cards
struct SpeakButton: View {
    let action: () -> Void
    let isSpeaking: Bool

    var body: some View {
        Button(action: action) {
            Image(systemName: isSpeaking ? "speaker.wave.3.fill" : "speaker.wave.2")
        }
    }
}
```

## Settings Screen Additions

- **Enable Speech:** Toggle for auto-speak on card reveal
- **Speech Rate:** Slider (slow/normal/fast)
- **Voice Quality:** Shows current voice with guidance to upgrade
- **Test Voice:** Button to preview current voice

## Recommendations

### Phase 1: Basic Implementation
- Add `SpeechSynthesisService` to ViaVeredaCore
- Integrate with vocabulary practice (manual speaker button)
- Use default voice with enhanced fallback

### Phase 2: Enhanced UX
- Add voice quality detection and user guidance
- Add Settings screen controls
- Add auto-speak option

### Phase 3: Polish
- Speech rate customization
- Visual feedback during speech
- Handle interruptions gracefully

### Phase 4: Future (Optional)
- Speech recognition for pronunciation feedback
- Personal Voice support (iOS 17+)

## Known Limitations

1. Cannot programmatically trigger Settings app
2. Cannot check what voices are available for download (only what's installed)
3. Siri's highest-quality voices are not available to `AVSpeechSynthesizer`
4. Each enhanced voice is ~100MB download
5. Personal Voice requires iOS 17+, iPhone 12 or newer

## Sources

- [AVSpeechSynthesizer Documentation](https://developer.apple.com/documentation/avfaudio/avspeechsynthesizer)
- [AVSpeechSynthesisVoice Documentation](https://developer.apple.com/documentation/avfaudio/avspeechsynthesisvoice)
- [AVSpeechSynthesisVoiceQuality Documentation](https://developer.apple.com/documentation/avfaudio/avspeechsynthesisvoicequality)
- [Use Live Speech on your iPhone, iPad, Mac, or Apple Watch](https://support.apple.com/en-us/105018)
- [Create a Personal Voice on iPhone, iPad, or Mac](https://support.apple.com/en-us/104993)
- [Using your Personal Voice with AVSpeechSynthesizer](https://bendodson.com/weblog/2024/04/03/using-your-personal-voice-in-an-ios-app/)
- [Speech Synthesis: Text To Speech in SwiftUI](https://www.devtechie.com/community/public/posts/151897-speech-synthesis-text-to-speech-in-swiftui)
- [Extend Speech Synthesis with Personal and Custom Voices - WWDC23](https://developer.apple.com/videos/play/wwdc2023/10033/)

---

## Decisions

**Date:** 2026-01-20

### Decision 1: Implement Phase 1 Only (MVP)

**Choice:** Implement Phase 1 (basic implementation) only for this iteration.

**Rationale:**
- Phase 1 provides core value: manual speaker button + auto-speak when answer is revealed
- Phases 2-3 (settings UI, rate customization, voice quality guidance) can be added incrementally
- Reduces scope and risk; gets feature in users' hands faster
- Voice quality detection code will be included but not surfaced in UI yet

### Decision 2: Fire-and-Forget Pattern (No async/await)

**Choice:** Use fire-and-forget pattern instead of async/await completion.

**Rationale:**
- Speech playback is a side effect, not a blocking operation
- UI should not wait for speech to complete before allowing interaction
- `isSpeaking` property is sufficient for UI state (button icon changes)
- Simpler implementation without delegate callbacks or continuation wrappers
- Matches iOS system behavior (tap to speak, tap again to stop)

### Decision 3: Service Protocol in ViaVeredaCore

**Choice:** Define `SpeechSynthesisService` protocol in ViaVeredaCore with implementation.

**Rationale:**
- Follows existing architecture: protocols in Core, implementations in Core
- Service is business logic (when/what to speak), not UI
- However, `AVSpeechSynthesizer` requires AVFoundation import
- Decision: Protocol AND implementation live in Core (AVFoundation is allowed in Core)
- Core already imports Foundation; AVFoundation is same category (system framework)

### Decision 4: SpeakButton in ViaVeredaUI

**Choice:** Place `SpeakButton` component in `Packages/ViaVeredaUI/Sources/Components/`.

**Rationale:**
- SpeakButton is a reusable UI component (icon + styling)
- Follows existing pattern: `GlassCloseButton` is in ViaVeredaUI
- Component only needs action callback and `isSpeaking` state
- No ViaVeredaCore dependency required

### Decision 5: Manual Integration per Card View (Not Automatic)

**Choice:** Add speaker button manually to VocabCardView; do NOT auto-speak on card appear.

**Rationale:**
- Auto-speak can be intrusive (user in quiet environment, listening to music)
- Manual button gives user control
- Auto-speak on answer reveal (after submit) is less intrusive and pedagogically valuable
- Can add auto-speak toggle in Settings later (Phase 2)

### Decision 6: Speak Portuguese Text Only

**Choice:** Only speak Portuguese text, never English translations.

**Rationale:**
- App teaches Brazilian Portuguese; pronunciation practice is the goal
- Speaking English provides no learning value
- PT→EN cards: speak Portuguese word
- EN→PT cards: speak Portuguese answer after reveal
- Example sentences: speak Portuguese examples

### Decision 7: Speech Rate = 0.45 (Slightly Slower)

**Choice:** Use fixed rate of 0.45 for all speech.

**Rationale:**
- 0.5 is normal speed
- 0.45 gives learners slightly more time to parse pronunciation
- Rate customization can be added in Phase 2 via Settings
- Example sentences could use 0.4 in future (Phase 3 polish)

### Decision 8: Service as Singleton via AppDependencies

**Choice:** Add `SpeechSynthesisService` to `AppDependencies` as a shared instance.

**Rationale:**
- Single `AVSpeechSynthesizer` instance avoids multiple voices playing
- Follows existing pattern: all services injected via `AppDependencies`
- ViewModel receives service via factory method
- View gets action callback from ViewModel (View doesn't know about service)

### Decision 9: Integration Scope for Phase 1

**Choice:** Integrate with VocabCardView only; ConjugationCardView deferred.

**Rationale:**
- VocabCardView is the primary vocabulary practice view
- Conjugation cards are more complex (sentence context, multiple persons)
- Can add to conjugation practice in Phase 2
- Reduces initial scope while delivering value

### Decision 10: No Settings UI in Phase 1

**Choice:** No Settings screen changes for Phase 1.

**Rationale:**
- Service works with default settings
- Voice quality detection happens automatically
- Settings UI for speech rate, auto-speak toggle added in Phase 2
