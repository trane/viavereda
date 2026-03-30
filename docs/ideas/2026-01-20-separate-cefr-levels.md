# Idea: Separate CEFR Level Settings for Vocabulary vs Conjugation

## Context

Currently the app uses a single mechanism for filtering content difficulty:
- **Conjugation:** Filtered by "Presets" which are named with CEFR labels (e.g., "A1 - level 1") but actually filter by tenses and verbs
- **Vocabulary:** Hardcoded to `Set(CEFRLevel.allCases)` - no user control

The problem: vocabulary at C1 level (e.g., "to become res judicata" - legal terminology) is significantly harder than conjugation at C1 (e.g., "tivesse falado" - past subjunctive compound). Users may want:
- Vocabulary at A2-B1 level (common words)
- Conjugation at B2-C1 level (advanced tenses)

## Current State Analysis

### Where CEFR Levels Are Defined

**Model:** `/Packages/ViaVeredaCore/Sources/Models/CEFRLevel.swift`
```swift
public enum CEFRLevel: String, Codable, CaseIterable, Comparable, Sendable {
    case a1, a2, b1, b2, c1, c2
}
```

### Where CEFR Levels Are Stored on Cards

**Conjugation cards:** `/Packages/ViaVeredaCore/Sources/Models/ConjugationCard.swift`
- Each card has `cefrLevel: CEFRLevel`
- CEFR is determined by tense complexity (e.g., presente = A1, subjuntivo = B2+)

**Vocabulary cards:** `/Packages/ViaVeredaCore/Sources/Models/VocabCard.swift`
- Each card has `cefrLevel: CEFRLevel`
- CEFR is determined by word frequency/complexity

### How Cards Are Currently Filtered

**Conjugation (HomeViewModel.getSessionCards):**
```swift
let conjugationCards = cardSelector.selectCardsForSession(
    allCards: allCards,
    practiceRecords: recordsDict,
    settings: settings,
    preset: selectedPreset,  // <-- Presets filter by tenses/verbs, NOT CEFR
    maxCards: settings.cardsPerSession
)
```

**Vocabulary (HomeViewModel.getSessionCards):**
```swift
let selectedVocabCards = vocabSelector.selectForSession(
    levels: Set(CEFRLevel.allCases),  // <-- Hardcoded to ALL levels
    maxCards: settings.cardsPerSession,
    maxNewCards: settings.cardsPerSession / 2
)
```

### User Settings Model

**Current:** `/Packages/ViaVeredaCore/Sources/Repositories/SettingsRepository.swift`
```swift
public struct UserSettings: Codable, Sendable {
    public var selectedPresetId: String?      // For conjugation preset selection
    public var cardsPerSession: Int
    public var language: AppLanguage
    public var conjugationPracticeEnabled: Bool
    public var vocabularyPracticeEnabled: Bool
    // NOTE: No CEFR level fields exist
}
```

**Persisted via SwiftData:** `/Packages/ViaVeredaCore/Sources/Repositories/UserSettingsEntity.swift`

### Current Settings UI

**File:** `/ViaVeredaApp/Sources/Features/Settings/SettingsView.swift`

Current sections:
1. Language picker
2. Preset picker (for conjugation tenses - shows PresetPickerView)
3. Cards per session stepper
4. Practice type toggles (conjugation/vocabulary on/off)
5. Tense reference link

No CEFR level pickers exist in the UI.

---

## Proposed Data Model Changes

### Option A: Direct CEFR Level Settings

Add two new fields to `UserSettings`:

```swift
public struct UserSettings: Codable, Sendable {
    // Existing fields...

    // NEW: Maximum CEFR level for each practice type
    public var vocabMaxCEFRLevel: CEFRLevel     // Default: .b1
    public var conjugationMaxCEFRLevel: CEFRLevel  // Default: .b2
}
```

**Behavior:**
- Vocabulary: Filter to cards where `card.cefrLevel <= settings.vocabMaxCEFRLevel`
- Conjugation: Filter to cards where `card.cefrLevel <= settings.conjugationMaxCEFRLevel`

**Pros:**
- Simple, direct control
- Easy to understand "up to B1 vocabulary"

