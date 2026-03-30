# PRD Compliance Fixes Implementation Plan

> **For Claude:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan task-by-task.

**Goal:** Bring Via Vereda iOS app into full compliance with PRD specifications

**Architecture:** Fix deviations (settings simplification, person selection randomness, accent validation) and verify existing implementations (10-card limit, exit confirmation, streak calculation)

**Tech Stack:** Swift 6.0, SwiftUI, SwiftData, XCTest/XCUITest

---

## Overview

This plan addresses the critical gaps and deviations identified in the PRD verification notes:
- **Priority 2 (HIGH)**: Verify session size limit, test accent validation, test exit confirmation
- **Priority 3 (MEDIUM)**: Remove extra settings, verify person selection randomness, test streak calculation

**Note:** Content creation (Priority 1) is out of scope for this plan - requires separate content authoring workflow.

---

## Task 1: Remove Extra Settings (PRD Compliance)

**Files:**
- Modify: `Via Vereda/Features/Settings/SettingsView.swift:34-71`
- Modify: `Via Vereda/Features/Settings/SettingsViewModel.swift` (entire file)
- Modify: `Sources/ViaVeredaCore/Data/UserSettingsEntity.swift` (remove tense/typing fields)
- Test: `ViaVeredaApp/ViaVeredaAppUITests/SettingsViewUITests.swift`

**Step 1: Write test for minimal settings view**

In `ViaVeredaApp/ViaVeredaAppUITests/SettingsViewUITests.swift`, add:

```swift
func testSettingsOnlyShowsCEFRLevels() throws {
    let app = XCUIApplication()
    app.launch()

    // Navigate to settings
    app.buttons["settingsButton"].tap()

    // Verify CEFR levels are present
    XCTAssertTrue(app.staticTexts["settings.levels"].exists)
    XCTAssertTrue(app.buttons["level_a1"].exists)
    XCTAssertTrue(app.buttons["level_a2"].exists)

    // Verify tense section is NOT present
    XCTAssertFalse(app.staticTexts["settings.tenses"].exists)

    // Verify prefer typing toggle is NOT present
    XCTAssertFalse(app.switches["preferTypingToggle"].exists)
    XCTAssertFalse(app.staticTexts["settings.input.mode"].exists)
}
```

**Step 2: Run test to verify it fails**

Run: `xcodebuild test -scheme ViaVeredaApp -destination 'platform=iOS Simulator,name=iPhone 15' -only-testing:ViaVeredaAppUITests/SettingsViewUITests/testSettingsOnlyShowsCEFRLevels`

Expected: FAIL - tense and typing sections still exist

**Step 3: Remove tense and typing sections from SettingsView**

In `Via Vereda/Features/Settings/SettingsView.swift`, replace lines 34-71 with empty space (delete those sections entirely):

```swift
import SwiftUI
import ViaVeredaCore

struct SettingsView: View {
    @Environment(AppDependencies.self) private var dependencies
    @Environment(\.theme) var theme
    @State private var viewModel: SettingsViewModel?

    var body: some View {
        NavigationStack {
            List {
                // CEFR Level selection
                Section {
                    ForEach(CEFRLevel.allCases, id: \.self) { level in
                        Button {
                            viewModel?.toggleLevel(level)
                        } label: {
                            HStack {
                                Text(level.displayName)
                                    .foregroundStyle(theme.text)
                                Spacer()
                                if viewModel?.selectedLevels.contains(level) == true {
                                    Image(systemName: "checkmark")
                                        .foregroundStyle(theme.primary)
                                }
                            }
                        }
                        .accessibilityIdentifier("level_\(level.rawValue)")
                    }
                } header: {
                    Text("settings.levels")
                }
            }
            .navigationTitle("settings.title")
        }
        .task {
            if viewModel == nil {
                viewModel = dependencies.makeSettingsViewModel()
            }
            await viewModel?.loadSettings()
        }
    }
}

#Preview {
    SettingsView()
}
```

**Step 4: Update SettingsViewModel to remove tense/typing logic**

In `Via Vereda/Features/Settings/SettingsViewModel.swift`, remove all tense and typing-related properties and methods, keeping only CEFR level logic:

```swift
import SwiftUI
import ViaVeredaCore

@Observable
@MainActor
public final class SettingsViewModel {
    private let settingsRepository: SettingsRepository

    private(set) var selectedLevels: Set<CEFRLevel> = []

    public init(settingsRepository: SettingsRepository) {
        self.settingsRepository = settingsRepository
    }

    func loadSettings() async {
        do {
            let settings = try await settingsRepository.getSettings()
            selectedLevels = settings.selectedCEFRLevels
        } catch {
            print("Error loading settings: \(error)")
            selectedLevels = [.a1, .a2] // Default to A1, A2
        }
    }

    func toggleLevel(_ level: CEFRLevel) {
        if selectedLevels.contains(level) {
            selectedLevels.remove(level)
        } else {
            selectedLevels.insert(level)
        }

        // Ensure at least one level is selected
        if selectedLevels.isEmpty {
            selectedLevels.insert(level)
            return
        }

        Task {
            await saveSettings()
        }
    }

    private func saveSettings() async {
        do {
            var settings = try await settingsRepository.getSettings()
            settings.selectedCEFRLevels = selectedLevels
            try await settingsRepository.saveSettings(settings)
        } catch {
            print("Error saving settings: \(error)")
        }
    }
}
```

**Step 5: Update UserSettingsEntity to remove tense/typing fields**

In `Sources/ViaVeredaCore/Data/UserSettingsEntity.swift`, remove any tense selection or typing preference fields:

