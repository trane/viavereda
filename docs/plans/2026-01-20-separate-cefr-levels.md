# Implementation Plan: Separate CEFR Level Settings for Vocabulary

**Source:** `docs/ideas/2026-01-20-separate-cefr-levels.md`
**Date:** 2026-01-20
**Status:** Ready for implementation

## Summary

Add a user-configurable CEFR level setting for vocabulary practice. This allows users to filter vocabulary cards by difficulty level (A1-C2) independently of conjugation, which continues to use the existing Preset system.

## Key Decisions

See idea doc for full rationale:
- **Option B**: CEFR setting for vocabulary only (not conjugation)
- **Default value**: B1 (everyday vocabulary)
- **No changes** to Presets, SessionTypeSelector, or stats tracking
- **Migration**: Existing users get B1 default automatically

---

## Implementation Steps

### Phase 1: Data Model (ViaVeredaCore)

#### 1.1 Add CEFRLevel Helper Method

**File:** `Packages/ViaVeredaCore/Sources/Models/CEFRLevel.swift`

Add a helper method to get all levels up to and including a given level:

```swift
extension CEFRLevel {
    /// Returns all CEFR levels from A1 up to and including this level.
    ///
    /// Example: `.b1.allLevelsUpToSelf` returns `[.a1, .a2, .b1]`
    public var allLevelsUpToSelf: Set<CEFRLevel> {
        Set(CEFRLevel.allCases.filter { $0 <= self })
    }
}
```

#### 1.2 Update UserSettings

**File:** `Packages/ViaVeredaCore/Sources/Repositories/SettingsRepository.swift`

Add the new field with default value:

```swift
public struct UserSettings: Codable, Sendable {
    public var selectedPresetId: String?
    public var cardsPerSession: Int
    public var language: AppLanguage
    public var conjugationPracticeEnabled: Bool
    public var vocabularyPracticeEnabled: Bool
    public var vocabMaxCEFRLevel: CEFRLevel  // NEW

    public init(
        selectedPresetId: String? = nil,
        cardsPerSession: Int = 10,
        language: AppLanguage = .portuguese,
        conjugationPracticeEnabled: Bool = true,
        vocabularyPracticeEnabled: Bool = true,
        vocabMaxCEFRLevel: CEFRLevel = .b1  // NEW - default B1
    ) {
        self.selectedPresetId = selectedPresetId
        self.cardsPerSession = cardsPerSession
        self.language = language
        self.conjugationPracticeEnabled = conjugationPracticeEnabled
        self.vocabularyPracticeEnabled = vocabularyPracticeEnabled
        self.vocabMaxCEFRLevel = vocabMaxCEFRLevel
    }
}
```

**Migration handling:** Use `decodeIfPresent` with fallback for backward compatibility:

```swift
// Add CodingKeys enum if not present
enum CodingKeys: String, CodingKey {
    case selectedPresetId, cardsPerSession, language
    case conjugationPracticeEnabled, vocabularyPracticeEnabled
    case vocabMaxCEFRLevel
}

public init(from decoder: Decoder) throws {
    let container = try decoder.container(keyedBy: CodingKeys.self)

    selectedPresetId = try container.decodeIfPresent(String.self, forKey: .selectedPresetId)
    cardsPerSession = try container.decodeIfPresent(Int.self, forKey: .cardsPerSession) ?? 10
    language = try container.decodeIfPresent(AppLanguage.self, forKey: .language) ?? .portuguese
    conjugationPracticeEnabled = try container.decodeIfPresent(Bool.self, forKey: .conjugationPracticeEnabled) ?? true
    vocabularyPracticeEnabled = try container.decodeIfPresent(Bool.self, forKey: .vocabularyPracticeEnabled) ?? true

    // NEW: Migration - defaults to B1 for existing users
    vocabMaxCEFRLevel = try container.decodeIfPresent(CEFRLevel.self, forKey: .vocabMaxCEFRLevel) ?? .b1
}
```

