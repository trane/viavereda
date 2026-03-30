# Vocabulary Mastery Feature PRD

## Overview

Add vocabulary flashcard practice to Via Vereda as a standalone feature alongside conjugation practice. Users practice Portuguese↔English vocabulary using SM2 spaced repetition, with bidirectional testing within each session. **Focus: teaching gender through article usage.**

## Problem Statement

The app currently only supports conjugation practice. Users need a way to build and maintain vocabulary knowledge with the same spaced repetition rigor. Additionally, the user has personal vocabulary from Apple Notes and physical flashcards that they want to import and practice.

## Goals

- Enable vocabulary practice with SM2 spaced repetition
- Support bidirectional learning (PT→EN and EN→PT) in each session
- **Teach Portuguese gender through mandatory article usage**
- Handle multi-meaning words with progressive mastery
- Integrate with existing CEFR-based preset system
- Provide flexible pipeline for importing vocabulary from various sources

## Non-Goals (for this version)

- Mixed conjugation+vocabulary sessions (separate future feature)
- Sentence-based vocabulary learning with blanks (separate future feature)
- AI-powered answer validation (exact match only)
- Audio pronunciation
- Vocabulary for verbs (verbs are tested through conjugation system)

---

## Feature Specification

### Core Concept: Gender Learning Through Articles

The vocabulary system tests **nominalized forms only** - words that take articles. This includes:

1. **Standard nouns**: a casa (the house), o carro (the car)
2. **Substantivized verbs** (infinitive nouns): o jantar (the dinner), o olhar (the gaze)
3. **Substantivized adjectives**: o azul (the blue), o bem (the good)
4. **Substantivized adverbs**: o amanhã (the future), o não (the rejection)
5. **Gender-contrasting pairs**: a capital (the city) vs o capital (the money)

Every vocabulary card requires the user to know and type the correct article, reinforcing gender learning.

### Session Flow

Vocabulary sessions are **separate from conjugation sessions** (not interleaved).

**Session structure:**
1. **Phase 1: PT→EN** - Show Portuguese word with article, user types English translation(s)
2. **Phase 1 Mastery Loop** - Repeat incorrect cards until all correct
3. **Phase 2: EN→PT** - Show English meanings, user types Portuguese with article
4. **Phase 2 Mastery Loop** - Repeat incorrect cards until all correct
5. **Session Complete** - Update SM2 for all cards

**SM2 Update Rule:** A word is marked "incorrect" for SM2 if the user had **any error on any variant in either direction**. Binary pass/fail per base word - a single error anywhere means the word failed.

**Mastery Loop Behavior:** Reuse existing conjugation mastery loop logic - cards repeat until correct (no attempt limit).

### Card Display

**PT→EN Direction:**
- Display: Portuguese word with article (e.g., "a casa", "o jantar")
- Input: Free text field
- For single-meaning words: simple submit button
- For multi-meaning words: "add" button to queue answers, then submit
- Validation: Batch on submit (not per-add)

**EN→PT Direction:**
- Display: English word/phrase only, no article (e.g., "house", "dinner")
- **Context relies on Phase 1** - user remembers which Portuguese word mapped to this English meaning
- Input: Free text field
- User must include the correct article when typing Portuguese (e.g., "a casa")
- **No hints or feedback until submit** - pure recall test

### Multi-Meaning Words

**Progressive Unlock Within Session:**
- User enters first meaning, taps "add" (queued, not validated yet)
- User enters additional meanings, each tapped to "add"
- User taps "submit" to validate all answers at once
- Correct answers shown with ✅, incorrect cleared
- Card re-appears in mastery loop asking only for remaining meanings
- **Previously correct meanings shown as hints (Portuguese answers, always visible)**

**SM2 Impact:** If user doesn't get all meanings on first attempt, card is marked incorrect for SM2.

### Gender-Contrasting Pairs

Words like "capital" that have different meanings based on gender (a capital = city, o capital = money) receive special handling:

**Session Grouping:** When any card for a base word is due, **all cards for that base word appear in the same session**. This ensures contrasting pairs are always practiced together for pedagogical benefit.

**Selection Logic:** If "vocab-capital-f-a1" is due Jan 1 and "vocab-capital-m-a1" is due Jan 15, a session on Jan 10 includes both (pulled by the most overdue variant).

**SM2 Tracking:** Each gendered variant has its own SM2 record and interval. They may diverge over time, but session grouping keeps them practiced together.

### Answer Validation

**Rules:**
- **Exact match required** against stored translations
- **Case insensitive** - "House" and "house" both valid
- **Whitespace normalized** - trim edges, collapse multiple spaces
- **Accents required** - "capa" ≠ "capá", exact diacritics matter
- **Portuguese format:** must include correct article (e.g., "a casa", "o carro")
- **English format:** no article ever (e.g., "house", "car", "man" not "the man")
- **No feedback until submit** - no real-time hints on article correctness
- **Hard failure for missing/wrong article** - no "almost correct" messages

### CEFR Tiered Cards

**Architecture:** Generate separate cards per CEFR tier, deduplicate at selection time.

**Example:** Word "bota" with meanings:
- A1: "boot" (noun)
- B2: "kick" (noun, different meaning)

**Generated cards:**
- `vocab-bota-f-a1` → meanings: [{en: "boot", cefr: "A1"}]
- `vocab-bota-f-b2` → meanings: [{en: "boot", cefr: "A1"}, {en: "kick", cefr: "B2"}]

**Selection logic:** Take the highest-tier card that matches user's CEFR setting. At A1, show `vocab-bota-f-a1`. At B2+, show `vocab-bota-f-b2`. User only tested on meanings at/below their CEFR level.

**Priority on CEFR change:** When switching to higher CEFR, if any PracticeRecord exists for the same Portuguese word (from a lower tier), treat the new tier card as "due" rather than "new" for faster re-learning.

### Settings Integration

**New Settings:**
- **Practice Types (multi-select checkboxes):**
  - [ ] Conjugations
  - [ ] Vocabulary

When both enabled, the app uses **smart auto-selection** to determine session type.

**Shared Setting:** "Cards per session" applies to both conjugation and vocabulary. Default is 20 cards.

### Smart Auto-Selection

**Logic:** Compare the most overdue card from each enabled type. Start a session with the type that has the most overdue card.

**Home Screen Preview:**
- Show recommended session type and due card count
- "12 vocabulary cards due"
- "Switch to conjugations" button (no count shown) if alternative type also has due cards

### Stats Integration

**Streak:** Either session type maintains the daily streak. User only needs to complete one session (vocab OR conjugation) to maintain streak.

**Mastery breakdown (per-type only, no overall aggregate):**
- Conjugation mastery: 45%
- Vocabulary mastery: 38%

**Mastery calculation:** Use same logic as conjugation mastery (based on SM2 intervals).

**Session completion screen:** Reuse existing screen (no vocabulary-specific changes for v1).

---

## Data Model

### VocabCard

```swift
struct VocabCard: Identifiable, Codable {
    let id: String                    // "vocab-capital-f-a1" (includes gender)
    let baseWord: String              // "capital" (without article)
    let gender: Gender                // .feminine, .masculine
    let cefrLevel: CEFRLevel          // Highest CEFR of included meanings
    let meanings: [VocabMeaning]      // All meanings at this tier

    /// Full Portuguese form with article
    var portuguese: String {
        "\(gender.article) \(baseWord)"
    }
}

enum Gender: String, Codable {
    case feminine = "f"
    case masculine = "m"

    var article: String {
        switch self {
        case .feminine: return "a"
        case .masculine: return "o"
        }
    }
}

struct VocabMeaning: Codable {
    let english: String               // "house" or "city" (no article)
    let cefrLevel: CEFRLevel          // Individual meaning's level
}
```

### Card Type Union

```swift
enum AnyCard {
    case conjugation(ConjugationCard)
    case vocabulary(VocabCard)

    var id: String { ... }
    var cefrLevel: CEFRLevel { ... }
}
```

