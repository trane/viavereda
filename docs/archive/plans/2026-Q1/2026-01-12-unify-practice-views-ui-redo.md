# Unified Glass HUD Practice View

**Date:** 2026-01-12
**Status:** Specification
**Goal:** Replace popup-modal feedback with inline "Unified Glass HUD" that keeps users in flow.

---

## Overview

Move from the current two-view architecture (PracticeCardView + PracticeResultView) to a single composable HUD where feedback happens inline without blocking the user's flow. The artwork remains visible throughout, and all state transitions occur within the glass container.

---

## Visual Architecture

### Screen Layout

```
┌─────────────────────────────────────────┐
│ [X]                    ▓▓▓▓▓░░░░░░░░░░░ │  ← Progress bar at screen edge (green)
│                                         │
│         (Artwork visible ~20%)          │  ← Top margin shows artwork
│                                         │
├─────────────────────────────────────────┤
│ ┌─────────────────────────────────────┐ │
│ │        .ultraThinMaterial           │ │
│ │                                     │ │
│ │   passar • 1ª plural • Futuro...    │ │  ← Header: verb • person • tense
│ │                                     │ │
│ │   _"Fazendo planos de férias"_      │ │  ← Scene setting (italic)
│ │                                     │ │
│ │   Se viajássemos, nós ____          │ │  ← Sentence (tappable for translation)
│ │   os feriados na praia.             │ │
│ │                                     │ │
│ │   ┌─────────────────────────────┐   │ │  ← TextField (typing state)
│ │   │ Digite sua resposta         │   │ │
│ │   └─────────────────────────────┘   │ │
│ │                                     │ │
│ │   ┌─────────────────────────────┐   │ │  ← Button
│ │   │        Verificar            │   │ │
│ │   └─────────────────────────────┘   │ │
│ │                                     │ │
│ └─────────────────────────────────────┘ │
│                                         │
│         (Artwork visible at edges)      │
│                                         │
└─────────────────────────────────────────┘
```

### HUD Properties

- **Material:** `.background(.ultraThinMaterial)` (glassmorphism)
- **Coverage:** Center/bottom ~80% of screen
- **Shape:** Rounded top corners (bottom-sheet style), extends to left/right/bottom edges
- **Corner radius:** System default for sheets (~16pt)
- **Content padding:** Standard SwiftUI spacing

### Progress Bar

- **Position:** Very top edge of screen (safe area), above the HUD
- **Style:** Thin horizontal line
- **Color:** Static green (app brand color)
- **Behavior:** Fills left-to-right based on `progress` from ViewModel

---

## Content Hierarchy (Top to Bottom)

### 1. Header Row

**Format:** `{infinitive} • {person} • {tense}`

- **Infinitive:** Bold, e.g., "passar"
- **Person:** Grammatical term, e.g., "1ª plural"
- **Tense:** Full name, e.g., "Futuro do Pretérito"
- **Separator:** Bullet point (•)
- **Tense is tappable:** Opens half-sheet modal with tense conjugation table and common mistakes (reuse existing tense detail view from Settings)

### 2. Scene Setting

**Format:** Italic text in quotes

- **Example:** _"Fazendo planos de férias"_
- **Style:** Secondary text color, italic
- **Optional:** Only shown if `card.sceneSetting` is non-nil

### 3. Sentence Display

**Composition:** Use SwiftUI `Text() + Text()` concatenation for natural wrapping.

**States:**

#### Typing State
```
Se viajássemos, nós ____ os feriados na praia.
```
- Blank represented as underscores: `____`
- Standard text color
- **Tappable:** Tap toggles to English translation

#### Verified State (Correct)
```
Se viajássemos, nós passaríamos os feriados na praia.
                    ^^^^^^^^^^^
                    (green)
```
- Correct word replaces blank in **green** color
- Same font size (no shrinking)
- **Tappable:** Tap toggles to English translation

#### Verified State (Incorrect)
```
Se viajássemos, nós passariamos̶ passaríamos os feriados na praia.
                    ^^^^^^^^^^^  ^^^^^^^^^^^
                    (red+strike) (green)
```
- User's wrong answer shown with **strikethrough** in **red**
- Correct answer shown immediately after in **green**
- Uses Text concatenation (not AttributedString)
- Visual order: wrong (strikethrough) → correct
- **Tappable:** Tap toggles to English translation

