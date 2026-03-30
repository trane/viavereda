# Engineering Design: Via Vereda Full PRD Implementation

**Date:** 2025-12-19
**Status:** Ready for Implementation
**Target:** Complete implementation of PRD requirements

## Overview

This design implements the complete Via Vereda PRD for a Brazilian Portuguese verb conjugation app using spaced repetition. The architecture emphasizes pure Swift business logic, strict concurrency safety, and comprehensive test coverage.

## High-Level Architecture

### Layered Architecture

**Layer 1: Data**
- **JSON Content**: Static verb data with conjugations (read-only)
- **SwiftData Persistence**: User progress, settings, cached stats (read-write)
- **Repository Pattern**: Abstracts persistence behind protocols

**Layer 2: Domain Services**
- **SessionCoordinator**: Two-phase session flow (initial pass → mastery loop)
- **CardPresenter**: Person selection (round-robin), answer validation
- **ProgressTracker**: SM-2 updates with irregular verb weighting
- **StatsCalculator**: Streak, tense mastery, weak verb computation
- All services are pure Swift, protocol-based, Sendable-safe

**Layer 3: ViewModels**
- Orchestrate services
- Expose UI state via `@Observable`
- All async operations on `@MainActor`

**Layer 4: SwiftUI Views**
- Thin presentation layer
- Zero business logic
- Brazilian color theme system

### Key Design Principles

1. **Pure Swift Services**: No UIKit/SwiftUI dependencies in business logic
2. **Protocol-Oriented**: All services behind protocols for testing
3. **Sendable-Safe**: Swift 6 strict concurrency throughout
4. **Value Types at Boundaries**: SwiftData entities isolated in repositories
5. **Scale-Ready**: Handles 1,500 cards with 20-verb MVP

## Data Models

### Domain Models

```swift
// 4 unique conjugation forms (BR Portuguese collapses você/ele/ela)
enum Person: String, Codable, CaseIterable {
    case eu
    case voce_ele_ela
    case nos
    case voces_eles_elas

    var subjectVariants: [String] {
        switch self {
        case .eu: return ["eu"]
        case .voce_ele_ela: return ["você", "ele", "ela", "a gente"]
        case .nos: return ["nós"]
        case .voces_eles_elas: return ["vocês", "eles", "elas"]
        }
    }

    // Reflexive pronouns for reflexive verbs (e.g., chamar-se)
    var reflexivePronoun: String {
        switch self {
        case .eu: return "me"
        case .voce_ele_ela: return "se"
        case .nos: return "nos"
        case .voces_eles_elas: return "se"
        }
    }
}

// 10 Portuguese tenses
enum Tense: String, Codable, CaseIterable {
    case presente, preteritoPerfeito, preteritoImperfeito
    case futuroDoPresente, futuroDoPreterito
    case presenteDoSubjuntivo, preteritoImperfeitoDoSubjuntivo
    case futuroDoSubjuntivo, imperativo, gerundioParticipio
}

// Verb model (loaded from JSON)
struct Verb: Codable, Identifiable, Sendable {
    let id: String
    let infinitive: String
    let translation: String
    let isIrregular: Bool
    let isReflexive: Bool
    let cefrLevel: CEFRLevel
    let conjugations: [Tense: [Person: String]]
    let sentenceTemplates: [Tense: String]
}

// ConjugationCard (generated from Verb × Tense)
struct ConjugationCard: Card, Codable, Identifiable, Sendable {
    let id: String              // "falar-presente"
    let verbId: String
    let infinitive: String
    let tense: Tense
    let cefrLevel: CEFRLevel
    let isIrregular: Bool
    let isReflexive: Bool
    let sentenceTemplate: String
    let conjugations: [Person: String]

    var cardType: CardType { .conjugation }

    func questionText(for person: Person) -> String
    func correctAnswer(for person: Person) -> String {
        guard let conjugation = conjugations[person] else { return "" }
        if isReflexive {
            return "\(person.reflexivePronoun) \(conjugation)"
        }
        return conjugation
    }
}
```

### Persistence Models

**Value Types (Sendable):**

