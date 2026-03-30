# Product Requirements Document: Via Vereda iOS App

## Overview
Via Vereda is a mobile-first spaced repetition app for learning Brazilian Portuguese verb conjugations. The app focuses on streamlined, distraction-free practice using typing input and intelligent card scheduling.

## Product Vision
Enable learners to master Portuguese verb conjugations through focused, daily practice sessions with adaptive spaced repetition that prioritizes irregular verbs and challenging content.

---

## Core Principles

1. **Mobile-First**: Streamlined experience optimized for iOS, not a web port
2. **Typing Over Multiple Choice**: Reinforces active recall and muscle memory
3. **Offline-First**: All data stored locally, no social features, no network dependency
4. **Smart Difficulty**: Irregular verbs and challenging content appear more frequently
5. **Minimal Friction**: Simple settings, clear feedback, no unnecessary features

---

## User Flow

### First Launch
- User opens app
- Current onboarding flow (no changes needed)
- Lands on Home screen

### Practice Session

**Session Structure:**
- Each session = up to 10 cards maximum
- User can do unlimited consecutive sessions
- Must complete current session to save progress
- If 50+ cards are due, user does multiple 10-card sessions

**Within-Session Flow:**

1. User taps "Practice" on Home screen
2. App selects up to 10 cards (due cards sorted by oldest first, fill remaining with new cards)
3. **Initial Pass**: Present all 10 cards once
   - User types conjugation answer
   - Immediate feedback (correct/incorrect with answer shown)
   - SM-2 updated based on first attempt only
   - Track which cards were incorrect
4. **Mastery Loop**: If any cards were incorrect
   - Re-present ONLY the incorrect cards
   - User answers again
   - Continue looping until ALL cards are answered correctly
   - SM-2 NOT updated during loop (only first attempt counts)
5. Session complete when all cards correct
6. Show session summary stats
7. Save all progress (SM-2 intervals updated)
8. User can start another session immediately or return to home

**Quitting Mid-Session:**
- User cannot quit mid-session and save progress
- Must complete current session (master all 10 cards) to save
- Back button should confirm: "Progress won't be saved if you quit now"

**Example Session:**
- 10 cards loaded
- Initial pass: 7 correct, 3 incorrect (SM-2 updated for all 10)
- Loop 1: Present 3 incorrect cards → 1 correct, 2 incorrect
- Loop 2: Present 2 incorrect cards → 2 correct
- Session complete! All 10 cards mastered
- SM-2 changes from initial pass are saved

### Home Screen
- Display key metrics:
  - Current streak (days in a row with practice)
  - Cards due today
  - Quick access to Practice
- Navigation to Settings and Stats

### Stats View
- **Streak**: Days in a row with practice
- **Tense Breakdown**: Progress per tense (% mastered)
- **Weak Verbs**: Verbs with lowest ease factor (need more practice)

### Settings
- **CEFR Level Filter**: Select which levels to include (A1, A2, B1, B2, C1, C2)
- That's it. Keep it minimal.

---

## Key Session Mechanics Summary

This is the core of the app - make sure this is crystal clear:

### Session Size & Structure
- **Max 10 cards per session**
- **Unlimited consecutive sessions** - user can keep going
- **Must complete session** to save progress

### Two-Phase Learning Flow

**Phase 1: Initial Pass**
- Present all 10 cards once
- Record answer for each card
- **Update SM-2 immediately** after each first attempt
- Track which cards were incorrect

**Phase 2: Mastery Loop** (if any cards were incorrect)
- Re-present ONLY incorrect cards
- Loop until ALL are answered correctly
- **No SM-2 updates** during this phase (already updated in Phase 1)
- This ensures within-session mastery without affecting spaced repetition

### Why This Design Works