#### 1.3 Update UserSettingsEntity (SwiftData)

**File:** `Packages/ViaVeredaCore/Sources/Repositories/UserSettingsEntity.swift`

```swift
@Model
public final class UserSettingsEntity {
    @Attribute(.unique) public var id: String
    public var selectedPresetId: String?
    public var cardsPerSession: Int
    public var language: String?
    public var conjugationPracticeEnabled: Bool = true
    public var vocabularyPracticeEnabled: Bool = true
    public var vocabMaxCEFRLevel: String = "b1"  // NEW - stored as raw value

    public init(from settings: UserSettings) {
        self.id = "singleton"
        self.selectedPresetId = settings.selectedPresetId
        self.cardsPerSession = settings.cardsPerSession
        self.language = settings.language.rawValue
        self.conjugationPracticeEnabled = settings.conjugationPracticeEnabled
        self.vocabularyPracticeEnabled = settings.vocabularyPracticeEnabled
        self.vocabMaxCEFRLevel = settings.vocabMaxCEFRLevel.rawValue  // NEW
    }

    public func toUserSettings() -> UserSettings {
        let languageValue = language.flatMap { AppLanguage(rawValue: $0) } ?? .portuguese
        let cefrLevel = CEFRLevel(rawValue: vocabMaxCEFRLevel) ?? .b1  // NEW
        return UserSettings(
            selectedPresetId: selectedPresetId,
            cardsPerSession: cardsPerSession,
            language: languageValue,
            conjugationPracticeEnabled: conjugationPracticeEnabled,
            vocabularyPracticeEnabled: vocabularyPracticeEnabled,
            vocabMaxCEFRLevel: cefrLevel  // NEW
        )
    }

    public func update(from settings: UserSettings) {
        self.selectedPresetId = settings.selectedPresetId
        self.cardsPerSession = settings.cardsPerSession
        self.language = settings.language.rawValue
        self.conjugationPracticeEnabled = settings.conjugationPracticeEnabled
        self.vocabularyPracticeEnabled = settings.vocabularyPracticeEnabled
        self.vocabMaxCEFRLevel = settings.vocabMaxCEFRLevel.rawValue  // NEW
    }
}
```

---

### Phase 2: Card Selection (ViaVeredaCore)

#### 2.1 Update HomeViewModel to Use Settings

**File:** `ViaVeredaApp/Sources/Features/Home/HomeViewModel.swift`

Update `getSessionCards()` to use the CEFR setting for vocabulary:

```swift
case .vocabulary:
    let vocabSelector = VocabCardSelector(
        cards: vocabCards,
        records: recordsDict
    )
    // Use settings-derived CEFR levels instead of allCases
    let selectedVocabCards = vocabSelector.selectForSession(
        levels: settings.vocabMaxCEFRLevel.allLevelsUpToSelf,  // CHANGED
        maxCards: settings.cardsPerSession,
        maxNewCards: settings.cardsPerSession / 2
    )
    return selectedVocabCards.map { AnyCard.vocabulary($0) }
```

#### 2.2 Update SessionTypeSelector to Use Settings

**File:** `Packages/ViaVeredaCore/Sources/Services/SessionTypeSelector.swift`

The `analyzeVocabCards()` method needs to respect CEFR settings. Update to filter cards:

```swift
private func analyzeVocabCards() -> CardAnalysis {
    var dueCount = 0
    var oldestDueDate: Date?

    // Filter by user's CEFR level setting
    let eligibleLevels = settings.vocabMaxCEFRLevel.allLevelsUpToSelf  // NEW

    for card in vocabCards {
        // Only count cards within user's CEFR level
        guard eligibleLevels.contains(card.cefrLevel) else { continue }  // NEW
        guard let record = records[card.id], record.isDue else { continue }

        dueCount += 1

        if let dueDate = record.nextDueDate {
            if oldestDueDate == nil || dueDate < oldestDueDate! {
                oldestDueDate = dueDate
            }
        }
    }

    return CardAnalysis(dueCount: dueCount, oldestDueDate: oldestDueDate)
}
```