**Cons:**
- Conjugation already uses Presets which implicitly control difficulty via tenses
- Two competing difficulty mechanisms for conjugation (Preset vs CEFR)

### Option B: CEFR Level Only for Vocabulary

Add only vocabulary CEFR setting:

```swift
public struct UserSettings: Codable, Sendable {
    // Existing fields...

    // NEW: Maximum CEFR level for vocabulary only
    public var vocabMaxCEFRLevel: CEFRLevel     // Default: .b1
}
```

Keep conjugation using Presets (which already encode difficulty progression).

**Pros:**
- No conflict with existing Preset system
- Addresses main pain point (C1 vocabulary being too hard)
- Simpler change

**Cons:**
- Asymmetric UX (different controls for vocab vs conjugation)
- May confuse users expecting consistent CEFR controls

### Option C: Unified CEFR Range Picker

Replace or augment Presets with explicit CEFR ranges:

```swift
public struct UserSettings: Codable, Sendable {
    // Existing fields...

    // NEW: CEFR range for each type (min to max)
    public var vocabCEFRMin: CEFRLevel         // Default: .a1
    public var vocabCEFRMax: CEFRLevel         // Default: .b1
    public var conjugationCEFRMin: CEFRLevel   // Default: .a1
    public var conjugationCEFRMax: CEFRLevel   // Default: .b2
}
```

**Pros:**
- Most flexible
- Could phase out Presets in favor of explicit ranges

**Cons:**
- Most complex to implement
- More UI controls needed
- Breaking change if Presets are removed

---

## OPEN QUESTION: Relationship to Presets

The existing Preset system complicates this feature. Presets:
- Are named with CEFR labels ("A1 - level 1", "B1 - level 3")
- Filter by tenses (presente, preterito, etc.)
- Optionally filter by specific verbs
- Do NOT filter by card CEFR level directly

**Questions needing guidance:**

1. Should we keep Presets as-is and add CEFR filtering as an additional layer?
   - Risk: Preset "B2" combined with CEFR limit "A2" could confuse users

2. Should CEFR settings replace Presets entirely?
   - Risk: Users lose fine-grained tense selection

3. Should we modify Presets to include explicit CEFR bounds?
   - Example: Preset now has `minCEFR: .a1, maxCEFR: .b1`

---

## UI/UX Mockup Description

### Approach: Two CEFR Level Pickers in Settings

Add a new "Difficulty" section to SettingsView:

```
┌─────────────────────────────────────┐
│ Difficulty                          │
├─────────────────────────────────────┤
│ Vocabulary Level                    │
│ [A1] [A2] [B1] [B2] [C1] [C2]       │
│       ↑ selected (B1)               │
│                                     │
│ Conjugation Level                   │
│ [A1] [A2] [B1] [B2] [C1] [C2]       │
│             ↑ selected (B2)         │
│                                     │
│ ℹ️ Vocabulary at B1 includes:       │
│    ~2,400 words (everyday vocab)    │
│                                     │
│ ℹ️ Conjugation at B2 includes:      │
│    Present, past, future,           │
│    subjunctive moods                │
└─────────────────────────────────────┘
```

**Design considerations:**

1. **Picker style:** Segmented control (like the language picker) vs dropdown
   - Segmented shows all options at a glance
   - May be too wide for 6 CEFR levels

2. **Labels:** Should explain what each level includes
   - "A1-A2: Basic tenses (present, simple past)"
   - "B1-B2: Intermediate (imperfect, future, conditional)"
   - "C1-C2: Advanced (subjunctive, compound tenses)"

3. **Relationship to Presets:** If keeping Presets...
   - Show CEFR picker only when no Preset is selected?
   - Or show both with explanation of how they interact?

---

## Test-Driven Implementation Plan

### Phase 1: Data Model Tests

**Test File:** `ViaVeredaCoreTests/CEFRLevelSettingsTests.swift`