### PracticeRecord

Existing `PracticeRecord` model works unchanged. Card IDs differentiate types:
- Conjugation: `conjugation-falar-presente`
- Vocabulary: `vocab-casa-f-a1` (includes gender in ID)

SM2 is tracked per card ID. Session selection groups cards by base word so related variants appear together.

---

## Pipeline Specification

### Input Format: CSV

```csv
portuguese,gender,english,cefr,pos
casa,f,house,A1,noun
bota,f,boot,A1,noun
bota,f,kick,B2,noun
capital,f,city,A1,noun
capital,m,money,A1,noun
jantar,m,dinner,A1,noun
jantar,,to dine,A1,verb
```

**Column order:** portuguese, gender, english, cefr, pos

**Rules:**
- `portuguese` column is the base word WITHOUT article
- `gender` column: f (feminine), m (masculine), or empty (for verbs not tested as vocab)
- `english` column has no article ever
- Multi-meaning words: multiple rows with same portuguese + gender
- Each row has its own CEFR and part-of-speech
- **One row per translation** - do not combine multiple English meanings in one row
- Verbs can appear in CSV (for future flexibility) but only rows with gender are processed for vocab cards

### Pipeline Processing

1. **Parse CSV** - Read rows, validate headers match expected order
2. **Filter vocab rows** - Only process rows with non-empty gender
3. **Group by (baseWord, gender)** - Collect meanings per word-gender pair
4. **Generate tiered cards** - For each unique CEFR level in a word's meanings, generate a card containing all meanings at or below that level
5. **Validation:**
   - Non-empty portuguese and english
   - Valid gender (f or m) for vocab rows
   - Valid CEFR level (A1-C2)
   - Valid part of speech
   - No duplicate (portuguese, gender, english) combinations
6. **Output** - Write to vocab-data.json at build time

### Output Schema (vocab-data.json)

```json
{
  "vocabularyCards": [
    {
      "id": "vocab-casa-f-a1",
      "baseWord": "casa",
      "gender": "f",
      "cefrLevel": "A1",
      "meanings": [
        {"english": "house", "cefrLevel": "A1"}
      ]
    },
    {
      "id": "vocab-capital-f-a1",
      "baseWord": "capital",
      "gender": "f",
      "cefrLevel": "A1",
      "meanings": [
        {"english": "city", "cefrLevel": "A1"}
      ]
    },
    {
      "id": "vocab-capital-m-a1",
      "baseWord": "capital",
      "gender": "m",
      "cefrLevel": "A1",
      "meanings": [
        {"english": "money", "cefrLevel": "A1"}
      ]
    }
  ]
}
```

**Note:** vocab-data.json is separate from app-data.json. Pipeline generates it fresh from CSV on each build.

---

## UI Changes

### Home Screen

- Session type indicator with due count
- "Start Practice" button
- "Switch to conjugations" option (no count) when both types have due cards

### Practice Session

**PT→EN Card:**
```
┌─────────────────────────┐
│                         │
│        a bota           │
│                         │
│   [          ] [Add]    │
│                         │
│   ✅ a bota (boot)      │
│                         │
│       [Submit]          │
└─────────────────────────┘
```

**EN→PT Card:**
```
┌─────────────────────────┐
│                         │
│      boot, kick         │
│                         │
│   [          ] [Add]    │
│                         │
│       [Submit]          │
└─────────────────────────┘
```

**Adaptive UI:**
- Single-meaning words: no "Add" button, just text field + Submit
- Multi-meaning words: "Add" button to queue, Submit to validate

**Mastery loop hints:** Show previously correct Portuguese answers (always visible, not collapsed)

### Settings Screen

```
Practice Types
  ☑ Conjugations
  ☑ Vocabulary

Cards per session: 20
```

### Stats Screen

```
Conjugations: 45%
Vocabulary: 38%

Streak: 12 days
```

(No "overall mastery" aggregate - just per-type breakdowns)

---

## Implementation Phases

