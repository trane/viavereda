# Via Vereda BR - Design Document

A spaced repetition app for learning Brazilian Portuguese, built with Swift 6 and SwiftUI.

## Overview

### Core Concept
Quick-session practice (2-5 minutes) powered by spaced repetition. Generic card system with conjugations as the first content type. Users select CEFR levels and what to practice; the algorithm schedules reviews for optimal retention.

### Key Decisions

| Aspect | Decision |
|--------|----------|
| Core system | Spaced repetition (generic card engine) |
| v1 content | Conjugation cards only |
| Mobile focus | Quick 2-5 minute sessions |
| Card selection | Hybrid (user picks CEFR + tenses, algorithm schedules) |
| Answer format | Both typing and multiple choice (user toggle) |
| Data source | Hybrid (existing conjugation tables + AI sentences) |
| Data format | JSON files in repo, extensible card schema |
| Accounts | Local only, no backend |
| Visual style | Minimal/clean with Brazilian green/yellow accents |
| Platforms | iPhone + iPad, portrait only |
| UI language | Brazilian Portuguese (with English fallback) |
| Testing | Unit tests + simulator tests via ios-simulator-skill |
| Monetization | Free |
| Extensibility | Architecture supports future card types (vocabulary, phrases) |

---

## Technical Stack

- **Swift 6** with strict concurrency
- **SwiftUI** for all UI
- **SwiftData** for local persistence
- **No backend** - everything local to device

---

## Architecture

```
├── App/              # App entry, navigation
├── Features/
│   ├── Practice/     # Generic card practice flow
│   ├── CardTypes/
│   │   └── Conjugation/  # Conjugation-specific UI & logic
│   ├── LevelSelect/  # CEFR levels
│   ├── Progress/     # Stats & history
│   └── Settings/     # Preferences
├── Core/
│   ├── SpacedRep/    # SM-2 algorithm (generic)
│   ├── CardEngine/   # Card protocol & base logic
│   └── Models/       # Card, CEFRLevel, UserProgress
└── Design/           # Colors, typography, components
```

### Data Model

- **Card** (protocol): id, cardType, cefrLevel, front, back, metadata
- **ConjugationCard**: implements Card - verb, tense, sentence, answer
- **PracticeRecord**: cardId, cardType, last practiced, ease factor, interval, next due
- **CEFRLevel**: enum (A1–C2)

---

## Practice Flow

### Session Structure
A quick session consists of **10 cards** (fits 2-5 minutes). Users can exit anytime; progress saves after each card.

### Starting a Session
1. User opens app → sees "Praticar" button prominently
2. Before first session: prompted to select CEFR levels and card types (conjugations for v1)
3. After setup: one tap to start practicing