```swift
struct PracticeRecord: Codable, Sendable, Equatable {
    let cardId: String
    var interval: Int
    var repetition: Int
    var easeFactor: Double
    var nextReviewDate: Date
    var lastReviewDate: Date?
    let isIrregularVerb: Bool
    var nextPersonIndex: Int                    // Round-robin state (0-3)
    var personMistakeCounts: [String: Int]      // Future analytics
}

struct CachedStats: Codable, Sendable {
    var currentStreak: Int
    var lastPracticeDate: Date?
    var tenseMastery: [String: Double]          // Tense -> % mastered
    var weakVerbIds: [String]                   // Top 10 by ease factor
    var lastUpdated: Date
}

struct UserSettings: Codable, Sendable {
    var selectedCEFRLevels: Set<CEFRLevel>
}
```

**SwiftData Entities (repository-internal):**

```swift
@Model
final class PracticeRecordEntity: @unchecked Sendable {
    @Attribute(.unique) var cardId: String
    var interval: Int
    var repetition: Int
    var easeFactor: Double
    var nextReviewDate: Date
    var lastReviewDate: Date?
    var isIrregularVerb: Bool
    var nextPersonIndex: Int
    var personMistakeCounts: [String: Int]

    init(cardId: String, isIrregular: Bool) {
        self.cardId = cardId
        self.interval = 0
        self.repetition = 0
        self.easeFactor = isIrregular ? 1.8 : 2.5  // PRD: irregular weighting
        self.nextReviewDate = Date()
        self.lastReviewDate = nil
        self.isIrregularVerb = isIrregular
        self.nextPersonIndex = 0
        self.personMistakeCounts = [:]
    }

    func toValue() -> PracticeRecord
    func update(from value: PracticeRecord)
}

@Model
final class CachedStatsEntity: @unchecked Sendable {
    @Attribute(.unique) var id: String = "singleton"
    var currentStreak: Int
    var lastPracticeDate: Date?
    var tenseMastery: [String: Double]
    var weakVerbIds: [String]
    var lastUpdated: Date
}

@Model
final class UserSettingsEntity: @unchecked Sendable {
    @Attribute(.unique) var id: String = "singleton"
    var selectedCEFRLevels: [String]
}
```

**Repository Pattern:**

```swift
protocol PracticeRepository: Sendable {
    func getRecord(for cardId: String) async throws -> PracticeRecord?
    func saveRecord(_ record: PracticeRecord) async throws
    func getAllRecords() async throws -> [PracticeRecord]
}

// SwiftData entities never leave repository layer
// Services work exclusively with Sendable value types
```

### JSON Schema

**verbs.json structure:**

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
          "voce_ele_ela": "fala",
          "nos": "falamos",
          "voces_eles_elas": "falam"
        }
      },
      "sentenceTemplates": {
        "presente": "____ português todos os dias."
      }
    }
  ]
}
```

**Reflexive Verbs:**

For reflexive verbs like "chamar-se" (to call oneself), store conjugations without pronouns:

```json
{
  "id": "chamar-se",
  "infinitive": "chamar-se",
  "translation": "to call oneself",
  "isIrregular": false,
  "isReflexive": true,
  "conjugations": {
    "presente": {
      "eu": "chamo",
      "voce_ele_ela": "chama",
      "nos": "chamamos",
      "voces_eles_elas": "chamam"
    }
  }
}
```

The `ConjugationCard.correctAnswer()` method automatically prepends reflexive pronouns:
- "eu" → "me chamo"
- "você" → "se chama"
- "nós" → "nos chamamos"
- "a gente" → "se chama" (third-person singular pronoun)

**Content Scale:**
- MVP: 20 verbs × 10 tenses = 200 cards
- Full: 150 verbs × 10 tenses = 1,500 cards

## Business Logic Services

### SessionCoordinator

Manages two-phase session flow.

```swift
protocol SessionCoordinator: Sendable {
    func createSession(cards: [ConjugationCard],
                      practiceRecords: [String: PracticeRecord]) -> SessionState
    func submitAnswer(_ answer: String, to state: SessionState)
        -> (newState: SessionState, result: AnswerResult)
    func advanceToNext(_ state: SessionState) -> SessionState
}