---

### Phase 3: ViewModel (ViaVeredaApp)

#### 3.1 Update SettingsViewModel

**File:** `ViaVeredaApp/Sources/Features/Settings/SettingsViewModel.swift`

Add property and update method:

```swift
@Observable
@MainActor
public final class SettingsViewModel {
    // ... existing properties ...
    private(set) var vocabCEFRLevel: CEFRLevel = .b1  // NEW

    // ... existing init and methods ...

    func loadSettings() async {
        // ... existing code ...
        await loadUserSettings()
        // ...
    }

    private func loadUserSettings() async {
        do {
            let settings = try await settingsRepository.getSettings()
            selectedPresetId = settings.selectedPresetId
            cardsPerSession = settings.cardsPerSession
            language = settings.language
            conjugationPracticeEnabled = settings.conjugationPracticeEnabled
            vocabularyPracticeEnabled = settings.vocabularyPracticeEnabled
            vocabCEFRLevel = settings.vocabMaxCEFRLevel  // NEW
        } catch {
            print("Error loading settings: \(error)")
            // ... existing defaults ...
            vocabCEFRLevel = .b1  // NEW
        }
    }

    // NEW: Update vocabulary CEFR level
    func updateVocabCEFRLevel(_ level: CEFRLevel) {
        vocabCEFRLevel = level
        Task {
            await saveSettings()
        }
    }

    private func saveSettings() async {
        do {
            var settings = try await settingsRepository.getSettings()
            settings.selectedPresetId = selectedPresetId
            settings.cardsPerSession = cardsPerSession
            settings.language = language
            settings.conjugationPracticeEnabled = conjugationPracticeEnabled
            settings.vocabularyPracticeEnabled = vocabularyPracticeEnabled
            settings.vocabMaxCEFRLevel = vocabCEFRLevel  // NEW
            try await settingsRepository.saveSettings(settings)
        } catch {
            print("Error saving settings: \(error)")
        }
    }
}
```

---

### Phase 4: UI (ViaVeredaApp)

#### 4.1 Create CEFRLevelPickerView

**File:** `ViaVeredaApp/Sources/Features/Settings/CEFRLevelPickerView.swift` (NEW)

```swift
import SwiftUI
import ViaVeredaCore
import ViaVeredaUI

struct CEFRLevelPickerView: View {
    let title: LocalizedStringKey
    @Binding var selectedLevel: CEFRLevel
    @Environment(\.theme) var theme

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(.subheadline)
                .foregroundStyle(theme.secondary)

            HStack(spacing: 8) {
                ForEach(CEFRLevel.allCases, id: \.self) { level in
                    Button {
                        selectedLevel = level
                    } label: {
                        Text(level.displayName)
                            .font(.subheadline.weight(.medium))
                            .frame(minWidth: 36)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 6)
                            .background(
                                level == selectedLevel
                                    ? theme.accent
                                    : theme.card
                            )
                            .foregroundStyle(
                                level == selectedLevel
                                    ? .white
                                    : theme.text
                            )
                            .clipShape(RoundedRectangle(cornerRadius: 8))
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("cefrLevel\(level.displayName)")
                }
            }

            Text(levelDescription)
                .font(.caption)
                .foregroundStyle(theme.secondary)
        }
    }

    private var levelDescription: String {
        switch selectedLevel {
        case .a1:
            return "Basic vocabulary (~500 words)"
        case .a2:
            return "Elementary vocabulary (~1,000 words)"
        case .b1:
            return "Intermediate vocabulary (~2,400 words)"
        case .b2:
            return "Upper intermediate vocabulary (~4,000 words)"
        case .c1:
            return "Advanced vocabulary (~8,000 words)"
        case .c2:
            return "Mastery vocabulary (10,000+ words)"
        }
    }
}

#Preview {
    CEFRLevelPickerView(
        title: "Vocabulary Level",
        selectedLevel: .constant(.b1)
    )
    .padding()
}
```