### 4. Translation Toggle

**Trigger:** Tap on sentence area

**Behavior:**
- Tapping sentence **replaces** Portuguese text with full English translation
- Tapping again restores the sentence to its previous state
- Works in both typing and verified states
- Translation is complete (no blank shown in English)
- **Data source:** `card.translationNatural`

### 5. Input Area (Typing State Only)

**TextField:**
- Placeholder: "Digite sua resposta"
- Auto-focused on appear
- Keyboard: System default appearance
- Submit on Return key enabled

**Button:**
- Text: "Verificar"
- Disabled state: Grayed out when input is empty (Apple standard)
- Submit methods: Tap button OR press Return key
- Both trigger the same `submitAnswer()` action

### 6. Button (Verified State)

**After verification:**
- TextField is removed (not morphed - just gone)
- Button text changes to "Continuar"
- Button is always enabled
- Keyboard is dismissed immediately

---

## State Machine

```swift
enum PracticeHUDState {
    case typing
    case verified(isCorrect: Bool)
}
```

**Transitions:**
1. `typing` → User taps Verificar/Return → `verified(isCorrect:)`
2. `verified` → User taps Continuar → ViewModel advances → `typing` (next card)

---

## Interactions & Gestures

| Element | Gesture | Action |
|---------|---------|--------|
| Sentence | Tap | Toggle Portuguese ↔ English translation |
| Tense label | Tap | Open half-sheet with tense details |
| TextField | Focus | Show keyboard |
| Verificar button | Tap | Submit answer, transition to verified |
| Return key | Press | Submit answer (same as button) |
| Continuar button | Tap | Advance to next card |
| X button | Tap | Show exit confirmation (if in-progress) |
| ... menu | Tap | Show "Report Issue" option |

---

## Haptic Feedback

**On verification:**
- Correct answer: `UINotificationFeedbackGenerator.success` (light tap)
- Incorrect answer: `UINotificationFeedbackGenerator.error` (subtle buzz)

---

## Exit Flow

**X button position:** Follow Apple HIG (top-left corner of HUD or screen)

**Confirmation logic:**
- If user has answered at least one card → Show confirmation dialog
- If no cards answered yet → Exit immediately without confirmation

**Dialog text:** "O progresso não será salvo se você sair agora" (existing localization)

---

## Menu

**Trigger:** "..." icon (ellipsis menu)

**Position:** Top-right area of HUD

**Contents:**
- "Report Issue" → Opens existing report issue flow

---

## Animation Specifications

**Duration:** 0.2 seconds (snappy)

**Transitions to animate:**
- TextField disappear on verification
- Button text change (Verificar → Continuar)
- Wrong answer strikethrough appear
- Translation toggle (fade/crossfade)

**Spring animation:** Use `.spring(duration: 0.2)` for organic feel

---

## Keyboard Behavior

**On appear:** TextField auto-focuses, keyboard slides up

**On Verificar tap:**
1. Dismiss keyboard immediately (`focused = false`)
2. Show verification result
3. User sees full HUD without keyboard obstruction

**Keyboard avoidance:** Use `.background { }` modifier pattern (not ZStack) per CLAUDE.md guidelines

---

## Component Architecture

### Recommended Structure (Composition-First)

```
PracticeSessionView (existing container)
└── PracticeHUDView (new unified view)
    ├── PracticeHUDHeaderView (verb • person • tense)
    ├── PracticeSceneSettingView (italic context)
    ├── PracticeSentenceView (sentence with blank/answer)
    │   └── Handles translation toggle internally
    ├── PracticeInputView (TextField, only in typing state)
    └── PracticeActionButton (Verificar/Continuar)
```

**Benefits:**
- Each sub-component is testable with ViewInspector
- Clear separation of concerns
- State flows down from PracticeHUDView
- No Simulator required for unit tests

### State Management

**PracticeHUDView receives from ViewModel:**
```swift
// From existing PracticeSessionViewModel
var currentCard: ConjugationCard?
var currentPerson: Person?
var currentSubjectVariant: String?
var progress: Double
var state: State  // .answering, .showingResult(...), .completed
```

**Local @State in PracticeHUDView:**
```swift
@State private var userInput: String = ""
@State private var isShowingTranslation: Bool = false
@FocusState private var isInputFocused: Bool
```

---

## Sentence Parsing