struct SessionState: Sendable, Equatable {
    let cards: [ConjugationCard]
    let cardRecords: [String: PracticeRecord]
    var phase: SessionPhase
    var currentIndex: Int
    var firstAttemptResults: [CardResult]       // SM-2 updates from here
    var incorrectCardIndices: Set<Int>          // Cards needing mastery

    enum SessionPhase: Sendable, Equatable {
        case initialPass
        case masteryLoop
        case complete
    }

    var effectiveCards: [ConjugationCard] {
        switch phase {
        case .initialPass: return cards
        case .masteryLoop: return incorrectCardIndices.sorted().map { cards[$0] }
        case .complete: return []
        }
    }
}

struct CardResult: Sendable, Equatable {
    let cardId: String
    let cardIndex: Int
    let person: Person
    let subjectVariant: String
    let userAnswer: String
    let correctAnswer: String
    let isCorrect: Bool
    let isFirstAttempt: Bool
    let timestamp: Date
}
```

**Phase Transitions:**

1. **Initial Pass**: Present all cards once, update SM-2 immediately
2. **Mastery Loop**: Re-present incorrect cards until all correct, no SM-2 updates
3. **Complete**: All cards mastered

### CardPresenter

Handles person selection and answer validation.

```swift
protocol CardPresenter: Sendable {
    func selectPerson(for card: ConjugationCard,
                     record: PracticeRecord) -> (person: Person, subjectVariant: String)
    func formatQuestion(card: ConjugationCard, person: Person,
                       subjectVariant: String) -> String
    func validateAnswer(_ userAnswer: String, card: ConjugationCard,
                       person: Person) -> Bool
    func getCorrectAnswer(card: ConjugationCard, person: Person) -> String
}
```

**Person Selection:**
- Round-robin through 4 persons via `nextPersonIndex`
- Random subject variant from `Person.subjectVariants`
- Example: `voce_ele_ela` → randomly picks "você", "ele", or "ela"

**Answer Validation:**
- Case-insensitive: "FALO" = "falo" ✓
- Whitespace-trimmed: "falo  " = "falo" ✓
- Accent-sensitive: "fálo" ≠ "falo" ✗

### ProgressTracker

Updates SM-2 intervals and tracks progress.

```swift
protocol ProgressTracker: Sendable {
    func updateRecord(_ record: PracticeRecord, cardResult: CardResult,
                     card: ConjugationCard) -> PracticeRecord
    func updatePersonMistakes(_ record: PracticeRecord, person: Person,
                             wasIncorrect: Bool) -> PracticeRecord
    func advancePersonIndex(_ record: PracticeRecord) -> PracticeRecord
}
```

**SM-2 Behavior:**
- Updates only on `isFirstAttempt = true`
- Irregular verbs start with ease factor 1.8
- Regular verbs start with ease factor 2.5
- Lower ease factor → shorter intervals → more frequent reviews

### CardSelector

Selects up to 10 cards per session.

```swift
protocol CardSelector: Sendable {
    func selectCardsForSession(
        allCards: [ConjugationCard],
        practiceRecords: [String: PracticeRecord],
        settings: UserSettings,
        maxCards: Int
    ) -> [ConjugationCard]
}
```

**Selection Algorithm:**

1. Filter by CEFR level settings
2. Split into due cards (nextReviewDate ≤ now) and new cards
3. Sort due cards by oldest first
4. Take up to 10 due cards
5. Fill remaining slots with shuffled new cards

**Natural Prioritization:**
- Failed cards get 1-day interval → due tomorrow
- Low ease factor → shorter intervals → appear more often
- Irregular verbs naturally prioritized via lower ease factor

### StatsCalculator

Computes statistics with caching.

```swift
protocol StatsCalculator: Sendable {
    func calculateStreak(currentStreak: Int, lastPracticeDate: Date?,
                        sessionCompletedDate: Date) -> Int
    func calculateTenseMastery(practiceRecords: [PracticeRecord],
                              cards: [ConjugationCard]) -> [Tense: Double]
    func findWeakVerbs(practiceRecords: [PracticeRecord],
                      cards: [ConjugationCard], limit: Int) -> [String]
}
```

**Metrics:**
- **Streak**: Consecutive days with ≥1 session, resets if day missed
- **Tense Mastery**: (cards with interval ≥ 21 days) / (total cards) × 100%
- **Weak Verbs**: Aggregate ease factors per verb, return 10 lowest

**Caching Strategy:**
- Store computed stats in `CachedStatsEntity`
- Invalidate and recalculate after each session completion
- Fast reads, updates only on write

## Two-Phase Session Flow

### Phase 1: Initial Pass

1. User starts session with up to 10 cards
2. Present each card once with round-robin person selection
3. User submits answer → immediate feedback
4. Update SM-2 immediately (regardless of correct/incorrect)
5. Track incorrect cards in `incorrectCardIndices`
6. Continue until all 10 cards presented

### Phase 2: Mastery Loop

7. If `incorrectCardIndices.isEmpty` → skip to Complete
8. Filter to only incorrect cards
9. Present in same order
10. User answers → immediate feedback
11. If correct: remove from `incorrectCardIndices`
12. If incorrect: keep in set
13. Loop until `incorrectCardIndices.isEmpty`

### Phase 3: Complete

14. All SM-2 updates already saved (from Phase 1)
15. Update cached stats (streak, mastery)
16. Show session summary
17. Offer "Practice More" or "Done"

### State Machine

```swift
func advanceToNext(_ state: SessionState) -> SessionState {
    var newState = state
    newState.currentIndex += 1

    switch state.phase {
    case .initialPass:
        if newState.currentIndex >= state.cards.count {
            if state.incorrectCardIndices.isEmpty {
                newState.phase = .complete
            } else {
                newState.phase = .masteryLoop
                newState.currentIndex = 0
            }
        }

    case .masteryLoop:
        if newState.currentIndex >= state.incorrectCardIndices.count {
            if state.incorrectCardIndices.isEmpty {
                newState.phase = .complete
            } else {
                newState.currentIndex = 0  // Loop again
            }
        }

    case .complete:
        break
    }

    return newState
}
```

## ViewModel Architecture

### PracticeSessionViewModel

Orchestrates session services.

```swift
@Observable
final class PracticeSessionViewModel {
    private let sessionCoordinator: SessionCoordinator
    private let cardPresenter: CardPresenter
    private let progressTracker: ProgressTracker
    private let practiceRepository: PracticeRepository
    private let statsRepository: StatsRepository