#### 4.2 Update SettingsView

**File:** `ViaVeredaApp/Sources/Features/Settings/SettingsView.swift`

Add new section for vocabulary CEFR level after the Language section:

```swift
// Vocabulary Level (add after Language section)
Section {
    if let vm = viewModel {
        CEFRLevelPickerView(
            title: "settings.vocab.level.description",
            selectedLevel: Binding(
                get: { vm.vocabCEFRLevel },
                set: { vm.updateVocabCEFRLevel($0) }
            )
        )
    }
} header: {
    Text("settings.vocab.level")
}
```

#### 4.3 Add Localization Keys

**File:** `ViaVeredaApp/Resources/Localizable.xcstrings` (or equivalent)

Add these keys:
- `settings.vocab.level` = "Vocabulary Level"
- `settings.vocab.level.description` = "Maximum difficulty for vocabulary cards"

---

## Test Plan

### Phase 1 Tests: Data Model

**File:** `Packages/ViaVeredaCore/Tests/ViaVeredaCoreTests/CEFRLevelSettingsTests.swift` (NEW)

```swift
import Testing
import Foundation
@testable import ViaVeredaCore

@Suite("CEFR Level Settings Tests")
struct CEFRLevelSettingsTests {

    // MARK: - CEFRLevel Helper Tests

    @Test("allLevelsUpToSelf returns correct levels for A1")
    func allLevelsUpToA1() {
        let levels = CEFRLevel.a1.allLevelsUpToSelf
        #expect(levels == Set([.a1]))
    }

    @Test("allLevelsUpToSelf returns correct levels for B1")
    func allLevelsUpToB1() {
        let levels = CEFRLevel.b1.allLevelsUpToSelf
        #expect(levels == Set([.a1, .a2, .b1]))
    }

    @Test("allLevelsUpToSelf returns all levels for C2")
    func allLevelsUpToC2() {
        let levels = CEFRLevel.c2.allLevelsUpToSelf
        #expect(levels == Set(CEFRLevel.allCases))
    }

    // MARK: - UserSettings Default Value Tests

    @Test("UserSettings defaults vocabMaxCEFRLevel to B1")
    func defaultVocabLevel() {
        let settings = UserSettings()
        #expect(settings.vocabMaxCEFRLevel == .b1)
    }

    // MARK: - Codable Round-Trip Tests

    @Test("UserSettings encodes and decodes vocabMaxCEFRLevel")
    func codableRoundTrip() throws {
        var settings = UserSettings()
        settings.vocabMaxCEFRLevel = .c1

        let data = try JSONEncoder().encode(settings)
        let decoded = try JSONDecoder().decode(UserSettings.self, from: data)

        #expect(decoded.vocabMaxCEFRLevel == .c1)
    }

    // MARK: - Migration Tests

    @Test("Decoding old settings without vocabMaxCEFRLevel uses B1 default")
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
        #expect(settings.cardsPerSession == 15)
    }

    @Test("Decoding settings with explicit A2 preserves value")
    func preservesExplicitValue() throws {
        let json = """
        {
            "cardsPerSession": 10,
            "language": "portuguese",
            "conjugationPracticeEnabled": true,
            "vocabularyPracticeEnabled": true,
            "vocabMaxCEFRLevel": "a2"
        }
        """
        let data = json.data(using: .utf8)!
        let settings = try JSONDecoder().decode(UserSettings.self, from: data)

        #expect(settings.vocabMaxCEFRLevel == .a2)
    }
}
```

### Phase 2 Tests: Card Selection

**File:** `Packages/ViaVeredaCore/Tests/ViaVeredaCoreTests/CardEngine/VocabCardSelectorCEFRTests.swift` (NEW)