### Phase 1: Pipeline & Data Model
- [ ] Create `VocabCard`, `VocabMeaning`, and `Gender` models in ViaVeredaCore
- [ ] Create `AnyCard` enum for unified card handling (prefer composition over inheritance)
- [ ] Add vocabulary CSV parser to scripts pipeline
- [ ] Add tiered card generation logic with gender grouping
- [ ] Add vocabulary validation rules
- [ ] Generate vocab-data.json as separate output file
- [ ] Create VocabCardLoader (separate from conjugation loader, composition-based)

### Phase 2: Session Logic
- [ ] Add vocabulary session state (PT→EN phase, EN→PT phase)
- [ ] Implement bidirectional session flow in SessionCoordinator
- [ ] Add multi-meaning progressive unlock tracking
- [ ] Implement answer validation for vocabulary (exact match, case insensitive, accents required)
- [ ] Update SM2 integration for vocabulary cards (binary pass/fail per base word)
- [ ] Implement base-word grouping (all gendered variants appear together)

### Phase 3: Card Selection
- [ ] Extend CardSelectorService to handle vocabulary cards
- [ ] Implement smart auto-selection (most overdue type)
- [ ] Add CEFR tier deduplication
- [ ] Add priority boost for words with prior records
- [ ] Implement "most overdue pulls all variants" grouping logic

### Phase 4: UI
- [ ] Create VocabCardView for PT→EN display
- [ ] Create VocabCardView for EN→PT display (context from Phase 1, no hints)
- [ ] Implement adaptive add/submit flow for multi-meaning
- [ ] Implement batch validation on submit
- [ ] Show Portuguese answers as hints in mastery loop (always visible)
- [ ] Add session type indicator to Home screen
- [ ] Add "switch type" option to Home screen (no count shown)
- [ ] Add practice type toggles to Settings
- [ ] Ensure shared "Cards per session" setting works for both types

### Phase 5: Stats
- [ ] Extend stats calculation for vocabulary mastery (same logic as conjugation)
- [ ] Update Stats screen with per-type breakdown (no overall aggregate)
- [ ] Ensure vocabulary sessions maintain unified streak (either type counts)

### Phase 6: Testing & Polish
- [ ] Create test vocabulary dataset (~20 words covering edge cases)
- [ ] Unit tests for vocabulary session logic
- [ ] Unit tests for multi-meaning validation
- [ ] Unit tests for CEFR tier selection
- [ ] Unit tests for gender-variant grouping
- [ ] ViewInspector tests for vocab card views
- [ ] Pipeline tests for CSV parsing and tiering
- [ ] Manual testing with personal vocabulary data

---

## Open Questions (Resolved)

1. **Article validation:** Trust input data, pipeline validates gender column presence
2. **Homograph handling:** Same base word with different genders = different cards (e.g., "a capital" vs "o capital")
3. **Phrase translations:** No limit, but recommend keeping under 5 words
4. **Part-of-speech field:** Kept in CSV for future flexibility, but only rows with gender generate vocab cards
5. **Verb handling:** Verbs can exist in CSV but are not tested as vocabulary (no article)
6. **SM2 tracking:** Per card ID (including gender), but session groups by base word

---

## Success Metrics

- Users can import personal vocabulary via CSV
- Vocabulary practice sessions complete without errors
- SM2 scheduling works correctly for vocabulary cards
- Gender-contrasting pairs appear together in sessions
- Users can switch between conjugation and vocabulary sessions
- Stats reflect per-type mastery accurately
- Either session type maintains streak

---

## References

- Existing SM2 implementation: `Packages/ViaVeredaCore/Sources/SpacedRep/SM2Algorithm.swift`
- Session flow: `Packages/ViaVeredaCore/Sources/Services/SessionCoordinator.swift`
- Card selection: `Packages/ViaVeredaCore/Sources/Services/CardSelectorService.swift`
- CEFR reference: `docs/reference/wordComparisons.pdf`
- Code architecture: `docs/reference/code-architecture.md`