1. **SM-2 accuracy**: Only first attempts count, preventing inflated ease factors
2. **Immediate mastery**: User leaves session having answered everything correctly
3. **Cross-session retention**: SM-2 brings back struggled cards sooner (shorter intervals)
4. **No gaming**: Can't quit mid-session to avoid consequences
5. **Sustainable practice**: 10-card chunks are manageable, but unlimited sessions allow intensive practice

### Example Flow

User has 50 cards due:

**Session 1:**
- 10 cards selected
- Initial pass: 8 correct, 2 incorrect (all SM-2 updated)
- Loop: Present 2 incorrect cards until both correct
- Session complete! → "Practice More" or "Done"

**Session 2:** (if user continues)
- Next 10 cards selected (next oldest due cards)
- Initial pass: 9 correct, 1 incorrect
- Loop: Present 1 incorrect card until correct
- Session complete!

**And so on...**

---

## Content Specification

### Verbs
- **Total**: 150 verbs
- **Mix**: Regular + irregular verbs
- **Types**: Include reflexive verbs (e.g., "chamar-se", "vestir-se")
- **Context**: Include idiomatic expressions as contextual examples (no separate tracking)

### Tenses Coverage
Support all major Portuguese tenses:
1. Presente (Present)
2. Pretérito Perfeito (Preterite)
3. Pretérito Imperfeito (Imperfect)
4. Futuro do Presente (Future)
5. Futuro do Pretérito (Conditional)
6. Presente do Subjuntivo (Present Subjunctive)
7. Pretérito Imperfeito do Subjuntivo (Imperfect Subjunctive)
8. Futuro do Subjuntivo (Future Subjunctive)
9. Imperativo (Commands)
10. Gerúndio/Particípio (Gerund/Participle forms)

### Card Granularity
- **One card per verb per tense**: 150 verbs × 10 tenses = ~1,500 cards total
- **Random person selection**: Each review randomly selects person (eu, você, ele/ela, nós, vocês, eles/elas)
- **Dynamic questions**: Same card presents different persons on different reviews for variety

Example:
- Card ID: "falar-presente"
- Review 1: "Eu ____ (falar - presente)" → "falo"
- Review 2: "Eles ____ (falar - presente)" → "falam"
- Review 3: "Você ____ (falar - presente)" → "fala"

### Card Format
```
Context sentence: "Eu ____ português todos os dias."
Prompt: "(falar - presente)"
Expected answer: "falo"
```

---

## Spaced Repetition Algorithm

### Base Algorithm
- **SM-2 Algorithm** (already implemented) ✅

### Irregular Verb Weighting
- **Strategy**: Lower initial ease factor for irregular verbs
- **Implementation**:
  - Regular verbs: Start with ease factor 2.5
  - Irregular verbs: Start with ease factor 1.8
  - Result: Irregular verbs appear more frequently due to SM-2 math

### Card Selection for Sessions

**Session Size**: Up to 10 cards per session

**Selection Logic**:
1. **CEFR filtering**: Only include cards matching user's selected levels
2. **Get due cards**: Cards where `nextReviewDate <= today`
3. **Sort by due date**: Oldest due date first
4. **Fill with new cards**: If < 10 due cards, add new cards (never reviewed)
5. **Take 10**: Select up to 10 cards

**Selection Algorithm:**
```swift
let eligibleCards = allCards.filter { card in
    card.matchesCEFRSettings(settings) // Only selected CEFR levels
}

let dueCards = eligibleCards
    .filter { $0.nextReviewDate <= Date() }
    .sorted { $0.nextReviewDate < $1.nextReviewDate } // Oldest first

let newCards = eligibleCards
    .filter { $0.isNew } // Never reviewed
    .shuffled()

let sessionCards = Array(dueCards.prefix(10))
if sessionCards.count < 10 {
    sessionCards += newCards.prefix(10 - sessionCards.count)
}
```

**SM-2 Handles Prioritization Naturally**:
- Failed cards get interval reset to 1 day → due again tomorrow
- Cards with low ease factor have shorter intervals → appear more frequently
- Cards you've mastered have long intervals → appear rarely
- No special "recently missed" tracking needed - SM-2 does it all