```swift
import Testing
import Foundation
@testable import ViaVeredaCore

@Suite("VocabCardSelector CEFR Settings Tests")
struct VocabCardSelectorCEFRTests {

    // MARK: - Test Helpers

    func makeTestCard(
        id: String,
        baseWord: String,
        gender: Gender = .masculine,
        level: CEFRLevel = .a1
    ) -> VocabCard {
        VocabCard(
            id: id,
            baseWord: baseWord,
            gender: gender,
            cefrLevel: level,
            meanings: [VocabMeaning(english: "meaning", cefrLevel: level)]
        )
    }

    // MARK: - allLevelsUpToSelf Integration Tests

    @Test("selectForSession with B1 max includes A1, A2, B1 cards")
    func selectsUpToMaxLevel() {
        let cards = [
            makeTestCard(id: "a1-word", baseWord: "casa", level: .a1),
            makeTestCard(id: "a2-word", baseWord: "mesa", level: .a2),
            makeTestCard(id: "b1-word", baseWord: "janela", level: .b1),
            makeTestCard(id: "b2-word", baseWord: "sacada", level: .b2),
            makeTestCard(id: "c1-word", baseWord: "jurisprudencia", level: .c1),
        ]
        let selector = VocabCardSelector(cards: cards, records: [:])

        // Using B1 max level
        let levels = CEFRLevel.b1.allLevelsUpToSelf
        let selected = selector.selectForSession(
            levels: levels,
            maxCards: 10,
            maxNewCards: 10
        )

        #expect(selected.count == 3)
        #expect(selected.contains { $0.id == "a1-word" })
        #expect(selected.contains { $0.id == "a2-word" })
        #expect(selected.contains { $0.id == "b1-word" })
        #expect(!selected.contains { $0.id == "b2-word" })
        #expect(!selected.contains { $0.id == "c1-word" })
    }

    @Test("selectForSession with A1 max returns only A1 cards")
    func selectsOnlyA1() {
        let cards = [
            makeTestCard(id: "a1-word", baseWord: "casa", level: .a1),
            makeTestCard(id: "b1-word", baseWord: "janela", level: .b1),
        ]
        let selector = VocabCardSelector(cards: cards, records: [:])

        let levels = CEFRLevel.a1.allLevelsUpToSelf
        let selected = selector.selectForSession(
            levels: levels,
            maxCards: 10,
            maxNewCards: 10
        )

        #expect(selected.count == 1)
        #expect(selected.first?.id == "a1-word")
    }

    @Test("selectForSession with C2 max returns all cards")
    func selectsAllLevels() {
        let cards = [
            makeTestCard(id: "a1-word", baseWord: "casa", level: .a1),
            makeTestCard(id: "c2-word", baseWord: "idiossincrasia", level: .c2),
        ]
        let selector = VocabCardSelector(cards: cards, records: [:])

        let levels = CEFRLevel.c2.allLevelsUpToSelf
        let selected = selector.selectForSession(
            levels: levels,
            maxCards: 10,
            maxNewCards: 10
        )

        #expect(selected.count == 2)
    }
}
```

### Phase 3 Tests: SessionTypeSelector

**File:** `Packages/ViaVeredaCore/Tests/ViaVeredaCoreTests/Services/SessionTypeSelectorCEFRTests.swift` (NEW)