**Input:** `card.sentenceTemplate` is a single string with `____` placeholder

**Example:** `"Se viajássemos, nós ____ os feriados na praia."`

**Parsing logic:**
```swift
func parseSentence(_ template: String) -> (before: String, after: String) {
    let parts = template.components(separatedBy: "____")
    return (
        before: parts[0],
        after: parts.count > 1 ? parts[1] : ""
    )
}
```

**Rendering:**
```swift
// Typing state
Text(before) + Text("____") + Text(after)

// Verified correct
Text(before) + Text(correctAnswer).foregroundColor(.green) + Text(after)

// Verified incorrect
Text(before)
+ Text(userAnswer).strikethrough().foregroundColor(.red)
+ Text(" ")
+ Text(correctAnswer).foregroundColor(.green)
+ Text(after)
```

---

## Tense Detail Sheet

**Trigger:** Tap on tense label in header

**Presentation:** `.sheet` modifier (half-sheet on iOS 16+)

**Content:** Reuse existing tense detail view from Settings that shows:
- Full conjugation table for the tense
- Common mistakes / tips

**Dismissal:** Standard sheet gestures (drag down, tap outside)

---

## Colors & Typography

### Text Colors
- Primary text: System label color
- Secondary text (scene setting): System secondary label color
- Correct answer: System green
- Incorrect answer: System red
- Disabled button: System tertiary label color

### Typography
- Header infinitive: Bold, body size
- Header person/tense: Regular, body size
- Scene setting: Italic, subheadline size
- Sentence: Regular, title3 or headline size
- Button: System button style

---

## Accessibility

- VoiceOver: Announce state changes (correct/incorrect)
- Dynamic Type: All text scales appropriately
- Color contrast: System colors ensure WCAG compliance
- Haptics: Provide non-visual feedback for verification results

---

## Edge Cases

### Empty Input
- Button is disabled (grayed out)
- Return key does nothing
- No error state needed

### Very Long Sentences
- Text wraps naturally within HUD
- No font size reduction
- Sentence area scrolls if absolutely necessary (unlikely)

### Missing Translation
- If `card.translationNatural` is nil, sentence tap does nothing
- Or show placeholder: "Translation not available"

### Missing Scene Setting
- If `card.sceneSetting` is nil, scene setting row is hidden
- No empty space left behind

---

## Migration Notes

### Files to Modify
- `PracticeSessionView.swift` - Replace card/result view composition
- Create new `PracticeHUDView.swift` and sub-components

### Files to Deprecate/Remove
- `PracticeCardView.swift` - Functionality absorbed into HUD
- `PracticeResultView.swift` - Functionality absorbed into HUD

### ViewModel Changes
- Minimal - existing `PracticeSessionViewModel` provides all needed data
- May need to expose `userAnswer` for inline display on error

---

## Testing Strategy

### Unit Tests (ViewInspector)
- PracticeHUDHeaderView renders verb, person, tense correctly
- PracticeSentenceView shows blank in typing state
- PracticeSentenceView shows green correct answer when correct
- PracticeSentenceView shows strikethrough + correct when incorrect
- Translation toggle works correctly
- Button disabled when input empty
- Button enabled when input has text

### Integration Tests
- Full flow: type answer → verify → continue
- Haptic feedback triggers (mock UINotificationFeedbackGenerator)
- Keyboard dismisses on verification

---

## Open Questions (Resolved)

| Question | Decision |
|----------|----------|
| HUD reveal on verify? | HUD always present at 80% |
| Infinitive placement? | Integrated in header row |
| Progress indicator? | Thin bar at screen edge |
| Accent tolerance? | Strict match only |
| Error display? | Inline strikethrough |
| Feedback bar? | Removed (inline feedback only) |
| Grammar tip? | Moved to tappable tense label |
| Translation when? | Always available |
| Confirmation on exit? | Only if in-progress |

---

## Summary

This spec transforms the practice experience from a modal interrupt pattern to a fluid inline feedback loop. The user stays immersed in the artwork, receives immediate contextual feedback, and can explore additional information (translations, tense details) without leaving the flow.

**Key principles:**
1. Never interrupt - all feedback is inline
2. Information on demand - tap to reveal translation/tense details
3. Minimal visual changes between states - same layout, different content
4. Fast transitions - 0.2s keeps it snappy
5. Testable composition - ViewInspector-friendly sub-components