### Progress Tracking

**Within Session:**
- Track first attempt result for each card (correct/incorrect)
- Track SM-2 updates (interval, ease factor, repetition) after first attempt
- Loop attempts do NOT update SM-2 (only first attempt counts)

**Session Completion:**
- All cards must be answered correctly to complete session
- On completion: Save all SM-2 updates from first attempts
- Update last practice date for streak tracking
- Cards now have new `nextReviewDate` based on SM-2 intervals

**Mid-Session Quit:**
- No progress saved (prevents gaming the system)
- User must re-do the session from the beginning
- Show confirmation: "Your progress won't be saved if you quit now. Continue?"

---

## Input & Validation

### Answer Input
- **Method**: Typing only (no multiple choice, no hints)
- **Keyboard**: Standard iOS keyboard
- **Interface**: Single text field, "Check" button

### Answer Validation Rules
- **Lenient on format**:
  - Ignore capitalization: "Falo" = "falo" ✓
  - Ignore extra whitespace: "falo  " = "falo" ✓
- **Strict on accents**:
  - "e" ≠ "é" ✗
  - "comé" ≠ "comi" ✗
- **Implementation**: Normalize whitespace and case, then exact string match

### Feedback
- **On Correct**: Show "Correct!" + proceed to next card
- **On Incorrect**: Show "Incorrect. The answer is: [correct answer]"
- **No explanations**: Keep feedback minimal (just the correct answer)
- **No hints**: No first letter reveals, no accent helpers

---

## Data Model Updates

### Current Models ✅
- `CEFRLevel`: Enum with ordering
- `Card`: Protocol
- `ConjugationCard`: Implements Card
- `PracticeRecord`: SM-2 tracking data
- `PracticeRecordEntity`: SwiftData persistence

### New/Updated Models Needed

#### 1. Verb Model
```swift
struct Verb: Codable {
    let id: String // "falar"
    let infinitive: String // "falar"
    let translation: String // "to speak"
    let isIrregular: Bool
    let isReflexive: Bool
    let cefrLevel: CEFRLevel
}
```

#### 2. Enhanced ConjugationCard
```swift
struct ConjugationCard: Card {
    let id: String // "falar-presente"
    let verb: Verb
    let tense: Tense
    let sentenceTemplate: String // "Eu ____ português todos os dias."

    // Conjugation data (all persons)
    let conjugations: [Person: String] // [.eu: "falo", .voce: "fala", ...]

    // Random person selection for current review
    func currentQuestion(person: Person) -> String
    func correctAnswer(person: Person) -> String
}
```

#### 3. Tense Enum
```swift
enum Tense: String, Codable, CaseIterable {
    case presente
    case preteritoPerfeito
    case preteritoImperfeito
    case futuroDoPresente
    case futuroDoPreterito
    case presenteDoSubjuntivo
    case preteritoImperfeitoDoSubjuntivo
    case futuroDoSubjuntivo
    case imperativo
    case gerundioParticipio
}
```

#### 4. Person Enum
```swift
enum Person: String, Codable, CaseIterable {
    case eu
    case voce // você
    case ele_ela // ele/ela
    case nos // nós
    case voces // vocês
    case eles_elas // eles/elas
}
```

#### 5. Updated PracticeRecord
```swift
// Add irregular verb tracking
struct PracticeRecord: Codable {
    // ... existing SM-2 fields ...

    let isIrregularVerb: Bool // Affects initial ease factor
    var lastReviewedPerson: Person? // Track which person was shown
}
```