```swift
import Testing
import Foundation
@testable import ViaVeredaCore

@Suite("SessionTypeSelector CEFR Settings Tests")
struct SessionTypeSelectorCEFRTests {

    // MARK: - Test Helpers

    func makeVocabCard(
        id: String,
        level: CEFRLevel
    ) -> VocabCard {
        VocabCard(
            id: id,
            baseWord: "word-\(id)",
            gender: .masculine,
            cefrLevel: level,
            meanings: [VocabMeaning(english: "meaning", cefrLevel: level)]
        )
    }

    func makeDueRecord(for cardId: String) -> PracticeRecord {
        var record = PracticeRecord(cardId: cardId, cardType: .vocabulary)
        record.nextDueDate = Date().addingTimeInterval(-86400)
        return record
    }

    // MARK: - CEFR Filtering Tests

    @Test("recommend excludes vocab cards above max CEFR level")
    func excludesCardsAboveMaxLevel() {
        let vocabCards = [
            makeVocabCard(id: "a1-card", level: .a1),
            makeVocabCard(id: "c1-card", level: .c1),
        ]
        let records: [String: PracticeRecord] = [
            "a1-card": makeDueRecord(for: "a1-card"),
            "c1-card": makeDueRecord(for: "c1-card"),
        ]
        var settings = UserSettings()
        settings.vocabMaxCEFRLevel = .b1  // Max B1, so C1 card excluded
        settings.conjugationPracticeEnabled = false
        settings.vocabularyPracticeEnabled = true

        let selector = SessionTypeSelector(
            conjugationCards: [],
            vocabCards: vocabCards,
            records: records,
            settings: settings
        )
        let recommendation = selector.recommend()

        // Only A1 card should be counted as due
        #expect(recommendation.vocabularyDueCount == 1)
    }

    @Test("recommend counts all vocab cards when max is C2")
    func countsAllCardsAtC2() {
        let vocabCards = [
            makeVocabCard(id: "a1-card", level: .a1),
            makeVocabCard(id: "c2-card", level: .c2),
        ]
        let records: [String: PracticeRecord] = [
            "a1-card": makeDueRecord(for: "a1-card"),
            "c2-card": makeDueRecord(for: "c2-card"),
        ]
        var settings = UserSettings()
        settings.vocabMaxCEFRLevel = .c2
        settings.conjugationPracticeEnabled = false
        settings.vocabularyPracticeEnabled = true

        let selector = SessionTypeSelector(
            conjugationCards: [],
            vocabCards: vocabCards,
            records: records,
            settings: settings
        )
        let recommendation = selector.recommend()

        #expect(recommendation.vocabularyDueCount == 2)
    }

    @Test("dueCount respects CEFR setting")
    func dueCountRespectsCEFRSetting() {
        let vocabCards = [
            makeVocabCard(id: "a1-card", level: .a1),
            makeVocabCard(id: "b2-card", level: .b2),
        ]
        let records: [String: PracticeRecord] = [
            "a1-card": makeDueRecord(for: "a1-card"),
            "b2-card": makeDueRecord(for: "b2-card"),
        ]
        var settings = UserSettings()
        settings.vocabMaxCEFRLevel = .a2  // Max A2, so B2 card excluded
        settings.vocabularyPracticeEnabled = true

        let selector = SessionTypeSelector(
            conjugationCards: [],
            vocabCards: vocabCards,
            records: records,
            settings: settings
        )

        #expect(selector.dueCount(for: .vocabulary) == 1)
    }
}
```

### Phase 4 Tests: UI (ViewInspector)

**File:** `ViaVeredaApp/Tests/UnitTests/CEFRLevelPickerViewTests.swift` (NEW)

```swift
import Testing
import SwiftUI
import ViewInspector
@testable import ViaVeredaApp
@testable import ViaVeredaCore

@Suite("CEFRLevelPickerView Tests")
struct CEFRLevelPickerViewTests {

    @Test("displays all six CEFR levels")
    func displaysAllLevels() throws {
        let view = CEFRLevelPickerView(
            title: "Vocabulary Level",
            selectedLevel: .constant(.b1)
        )
        let sut = try view.inspect()

        // Should have 6 buttons, one for each CEFR level
        for level in CEFRLevel.allCases {
            let button = try sut.find(viewWithAccessibilityIdentifier: "cefrLevel\(level.displayName)")
            #expect(try button.button().labelView().text().string() == level.displayName)
        }
    }

    @Test("selecting a level updates binding")
    func selectionUpdatesBinding() throws {
        var selectedLevel = CEFRLevel.a1
        let view = CEFRLevelPickerView(
            title: "Test",
            selectedLevel: Binding(
                get: { selectedLevel },
                set: { selectedLevel = $0 }
            )
        )

        let sut = try view.inspect()
        let b2Button = try sut.find(viewWithAccessibilityIdentifier: "cefrLevelB2")
        try b2Button.button().tap()

        #expect(selectedLevel == .b2)
    }

    @Test("shows description for selected level")
    func showsLevelDescription() throws {
        let view = CEFRLevelPickerView(
            title: "Test",
            selectedLevel: .constant(.b1)
        )
        let sut = try view.inspect()

        // Should show B1 description
        let description = try sut.find(text: "Intermediate vocabulary (~2,400 words)")
        #expect(description != nil)
    }
}
```