    private(set) var sessionState: SessionState?
    private(set) var currentPerson: Person?
    private(set) var currentSubjectVariant: String?
    private(set) var feedbackState: FeedbackState = .none

    enum FeedbackState: Equatable {
        case none
        case correct(answer: String)
        case incorrect(userAnswer: String, correctAnswer: String)
    }

    @MainActor
    func startSession(cards: [ConjugationCard]) async

    @MainActor
    func submitAnswer(_ answer: String)

    @MainActor
    func continueToNext() async

    private func finalizeSession() async  // Update stats cache
}
```

### HomeViewModel

```swift
@Observable
final class HomeViewModel {
    private let cardSelector: CardSelector
    private let cardLoader: CardLoader
    private let practiceRepository: PracticeRepository
    private let statsRepository: StatsRepository
    private let settingsRepository: SettingsRepository

    private(set) var dueCount: Int = 0
    private(set) var currentStreak: Int = 0

    @MainActor
    func loadData() async

    @MainActor
    func getSessionCards() async -> [ConjugationCard]
}
```

### StatsViewModel

```swift
@Observable
final class StatsViewModel {
    private let statsRepository: StatsRepository

    private(set) var currentStreak: Int = 0
    private(set) var tenseMastery: [Tense: Double] = [:]
    private(set) var weakVerbs: [(verbId: String, easeFactor: Double)] = []

    @MainActor
    func loadStats() async
}
```

### SettingsViewModel

```swift
@Observable
final class SettingsViewModel {
    private let settingsRepository: SettingsRepository

    private(set) var selectedLevels: Set<CEFRLevel> = []