#### 6. Session State
```swift
struct PracticeSession {
    let cards: [ConjugationCard] // Up to 10 cards
    var currentPhase: SessionPhase
    var currentIndex: Int
    var firstAttemptResults: [CardResult] // Results from initial pass (used for SM-2)
    var loopAttempts: [CardResult] // Results from mastery loop (not used for SM-2)
    var incorrectCardIds: Set<String> // Cards still needing mastery
    var sessionStartTime: Date

    enum SessionPhase {
        case initialPass    // First attempt at all cards
        case masteryLoop    // Re-presenting incorrect cards
        case complete       // All cards mastered
    }

    struct CardResult {
        let cardId: String
        let person: Person
        let userAnswer: String
        let correctAnswer: String
        let isCorrect: Bool
        let isFirstAttempt: Bool // Only first attempts update SM-2
        let timestamp: Date
    }

    // Get cards for current phase
    func currentCards() -> [ConjugationCard] {
        switch currentPhase {
        case .initialPass:
            return cards
        case .masteryLoop:
            return cards.filter { incorrectCardIds.contains($0.id) }
        case .complete:
            return []
        }
    }
}
```

---

## Statistics & Progress

### Metrics to Track

#### Streak Calculation
- **Definition**: Consecutive days with at least 1 completed session
- **Storage**: Last practice date, current streak count
- **Reset**: Miss a day = streak resets to 0

#### Tense Mastery
- **Definition**: % of cards in a tense with interval ≥ 21 days
- **Display**: Progress bar per tense
- **Calculation**:
  ```
  mastery = (cards with interval ≥ 21 days) / (total cards in tense) × 100%
  ```

#### Weak Verbs
- **Definition**: Verbs with ease factor < 2.0
- **Display**: List of verb infinitives sorted by ease factor (lowest first)
- **Limit**: Show top 10 weakest verbs

### Home Screen Metrics
- Cards due today (count)
- Current streak (days)

### Stats Screen
- Streak with calendar visualization (optional v2)
- Tense breakdown (10 progress bars)
- Weak verbs list (scrollable)

---

## UI/UX Requirements

### Design System
- **Colors**: Brazilian flag-inspired palette (already implemented) ✅
- **Typography**: System fonts, clear hierarchy
- **Layout**: Portrait orientation only ✅

### Practice Card UI

**Initial Pass:**
```
┌─────────────────────────────────┐
│  Card 5 / 10                    │
│                                 │
│  Eu ____ português todos os     │
│  dias.                          │
│                                 │
│  (falar - presente)             │
│                                 │
│  ┌──────────────────────────┐  │
│  │ [User types here]        │  │
│  └──────────────────────────┘  │
│                                 │
│          [Check Button]         │
│                                 │
└─────────────────────────────────┘
```

**Mastery Loop:**
```
┌─────────────────────────────────┐
│  Review: Card 2 / 3             │
│  (Reviewing missed cards)       │
│                                 │
│  Eles ____ português todos os   │
│  dias.                          │
│                                 │
│  (falar - presente)             │
│                                 │
│  ┌──────────────────────────┐  │
│  │ [User types here]        │  │
│  └──────────────────────────┘  │
│                                 │
│          [Check Button]         │
│                                 │
└─────────────────────────────────┘
```

### Feedback UI
```
┌─────────────────────────────────┐
│  ✓ Correct!                     │
│                                 │
│  Eu falo português todos os     │
│  dias.                          │
│                                 │
│          [Next Card →]          │
│                                 │
└─────────────────────────────────┘

┌─────────────────────────────────┐
│  ✗ Incorrect                    │
│                                 │
│  The answer is: falo            │
│                                 │
│  Eu falo português todos os     │
│  dias.                          │
│                                 │
│          [Next Card →]          │
│                                 │
└─────────────────────────────────┘
```

### Session Complete UI
```
┌─────────────────────────────────┐
│  Session Complete! 🎉           │
│                                 │
│  10 cards mastered              │
│                                 │
│  Initial pass: 7/10 correct     │
│  (3 cards needed review)        │
│                                 │
│  Streak: 7 days 🔥              │
│                                 │
│      [Practice More]            │
│      [Done]                     │
│                                 │
└─────────────────────────────────┘
```