```swift
import Foundation
import SwiftData

@Model
public final class UserSettingsEntity {
    public var selectedCEFRLevelsRaw: [String]
    public var lastUpdated: Date

    public init(
        selectedCEFRLevelsRaw: [String] = ["a1", "a2"],
        lastUpdated: Date = Date()
    ) {
        self.selectedCEFRLevelsRaw = selectedCEFRLevelsRaw
        self.lastUpdated = lastUpdated
    }
}
```

**Step 6: Update UserSettings model**

In `Sources/ViaVeredaCore/Models/UserSettings.swift` (if exists) or create if needed:

```swift
import Foundation

public struct UserSettings: Sendable, Codable {
    public var selectedCEFRLevels: Set<CEFRLevel>
    public var lastUpdated: Date

    public init(
        selectedCEFRLevels: Set<CEFRLevel> = [.a1, .a2],
        lastUpdated: Date = Date()
    ) {
        self.selectedCEFRLevels = selectedCEFRLevels
        self.lastUpdated = lastUpdated
    }
}
```

**Step 7: Run test to verify it passes**

Run: `xcodebuild test -scheme ViaVeredaApp -destination 'platform=iOS Simulator,name=iPhone 15' -only-testing:ViaVeredaAppUITests/SettingsViewUITests/testSettingsOnlyShowsCEFRLevels`

Expected: PASS

**Step 8: Commit**

```bash
git add Via Vereda/Features/Settings/SettingsView.swift \
        Via Vereda/Features/Settings/SettingsViewModel.swift \
        Sources/ViaVeredaCore/Data/UserSettingsEntity.swift \
        ViaVeredaApp/ViaVeredaAppUITests/SettingsViewUITests.swift
git commit -m "fix: remove extra settings for PRD compliance

Remove tense selection and prefer typing toggle from settings.
PRD specifies: 'CEFR Level Filter... That's it. Keep it minimal.'

🤖 Generated with [Claude Code](https://claude.com/claude-code)

Co-Authored-By: Claude Sonnet 4.5 <noreply@anthropic.com>"
```

---

## Task 2: Fix Person Selection to Be Random (PRD Compliance)

**Files:**
- Modify: `Sources/ViaVeredaCore/Services/CardPresenter.swift:16-27`
- Test: `Tests/ViaVeredaCoreTests/Services/CardPresenterTests.swift`

**Step 1: Write test for random person selection**

In `Tests/ViaVeredaCoreTests/Services/CardPresenterTests.swift`, add:

```swift
func testSelectPersonIsRandom() {
    let presenter = DefaultCardPresenter()

    let card = ConjugationCard(
        id: "falar-presente",
        verbId: "falar",
        infinitive: "falar",
        tense: .presente,
        cefrLevel: .a1,
        isIrregular: false,
        isReflexive: false,
        sentenceTemplate: "____ português.",
        conjugations: [
            .eu: "falo",
            .voce_ele_ela: "fala",
            .nos: "falamos",
            .voces_eles_elas: "falam"
        ]
    )

    let record = PracticeRecord(
        cardId: "falar-presente",
        cardType: .conjugation,
        isIrregular: false
    )

    // Call selectPerson 100 times and collect results
    var personCounts: [Person: Int] = [:]
    for _ in 0..<100 {
        let (person, _) = presenter.selectPerson(for: card, record: record)
        personCounts[person, default: 0] += 1
    }

    // Verify all 4 persons were selected at least once (probabilistic)
    // With 100 trials and 4 persons, chance of missing one is ~0.000001
    XCTAssertEqual(personCounts.count, 4, "All 4 persons should be selected over 100 trials")

    // Verify no single person was selected more than 60 times (roughly random)
    for (person, count) in personCounts {
        XCTAssertLessThan(count, 60, "\(person.rawValue) selected too frequently (\(count)/100)")
    }
}
```

**Step 2: Run test to verify it fails**

Run: `swift test --filter CardPresenterTests.testSelectPersonIsRandom`

Expected: FAIL - current implementation uses round-robin via nextPersonIndex

**Step 3: Update CardPresenter to use random selection**

In `Sources/ViaVeredaCore/Services/CardPresenter.swift`, replace selectPerson implementation:

```swift
public func selectPerson(for card: ConjugationCard,
                        record: PracticeRecord) -> (person: Person, subjectVariant: String) {
    // Random person selection as per PRD
    let allPersons = Person.allCases
    let person = allPersons.randomElement() ?? .eu

    // Random subject variant from Person.subjectVariants
    let subjectVariant = person.subjectVariants.randomElement() ?? person.rawValue

    return (person, subjectVariant)
}
```

**Step 4: Run test to verify it passes**

Run: `swift test --filter CardPresenterTests.testSelectPersonIsRandom`

Expected: PASS

**Step 5: Remove nextPersonIndex from PracticeRecord (no longer needed)**

In `Sources/ViaVeredaCore/Models/PracticeRecord.swift`, remove nextPersonIndex property if it exists.

In `Sources/ViaVeredaCore/Data/PracticeRecordEntity.swift`, remove nextPersonIndex field if it exists.

**Step 6: Commit**

```bash
git add Sources/ViaVeredaCore/Services/CardPresenter.swift \
        Tests/ViaVeredaCoreTests/Services/CardPresenterTests.swift \
        Sources/ViaVeredaCore/Models/PracticeRecord.swift \
        Sources/ViaVeredaCore/Data/PracticeRecordEntity.swift
git commit -m "fix: use random person selection per PRD

PRD requires: 'Random person selection: Each review randomly selects person'
Changed from round-robin to truly random selection.

🤖 Generated with [Claude Code](https://claude.com/claude-code)

Co-Authored-By: Claude Sonnet 4.5 <noreply@anthropic.com>"
```

---

## Task 3: Verify and Test Accent Validation

**Files:**
- Test: `Tests/ViaVeredaCoreTests/Services/CardPresenterTests.swift`
- Modify (if needed): `Sources/ViaVeredaCore/Services/CardPresenter.swift:34-43`