    @MainActor
    func loadSettings() async

    @MainActor
    func toggleLevel(_ level: CEFRLevel) async
}
```

## SwiftUI Views

### View Principles

- Thin views with zero business logic
- All state from ViewModels
- Brazilian color theme system
- Portrait orientation only

### Theme System

```swift
protocol Theme {
    var primary: Color { get }
    var secondary: Color { get }
    var accent: Color { get }
    var success: Color { get }
    var error: Color { get }
    var background: Color { get }
    var secondaryBackground: Color { get }
    var text: Color { get }
    var secondaryText: Color { get }
}

struct BrazilianTheme: Theme {
    var primary: Color { BrazilianColors.green }
    var secondary: Color { BrazilianColors.yellow }
    var accent: Color { BrazilianColors.blue }
    // ...
}

struct BrazilianDarkTheme: Theme {
    // Dark mode variant (future)
}

// Environment integration
extension EnvironmentValues {
    var theme: Theme { /* ... */ }
}
```

### Practice Views

**PracticeSessionView:**
- Shows `PracticeCardView` during session
- Shows `SessionCompleteView` when done
- Quit confirmation: "Progress won't be saved if you quit now"

**PracticeCardView:**
- Progress text: "Card 5 / 10" or "Review: 2 / 3"
- Question with sentence template
- Text field for answer (autocorrection disabled)
- Check button
- Feedback overlay (correct/incorrect)

**SessionCompleteView:**
- Total cards mastered
- Initial pass accuracy (X/10 correct)
- Cards that needed review
- Streak display
- "Practice More" and "Done" buttons

### Other Views

**HomeView:**
- Streak badge
- Due count display
- Practice button (disabled if 0 due)
- Navigation to Stats and Settings

**StatsView:**
- Current streak
- Tense mastery progress bars (10 tenses)
- Weak verbs list (scrollable)

**SettingsView:**
- CEFR level toggles (A1-C2)

## Content Management

### Initial Content (MVP)

20 verbs across CEFR levels:
- A1 (8): ser, estar, ter, fazer, ir, falar, comer, beber
- A2 (6): poder, querer, saber, ver, dar, dizer
- B1 (4): conseguir, precisar, gostar, conhecer
- B2 (2): acreditar, perceber

Total: 200 cards (20 verbs × 10 tenses)

### Content Generation Scripts

**Node v24 TypeScript scripts (zero external deps):**

```typescript
// Scripts/generate_verbs.ts
#!/usr/bin/env node
import { writeFile } from 'node:fs/promises';
import { join } from 'node:path';

// Validates:
// - All 10 tenses present
// - All 4 persons per tense
// - Sentence templates have ____ placeholder
// - No duplicate IDs

// Outputs: Via Vereda/Resources/Data/verbs.json
```

```typescript
// Scripts/validate_verbs.ts
// Loads and validates existing verbs.json

// Scripts/analyze_content.ts
// Shows stats: verb count by CEFR level, irregular count, etc.
```

### Future Expansion

Scale to 150 verbs incrementally:
- Add in batches (+30 per release)
- JSON structure unchanged
- Manual review for irregular verbs
- Consider Portuguese conjugation library for generation assistance

## Testing Strategy

### Unit Tests (Tests/ViaVeredaCoreTests/)

Test pure business logic in isolation:

- **SessionCoordinatorTests**: Phase transitions, mastery loop logic
- **CardPresenterTests**: Round-robin selection, answer validation
- **ProgressTrackerTests**: SM-2 updates, irregular ease factors
- **StatsCalculatorTests**: Streak calculation, tense mastery, weak verbs
- **CardSelectorTests**: CEFR filtering, due date sorting

**Coverage Goal**: 90%+ of business logic

### Integration Tests (Tests/ViaVeredaIntegrationTests/)

Test with real SwiftData:

- **PracticeFlowIntegrationTests**: Complete session saves records
- **StatsCacheTests**: Cache updates after session
- **CardSelectionTests**: Real database queries

**Coverage Goal**: Critical persistence paths

### UI Tests (ViaVeredaApp/ViaVeredaAppUITests/)

Test user-facing flows:

- **PracticeFlowUITests**:
  - Complete session with all correct
  - Mastery loop repeats until correct
  - Quit confirmation
  - Session summary stats
  - Practice More button
- **HomeViewUITests**: Due count, streak display
- **SettingsViewUITests**: CEFR level toggling

**Coverage Goal**: Happy paths and critical edge cases

### Test Data

```swift
struct TestData {
    static func mockVerbs() -> [Verb]
    static func mockCards() -> [ConjugationCard]
    static func mockPracticeRecords() -> [PracticeRecord]
    static var testContainer: ModelContainer  // In-memory SwiftData
}
```

## Linting & Formatting

### SwiftFormat

**`.swiftformat`:**
```
--swiftversion 6.0
--indent 4
--maxwidth 100
--self remove
--redundanttype inferred
--asynccapturing enabled
```

### SwiftLint

**`.swiftlint.yml`:**
```yaml
opt_in_rules:
  - explicit_type_interface
  - strict_fileprivate
  - closure_spacing