### Card Selection Algorithm
1. Filter cards by user's selected CEFR levels
2. Filter by enabled card types (conjugations in v1)
3. For conjugations: also filter by selected tenses
4. From that pool, prioritize:
   - **Due cards first** (spaced repetition says it's time)
   - **New cards** (introduced gradually, max ~3 per session)

### During Practice
1. Card renders based on its type:
   - **Conjugation card**: sentence with blank, tense indicator, translation
2. User answers (multiple choice OR typing based on settings)
3. Reveal result:
   - **Correct**: green flash, show complete answer
   - **Incorrect**: show correct answer, option to see details (e.g., full conjugation table)
4. Tap to continue → next card

### Post-Session
Brief summary: cards practiced, accuracy %, streak count

---

## Spaced Repetition System

### Algorithm: SM-2 (SuperMemo 2)
Proven algorithm used by Anki. Simple to implement, effective for language learning.

### How It Works
Each card tracks:
- **Ease Factor (EF)**: starts at 2.5, adjusts based on performance
- **Interval**: days until next review (starts at 1)
- **Next Due Date**: when to show this card again

### After Each Answer

**Correct answer:**
```
interval = previous_interval × ease_factor
ease_factor = max(1.3, ease_factor + 0.1)
next_due = today + interval
```

**Incorrect answer:**
```
interval = 1 (reset to tomorrow)
ease_factor = max(1.3, ease_factor - 0.2)
next_due = today + 1
```

### Card States
- **New**: never practiced, no schedule yet
- **Learning**: seen but interval < 1 day
- **Review**: interval ≥ 1 day, practicing for retention
- **Due**: next_due ≤ today, needs practice

### New Card Introduction
- Maximum 3 new cards per session
- New cards always start in multiple choice mode (even if user prefers typing)
- After 2 correct answers on a new card, it graduates to user's preferred mode

---

## Visual Design

### Design Principles
- **Minimal/Clean**: generous whitespace, clear typography, no clutter
- **Brazilian accents**: green (#009739) and yellow (#FFDF00) as accent colors
- **Focus on content**: the card content is the hero, everything else recedes
- **Portrait only**: iPhone and iPad, no landscape support

### Responsive Layout
- Use SwiftUI's adaptive layouts (no hardcoded widths)
- Maximum content width of ~600pt on iPad (centered, not stretched edge-to-edge)
- Larger touch targets and text on iPad, but same visual hierarchy
- Lock orientation to portrait via Info.plist

### Color Palette
```
Primary:       #009739 (Brazilian green) - buttons, progress
Accent:        #FFDF00 (Brazilian yellow) - highlights, streaks
Background:    System background (adapts to light/dark mode)
Text:          System label colors
Correct:       Green tint
Incorrect:     Soft red tint
```

### Typography
- San Francisco (system font) throughout
- Dynamic Type support for accessibility
- Large, readable text for sentences (scales with device)

### Key Screens
- **Home**: Big "Praticar" button, current streak, quick stats
- **Practice Card**: Card content centered, input below, progress dots at top
- **Settings**: CEFR levels, tense selection, typing/multiple choice toggle

### Animations
- Subtle card transitions, gentle color flash, progress bar fill

---

## Data & Content

### Data Format
Store the master dataset as **JSON files** in the repo:
```
Data/
├── cards/
│   └── conjugations/
│       ├── verbs.json         # Verb metadata
│       ├── conjugations.json  # Conjugation tables
│       └── sentences.json     # Example sentences
├── tenses.json                # Tense metadata & CEFR mapping
├── levels.json                # CEFR level definitions
└── schema-version.json        # Data version tracking
```

### Generic Card Schema
```json
{
  "id": "falar-presente-001",
  "cardType": "conjugation",
  "cefrLevel": "A1",
  "front": { ... },
  "back": { ... },
  "metadata": { ... }
}
```

### Conjugation Card Example
```json
{
  "id": "falar-presente-001",
  "cardType": "conjugation",
  "cefrLevel": "A1",
  "front": {
    "sentence": "Eu ___ português todos os dias.",
    "translation": "I speak Portuguese every day.",
    "tense": "presente"
  },
  "back": {
    "answer": "falo",
    "infinitive": "falar"
  }
}
```

### Verb Coverage by CEFR Level
```
A1: ~30 verbs  (ser, estar, ter, ir, fazer, poder, querer, etc.)
A2: ~50 verbs  (saber, conhecer, trazer, pôr, vir, etc.)
B1: ~70 verbs  (conseguir, parecer, deixar, seguir, etc.)
B2: ~80 verbs  (atingir, desenvolver, manter, etc.)
C1: ~50 verbs  (abranger, carecer, preterir, etc.)
C2: ~30 verbs  (rare/literary verbs)
```
**Total: ~310 verbs** for v1

### Tenses by CEFR Level
```
A1: Presente, Pretérito Perfeito
A2: Pretérito Imperfeito, Futuro do Presente, Imperativo
B1: Pretérito Mais-que-perfeito, Futuro do Pretérito
B2: Presente do Subjuntivo, Pretérito Imperfeito do Subjuntivo
C1: Futuro do Subjuntivo, Pretérito Perfeito Composto
C2: All remaining compound tenses
```

### Example Sentences
- AI-generated, then curated for quality
- 2-3 sentences per verb+tense combination
- Focus on natural, everyday Brazilian Portuguese usage
- Include English translation for context

### Extensibility
Adding new card types (vocabulary, phrases) means:
1. Add new folder under `Data/cards/`
2. Implement `Card` protocol in Swift
3. Add card-specific UI renderer

---

## Internationalization

### UI Localization
- **Default language**: Brazilian Portuguese
- **Secondary**: English (for international learners)
- Use SwiftUI's native localization (`String(localized:)`)

### String Files Structure
```
Localization/
├── pt-BR.lproj/
│   └── Localizable.strings
└── en.lproj/
    └── Localizable.strings
```

### Approach
- All UI strings externalized from code (no hardcoded text)
- Use `LocalizedStringKey` throughout SwiftUI views
- Device language determines which strings load
- Keep string keys descriptive: `"practice.button.start"`, `"settings.tense.select"`

### Example
```swift
// In code
Button("practice.button.start") { ... }

// pt-BR.lproj/Localizable.strings
"practice.button.start" = "Praticar";

// en.lproj/Localizable.strings
"practice.button.start" = "Practice";
```

---

## Testing

### Testing Strategy
- **Unit tests**: Spaced repetition algorithm, card selection logic, data parsing
- **UI tests**: Practice flow completion, settings changes persist
- **Snapshot tests**: Key screens render correctly on iPhone and iPad
- **Simulator testing**: Automated via ios-simulator-skill (assumed available)

### Test Coverage Priorities
1. SM-2 algorithm correctness (unit tests)
2. JSON data loading and validation (unit tests)
3. CEFR/tense filtering logic (unit tests)
4. Practice flow end-to-end (simulator tests)
5. Progress persistence across app launches (simulator tests)

---

## Out of Scope for v1

- User accounts / cloud sync
- Listening exercises
- Vocabulary flashcards
- Crossword puzzles
- Leaderboards / social features
- Push notifications
- Widgets
- Landscape mode
- macOS / watchOS support
- In-app purchases

---

## Future Considerations (v2+)

- Optional account for backup/sync
- Vocabulary cards
- Listening exercises with audio
- Phrase cards
- Daily reminders via notifications
- Home screen widget