Notes:
- "Practice More" starts a new session immediately
- "Done" returns to home screen
- Stats focus on first attempt accuracy (what matters for SM-2)

---

## Technical Implementation Notes

### Data Storage
- **SwiftData** for persistence ✅
- **JSON** for verb/card data loading ✅
- All data local, no network calls

### Content Pipeline
- 150 verbs × 10 tenses = 1,500 cards
- Store as JSON with structure:
```json
{
  "verbs": [
    {
      "id": "falar",
      "infinitive": "falar",
      "translation": "to speak",
      "isIrregular": false,
      "isReflexive": false,
      "cefrLevel": "A1",
      "conjugations": {
        "presente": {
          "eu": "falo",
          "voce": "fala",
          "ele_ela": "fala",
          "nos": "falamos",
          "voces": "falam",
          "eles_elas": "falam"
        },
        "preteritoPerfeito": { ... }
      },
      "sentenceTemplates": {
        "presente": "Eu ____ português todos os dias."
      }
    }
  ]
}
```

### Answer Validation Implementation
```swift
func validateAnswer(_ userInput: String, expected: String) -> Bool {
    let normalized = userInput.trimmingCharacters(in: .whitespacesAndNewlines)
                              .lowercased()
    let expectedNormalized = expected.trimmingCharacters(in: .whitespacesAndNewlines)
                                     .lowercased()
    return normalized == expectedNormalized
}
```

### Irregular Verb Initial Ease Factor
```swift
func initialEaseFactor(for card: ConjugationCard) -> Double {
    return card.verb.isIrregular ? 1.8 : 2.5
}
```

---

## Success Metrics

### User Engagement
- Daily active users completing at least 1 session
- Average session completion rate (vs. quit rate)
- Average streak length

### Learning Effectiveness
- Average ease factor improvement over time
- Time to mastery per tense (reach 80% mastery)
- Retention rate (cards staying mastered)

### Content Coverage
- % of card library reviewed at least once
- Distribution across CEFR levels (are users progressing?)

---

## Future Considerations (Out of Scope for MVP)

### V2 Features
- Pronunciation practice (voice input)
- Listening comprehension (audio prompts)
- Conjugation table reference during practice
- Hints system (optional)
- Dark mode
- Widget for home screen
- Notifications (daily reminders)

### Content Expansion
- More verbs (300+)
- Compound tenses (e.g., "tenho falado")
- Regional variations (PT-PT vs PT-BR)
- Verb phrases and collocations

### Social Features (Explicitly Excluded)
- No leaderboards
- No sharing
- No multiplayer
- No cloud sync

---

## Open Questions for Implementation

1. **Sentence template quality**: How many unique sentence templates per verb/tense? One universal or multiple for variety?

2. **Person selection randomness**: Pure random or weighted (e.g., prioritize less-practiced persons)?

3. **Keyboard optimization**: Should we provide quick-access to accented characters (ã, ç, é, etc.) or rely on iOS long-press?

4. **Tense naming**: Use Portuguese names (Presente) or English (Present) or both based on app language setting?

5. **Loop ordering**: In mastery loop, should incorrect cards be shown in same order or randomized?

6. **Home screen CTA**: When 50+ cards are due, should button say "Practice (50+ due)" or just "Practice"?

---

## Appendix: Comparison with Web Version

### Features in Web NOT in iOS MVP
- Detailed conjugation info modal
- Tab-based exercise navigation
- Rich preset details display
- Full conjugation table reference

### Features in iOS NOT in Web
- Native mobile experience
- Offline-first by default
- Irregular verb intelligent weighting (lower initial ease factor)
- Random person selection per card (variety in reviews)
- Within-session mastery loop (drill until all correct)
- 10-card session size with unlimited consecutive sessions
- Streak tracking
- Weak verb identification
- Tense mastery % tracking

### Design Philosophy Differences
- **Web**: Information-rich, reference-heavy
- **iOS**: Practice-focused, minimal friction