```swift
@Suite("CEFR Level Settings Tests")
struct CEFRLevelSettingsTests {

    // Test 1: UserSettings default values
    @Test("UserSettings defaults vocabMaxCEFRLevel to B1")
    func defaultVocabLevel() {
        let settings = UserSettings()
        #expect(settings.vocabMaxCEFRLevel == .b1)
    }

    @Test("UserSettings defaults conjugationMaxCEFRLevel to B2")
    func defaultConjugationLevel() {
        let settings = UserSettings()
        #expect(settings.conjugationMaxCEFRLevel == .b2)
    }

    // Test 2: Codable round-trip
    @Test("UserSettings encodes and decodes CEFR levels")
    func codableRoundTrip() throws {
        var settings = UserSettings()
        settings.vocabMaxCEFRLevel = .c1
        settings.conjugationMaxCEFRLevel = .a2

        let data = try JSONEncoder().encode(settings)
        let decoded = try JSONDecoder().decode(UserSettings.self, from: data)

        #expect(decoded.vocabMaxCEFRLevel == .c1)
        #expect(decoded.conjugationMaxCEFRLevel == .a2)
    }

    // Test 3: Migration from old settings (no CEFR fields)
    @Test("Decoding old settings without CEFR fields uses defaults")
    func migrationFromOldSettings() throws {
        let oldJson = """
        {
            "cardsPerSession": 15,
            "language": "portuguese",
            "conjugationPracticeEnabled": true,
            "vocabularyPracticeEnabled": true
        }
        """
        let data = oldJson.data(using: .utf8)!
        let settings = try JSONDecoder().decode(UserSettings.self, from: data)

        #expect(settings.vocabMaxCEFRLevel == .b1)
        #expect(settings.conjugationMaxCEFRLevel == .b2)
        #expect(settings.cardsPerSession == 15)
    }
}
```

### Phase 2: Card Selection Tests

**Test File:** `ViaVeredaCoreTests/CardEngine/VocabCardSelectorCEFRTests.swift`

```swift
@Suite("VocabCardSelector CEFR Filtering Tests")
struct VocabCardSelectorCEFRTests {

    @Test("selectForSession filters by max CEFR level")
    func filtersByMaxLevel() {
        let cards = [
            makeVocabCard(id: "a1-word", cefrLevel: .a1),
            makeVocabCard(id: "b1-word", cefrLevel: .b1),
            makeVocabCard(id: "c1-word", cefrLevel: .c1),
        ]
        let selector = VocabCardSelector(cards: cards, records: [:])

        // Max level B1 should include A1 and B1, exclude C1
        let selected = selector.selectForSession(
            levels: Set([.a1, .a2, .b1]),  // All levels up to B1
            maxCards: 10,
            maxNewCards: 10
        )

        #expect(selected.count == 2)
        #expect(selected.contains { $0.id == "a1-word" })
        #expect(selected.contains { $0.id == "b1-word" })
        #expect(!selected.contains { $0.id == "c1-word" })
    }

    @Test("selectForSession with single level returns only that level")
    func singleLevelFilter() {
        let cards = [
            makeVocabCard(id: "a1-word", cefrLevel: .a1),
            makeVocabCard(id: "b1-word", cefrLevel: .b1),
        ]
        let selector = VocabCardSelector(cards: cards, records: [:])

        let selected = selector.selectForSession(
            levels: Set([.b1]),  // Only B1
            maxCards: 10,
            maxNewCards: 10
        )

        #expect(selected.count == 1)
        #expect(selected.first?.id == "b1-word")
    }
}
```

**Test File:** `ViaVeredaCoreTests/Services/CardSelectorCEFRTests.swift`