included:
  - Sources
  - Via Vereda
  - Tests

excluded:
  - .build
  - .worktrees
  - Scripts
```

### Git Hooks

**`.githooks/pre-commit`:**
- Format and lint staged Swift files
- Auto-fix and re-stage
- Setup: `bash Scripts/setup_githooks.sh`

### Commands

```bash
npm run format  # swiftformat .
npm run lint    # swiftlint
```

## Project Structure

```
viavereda/
├── Package.swift
├── package.json
├── .swiftformat
├── .swiftlint.yml
├── .githooks/
│   └── pre-commit
│
├── Scripts/
│   ├── generate_verbs.ts
│   ├── validate_verbs.ts
│   ├── analyze_content.ts
│   └── setup_githooks.sh
│
├── Sources/ViaVeredaCore/
│   ├── Models/
│   ├── CardEngine/
│   ├── SpacedRep/
│   ├── Services/
│   └── Data/
│
├── Tests/
│   ├── ViaVeredaCoreTests/
│   └── ViaVeredaIntegrationTests/
│
├── Via Vereda/
│   ├── ViaVeredaApp.swift
│   ├── Design/
│   ├── Features/
│   ├── Resources/
│   └── DependencyInjection/
│
└── ViaVeredaApp/
    ├── ViaVeredaApp.xcodeproj
    └── ViaVeredaAppUITests/
```

## Dependency Injection

```swift
@MainActor
final class AppDependencies {
    let modelContainer: ModelContainer
    let practiceRepository: PracticeRepository
    let statsRepository: StatsRepository
    let settingsRepository: SettingsRepository
    let cardLoader: CardLoader
    let cardSelector: CardSelector
    let sessionCoordinator: SessionCoordinator
    let cardPresenter: CardPresenter
    let progressTracker: ProgressTracker
    let statsCalculator: StatsCalculator

    init() {
        // Initialize SwiftData
        // Instantiate repositories
        // Create services
    }