---

## Run Commands

### Run All Tests

```bash
# Core package tests (fast, no simulator)
swift test --package-path Packages/ViaVeredaCore 2>&1 | xcsift -f toon

# App unit tests (ViewInspector)
xcodebuild test \
  -workspace viavereda.xcworkspace \
  -scheme ViaVeredaApp \
  -destination 'platform=iOS Simulator,name=iPhone 14 Pro' \
  -only-testing:ViaVeredaAppUnitTests 2>&1 | xcsift -f toon
```

### Run Specific Test Suites

```bash
# Phase 1: Data model tests
swift test --package-path Packages/ViaVeredaCore \
  --filter "CEFRLevelSettingsTests" 2>&1 | xcsift -f toon

# Phase 2: Card selection tests
swift test --package-path Packages/ViaVeredaCore \
  --filter "VocabCardSelectorCEFRTests" 2>&1 | xcsift -f toon

# Phase 3: SessionTypeSelector tests
swift test --package-path Packages/ViaVeredaCore \
  --filter "SessionTypeSelectorCEFRTests" 2>&1 | xcsift -f toon
```

---

## Acceptance Criteria

1. **Settings Persistence**
   - [ ] `vocabMaxCEFRLevel` persists across app launches
   - [ ] Existing users default to B1 (migration)
   - [ ] New users default to B1

2. **Vocabulary Filtering**
   - [ ] Vocabulary sessions only show cards at or below selected CEFR level
   - [ ] Changing CEFR level immediately affects next session
   - [ ] CEFR tier deduplication still works correctly

3. **SessionTypeSelector**
   - [ ] Due count for vocabulary respects CEFR setting
   - [ ] Recommendation logic uses filtered due counts

4. **UI**
   - [ ] Settings shows vocabulary CEFR picker
   - [ ] All 6 levels are selectable
   - [ ] Selected level is visually distinct
   - [ ] Description updates when level changes

5. **No Regressions**
   - [ ] Conjugation still uses Presets (unchanged)
   - [ ] Existing tests continue to pass
   - [ ] Stats tracking unchanged

---

## Files to Create/Modify

### New Files
- `Packages/ViaVeredaCore/Tests/ViaVeredaCoreTests/CEFRLevelSettingsTests.swift`
- `Packages/ViaVeredaCore/Tests/ViaVeredaCoreTests/CardEngine/VocabCardSelectorCEFRTests.swift`
- `Packages/ViaVeredaCore/Tests/ViaVeredaCoreTests/Services/SessionTypeSelectorCEFRTests.swift`
- `ViaVeredaApp/Sources/Features/Settings/CEFRLevelPickerView.swift`
- `ViaVeredaApp/Tests/UnitTests/CEFRLevelPickerViewTests.swift`

### Modified Files
- `Packages/ViaVeredaCore/Sources/Models/CEFRLevel.swift` (add helper)
- `Packages/ViaVeredaCore/Sources/Repositories/SettingsRepository.swift` (add field)
- `Packages/ViaVeredaCore/Sources/Repositories/UserSettingsEntity.swift` (add field)
- `Packages/ViaVeredaCore/Sources/Services/SessionTypeSelector.swift` (CEFR filtering)
- `ViaVeredaApp/Sources/Features/Settings/SettingsViewModel.swift` (add property/method)
- `ViaVeredaApp/Sources/Features/Settings/SettingsView.swift` (add section)
- `ViaVeredaApp/Sources/Features/Home/HomeViewModel.swift` (use setting)
- Localization files (add keys)