```swift
@Suite("CardSelector CEFR Filtering Tests")
struct CardSelectorCEFRTests {

    @Test("selectCardsForSession respects maxCEFRLevel setting")
    func respectsMaxCEFRLevel() {
        let cards = [
            makeConjugationCard(id: "a1-card", cefrLevel: .a1),
            makeConjugationCard(id: "b2-card", cefrLevel: .b2),
            makeConjugationCard(id: "c1-card", cefrLevel: .c1),
        ]
        var settings = UserSettings()
        settings.conjugationMaxCEFRLevel = .b2  // Max B2

        let selector = DefaultCardSelector()
        let selected = selector.selectCardsForSession(
            allCards: cards,
            practiceRecords: [:],
            settings: settings,
            preset: nil,
            maxCards: 10
        )

        #expect(selected.count == 2)
        #expect(!selected.contains { $0.id == "c1-card" })
    }

    @Test("CEFR filter combines with Preset filter")
    func combinesWithPresetFilter() {
        let cards = [
            makeConjugationCard(id: "a1-presente", cefrLevel: .a1, tense: .presente),
            makeConjugationCard(id: "b2-subjuntivo", cefrLevel: .b2, tense: .presenteDoSubjuntivo),
            makeConjugationCard(id: "c1-subjuntivo", cefrLevel: .c1, tense: .presenteDoSubjuntivo),
        ]
        var settings = UserSettings()
        settings.conjugationMaxCEFRLevel = .b2

        let preset = Preset(
            id: "test",
            name: "Test",
            tenses: [.presenteDoSubjuntivo],  // Only subjunctive
            verbs: nil,
            persons: nil
        )

        let selector = DefaultCardSelector()
        let selected = selector.selectCardsForSession(
            allCards: cards,
            practiceRecords: [:],
            settings: settings,
            preset: preset,
            maxCards: 10
        )

        // Should get only B2 subjunctive (A1 presente excluded by preset, C1 excluded by CEFR)
        #expect(selected.count == 1)
        #expect(selected.first?.id == "b2-subjuntivo")
    }
}
```

### Phase 3: Settings ViewModel Tests

**Test File:** `ViaVeredaAppUnitTests/SettingsViewModelCEFRTests.swift`

```swift
@Suite("SettingsViewModel CEFR Tests")
struct SettingsViewModelCEFRTests {

    @Test("updateVocabCEFRLevel saves to repository")
    func updateVocabLevel() async throws {
        let mockRepo = MockSettingsRepository()
        let vm = SettingsViewModel(settingsRepository: mockRepo)

        await vm.loadSettings()
        vm.updateVocabCEFRLevel(.c1)

        // Wait for async save
        try await Task.sleep(nanoseconds: 100_000_000)

        let savedSettings = try await mockRepo.getSettings()
        #expect(savedSettings.vocabMaxCEFRLevel == .c1)
    }

    @Test("loadSettings loads CEFR levels from repository")
    func loadSettings() async throws {
        let mockRepo = MockSettingsRepository()
        var settings = UserSettings()
        settings.vocabMaxCEFRLevel = .a2
        settings.conjugationMaxCEFRLevel = .c1
        try await mockRepo.saveSettings(settings)

        let vm = SettingsViewModel(settingsRepository: mockRepo)
        await vm.loadSettings()

        #expect(vm.vocabCEFRLevel == .a2)
        #expect(vm.conjugationCEFRLevel == .c1)
    }
}
```

### Phase 4: UI Tests (ViewInspector)

**Test File:** `ViaVeredaAppUnitTests/CEFRLevelPickerViewTests.swift`

```swift
@Suite("CEFRLevelPickerView Tests")
struct CEFRLevelPickerViewTests {

    @Test("displays all six CEFR levels")
    func displaysAllLevels() throws {
        let view = CEFRLevelPickerView(
            title: "Vocabulary Level",
            selectedLevel: .constant(.b1)
        )
        let sut = try view.inspect()

        for level in CEFRLevel.allCases {
            let button = try sut.find(button: level.displayName)
            #expect(button != nil)
        }
    }

    @Test("selecting a level calls binding")
    func selectionCallsBinding() throws {
        var selectedLevel = CEFRLevel.a1
        let view = CEFRLevelPickerView(
            title: "Test",
            selectedLevel: Binding(
                get: { selectedLevel },
                set: { selectedLevel = $0 }
            )
        )

        let sut = try view.inspect()
        try sut.find(button: "B2").tap()

        #expect(selectedLevel == .b2)
    }

    @Test("current selection is visually highlighted")
    func highlightsCurrentSelection() throws {
        let view = CEFRLevelPickerView(
            title: "Test",
            selectedLevel: .constant(.b1)
        )
        let sut = try view.inspect()

        // B1 should have highlighted styling
        let b1Button = try sut.find(button: "B1")
        // Check for highlighted background color or style
        // Implementation-dependent
    }
}
```

### Phase 5: Integration Tests

**Test File:** `ViaVeredaIntegrationTests/CEFRSettingsIntegrationTests.swift`