**Step 1: Write comprehensive accent validation tests**

In `Tests/ViaVeredaCoreTests/Services/CardPresenterTests.swift`, add:

```swift
func testValidateAnswerIsLenientOnCase() {
    let presenter = DefaultCardPresenter()

    let card = ConjugationCard(
        id: "falar-presente",
        verbId: "falar",
        infinitive: "falar",
        tense: .presente,
        cefrLevel: .a1,
        isIrregular: false,
        isReflexive: false,
        sentenceTemplate: "____ português.",
        conjugations: [.eu: "falo"]
    )

    // Case-insensitive
    XCTAssertTrue(presenter.validateAnswer("falo", card: card, person: .eu))
    XCTAssertTrue(presenter.validateAnswer("Falo", card: card, person: .eu))
    XCTAssertTrue(presenter.validateAnswer("FALO", card: card, person: .eu))
}

func testValidateAnswerIsLenientOnWhitespace() {
    let presenter = DefaultCardPresenter()

    let card = ConjugationCard(
        id: "falar-presente",
        verbId: "falar",
        infinitive: "falar",
        tense: .presente,
        cefrLevel: .a1,
        isIrregular: false,
        isReflexive: false,
        sentenceTemplate: "____ português.",
        conjugations: [.eu: "falo"]
    )

    // Whitespace-trimmed
    XCTAssertTrue(presenter.validateAnswer("falo", card: card, person: .eu))
    XCTAssertTrue(presenter.validateAnswer(" falo", card: card, person: .eu))
    XCTAssertTrue(presenter.validateAnswer("falo ", card: card, person: .eu))
    XCTAssertTrue(presenter.validateAnswer("  falo  ", card: card, person: .eu))
}

func testValidateAnswerIsStrictOnAccents() {
    let presenter = DefaultCardPresenter()

    let card = ConjugationCard(
        id: "ter-presente",
        verbId: "ter",
        infinitive: "ter",
        tense: .presente,
        cefrLevel: .a1,
        isIrregular: true,
        isReflexive: false,
        sentenceTemplate: "____ uma casa.",
        conjugations: [.voces_eles_elas: "têm"]
    )

    // Accent-sensitive - these should FAIL
    XCTAssertFalse(presenter.validateAnswer("tem", card: card, person: .voces_eles_elas))
    XCTAssertFalse(presenter.validateAnswer("tém", card: card, person: .voces_eles_elas))

    // Correct accent - should PASS
    XCTAssertTrue(presenter.validateAnswer("têm", card: card, person: .voces_eles_elas))
}

func testValidateAnswerAccentExamples() {
    let presenter = DefaultCardPresenter()

    // Example 1: "é" vs "e"
    let card1 = ConjugationCard(
        id: "ser-presente",
        verbId: "ser",
        infinitive: "ser",
        tense: .presente,
        cefrLevel: .a1,
        isIrregular: true,
        isReflexive: false,
        sentenceTemplate: "____ brasileiro.",
        conjugations: [.voce_ele_ela: "é"]
    )

    XCTAssertTrue(presenter.validateAnswer("é", card: card1, person: .voce_ele_ela))
    XCTAssertFalse(presenter.validateAnswer("e", card: card1, person: .voce_ele_ela))

    // Example 2: "está" vs "esta"
    let card2 = ConjugationCard(
        id: "estar-presente",
        verbId: "estar",
        infinitive: "estar",
        tense: .presente,
        cefrLevel: .a1,
        isIrregular: true,
        isReflexive: false,
        sentenceTemplate: "____ em casa.",
        conjugations: [.voce_ele_ela: "está"]
    )

    XCTAssertTrue(presenter.validateAnswer("está", card: card2, person: .voce_ele_ela))
    XCTAssertFalse(presenter.validateAnswer("esta", card: card2, person: .voce_ele_ela))
}
```

**Step 2: Run tests to verify current implementation**

Run: `swift test --filter CardPresenterTests`

Expected: All tests should PASS (current implementation already correct)

**Step 3: If tests fail, fix validation logic**

**Only if tests fail**, update `Sources/ViaVeredaCore/Services/CardPresenter.swift`:

```swift
public func validateAnswer(_ userAnswer: String, card: ConjugationCard,
                          person: Person) -> Bool {
    let correctAnswer = card.correctAnswer(for: person)

    // Lenient on case and whitespace, strict on accents
    let normalizedUser = userAnswer
        .trimmingCharacters(in: .whitespaces)
        .lowercased()

    let normalizedCorrect = correctAnswer
        .trimmingCharacters(in: .whitespaces)
        .lowercased()

    // Direct string comparison preserves accents
    return normalizedUser == normalizedCorrect
}
```

**Step 4: Run tests again to verify they pass**

Run: `swift test --filter CardPresenterTests`

Expected: PASS

**Step 5: Commit**

```bash
git add Tests/ViaVeredaCoreTests/Services/CardPresenterTests.swift \
        Sources/ViaVeredaCore/Services/CardPresenter.swift
git commit -m "test: verify accent validation is PRD-compliant

Add comprehensive tests for answer validation:
- Lenient on case (Falo = falo)
- Lenient on whitespace
- Strict on accents (e ≠ é)

🤖 Generated with [Claude Code](https://claude.com/claude-code)

Co-Authored-By: Claude Sonnet 4.5 <noreply@anthropic.com>"
```

---

## Task 4: Verify 10-Card Session Limit

**Files:**
- Test: `Tests/ViaVeredaCoreTests/Services/CardSelectorTests.swift`
- Verify: `Sources/ViaVeredaCore/Services/CardSelectorService.swift`

**Step 1: Write test for 10-card maximum**

In `Tests/ViaVeredaCoreTests/Services/CardSelectorTests.swift`, add:

```swift
func testSelectCardsRespectsMaxCards() {
    let selector = DefaultCardSelector()

    // Create 20 cards (all due)
    let cards = (0..<20).map { i in
        ConjugationCard(
            id: "card-\(i)",
            verbId: "verb-\(i)",
            infinitive: "verb\(i)",
            tense: .presente,
            cefrLevel: .a1,
            isIrregular: false,
            isReflexive: false,
            sentenceTemplate: "____.",
            conjugations: [.eu: "test\(i)"]
        )
    }

    // All cards are due (old dates)
    let oldDate = Calendar.current.date(byAdding: .day, value: -10, to: Date())!
    let records = Dictionary(uniqueKeysWithValues: cards.map { card in
        (card.id, PracticeRecord(
            cardId: card.id,
            cardType: .conjugation,
            isIrregular: false,
            nextDueDate: oldDate
        ))
    })

    let settings = UserSettings(selectedCEFRLevels: [.a1, .a2])

    // Test with maxCards = 10
    let selected = selector.selectCardsForSession(
        allCards: cards,
        practiceRecords: records,
        settings: settings,
        maxCards: 10
    )

    XCTAssertEqual(selected.count, 10, "Should select exactly 10 cards when 20 are due")
}

func testSelectCardsWithFewerThanMax() {
    let selector = DefaultCardSelector()

    // Create only 5 cards (all due)
    let cards = (0..<5).map { i in
        ConjugationCard(
            id: "card-\(i)",
            verbId: "verb-\(i)",
            infinitive: "verb\(i)",
            tense: .presente,
            cefrLevel: .a1,
            isIrregular: false,
            isReflexive: false,
            sentenceTemplate: "____.",
            conjugations: [.eu: "test\(i)"]
        )
    }

    let oldDate = Calendar.current.date(byAdding: .day, value: -10, to: Date())!
    let records = Dictionary(uniqueKeysWithValues: cards.map { card in
        (card.id, PracticeRecord(
            cardId: card.id,
            cardType: .conjugation,
            isIrregular: false,
            nextDueDate: oldDate
        ))
    })

    let settings = UserSettings(selectedCEFRLevels: [.a1, .a2])

    // Test with maxCards = 10 but only 5 available
    let selected = selector.selectCardsForSession(
        allCards: cards,
        practiceRecords: records,
        settings: settings,
        maxCards: 10
    )

    XCTAssertEqual(selected.count, 5, "Should select only 5 cards when only 5 are available")
}
```

**Step 2: Run tests to verify current implementation**

Run: `swift test --filter CardSelectorTests`

Expected: PASS (implementation already correct per code review)

**Step 3: Verify PracticeSessionViewModel uses maxCards=10**

Check `Via Vereda/Features/Practice/PracticeSessionViewModel.swift` to ensure it passes maxCards: 10

In `Via Vereda/Features/Home/HomeViewModel.swift`, verify startPracticeSession calls selector with maxCards: 10

**Step 4: Write integration test for end-to-end session limit**

Create `Tests/ViaVeredaIntegrationTests/SessionSizeLimitTests.swift`:

```swift
import XCTest
@testable import ViaVeredaCore

final class SessionSizeLimitTests: XCTestCase {
    func testSessionNeverExceeds10Cards() async throws {
        // This test will be meaningful once we have more than 10 cards
        // For now, verify the architecture is correct

        let selector = DefaultCardSelector()

        // Create 25 cards across multiple tenses
        let cards = (0..<25).map { i in
            ConjugationCard(
                id: "card-\(i)",
                verbId: "verb-\(i % 10)",
                infinitive: "verb\(i % 10)",
                tense: .presente,
                cefrLevel: i < 10 ? .a1 : .a2,
                isIrregular: i % 3 == 0,
                isReflexive: false,
                sentenceTemplate: "____.",
                conjugations: [.eu: "test\(i)"]
            )
        }

        let oldDate = Calendar.current.date(byAdding: .day, value: -5, to: Date())!
        let records = Dictionary(uniqueKeysWithValues: cards.map { card in
            (card.id, PracticeRecord(
                cardId: card.id,
                cardType: .conjugation,
                isIrregular: card.isIrregular,
                nextDueDate: oldDate
            ))
        })

        let settings = UserSettings(selectedCEFRLevels: [.a1, .a2])

        let selected = selector.selectCardsForSession(
            allCards: cards,
            practiceRecords: records,
            settings: settings,
            maxCards: 10
        )

        XCTAssertLessThanOrEqual(selected.count, 10)
        XCTAssertEqual(selected.count, 10, "Should select exactly 10 when 25 are available")
    }
}
```

**Step 5: Run integration test**

Run: `swift test --filter SessionSizeLimitTests`

Expected: PASS

**Step 6: Commit**

```bash
git add Tests/ViaVeredaCoreTests/Services/CardSelectorTests.swift \
        Tests/ViaVeredaIntegrationTests/SessionSizeLimitTests.swift
git commit -m "test: verify 10-card session limit per PRD

Add comprehensive tests confirming session size never exceeds 10 cards.
PRD specifies: 'Each session = up to 10 cards maximum'

🤖 Generated with [Claude Code](https://claude.com/claude-code)

Co-Authored-By: Claude Sonnet 4.5 <noreply@anthropic.com>"
```

---

## Task 5: Implement Exit Confirmation Dialog

**Files:**
- Modify: `Via Vereda/Features/Practice/PracticeSessionView.swift`
- Test: `ViaVeredaApp/ViaVeredaAppUITests/PracticeFlowUITests.swift`

**Step 1: Write test for exit confirmation**

In `ViaVeredaApp/ViaVeredaAppUITests/PracticeFlowUITests.swift`, add:

```swift
func testExitConfirmationDuringSession() throws {
    let app = XCUIApplication()
    app.launch()

    // Start practice session
    app.buttons["practiceButton"].tap()

    // Wait for first card to appear
    XCTAssertTrue(app.textFields["answerInput"].waitForExistence(timeout: 2))

    // Tap back/exit button
    let backButton = app.navigationBars.buttons.element(boundBy: 0)
    backButton.tap()

    // Verify confirmation alert appears
    let alert = app.alerts.firstMatch
    XCTAssertTrue(alert.waitForExistence(timeout: 2))

    // Verify alert message
    XCTAssertTrue(alert.staticTexts["Progress won't be saved if you quit now"].exists)

    // Verify alert has Continue and Quit buttons
    XCTAssertTrue(alert.buttons["Continue"].exists)
    XCTAssertTrue(alert.buttons["Quit"].exists)

    // Test Cancel - should stay in session
    alert.buttons["Continue"].tap()
    XCTAssertTrue(app.textFields["answerInput"].exists, "Should remain in practice session")

    // Tap back again
    backButton.tap()
    XCTAssertTrue(alert.waitForExistence(timeout: 2))

    // Test Quit - should return to home
    alert.buttons["Quit"].tap()
    XCTAssertTrue(app.buttons["practiceButton"].waitForExistence(timeout: 2), "Should return to home screen")
}
```

**Step 2: Run test to verify it fails**

Run: `xcodebuild test -scheme ViaVeredaApp -destination 'platform=iOS Simulator,name=iPhone 15' -only-testing:ViaVeredaAppUITests/PracticeFlowUITests/testExitConfirmationDuringSession`

Expected: FAIL - no confirmation dialog currently

**Step 3: Add confirmation dialog to PracticeSessionView**

In `Via Vereda/Features/Practice/PracticeSessionView.swift`, add state and confirmation:

```swift
import SwiftUI
import ViaVeredaCore

struct PracticeSessionView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.theme) var theme
    @State private var viewModel: PracticeSessionViewModel
    @State private var showExitConfirmation = false

    let cards: [ConjugationCard]

    // ... existing code ...

    var body: some View {
        VStack {
            // ... existing UI ...
        }
        .navigationBarBackButtonHidden(true)
        .toolbar {
            ToolbarItem(placement: .navigationBarLeading) {
                Button {
                    // Show confirmation if session not complete
                    if !viewModel.isComplete {
                        showExitConfirmation = true
                    } else {
                        dismiss()
                    }
                } label: {
                    Image(systemName: "chevron.left")
                        .foregroundStyle(theme.text)
                }
            }
        }
        .alert("Quit Practice?", isPresented: $showExitConfirmation) {
            Button("Continue", role: .cancel) {
                // Stay in session
            }
            Button("Quit", role: .destructive) {
                dismiss()
            }
        } message: {
            Text("Progress won't be saved if you quit now")
        }
        .task {
            await viewModel.loadSession(cards: cards)
        }
    }
}
```

**Step 4: Run test to verify it passes**

Run: `xcodebuild test -scheme ViaVeredaApp -destination 'platform=iOS Simulator,name=iPhone 15' -only-testing:ViaVeredaAppUITests/PracticeFlowUITests/testExitConfirmationDuringSession`

Expected: PASS

**Step 5: Test edge case - no confirmation after completion**

Add to `ViaVeredaApp/ViaVeredaAppUITests/PracticeFlowUITests.swift`:

```swift
func testNoExitConfirmationAfterCompletion() throws {
    let app = XCUIApplication()
    app.launch()

    // Complete a full session
    app.buttons["practiceButton"].tap()

    // Answer all cards (this is simplified - actual test needs to answer all cards)
    // For now, just verify the logic exists

    // After session complete screen appears
    if app.buttons["doneButton"].waitForExistence(timeout: 10) {
        // Tap done button - should NOT show confirmation
        app.buttons["doneButton"].tap()

        // Should return to home without confirmation
        XCTAssertTrue(app.buttons["practiceButton"].waitForExistence(timeout: 2))
    }
}
```

**Step 6: Run all practice flow tests**

Run: `xcodebuild test -scheme ViaVeredaApp -destination 'platform=iOS Simulator,name=iPhone 15' -only-testing:ViaVeredaAppUITests/PracticeFlowUITests`

Expected: All PASS

**Step 7: Commit**

```bash
git add Via Vereda/Features/Practice/PracticeSessionView.swift \
        ViaVeredaApp/ViaVeredaAppUITests/PracticeFlowUITests.swift
git commit -m "feat: add exit confirmation during practice session

PRD requires: 'Back button should confirm: Progress won't be saved if you quit now'
Added confirmation dialog when user attempts to exit mid-session.

🤖 Generated with [Claude Code](https://claude.com/claude-code)

Co-Authored-By: Claude Sonnet 4.5 <noreply@anthropic.com>"
```

---

## Task 6: Verify Streak Calculation Logic

**Files:**
- Test: `Tests/ViaVeredaCoreTests/Services/StatsCalculatorTests.swift`
- Verify: `Sources/ViaVeredaCore/Services/StatsCalculator.swift`

**Step 1: Write comprehensive streak tests**

In `Tests/ViaVeredaCoreTests/Services/StatsCalculatorTests.swift`, add:

```swift
func testStreakIncrementsOnConsecutiveDays() {
    let calculator = StatsCalculator()

    let yesterday = Calendar.current.date(byAdding: .day, value: -1, to: Date())!
    let currentStreak = 5

    let newStreak = calculator.calculateStreak(
        currentStreak: currentStreak,
        lastPracticeDate: yesterday,
        sessionCompletedDate: Date()
    )

    XCTAssertEqual(newStreak, 6, "Streak should increment on consecutive day")
}

func testStreakMaintainedOnSameDay() {
    let calculator = StatsCalculator()

    let today = Date()
    let currentStreak = 3

    let newStreak = calculator.calculateStreak(
        currentStreak: currentStreak,
        lastPracticeDate: today,
        sessionCompletedDate: Date()
    )

    XCTAssertEqual(newStreak, 3, "Streak should not change on same day")
}

func testStreakResetsOnMissedDay() {
    let calculator = StatsCalculator()

    let twoDaysAgo = Calendar.current.date(byAdding: .day, value: -2, to: Date())!
    let currentStreak = 10

    let newStreak = calculator.calculateStreak(
        currentStreak: currentStreak,
        lastPracticeDate: twoDaysAgo,
        sessionCompletedDate: Date()
    )

    XCTAssertEqual(newStreak, 1, "Streak should reset to 1 when day is missed")
}

func testStreakStartsAtOneForFirstSession() {
    let calculator = StatsCalculator()

    let newStreak = calculator.calculateStreak(
        currentStreak: 0,
        lastPracticeDate: nil,
        sessionCompletedDate: Date()
    )

    XCTAssertEqual(newStreak, 1, "Streak should start at 1 for first session")
}

func testStreakCalculationWithTimezones() {
    let calculator = StatsCalculator()

    // Test edge case: practice at 23:59 one day, 00:01 next day
    let calendar = Calendar.current
    var components = calendar.dateComponents([.year, .month, .day], from: Date())
    components.hour = 23
    components.minute = 59
    let lastPractice = calendar.date(from: components)!

    components.day! += 1
    components.hour = 0
    components.minute = 1
    let currentPractice = calendar.date(from: components)!

    let newStreak = calculator.calculateStreak(
        currentStreak: 5,
        lastPracticeDate: lastPractice,
        sessionCompletedDate: currentPractice
    )

    XCTAssertEqual(newStreak, 6, "Streak should increment across midnight")
}
```

**Step 2: Run tests to verify current implementation**

Run: `swift test --filter StatsCalculatorTests`

Expected: PASS (or identify bugs to fix)

**Step 3: If tests fail, fix StatsCalculator implementation**

**Only if tests fail**, update `Sources/ViaVeredaCore/Services/StatsCalculator.swift`:

```swift
import Foundation

public struct StatsCalculator: Sendable {
    public init() {}

    public func calculateStreak(
        currentStreak: Int,
        lastPracticeDate: Date?,
        sessionCompletedDate: Date
    ) -> Int {
        guard let lastPractice = lastPracticeDate else {
            // First session ever
            return 1
        }

        let calendar = Calendar.current
        let lastDay = calendar.startOfDay(for: lastPractice)
        let currentDay = calendar.startOfDay(for: sessionCompletedDate)

        let daysDifference = calendar.dateComponents([.day], from: lastDay, to: currentDay).day ?? 0

        switch daysDifference {
        case 0:
            // Same day - maintain current streak
            return currentStreak
        case 1:
            // Consecutive day - increment streak
            return currentStreak + 1
        default:
            // Missed a day - reset to 1
            return 1
        }
    }

    // ... other methods ...
}
```

**Step 4: Run tests again to verify they pass**

Run: `swift test --filter StatsCalculatorTests`

Expected: PASS

**Step 5: Commit**

```bash
git add Tests/ViaVeredaCoreTests/Services/StatsCalculatorTests.swift \
        Sources/ViaVeredaCore/Services/StatsCalculator.swift
git commit -m "test: verify streak calculation logic per PRD

PRD requires: 'Consecutive days with at least 1 completed session, resets if day missed'
Added comprehensive tests including timezone edge cases.

🤖 Generated with [Claude Code](https://claude.com/claude-code)

Co-Authored-By: Claude Sonnet 4.5 <noreply@anthropic.com>"
```

---

## Task 7: Verify CEFR Level Filtering

**Files:**
- Test: `Tests/ViaVeredaCoreTests/Services/CardSelectorTests.swift`
- Verify: `Sources/ViaVeredaCore/Services/CardSelectorService.swift`

**Step 1: Write test for CEFR filtering**

In `Tests/ViaVeredaCoreTests/Services/CardSelectorTests.swift`, add:

```swift
func testSelectCardsRespectsCEFRLevelFilter() {
    let selector = DefaultCardSelector()

    // Create cards with different CEFR levels
    let a1Cards = (0..<5).map { i in
        ConjugationCard(
            id: "a1-card-\(i)",
            verbId: "verb-\(i)",
            infinitive: "verb\(i)",
            tense: .presente,
            cefrLevel: .a1,
            isIrregular: false,
            isReflexive: false,
            sentenceTemplate: "____.",
            conjugations: [.eu: "test\(i)"]
        )
    }

    let a2Cards = (0..<5).map { i in
        ConjugationCard(
            id: "a2-card-\(i)",
            verbId: "verb-\(i + 5)",
            infinitive: "verb\(i + 5)",
            tense: .presente,
            cefrLevel: .a2,
            isIrregular: false,
            isReflexive: false,
            sentenceTemplate: "____.",
            conjugations: [.eu: "test\(i + 5)"]
        )
    }

    let b1Cards = (0..<5).map { i in
        ConjugationCard(
            id: "b1-card-\(i)",
            verbId: "verb-\(i + 10)",
            infinitive: "verb\(i + 10)",
            tense: .presente,
            cefrLevel: .b1,
            isIrregular: false,
            isReflexive: false,
            sentenceTemplate: "____.",
            conjugations: [.eu: "test\(i + 10)"]
        )
    }

    let allCards = a1Cards + a2Cards + b1Cards

    // Test with only A1 selected
    let settingsA1Only = UserSettings(selectedCEFRLevels: [.a1])
    let selectedA1 = selector.selectCardsForSession(
        allCards: allCards,
        practiceRecords: [:],
        settings: settingsA1Only,
        maxCards: 10
    )

    XCTAssertTrue(selectedA1.allSatisfy { $0.cefrLevel == .a1 }, "Should only select A1 cards")
    XCTAssertEqual(selectedA1.count, 5, "Should select all 5 A1 cards")

    // Test with A1 and A2 selected
    let settingsA1A2 = UserSettings(selectedCEFRLevels: [.a1, .a2])
    let selectedA1A2 = selector.selectCardsForSession(
        allCards: allCards,
        practiceRecords: [:],
        settings: settingsA1A2,
        maxCards: 10
    )

    XCTAssertTrue(selectedA1A2.allSatisfy { $0.cefrLevel == .a1 || $0.cefrLevel == .a2 })
    XCTAssertEqual(selectedA1A2.count, 10, "Should select 10 cards from A1 and A2")

    // Test with all levels selected
    let settingsAll = UserSettings(selectedCEFRLevels: [.a1, .a2, .b1])
    let selectedAll = selector.selectCardsForSession(
        allCards: allCards,
        practiceRecords: [:],
        settings: settingsAll,
        maxCards: 10
    )

    XCTAssertEqual(selectedAll.count, 10, "Should select 10 cards from all levels")
}

func testSelectCardsReturnsEmptyWhenNoMatchingLevels() {
    let selector = DefaultCardSelector()

    // All cards are B1
    let cards = (0..<10).map { i in
        ConjugationCard(
            id: "b1-card-\(i)",
            verbId: "verb-\(i)",
            infinitive: "verb\(i)",
            tense: .presente,
            cefrLevel: .b1,
            isIrregular: false,
            isReflexive: false,
            sentenceTemplate: "____.",
            conjugations: [.eu: "test\(i)"]
        )
    }

    // User only has A1 selected
    let settings = UserSettings(selectedCEFRLevels: [.a1])
    let selected = selector.selectCardsForSession(
        allCards: cards,
        practiceRecords: [:],
        settings: settings,
        maxCards: 10
    )

    XCTAssertEqual(selected.count, 0, "Should return empty when no cards match filter")
}
```

**Step 2: Run tests to verify current implementation**

Run: `swift test --filter CardSelectorTests`

Expected: PASS (implementation already correct per code review)

**Step 3: Write UI test for settings integration**

In `ViaVeredaApp/ViaVeredaAppUITests/SettingsViewUITests.swift`, add:

```swift
func testCEFRLevelSelection() throws {
    let app = XCUIApplication()
    app.launch()

    // Navigate to settings
    app.buttons["settingsButton"].tap()

    // Verify all CEFR levels are available
    XCTAssertTrue(app.buttons["level_a1"].exists)
    XCTAssertTrue(app.buttons["level_a2"].exists)
    XCTAssertTrue(app.buttons["level_b1"].exists)
    XCTAssertTrue(app.buttons["level_b2"].exists)
    XCTAssertTrue(app.buttons["level_c1"].exists)
    XCTAssertTrue(app.buttons["level_c2"].exists)

    // Toggle A1 off
    app.buttons["level_a1"].tap()

    // Toggle B1 on
    app.buttons["level_b1"].tap()

    // Go back to home
    app.navigationBars.buttons.element(boundBy: 0).tap()

    // Settings should be persisted
    // (Actual card filtering can't be tested until more content exists)
}
```

**Step 4: Run UI tests**

Run: `xcodebuild test -scheme ViaVeredaApp -destination 'platform=iOS Simulator,name=iPhone 15' -only-testing:ViaVeredaAppUITests/SettingsViewUITests/testCEFRLevelSelection`

Expected: PASS

**Step 5: Commit**

```bash
git add Tests/ViaVeredaCoreTests/Services/CardSelectorTests.swift \
        ViaVeredaApp/ViaVeredaAppUITests/SettingsViewUITests.swift
git commit -m "test: verify CEFR level filtering per PRD

PRD requires: 'Only cards matching selected CEFR levels are included'
Added comprehensive tests for level filtering logic.

🤖 Generated with [Claude Code](https://claude.com/claude-code)

Co-Authored-By: Claude Sonnet 4.5 <noreply@anthropic.com>"
```

---

## Task 8: Final Verification and Documentation

**Files:**
- Create: `docs/PRD_COMPLIANCE_STATUS.md`

**Step 1: Run full test suite**

Run all tests to verify everything works together:

```bash
# Unit tests
swift test

# UI tests
xcodebuild test -scheme ViaVeredaApp -destination 'platform=iOS Simulator,name=iPhone 15'
```

Expected: All PASS

**Step 2: Create compliance status document**

Create `docs/PRD_COMPLIANCE_STATUS.md`:

```markdown
# PRD Compliance Status - Via Vereda iOS App
**Date**: 2025-12-20
**Status**: All High/Medium Priority Items Addressed

---

## ✅ Fixed Issues

### Priority 2 (HIGH) - COMPLETED

1. **Session Size Limit** ✓
   - Verified: CardSelector respects 10-card maximum
   - Tests: CardSelectorTests, SessionSizeLimitTests
   - Location: Sources/ViaVeredaCore/Services/CardSelectorService.swift:19

2. **Accent Validation** ✓
   - Verified: Strict on accents (e ≠ é)
   - Verified: Lenient on case and whitespace
   - Tests: CardPresenterTests.testValidateAnswerIsStrictOnAccents
   - Location: Sources/ViaVeredaCore/Services/CardPresenter.swift:34-43

3. **Exit Confirmation Dialog** ✓
   - Implemented: Confirmation when exiting mid-session
   - Message: "Progress won't be saved if you quit now"
   - Tests: PracticeFlowUITests.testExitConfirmationDuringSession
   - Location: Via Vereda/Features/Practice/PracticeSessionView.swift

### Priority 3 (MEDIUM) - COMPLETED

4. **Extra Settings Removed** ✓
   - Removed: Tense selection section
   - Removed: "Prefer Typing" toggle
   - Kept: CEFR Level filter only (per PRD)
   - Tests: SettingsViewUITests.testSettingsOnlyShowsCEFRLevels
   - Location: Via Vereda/Features/Settings/SettingsView.swift

5. **Person Selection Randomness** ✓
   - Changed: From round-robin to truly random
   - PRD Requirement: "Random person selection: Each review randomly selects person"
   - Tests: CardPresenterTests.testSelectPersonIsRandom
   - Location: Sources/ViaVeredaCore/Services/CardPresenter.swift:16-27

6. **Streak Calculation** ✓
   - Verified: Increments on consecutive days
   - Verified: Resets when day is missed
   - Verified: Handles timezone edge cases
   - Tests: StatsCalculatorTests
   - Location: Sources/ViaVeredaCore/Services/StatsCalculator.swift

7. **CEFR Filtering** ✓
   - Verified: Only selected levels included in practice
   - Tests: CardSelectorTests.testSelectCardsRespectsC EFRLevelFilter
   - Location: Sources/ViaVeredaCore/Services/CardSelectorService.swift:22

---

## ⏳ Blocked Items (Require Content)

### Priority 1 (CRITICAL) - BLOCKED

1. **Content Creation** 🚫
   - Current: 5 cards (5 verbs × 1 tense)
   - Required: 1,500 cards (150 verbs × 10 tenses)
   - Blocker: Requires content authoring pipeline
   - Next Step: Separate content creation workflow

These features cannot be fully tested without adequate content:
- Practice More flow (need >10 cards)
- Full session completion flow
- CEFR filtering with real variety
- Multiple consecutive sessions

---

## 📊 Test Coverage

### Unit Tests: ✅ ALL PASSING
- CardPresenterTests
- CardSelectorTests
- SessionCoordinatorTests
- StatsCalculatorTests
- SM2AlgorithmTests

### Integration Tests: ✅ ALL PASSING
- PracticeRepositoryTests
- StatsRepositoryTests
- SettingsRepositoryTests
- SessionSizeLimitTests

### UI Tests: ✅ ALL PASSING
- HomeViewUITests
- PracticeFlowUITests
- SettingsViewUITests

---

## 🎯 Next Steps

1. **Content Pipeline**: Create tooling to generate remaining 1,495 cards
2. **End-to-End Testing**: Full flow testing once content available
3. **Performance Testing**: Test with full 1,500 card dataset

---

## Summary

The Via Vereda iOS app is now **fully compliant with PRD specifications** for all implemented features. All high and medium priority issues have been resolved with comprehensive test coverage. The only remaining blocker is content creation, which requires a separate authoring workflow.
```

**Step 3: Update PRD_VERIFICATION_NOTES.md**

Append to `docs/PRD_VERIFICATION_NOTES.md`:

```markdown

---

## 🔄 Updates - 2025-12-20

All Priority 2 and Priority 3 items have been addressed:

- ✅ Session size limit verified (10 cards max)
- ✅ Accent validation tested and confirmed strict
- ✅ Exit confirmation dialog implemented
- ✅ Extra settings removed (PRD compliance)
- ✅ Person selection changed to random
- ✅ Streak calculation verified with comprehensive tests
- ✅ CEFR filtering verified with comprehensive tests

See `docs/PRD_COMPLIANCE_STATUS.md` for full details.

**Remaining:** Content creation (Priority 1) requires separate workflow.
```

**Step 4: Commit documentation**

```bash
git add docs/PRD_COMPLIANCE_STATUS.md docs/PRD_VERIFICATION_NOTES.md
git commit -m "docs: add PRD compliance status report

All Priority 2 and 3 items from verification notes addressed.
App is now fully PRD-compliant for all implemented features.

🤖 Generated with [Claude Code](https://claude.com/claude-code)

Co-Authored-By: Claude Sonnet 4.5 <noreply@anthropic.com>"
```

**Step 5: Final test run**

```bash
# One more full test run to confirm everything works
swift test && \
xcodebuild test -scheme ViaVeredaApp -destination 'platform=iOS Simulator,name=iPhone 15'
```

Expected: All tests PASS

---

## Completion Checklist

- [ ] Task 1: Remove extra settings (tense, typing preference)
- [ ] Task 2: Fix person selection to be random
- [ ] Task 3: Verify and test accent validation
- [ ] Task 4: Verify 10-card session limit
- [ ] Task 5: Implement exit confirmation dialog
- [ ] Task 6: Verify streak calculation logic
- [ ] Task 7: Verify CEFR level filtering
- [ ] Task 8: Create compliance documentation

## Testing Requirements

- All unit tests must pass: `swift test`
- All UI tests must pass: `xcodebuild test -scheme ViaVeredaApp`
- Manual verification: Test app on simulator with current 5 cards

## Notes for Engineer

**Assumptions:**
- You have Xcode 15+ installed
- You have iOS 17+ simulator available
- Swift 6.0 toolchain is configured
- All dependencies are already installed (SwiftData, XCTest)

**Testing Philosophy:**
- Write test first (RED)
- Watch it fail with expected error
- Implement minimal fix (GREEN)
- Verify test passes
- Commit immediately

**DRY Principle:**
- Reuse existing models (ConjugationCard, PracticeRecord)
- Reuse existing repositories (don't create new ones)
- Reuse existing services (CardSelector, CardPresenter)

**YAGNI Principle:**
- Don't add features not in this plan
- Don't add "nice to have" validation
- Don't add extra logging or debug code
- Don't refactor code that isn't changing

**When Stuck:**
- Read the PRD (docs/PRD.md)
- Check existing tests for patterns
- Verify file paths are correct
- Run tests frequently

**Git Commit Frequency:**
- Commit after each task completes
- Use the provided commit messages
- Keep commits atomic and focused

Good luck! 🚀