    func makeHomeViewModel() -> HomeViewModel
    func makePracticeSessionViewModel() -> PracticeSessionViewModel
    func makeStatsViewModel() -> StatsViewModel
    func makeSettingsViewModel() -> SettingsViewModel
}
```

## Implementation Phases

### Phase 1: Enhanced Data Models (Week 1)
- Add `Person`, `Tense` enums
- Create `Verb` struct
- Update `ConjugationCard` with multi-person conjugations
- Update value types and SwiftData entities
- Generate 20-verb JSON content
- **Tests**: Model tests, JSON parsing

### Phase 2: Repository Layer (Week 1-2)
- Implement repository protocols
- Add Sendable conformance
- Entity ↔ value type conversion
- **Implementation Note**: When implementing SwiftData repositories, ensure all fetches convert to value-type PracticeRecord immediately within ModelContext operations to prevent threading issues with managed objects
- **Tests**: Repository integration tests

### Phase 3: Core Services (Week 2-3)
- Implement `CardPresenter`, `ProgressTracker`, `CardSelector`
- **Tests**: Comprehensive unit tests

### Phase 4: Session State Machine (Week 3-4)
- Implement `SessionCoordinator`
- Build two-phase flow logic
- **Tests**: State transition tests

### Phase 5: Stats & Caching (Week 4)
- Implement `StatsCalculator`
- Wire up cache invalidation
- **Tests**: Stats calculation tests

### Phase 6: ViewModels (Week 5)
- Update all ViewModels to use new services
- Add `AppDependencies` DI container
- **Tests**: ViewModel tests with mocks

### Phase 7: UI Updates (Week 5-6)
- Update Practice views for two-phase flow
- Build Stats view
- Apply theme system
- **Tests**: UI tests for critical flows

### Phase 8: Polish & Testing (Week 6)
- Full test suite regression
- Performance testing
- Localization review
- **Deliverable**: Production-ready app

### Phase 9: Content Expansion (Post-MVP)
- Expand from 20 to 150 verbs incrementally

## Success Criteria

### Technical
- ✓ All tests passing (90%+ coverage)
- ✓ Zero SwiftLint warnings
- ✓ SwiftFormat applied consistently
- ✓ Strict Swift 6 concurrency compliance
- ✓ No force unwraps in production code

### Functional (PRD Requirements)
- ✓ 10-card sessions with unlimited consecutive sessions
- ✓ Two-phase flow: initial pass → mastery loop
- ✓ SM-2 updates only on first attempts
- ✓ Round-robin person selection (4 persons)
- ✓ Irregular verb weighting (ease factor 1.8 vs 2.5)
- ✓ Streak tracking (consecutive days)
- ✓ Tense mastery % (21+ day interval = mastered)
- ✓ Weak verbs list (lowest ease factors)
- ✓ CEFR level filtering
- ✓ Quit confirmation prevents data loss

### User Experience
- ✓ Session completes in < 5 minutes
- ✓ Immediate feedback on every answer
- ✓ Clear progress indicators
- ✓ Fully offline (no network required)
- ✓ Brazilian color palette throughout

## Migration from Current State

### What Stays
- Core models foundation (CEFRLevel, Card protocol)
- SM2Algorithm implementation
- Basic SwiftUI structure
- Test infrastructure
- Brazilian color palette

### What Changes
- ConjugationCard gains multi-person support
- PracticeSessionViewModel uses service composition
- Practice views support two-phase flow
- PracticeRecord adds person tracking

### What's New
- SessionCoordinator, CardPresenter, ProgressTracker services
- Stats calculation and caching
- Theme system abstraction
- Content generation scripts

### Breaking Changes
- JSON format changes (requires content regeneration)
- PracticeRecord schema changes (SwiftData migration needed)
- View structure updates

## Key Design Decisions

1. **4 persons instead of 6**: Brazilian Portuguese collapses você/ele/ela and vocês/eles/elas
2. **"A gente" grammatical mapping**: Placed in `voce_ele_ela` subjectVariants (not `nos`) because "a gente" uses third-person singular conjugation despite meaning "we"
3. **Reflexive verb handling**: ConjugationCard adds reflexive pronouns (me/se/nos) to answers automatically based on `isReflexive` flag
4. **Value types at boundaries**: SwiftData entities isolated in repositories for Sendable safety
5. **Stateless services**: SessionCoordinator takes state in, returns new state (pure functions)
6. **Cached stats with invalidation**: Balance between performance and accuracy. Single-device only for MVP (no iCloud sync conflicts)
7. **SM-2 mastery threshold**: 21+ day interval prevents premature "mastery" from rapid repetition
8. **Round-robin person selection**: Guarantees even distribution without history tracking
9. **Theme abstraction**: Prepares for dark mode and future customization
10. **Protocol-based services**: Enables testing with mocks, future extensibility
11. **Hybrid persistence**: Static JSON content, dynamic SwiftData user data

## Next Steps

1. **Document validation**: Review this design with stakeholders
2. **Environment setup**: Install SwiftFormat, SwiftLint, setup git hooks
3. **Content generation**: Create initial 20-verb JSON dataset
4. **Begin Phase 1**: Start with data model updates

---

**Design Status**: ✅ Complete and ready for implementation