```swift
@Suite("CEFR Settings Integration Tests")
struct CEFRSettingsIntegrationTests {

    @Test("end-to-end: change vocab CEFR and get filtered cards")
    func e2eVocabFiltering() async throws {
        // 1. Set up dependencies with real SwiftData store
        let container = try ModelContainer(for: UserSettingsEntity.self)
        let settingsRepo = SwiftDataSettingsRepository(container: container)

        // 2. Save settings with A1 vocab max
        var settings = UserSettings()
        settings.vocabMaxCEFRLevel = .a1
        try await settingsRepo.saveSettings(settings)

        // 3. Create vocab cards at different levels
        let vocabCards = [
            makeVocabCard(id: "a1-word", cefrLevel: .a1),
            makeVocabCard(id: "b1-word", cefrLevel: .b1),
        ]

        // 4. Use HomeViewModel or similar to get session cards
        // (details depend on DI structure)

        // 5. Verify only A1 cards returned
        #expect(sessionCards.count == 1)
        #expect(sessionCards.first?.id == "a1-word")
    }
}
```

### Implementation Steps (After Tests Pass)

1. **Add fields to UserSettings** (make tests in Phase 1 pass)
   - Add `vocabMaxCEFRLevel` and `conjugationMaxCEFRLevel` with defaults
   - Update Codable conformance

2. **Update UserSettingsEntity** (SwiftData migration)
   - Add corresponding properties
   - Update `toUserSettings()` and `update(from:)` methods
   - Handle migration for existing users

3. **Update VocabCardSelector** (make tests in Phase 2 pass)
   - Already supports `levels` parameter
   - Need to pass settings-derived levels from HomeViewModel

4. **Update DefaultCardSelector** (make tests in Phase 2 pass)
   - Add CEFR filtering after preset filtering
   - Filter: `eligible = eligible.filter { $0.cefrLevel <= settings.conjugationMaxCEFRLevel }`

5. **Update SettingsViewModel** (make tests in Phase 3 pass)
   - Add `vocabCEFRLevel` and `conjugationCEFRLevel` properties
   - Add update methods with save

6. **Create CEFRLevelPickerView** (make tests in Phase 4 pass)
   - Reusable component for selecting a CEFR level
   - Segmented or button-based design

7. **Update SettingsView**
   - Add "Difficulty" section
   - Two CEFRLevelPickerView instances

8. **Update HomeViewModel.getSessionCards()**
   - Pass settings-derived CEFR levels to selectors

---

## Migration Strategy for Existing Users

### Approach: Graceful Defaults

1. **UserSettings decoding with defaults:**
   ```swift
   public init(from decoder: Decoder) throws {
       let container = try decoder.container(keyedBy: CodingKeys.self)
       // ... decode existing fields ...

       // New fields with fallback defaults
       self.vocabMaxCEFRLevel = try container.decodeIfPresent(
           CEFRLevel.self,
           forKey: .vocabMaxCEFRLevel
       ) ?? .b1

       self.conjugationMaxCEFRLevel = try container.decodeIfPresent(
           CEFRLevel.self,
           forKey: .conjugationMaxCEFRLevel
       ) ?? .b2
   }
   ```

2. **SwiftData migration:**
   - New properties with default values in `UserSettingsEntity`
   - SwiftData handles adding new columns automatically
   - Existing rows get default values

3. **No data loss:**
   - Existing practice records unaffected
   - Presets remain functional
   - CEFR settings layer on top

### Default Value Rationale

- **Vocabulary default B1:** Most users want everyday vocabulary, not legal/technical terms
- **Conjugation default B2:** More advanced tenses are useful earlier (subjunctive common in speech)

---

## Open Questions Requiring Guidance

### 1. Preset vs CEFR Interaction

**Question:** How should the CEFR level setting interact with the existing Preset system for conjugation?

Options:
- A) CEFR applies as additional filter on top of Preset (AND logic)
- B) CEFR replaces Preset filtering entirely
- C) User chooses: either Preset OR CEFR, not both
- D) Presets get updated to include CEFR bounds

**Recommendation:** Option A initially (simplest, backward compatible), consider migration to D later.

### 2. Vocabulary CEFR Data Quality

**Question:** How accurate are the CEFR labels on vocabulary cards?

If vocabulary CEFR is approximate or inconsistent, filtering by it may produce unexpected results. Should we audit/verify vocab CEFR labels before shipping this feature?

### 3. UI Treatment for Conjugation

**Question:** Should conjugation show CEFR picker, or rely solely on Presets?

The Preset system already handles conjugation difficulty progression. Adding a separate CEFR picker might confuse users. Should we:
- A) Add CEFR picker for both (symmetric UX)
- B) Add CEFR picker only for vocabulary (asymmetric but simpler)
- C) Replace Preset system with CEFR picker + custom tense selection

### 4. Stats Tracking by CEFR Level

**Question:** Should we track mastery per CEFR level?

Currently we have `conjugationMastery` and `vocabMastery` as single numbers. Should we add:
- `vocabMasteryByLevel: [CEFRLevel: Double]`
- Display breakdown in Stats view?

### 5. Session Type Selector Impact

**Question:** Should `SessionTypeSelector` consider CEFR when recommending session type?

Currently it compares due counts. Should it factor in whether a user has "unlocked" cards at their CEFR level?

---

## Dependencies

- None - this is a standalone feature enhancement

## Related Work

- `docs/ideas/2026-01-14-sentence-based-vocab-conjugation-learning.md` - mentions CEFR calibration for combined cards
- `docs/archive/plans/2025-Q4/2025-12-30-cefr-presets-implementation.md` - original Preset system design

## Status

**Ready for implementation** - All open questions have been resolved. See Decisions section below.

---

## Decisions

### Decision 1: Option B - Vocabulary CEFR Only

**Choice:** Add CEFR level setting only for vocabulary, not conjugation.

**Rationale:**
- The main pain point is C1 vocabulary being too hard (legal terminology like "to become res judicata")
- Conjugation already has a working difficulty system via Presets that filters by tenses
- Adding CEFR to conjugation would create competing mechanisms (Preset vs CEFR)
- Simpler implementation with clear scope
- Can always extend to conjugation later if needed

### Decision 2: Preset vs CEFR Interaction (Future Extension)

**Choice:** If CEFR is added to conjugation later, it applies as an additional filter (AND logic) on top of Presets.

**Rationale:**
- Presets control "what tenses to practice" (feature selection)
- CEFR would control "how difficult within those tenses" (difficulty filter)
- This separation of concerns is cleaner than replacing or merging systems
- Backward compatible - existing Preset behavior unchanged

### Decision 3: Vocabulary CEFR Data Quality

**Choice:** Trust existing CEFR labels on vocabulary cards. No audit required before shipping.

**Rationale:**
- The vocabulary pipeline already assigns CEFR levels based on frequency data
- Users can adjust their level setting if they find words too hard/easy
- A data audit would delay the feature significantly
- The feature provides value even with imperfect labels

### Decision 4: UI Treatment - Vocabulary Only Picker

**Choice:** Add CEFR picker only for vocabulary in Settings. No conjugation CEFR picker.

**Rationale:**
- Asymmetric but honest - conjugation uses Presets, vocabulary uses CEFR
- Avoids user confusion about two competing systems
- Clear mental model: "Presets for conjugation, Level for vocabulary"
- Section header makes this explicit

### Decision 5: Stats Tracking - Defer

**Choice:** Do not track per-CEFR level mastery. Keep existing aggregate stats.

**Rationale:**
- Current stats show overall mastery, which is sufficient
- Per-CEFR stats would require schema changes and new UI
- Can be added as a separate feature later
- Keeps this feature focused and shippable

### Decision 6: SessionTypeSelector - No Changes

**Choice:** Do not modify SessionTypeSelector to consider CEFR settings.

**Rationale:**
- SessionTypeSelector compares due counts between conjugation and vocabulary
- It already works correctly - CEFR filtering happens before cards reach the selector
- No conceptual change needed - just fewer vocab cards will be eligible
- Keeps the selector simple and single-purpose

### Decision 7: Default Value

**Choice:** Default `vocabMaxCEFRLevel` to B1.

**Rationale:**
- B1 covers everyday vocabulary (approximately ~2,400 common words)
- New users get a reasonable starting point without overwhelming content
- Users can easily increase to B2/C1/C2 as they progress
- Existing users get this default via migration (graceful, not jarring)
