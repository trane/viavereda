# Via Vereda BR v1 Implementation Plan

> **For Claude:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan task-by-task.

**Goal:** Build a spaced repetition iOS app for learning Brazilian Portuguese verb conjugations.

**Architecture:** SwiftUI app with SwiftData persistence, SM-2 spaced repetition algorithm, generic card protocol with conjugation implementation. JSON data bundled in app, imported on first launch.

**Tech Stack:** Swift 6, SwiftUI, SwiftData, XCTest

---

## Phase 1: Project Setup

### Task 1.1: Create Xcode Project

**Files:**
- Create: `ViaVeredaApp.xcodeproj` (via Xcode CLI)
- Create: `Via Vereda/ViaVeredaApp.swift`
- Create: `Via Vereda/ContentView.swift`

**Step 1: Create the iOS app project**

Run:
```bash
cd /Users/andrewkuhnhausen/code/viavereda/.worktrees/v1-app
mkdir -p Via Vereda
```

Create `Via Vereda/ViaVeredaApp.swift`:
```swift
import SwiftUI
import SwiftData

@main
struct ViaVeredaApp: App {
    var body: some Scene {
        WindowGroup {
            ContentView()
        }
    }
}
```

Create `Via Vereda/ContentView.swift`:
```swift
import SwiftUI

struct ContentView: View {
    var body: some View {
        Text("Via Vereda BR")
    }
}

#Preview {
    ContentView()
}
```

**Step 2: Create Package.swift for Swift PM structure**

Create `Package.swift`:
```swift
// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Via Vereda",
    platforms: [
        .iOS(.v17),
        .macOS(.v14)
    ],
    products: [
        .library(name: "ViaVeredaCore", targets: ["ViaVeredaCore"]),
    ],
    targets: [
        .target(
            name: "ViaVeredaCore",
            path: "Sources/ViaVeredaCore"
        ),
        .testTarget(
            name: "ViaVeredaCoreTests",
            dependencies: ["ViaVeredaCore"],
            path: "Tests/ViaVeredaCoreTests"
        ),
    ]
)
```

**Step 3: Create directory structure**

Run:
```bash
mkdir -p Sources/ViaVeredaCore/{Models,SpacedRep,CardEngine,Data}
mkdir -p Tests/ViaVeredaCoreTests
mkdir -p Data/cards/conjugations
mkdir -p Via Vereda/Features/{Practice,Home,Settings,Progress}
mkdir -p Via Vereda/Design
mkdir -p Via Vereda/Localization/pt-BR.lproj
mkdir -p Via Vereda/Localization/en.lproj
```

**Step 4: Verify structure**

Run: `find . -type d | head -30`

**Step 5: Commit**

```bash
git add -A
git commit -m "chore: initialize project structure

- SwiftUI app entry point
- Swift Package for core logic
- Directory structure for features, data, localization"
```

---

## Phase 2: Core Models

### Task 2.1: CEFRLevel Enum

**Files:**
- Create: `Sources/ViaVeredaCore/Models/CEFRLevel.swift`
- Create: `Tests/ViaVeredaCoreTests/CEFRLevelTests.swift`

**Step 1: Write the failing test**

Create `Tests/ViaVeredaCoreTests/CEFRLevelTests.swift`:
```swift
import Testing
@testable import ViaVeredaCore

@Suite("CEFRLevel Tests")
struct CEFRLevelTests {

    @Test("All six levels exist")
    func allLevelsExist() {
        let levels: [CEFRLevel] = [.a1, .a2, .b1, .b2, .c1, .c2]
        #expect(levels.count == 6)
    }

    @Test("Levels are ordered correctly")
    func levelsAreOrdered() {
        #expect(CEFRLevel.a1 < CEFRLevel.a2)
        #expect(CEFRLevel.a2 < CEFRLevel.b1)
        #expect(CEFRLevel.b1 < CEFRLevel.b2)
        #expect(CEFRLevel.b2 < CEFRLevel.c1)
        #expect(CEFRLevel.c1 < CEFRLevel.c2)
    }

    @Test("Display names are correct")
    func displayNames() {
        #expect(CEFRLevel.a1.displayName == "A1")
        #expect(CEFRLevel.c2.displayName == "C2")
    }
}
```

**Step 2: Run test to verify it fails**

Run: `swift test --filter CEFRLevelTests`
Expected: FAIL - cannot find `CEFRLevel`

**Step 3: Write minimal implementation**

Create `Sources/ViaVeredaCore/Models/CEFRLevel.swift`:
```swift
import Foundation

public enum CEFRLevel: String, Codable, CaseIterable, Comparable, Sendable {
    case a1, a2, b1, b2, c1, c2

    public var displayName: String {
        rawValue.uppercased()
    }

    public static func < (lhs: CEFRLevel, rhs: CEFRLevel) -> Bool {
        let order: [CEFRLevel] = [.a1, .a2, .b1, .b2, .c1, .c2]
        guard let lhsIndex = order.firstIndex(of: lhs),
              let rhsIndex = order.firstIndex(of: rhs) else {
            return false
        }
        return lhsIndex < rhsIndex
    }
}
```

**Step 4: Run test to verify it passes**

Run: `swift test --filter CEFRLevelTests`
Expected: PASS

**Step 5: Commit**

```bash
git add -A
git commit -m "feat: add CEFRLevel enum

A1-C2 proficiency levels with ordering and display names"
```

---

### Task 2.2: Card Protocol

**Files:**
- Create: `Sources/ViaVeredaCore/CardEngine/Card.swift`
- Create: `Tests/ViaVeredaCoreTests/CardTests.swift`

**Step 1: Write the failing test**

Create `Tests/ViaVeredaCoreTests/CardTests.swift`:
```swift
import Testing
@testable import ViaVeredaCore

struct MockCard: Card {
    let id: String
    let cardType: CardType
    let cefrLevel: CEFRLevel
}

@Suite("Card Protocol Tests")
struct CardTests {

    @Test("Card has required properties")
    func cardProperties() {
        let card = MockCard(
            id: "test-001",
            cardType: .conjugation,
            cefrLevel: .a1
        )

        #expect(card.id == "test-001")
        #expect(card.cardType == .conjugation)
        #expect(card.cefrLevel == .a1)
    }

    @Test("CardType enum exists")
    func cardTypeExists() {
        let type = CardType.conjugation
        #expect(type.rawValue == "conjugation")
    }
}
```

**Step 2: Run test to verify it fails**

Run: `swift test --filter CardTests`
Expected: FAIL - cannot find `Card`

**Step 3: Write minimal implementation**

Create `Sources/ViaVeredaCore/CardEngine/Card.swift`:
```swift
import Foundation

public enum CardType: String, Codable, Sendable {
    case conjugation
}

public protocol Card: Identifiable, Sendable {
    var id: String { get }
    var cardType: CardType { get }
    var cefrLevel: CEFRLevel { get }
}
```

**Step 4: Run test to verify it passes**

Run: `swift test --filter CardTests`
Expected: PASS

**Step 5: Commit**

```bash
git add -A
git commit -m "feat: add Card protocol and CardType enum

Generic card abstraction for extensible content types"
```

---

### Task 2.3: ConjugationCard Model

**Files:**
- Create: `Sources/ViaVeredaCore/Models/ConjugationCard.swift`
- Create: `Tests/ViaVeredaCoreTests/ConjugationCardTests.swift`

**Step 1: Write the failing test**

Create `Tests/ViaVeredaCoreTests/ConjugationCardTests.swift`:
```swift
import Testing
@testable import ViaVeredaCore

@Suite("ConjugationCard Tests")
struct ConjugationCardTests {

    @Test("ConjugationCard conforms to Card protocol")
    func conformsToCard() {
        let card = ConjugationCard(
            id: "falar-presente-001",
            cefrLevel: .a1,
            sentence: "Eu ___ português.",
            translation: "I speak Portuguese.",
            tense: "presente",
            answer: "falo",
            infinitive: "falar"
        )

        #expect(card.cardType == .conjugation)
        #expect(card.cefrLevel == .a1)
    }

    @Test("ConjugationCard stores conjugation data")
    func storesConjugationData() {
        let card = ConjugationCard(
            id: "falar-presente-001",
            cefrLevel: .a1,
            sentence: "Eu ___ português.",
            translation: "I speak Portuguese.",
            tense: "presente",
            answer: "falo",
            infinitive: "falar"
        )

        #expect(card.sentence == "Eu ___ português.")
        #expect(card.translation == "I speak Portuguese.")
        #expect(card.tense == "presente")
        #expect(card.answer == "falo")
        #expect(card.infinitive == "falar")
    }

    @Test("ConjugationCard is Codable")
    func isCodable() throws {
        let card = ConjugationCard(
            id: "falar-presente-001",
            cefrLevel: .a1,
            sentence: "Eu ___ português.",
            translation: "I speak Portuguese.",
            tense: "presente",
            answer: "falo",
            infinitive: "falar"
        )

        let encoder = JSONEncoder()
        let data = try encoder.encode(card)

        let decoder = JSONDecoder()
        let decoded = try decoder.decode(ConjugationCard.self, from: data)

        #expect(decoded.id == card.id)
        #expect(decoded.answer == card.answer)
    }
}
```

**Step 2: Run test to verify it fails**

Run: `swift test --filter ConjugationCardTests`
Expected: FAIL - cannot find `ConjugationCard`

**Step 3: Write minimal implementation**

Create `Sources/ViaVeredaCore/Models/ConjugationCard.swift`:
```swift
import Foundation

public struct ConjugationCard: Card, Codable, Sendable, Equatable {
    public let id: String
    public let cefrLevel: CEFRLevel
    public let sentence: String
    public let translation: String
    public let tense: String
    public let answer: String
    public let infinitive: String

    public var cardType: CardType { .conjugation }

    public init(
        id: String,
        cefrLevel: CEFRLevel,
        sentence: String,
        translation: String,
        tense: String,
        answer: String,
        infinitive: String
    ) {
        self.id = id
        self.cefrLevel = cefrLevel
        self.sentence = sentence
        self.translation = translation
        self.tense = tense
        self.answer = answer
        self.infinitive = infinitive
    }
}
```

**Step 4: Run test to verify it passes**

Run: `swift test --filter ConjugationCardTests`
Expected: PASS

**Step 5: Commit**

```bash
git add -A
git commit -m "feat: add ConjugationCard model

Implements Card protocol with conjugation-specific fields"
```

---

### Task 2.4: PracticeRecord Model

**Files:**
- Create: `Sources/ViaVeredaCore/Models/PracticeRecord.swift`
- Create: `Tests/ViaVeredaCoreTests/PracticeRecordTests.swift`

**Step 1: Write the failing test**

Create `Tests/ViaVeredaCoreTests/PracticeRecordTests.swift`:
```swift
import Testing
import Foundation
@testable import ViaVeredaCore

@Suite("PracticeRecord Tests")
struct PracticeRecordTests {

    @Test("New record has default SM-2 values")
    func newRecordDefaults() {
        let record = PracticeRecord(cardId: "test-001", cardType: .conjugation)

        #expect(record.easeFactor == 2.5)
        #expect(record.interval == 0)
        #expect(record.repetitions == 0)
        #expect(record.nextDueDate == nil)
    }

    @Test("Record tracks card reference")
    func tracksCardReference() {
        let record = PracticeRecord(cardId: "falar-presente-001", cardType: .conjugation)

        #expect(record.cardId == "falar-presente-001")
        #expect(record.cardType == .conjugation)
    }

    @Test("isDue returns true when nextDueDate is nil")
    func isDueWhenNil() {
        let record = PracticeRecord(cardId: "test-001", cardType: .conjugation)
        #expect(record.isDue == true)
    }

    @Test("isDue returns true when nextDueDate is in the past")
    func isDueWhenPast() {
        var record = PracticeRecord(cardId: "test-001", cardType: .conjugation)
        record.nextDueDate = Date().addingTimeInterval(-86400) // yesterday
        #expect(record.isDue == true)
    }

    @Test("isDue returns false when nextDueDate is in the future")
    func notDueWhenFuture() {
        var record = PracticeRecord(cardId: "test-001", cardType: .conjugation)
        record.nextDueDate = Date().addingTimeInterval(86400) // tomorrow
        #expect(record.isDue == false)
    }
}
```

**Step 2: Run test to verify it fails**

Run: `swift test --filter PracticeRecordTests`
Expected: FAIL - cannot find `PracticeRecord`

**Step 3: Write minimal implementation**

Create `Sources/ViaVeredaCore/Models/PracticeRecord.swift`:
```swift
import Foundation

public struct PracticeRecord: Codable, Sendable, Identifiable, Equatable {
    public let id: String
    public let cardId: String
    public let cardType: CardType
    public var easeFactor: Double
    public var interval: Int
    public var repetitions: Int
    public var nextDueDate: Date?
    public var lastPracticedDate: Date?

    public var isDue: Bool {
        guard let dueDate = nextDueDate else { return true }
        return dueDate <= Date()
    }

    public init(cardId: String, cardType: CardType) {
        self.id = "\(cardType.rawValue)-\(cardId)"
        self.cardId = cardId
        self.cardType = cardType
        self.easeFactor = 2.5
        self.interval = 0
        self.repetitions = 0
        self.nextDueDate = nil
        self.lastPracticedDate = nil
    }
}
```

**Step 4: Run test to verify it passes**

Run: `swift test --filter PracticeRecordTests`
Expected: PASS

**Step 5: Commit**

```bash
git add -A
git commit -m "feat: add PracticeRecord model

SM-2 tracking fields: easeFactor, interval, repetitions, nextDueDate"
```

---

## Phase 3: Spaced Repetition Algorithm

### Task 3.1: SM-2 Algorithm - Correct Answer

**Files:**
- Create: `Sources/ViaVeredaCore/SpacedRep/SM2Algorithm.swift`
- Create: `Tests/ViaVeredaCoreTests/SM2AlgorithmTests.swift`

**Step 1: Write the failing test**

Create `Tests/ViaVeredaCoreTests/SM2AlgorithmTests.swift`:
```swift
import Testing
import Foundation
@testable import ViaVeredaCore

@Suite("SM2 Algorithm Tests")
struct SM2AlgorithmTests {

    @Test("First correct answer sets interval to 1 day")
    func firstCorrectAnswer() {
        var record = PracticeRecord(cardId: "test", cardType: .conjugation)

        SM2Algorithm.processAnswer(record: &record, correct: true)

        #expect(record.interval == 1)
        #expect(record.repetitions == 1)
        #expect(record.easeFactor >= 2.5)
    }

    @Test("Second correct answer sets interval to 6 days")
    func secondCorrectAnswer() {
        var record = PracticeRecord(cardId: "test", cardType: .conjugation)

        SM2Algorithm.processAnswer(record: &record, correct: true)
        SM2Algorithm.processAnswer(record: &record, correct: true)

        #expect(record.interval == 6)
        #expect(record.repetitions == 2)
    }

    @Test("Third correct answer uses ease factor")
    func thirdCorrectAnswer() {
        var record = PracticeRecord(cardId: "test", cardType: .conjugation)

        SM2Algorithm.processAnswer(record: &record, correct: true)
        SM2Algorithm.processAnswer(record: &record, correct: true)
        SM2Algorithm.processAnswer(record: &record, correct: true)

        // interval = 6 * 2.6 = 15.6, rounded to 16
        #expect(record.interval >= 15)
        #expect(record.repetitions == 3)
    }

    @Test("Correct answer increases ease factor")
    func correctIncreasesEase() {
        var record = PracticeRecord(cardId: "test", cardType: .conjugation)
        let initialEase = record.easeFactor

        SM2Algorithm.processAnswer(record: &record, correct: true)

        #expect(record.easeFactor > initialEase)
    }

    @Test("Next due date is set after correct answer")
    func setsDueDate() {
        var record = PracticeRecord(cardId: "test", cardType: .conjugation)

        SM2Algorithm.processAnswer(record: &record, correct: true)

        #expect(record.nextDueDate != nil)
        #expect(record.lastPracticedDate != nil)
    }
}
```

**Step 2: Run test to verify it fails**

Run: `swift test --filter SM2AlgorithmTests`
Expected: FAIL - cannot find `SM2Algorithm`

**Step 3: Write minimal implementation**

Create `Sources/ViaVeredaCore/SpacedRep/SM2Algorithm.swift`:
```swift
import Foundation

public enum SM2Algorithm {

    public static func processAnswer(record: inout PracticeRecord, correct: Bool) {
        let now = Date()
        record.lastPracticedDate = now

        if correct {
            processCorrectAnswer(record: &record, now: now)
        } else {
            processIncorrectAnswer(record: &record, now: now)
        }
    }

    private static func processCorrectAnswer(record: inout PracticeRecord, now: Date) {
        record.repetitions += 1

        // SM-2 interval calculation
        switch record.repetitions {
        case 1:
            record.interval = 1
        case 2:
            record.interval = 6
        default:
            record.interval = Int(round(Double(record.interval) * record.easeFactor))
        }

        // Increase ease factor (max of 0.1 increase per correct)
        record.easeFactor = min(record.easeFactor + 0.1, 3.0)

        // Set next due date
        record.nextDueDate = Calendar.current.date(
            byAdding: .day,
            value: record.interval,
            to: now
        )
    }

    private static func processIncorrectAnswer(record: inout PracticeRecord, now: Date) {
        // Reset to beginning
        record.repetitions = 0
        record.interval = 1

        // Decrease ease factor (minimum 1.3)
        record.easeFactor = max(record.easeFactor - 0.2, 1.3)

        // Due tomorrow
        record.nextDueDate = Calendar.current.date(
            byAdding: .day,
            value: 1,
            to: now
        )
    }
}
```

**Step 4: Run test to verify it passes**

Run: `swift test --filter SM2AlgorithmTests`
Expected: PASS

**Step 5: Commit**

```bash
git add -A
git commit -m "feat: add SM-2 spaced repetition algorithm

Correct answers increase interval and ease factor.
First rep: 1 day, second: 6 days, then interval * ease factor."
```

---

### Task 3.2: SM-2 Algorithm - Incorrect Answer

**Files:**
- Modify: `Tests/ViaVeredaCoreTests/SM2AlgorithmTests.swift`

**Step 1: Add failing tests for incorrect answers**

Append to `Tests/ViaVeredaCoreTests/SM2AlgorithmTests.swift`:
```swift
    @Test("Incorrect answer resets interval to 1")
    func incorrectResetsInterval() {
        var record = PracticeRecord(cardId: "test", cardType: .conjugation)

        // Build up some progress
        SM2Algorithm.processAnswer(record: &record, correct: true)
        SM2Algorithm.processAnswer(record: &record, correct: true)
        SM2Algorithm.processAnswer(record: &record, correct: true)

        let intervalBefore = record.interval
        #expect(intervalBefore > 1)

        // Miss it
        SM2Algorithm.processAnswer(record: &record, correct: false)

        #expect(record.interval == 1)
        #expect(record.repetitions == 0)
    }

    @Test("Incorrect answer decreases ease factor")
    func incorrectDecreasesEase() {
        var record = PracticeRecord(cardId: "test", cardType: .conjugation)

        SM2Algorithm.processAnswer(record: &record, correct: true)
        let easeBefore = record.easeFactor

        SM2Algorithm.processAnswer(record: &record, correct: false)

        #expect(record.easeFactor < easeBefore)
    }

    @Test("Ease factor never goes below 1.3")
    func easeFactorMinimum() {
        var record = PracticeRecord(cardId: "test", cardType: .conjugation)

        // Many incorrect answers
        for _ in 0..<20 {
            SM2Algorithm.processAnswer(record: &record, correct: false)
        }

        #expect(record.easeFactor >= 1.3)
    }

    @Test("Ease factor never goes above 3.0")
    func easeFactorMaximum() {
        var record = PracticeRecord(cardId: "test", cardType: .conjugation)

        // Many correct answers
        for _ in 0..<50 {
            SM2Algorithm.processAnswer(record: &record, correct: true)
        }

        #expect(record.easeFactor <= 3.0)
    }
```

**Step 2: Run tests to verify they pass**

Run: `swift test --filter SM2AlgorithmTests`
Expected: PASS (implementation already handles these cases)

**Step 3: Commit**

```bash
git add -A
git commit -m "test: add SM-2 incorrect answer and boundary tests"
```

---

## Phase 4: Card Selection Engine

### Task 4.1: CardSelector - Filter by CEFR Level

**Files:**
- Create: `Sources/ViaVeredaCore/CardEngine/CardSelector.swift`
- Create: `Tests/ViaVeredaCoreTests/CardSelectorTests.swift`

**Step 1: Write the failing test**

Create `Tests/ViaVeredaCoreTests/CardSelectorTests.swift`:
```swift
import Testing
import Foundation
@testable import ViaVeredaCore

@Suite("CardSelector Tests")
struct CardSelectorTests {

    let testCards: [ConjugationCard] = [
        ConjugationCard(id: "a1-1", cefrLevel: .a1, sentence: "Eu ___", translation: "I", tense: "presente", answer: "sou", infinitive: "ser"),
        ConjugationCard(id: "a1-2", cefrLevel: .a1, sentence: "Tu ___", translation: "You", tense: "presente", answer: "és", infinitive: "ser"),
        ConjugationCard(id: "a2-1", cefrLevel: .a2, sentence: "Nós ___", translation: "We", tense: "imperfeito", answer: "éramos", infinitive: "ser"),
        ConjugationCard(id: "b1-1", cefrLevel: .b1, sentence: "Eles ___", translation: "They", tense: "futuro", answer: "serão", infinitive: "ser"),
    ]

    @Test("Filters cards by single CEFR level")
    func filterBySingleLevel() {
        let selector = CardSelector(cards: testCards, records: [:])

        let filtered = selector.filterByLevels([.a1])

        #expect(filtered.count == 2)
        #expect(filtered.allSatisfy { $0.cefrLevel == .a1 })
    }

    @Test("Filters cards by multiple CEFR levels")
    func filterByMultipleLevels() {
        let selector = CardSelector(cards: testCards, records: [:])

        let filtered = selector.filterByLevels([.a1, .a2])

        #expect(filtered.count == 3)
    }

    @Test("Empty level selection returns no cards")
    func emptyLevelSelection() {
        let selector = CardSelector(cards: testCards, records: [:])

        let filtered = selector.filterByLevels([])

        #expect(filtered.isEmpty)
    }
}
```

**Step 2: Run test to verify it fails**

Run: `swift test --filter CardSelectorTests`
Expected: FAIL - cannot find `CardSelector`

**Step 3: Write minimal implementation**

Create `Sources/ViaVeredaCore/CardEngine/CardSelector.swift`:
```swift
import Foundation

public struct CardSelector<C: Card> {
    private let cards: [C]
    private let records: [String: PracticeRecord]

    public init(cards: [C], records: [String: PracticeRecord]) {
        self.cards = cards
        self.records = records
    }

    public func filterByLevels(_ levels: Set<CEFRLevel>) -> [C] {
        cards.filter { levels.contains($0.cefrLevel) }
    }
}
```

**Step 4: Run test to verify it passes**

Run: `swift test --filter CardSelectorTests`
Expected: PASS

**Step 5: Commit**

```bash
git add -A
git commit -m "feat: add CardSelector with CEFR level filtering"
```

---

### Task 4.2: CardSelector - Filter by Tense

**Files:**
- Modify: `Sources/ViaVeredaCore/CardEngine/CardSelector.swift`
- Modify: `Tests/ViaVeredaCoreTests/CardSelectorTests.swift`

**Step 1: Add failing test**

Append to `Tests/ViaVeredaCoreTests/CardSelectorTests.swift`:
```swift
    @Test("Filters conjugation cards by tense")
    func filterByTense() {
        let selector = CardSelector(cards: testCards, records: [:])

        let filtered = selector.filterByTenses(["presente"])

        #expect(filtered.count == 2)
        #expect(filtered.allSatisfy { ($0 as? ConjugationCard)?.tense == "presente" })
    }

    @Test("Filters by multiple tenses")
    func filterByMultipleTenses() {
        let selector = CardSelector(cards: testCards, records: [:])

        let filtered = selector.filterByTenses(["presente", "imperfeito"])

        #expect(filtered.count == 3)
    }
```

**Step 2: Run test to verify it fails**

Run: `swift test --filter CardSelectorTests`
Expected: FAIL - no `filterByTenses` method

**Step 3: Add implementation**

Add to `Sources/ViaVeredaCore/CardEngine/CardSelector.swift`:
```swift
    public func filterByTenses(_ tenses: Set<String>) -> [C] {
        cards.filter { card in
            guard let conjugationCard = card as? ConjugationCard else {
                return true // Non-conjugation cards pass through
            }
            return tenses.contains(conjugationCard.tense)
        }
    }
```

**Step 4: Run test to verify it passes**

Run: `swift test --filter CardSelectorTests`
Expected: PASS

**Step 5: Commit**

```bash
git add -A
git commit -m "feat: add tense filtering to CardSelector"
```

---

### Task 4.3: CardSelector - Select Due and New Cards

**Files:**
- Modify: `Sources/ViaVeredaCore/CardEngine/CardSelector.swift`
- Modify: `Tests/ViaVeredaCoreTests/CardSelectorTests.swift`

**Step 1: Add failing test**

Append to `Tests/ViaVeredaCoreTests/CardSelectorTests.swift`:
```swift
    @Test("selectForSession prioritizes due cards")
    func prioritizesDueCards() {
        // Create records: a1-1 is due, a1-2 is not due
        var dueRecord = PracticeRecord(cardId: "a1-1", cardType: .conjugation)
        dueRecord.nextDueDate = Date().addingTimeInterval(-86400) // yesterday

        var notDueRecord = PracticeRecord(cardId: "a1-2", cardType: .conjugation)
        notDueRecord.nextDueDate = Date().addingTimeInterval(86400 * 7) // next week

        let records = [
            dueRecord.cardId: dueRecord,
            notDueRecord.cardId: notDueRecord
        ]

        let selector = CardSelector(cards: testCards, records: records)
        let selected = selector.selectForSession(
            levels: [.a1],
            tenses: ["presente"],
            maxCards: 10,
            maxNewCards: 3
        )

        // Due card should come first
        #expect(selected.first?.id == "a1-1")
    }

    @Test("selectForSession limits total cards")
    func limitsTotal() {
        let selector = CardSelector(cards: testCards, records: [:])

        let selected = selector.selectForSession(
            levels: [.a1, .a2, .b1],
            tenses: ["presente", "imperfeito", "futuro"],
            maxCards: 2,
            maxNewCards: 2
        )

        #expect(selected.count == 2)
    }

    @Test("selectForSession limits new cards")
    func limitsNewCards() {
        // All cards are new (no records)
        let manyCards = (0..<20).map { i in
            ConjugationCard(id: "card-\(i)", cefrLevel: .a1, sentence: "Test", translation: "Test", tense: "presente", answer: "test", infinitive: "test")
        }

        let selector = CardSelector(cards: manyCards, records: [:])

        let selected = selector.selectForSession(
            levels: [.a1],
            tenses: ["presente"],
            maxCards: 10,
            maxNewCards: 3
        )

        #expect(selected.count == 3)
    }
```

**Step 2: Run test to verify it fails**

Run: `swift test --filter CardSelectorTests`
Expected: FAIL - no `selectForSession` method

**Step 3: Add implementation**

Add to `Sources/ViaVeredaCore/CardEngine/CardSelector.swift`:
```swift
    public func selectForSession(
        levels: Set<CEFRLevel>,
        tenses: Set<String>,
        maxCards: Int,
        maxNewCards: Int
    ) -> [C] {
        // Filter by level and tense
        let eligible = cards
            .filter { levels.contains($0.cefrLevel) }
            .filter { card in
                guard let conjugationCard = card as? ConjugationCard else { return true }
                return tenses.contains(conjugationCard.tense)
            }

        // Separate due, not due, and new
        var dueCards: [C] = []
        var newCards: [C] = []

        for card in eligible {
            if let record = records[card.id] {
                if record.isDue {
                    dueCards.append(card)
                }
                // Skip not-due cards
            } else {
                newCards.append(card)
            }
        }

        // Build session: due cards first, then new cards up to limit
        var session: [C] = []

        // Add all due cards (up to maxCards)
        session.append(contentsOf: dueCards.prefix(maxCards))

        // Add new cards (up to maxNewCards, respecting maxCards total)
        let remainingSlots = maxCards - session.count
        let newCardLimit = min(maxNewCards, remainingSlots)
        session.append(contentsOf: newCards.prefix(newCardLimit))

        return session
    }
```

**Step 4: Run test to verify it passes**

Run: `swift test --filter CardSelectorTests`
Expected: PASS

**Step 5: Commit**

```bash
git add -A
git commit -m "feat: add session selection with due/new card prioritization"
```

---

## Phase 5: JSON Data Loading

### Task 5.1: JSON Card Loader

**Files:**
- Create: `Sources/ViaVeredaCore/Data/CardLoader.swift`
- Create: `Tests/ViaVeredaCoreTests/CardLoaderTests.swift`
- Create: `Data/cards/conjugations/test-cards.json` (test fixture)

**Step 1: Create test fixture**

Create `Data/cards/conjugations/test-cards.json`:
```json
[
  {
    "id": "falar-presente-001",
    "cefrLevel": "a1",
    "sentence": "Eu ___ português todos os dias.",
    "translation": "I speak Portuguese every day.",
    "tense": "presente",
    "answer": "falo",
    "infinitive": "falar"
  },
  {
    "id": "falar-presente-002",
    "cefrLevel": "a1",
    "sentence": "Ela ___ muito bem.",
    "translation": "She speaks very well.",
    "tense": "presente",
    "answer": "fala",
    "infinitive": "falar"
  }
]
```

**Step 2: Write the failing test**

Create `Tests/ViaVeredaCoreTests/CardLoaderTests.swift`:
```swift
import Testing
import Foundation
@testable import ViaVeredaCore

@Suite("CardLoader Tests")
struct CardLoaderTests {

    @Test("Loads conjugation cards from JSON data")
    func loadFromData() throws {
        let json = """
        [
          {
            "id": "test-001",
            "cefrLevel": "a1",
            "sentence": "Eu ___ aqui.",
            "translation": "I am here.",
            "tense": "presente",
            "answer": "estou",
            "infinitive": "estar"
          }
        ]
        """.data(using: .utf8)!

        let cards = try CardLoader.loadConjugationCards(from: json)

        #expect(cards.count == 1)
        #expect(cards[0].id == "test-001")
        #expect(cards[0].answer == "estou")
    }

    @Test("Throws error for invalid JSON")
    func invalidJSON() {
        let badJSON = "not valid json".data(using: .utf8)!

        #expect(throws: CardLoaderError.self) {
            try CardLoader.loadConjugationCards(from: badJSON)
        }
    }
}
```

**Step 3: Run test to verify it fails**

Run: `swift test --filter CardLoaderTests`
Expected: FAIL - cannot find `CardLoader`

**Step 4: Write minimal implementation**

Create `Sources/ViaVeredaCore/Data/CardLoader.swift`:
```swift
import Foundation

public enum CardLoaderError: Error {
    case invalidJSON
    case fileNotFound(String)
}

public enum CardLoader {

    public static func loadConjugationCards(from data: Data) throws -> [ConjugationCard] {
        do {
            let decoder = JSONDecoder()
            return try decoder.decode([ConjugationCard].self, from: data)
        } catch {
            throw CardLoaderError.invalidJSON
        }
    }

    public static func loadConjugationCards(fromBundle bundle: Bundle, fileName: String) throws -> [ConjugationCard] {
        guard let url = bundle.url(forResource: fileName, withExtension: "json") else {
            throw CardLoaderError.fileNotFound(fileName)
        }
        let data = try Data(contentsOf: url)
        return try loadConjugationCards(from: data)
    }
}
```

**Step 5: Run test to verify it passes**

Run: `swift test --filter CardLoaderTests`
Expected: PASS

**Step 6: Commit**

```bash
git add -A
git commit -m "feat: add CardLoader for JSON data parsing"
```

---

## Phase 6: SwiftData Persistence

### Task 6.1: PracticeRecordEntity for SwiftData

**Files:**
- Create: `Sources/ViaVeredaCore/Data/PracticeRecordEntity.swift`
- Create: `Tests/ViaVeredaCoreTests/PracticeRecordEntityTests.swift`

**Step 1: Write the failing test**

Create `Tests/ViaVeredaCoreTests/PracticeRecordEntityTests.swift`:
```swift
import Testing
import Foundation
import SwiftData
@testable import ViaVeredaCore

@Suite("PracticeRecordEntity Tests")
struct PracticeRecordEntityTests {

    @Test("Converts from PracticeRecord")
    func fromPracticeRecord() {
        var record = PracticeRecord(cardId: "test-001", cardType: .conjugation)
        record.easeFactor = 2.7
        record.interval = 6
        record.repetitions = 2

        let entity = PracticeRecordEntity(from: record)

        #expect(entity.cardId == "test-001")
        #expect(entity.cardTypeRaw == "conjugation")
        #expect(entity.easeFactor == 2.7)
        #expect(entity.interval == 6)
        #expect(entity.repetitions == 2)
    }

    @Test("Converts to PracticeRecord")
    func toPracticeRecord() {
        let entity = PracticeRecordEntity(from: PracticeRecord(cardId: "test-001", cardType: .conjugation))
        entity.easeFactor = 2.8
        entity.interval = 10

        let record = entity.toPracticeRecord()

        #expect(record.cardId == "test-001")
        #expect(record.cardType == .conjugation)
        #expect(record.easeFactor == 2.8)
        #expect(record.interval == 10)
    }
}
```

**Step 2: Run test to verify it fails**

Run: `swift test --filter PracticeRecordEntityTests`
Expected: FAIL - cannot find `PracticeRecordEntity`

**Step 3: Write minimal implementation**

Create `Sources/ViaVeredaCore/Data/PracticeRecordEntity.swift`:
```swift
import Foundation
import SwiftData

@Model
public final class PracticeRecordEntity {
    @Attribute(.unique) public var id: String
    public var cardId: String
    public var cardTypeRaw: String
    public var easeFactor: Double
    public var interval: Int
    public var repetitions: Int
    public var nextDueDate: Date?
    public var lastPracticedDate: Date?

    public init(from record: PracticeRecord) {
        self.id = record.id
        self.cardId = record.cardId
        self.cardTypeRaw = record.cardType.rawValue
        self.easeFactor = record.easeFactor
        self.interval = record.interval
        self.repetitions = record.repetitions
        self.nextDueDate = record.nextDueDate
        self.lastPracticedDate = record.lastPracticedDate
    }

    public func toPracticeRecord() -> PracticeRecord {
        var record = PracticeRecord(
            cardId: cardId,
            cardType: CardType(rawValue: cardTypeRaw) ?? .conjugation
        )
        record.easeFactor = easeFactor
        record.interval = interval
        record.repetitions = repetitions
        record.nextDueDate = nextDueDate
        record.lastPracticedDate = lastPracticedDate
        return record
    }

    public func update(from record: PracticeRecord) {
        self.easeFactor = record.easeFactor
        self.interval = record.interval
        self.repetitions = record.repetitions
        self.nextDueDate = record.nextDueDate
        self.lastPracticedDate = record.lastPracticedDate
    }
}
```

**Step 4: Update Package.swift to include SwiftData**

Update `Package.swift` targets section:
```swift
    targets: [
        .target(
            name: "ViaVeredaCore",
            path: "Sources/ViaVeredaCore"
        ),
        .testTarget(
            name: "ViaVeredaCoreTests",
            dependencies: ["ViaVeredaCore"],
            path: "Tests/ViaVeredaCoreTests"
        ),
    ]
```

**Step 5: Run test to verify it passes**

Run: `swift test --filter PracticeRecordEntityTests`
Expected: PASS

**Step 6: Commit**

```bash
git add -A
git commit -m "feat: add PracticeRecordEntity for SwiftData persistence"
```

---

## Phase 7: SwiftUI Views

### Task 7.1: Design System - Colors

**Files:**
- Create: `Via Vereda/Design/BrazilianColors.swift`

**Step 1: Create color definitions**

Create `Via Vereda/Design/BrazilianColors.swift`:
```swift
import SwiftUI

public extension Color {
    static let brazilianGreen = Color(red: 0, green: 0.592, blue: 0.224) // #009739
    static let brazilianYellow = Color(red: 1, green: 0.875, blue: 0) // #FFDF00

    static let correctAnswer = Color.green.opacity(0.2)
    static let incorrectAnswer = Color.red.opacity(0.2)
}

public extension ShapeStyle where Self == Color {
    static var brazilianGreen: Color { .brazilianGreen }
    static var brazilianYellow: Color { .brazilianYellow }
}
```

**Step 2: Commit**

```bash
git add -A
git commit -m "feat: add Brazilian color palette"
```

---

### Task 7.2: Home Screen

**Files:**
- Create: `Via Vereda/Features/Home/HomeView.swift`
- Create: `Via Vereda/Features/Home/HomeViewModel.swift`

**Step 1: Create HomeViewModel**

Create `Via Vereda/Features/Home/HomeViewModel.swift`:
```swift
import SwiftUI
import ViaVeredaCore

@Observable
public final class HomeViewModel {
    var dueCardCount: Int = 0
    var streakDays: Int = 0
    var totalCardsStudied: Int = 0

    func loadStats() {
        // TODO: Load from persistence
    }
}
```

**Step 2: Create HomeView**

Create `Via Vereda/Features/Home/HomeView.swift`:
```swift
import SwiftUI

struct HomeView: View {
    @State private var viewModel = HomeViewModel()

    var body: some View {
        NavigationStack {
            VStack(spacing: 32) {
                Spacer()

                // Stats card
                statsCard

                // Practice button
                NavigationLink {
                    Text("Practice View") // TODO: Replace with PracticeView
                } label: {
                    practiceButton
                }

                Spacer()
            }
            .padding()
            .navigationTitle("Via Vereda")
        }
        .onAppear {
            viewModel.loadStats()
        }
    }

    private var statsCard: some View {
        VStack(spacing: 16) {
            HStack(spacing: 32) {
                statItem(value: "\(viewModel.dueCardCount)", label: "cards.due")
                statItem(value: "\(viewModel.streakDays)", label: "streak.days")
            }
        }
        .padding()
        .background(Color(.systemGray6))
        .clipShape(RoundedRectangle(cornerRadius: 16))
    }

    private func statItem(value: String, label: LocalizedStringKey) -> some View {
        VStack(spacing: 4) {
            Text(value)
                .font(.system(size: 36, weight: .bold, design: .rounded))
                .foregroundStyle(.brazilianGreen)
            Text(label)
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
    }

    private var practiceButton: some View {
        Text("practice.button.start")
            .font(.title2.weight(.semibold))
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity)
            .frame(height: 56)
            .background(.brazilianGreen)
            .clipShape(RoundedRectangle(cornerRadius: 16))
    }
}

#Preview {
    HomeView()
}
```

**Step 3: Update ContentView**

Update `Via Vereda/ContentView.swift`:
```swift
import SwiftUI

struct ContentView: View {
    var body: some View {
        HomeView()
    }
}

#Preview {
    ContentView()
}
```

**Step 4: Commit**

```bash
git add -A
git commit -m "feat: add HomeView with stats and practice button"
```

---

### Task 7.3: Practice Card View

**Files:**
- Create: `Via Vereda/Features/Practice/PracticeCardView.swift`

**Step 1: Create the view**

Create `Via Vereda/Features/Practice/PracticeCardView.swift`:
```swift
import SwiftUI
import ViaVeredaCore

struct PracticeCardView: View {
    let card: ConjugationCard
    let onAnswer: (String) -> Void

    @State private var userAnswer: String = ""
    @State private var isMultipleChoice: Bool = true
    @FocusState private var isTextFieldFocused: Bool

    // Mock options for multiple choice (would be generated in real impl)
    private var options: [String] {
        [card.answer, "erro1", "erro2", "erro3"].shuffled()
    }

    var body: some View {
        VStack(spacing: 24) {
            // Tense indicator
            Text(card.tense.capitalized)
                .font(.subheadline.weight(.medium))
                .foregroundStyle(.secondary)
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background(Color(.systemGray5))
                .clipShape(Capsule())

            // Sentence with blank
            Text(card.sentence)
                .font(.title2)
                .multilineTextAlignment(.center)
                .padding(.horizontal)

            // Translation
            Text(card.translation)
                .font(.body)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)

            Spacer()

            // Input area
            if isMultipleChoice {
                multipleChoiceInput
            } else {
                typingInput
            }
        }
        .padding()
        .frame(maxWidth: 600)
    }

    private var multipleChoiceInput: some View {
        LazyVGrid(columns: [.init(), .init()], spacing: 12) {
            ForEach(options, id: \.self) { option in
                Button {
                    onAnswer(option)
                } label: {
                    Text(option)
                        .font(.body.weight(.medium))
                        .frame(maxWidth: .infinity)
                        .frame(height: 50)
                        .background(Color(.systemGray6))
                        .clipShape(RoundedRectangle(cornerRadius: 12))
                }
                .buttonStyle(.plain)
            }
        }
    }

    private var typingInput: some View {
        VStack(spacing: 16) {
            TextField("answer.placeholder", text: $userAnswer)
                .textFieldStyle(.roundedBorder)
                .font(.title3)
                .multilineTextAlignment(.center)
                .focused($isTextFieldFocused)
                .onSubmit {
                    onAnswer(userAnswer)
                }

            Button {
                onAnswer(userAnswer)
            } label: {
                Text("answer.submit")
                    .font(.body.weight(.semibold))
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .frame(height: 50)
                    .background(.brazilianGreen)
                    .clipShape(RoundedRectangle(cornerRadius: 12))
            }
        }
        .onAppear {
            isTextFieldFocused = true
        }
    }
}

#Preview {
    PracticeCardView(
        card: ConjugationCard(
            id: "preview",
            cefrLevel: .a1,
            sentence: "Eu ___ português.",
            translation: "I speak Portuguese.",
            tense: "presente",
            answer: "falo",
            infinitive: "falar"
        )
    ) { answer in
        print("Answered: \(answer)")
    }
}
```

**Step 2: Commit**

```bash
git add -A
git commit -m "feat: add PracticeCardView with multiple choice and typing modes"
```

---

### Task 7.4: Practice Result View

**Files:**
- Create: `Via Vereda/Features/Practice/PracticeResultView.swift`

**Step 1: Create the view**

Create `Via Vereda/Features/Practice/PracticeResultView.swift`:
```swift
import SwiftUI
import ViaVeredaCore

struct PracticeResultView: View {
    let card: ConjugationCard
    let userAnswer: String
    let isCorrect: Bool
    let onContinue: () -> Void

    var body: some View {
        VStack(spacing: 24) {
            // Result indicator
            Image(systemName: isCorrect ? "checkmark.circle.fill" : "xmark.circle.fill")
                .font(.system(size: 64))
                .foregroundStyle(isCorrect ? .green : .red)

            // Full sentence with answer
            Text(card.sentence.replacingOccurrences(of: "___", with: card.answer))
                .font(.title2)
                .multilineTextAlignment(.center)

            // Show correct answer if wrong
            if !isCorrect {
                VStack(spacing: 8) {
                    Text("result.your.answer")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                    Text(userAnswer)
                        .font(.body)
                        .strikethrough()
                        .foregroundStyle(.red)

                    Text("result.correct.answer")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .padding(.top, 8)
                    Text(card.answer)
                        .font(.title3.weight(.semibold))
                        .foregroundStyle(.green)
                }
                .padding()
                .background(Color(.systemGray6))
                .clipShape(RoundedRectangle(cornerRadius: 12))
            }

            Spacer()

            // Continue button
            Button {
                onContinue()
            } label: {
                Text("result.continue")
                    .font(.body.weight(.semibold))
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .frame(height: 50)
                    .background(.brazilianGreen)
                    .clipShape(RoundedRectangle(cornerRadius: 12))
            }
        }
        .padding()
        .frame(maxWidth: 600)
        .background(isCorrect ? Color.correctAnswer : Color.incorrectAnswer)
    }
}

#Preview("Correct") {
    PracticeResultView(
        card: ConjugationCard(
            id: "preview",
            cefrLevel: .a1,
            sentence: "Eu ___ português.",
            translation: "I speak Portuguese.",
            tense: "presente",
            answer: "falo",
            infinitive: "falar"
        ),
        userAnswer: "falo",
        isCorrect: true
    ) {}
}

#Preview("Incorrect") {
    PracticeResultView(
        card: ConjugationCard(
            id: "preview",
            cefrLevel: .a1,
            sentence: "Eu ___ português.",
            translation: "I speak Portuguese.",
            tense: "presente",
            answer: "falo",
            infinitive: "falar"
        ),
        userAnswer: "falar",
        isCorrect: false
    ) {}
}
```

**Step 2: Commit**

```bash
git add -A
git commit -m "feat: add PracticeResultView with correct/incorrect states"
```

---

### Task 7.5: Practice Session View

**Files:**
- Create: `Via Vereda/Features/Practice/PracticeSessionView.swift`
- Create: `Via Vereda/Features/Practice/PracticeSessionViewModel.swift`

**Step 1: Create the ViewModel**

Create `Via Vereda/Features/Practice/PracticeSessionViewModel.swift`:
```swift
import SwiftUI
import ViaVeredaCore

@Observable
public final class PracticeSessionViewModel {
    enum State {
        case answering
        case showingResult(userAnswer: String, isCorrect: Bool)
        case completed
    }

    private(set) var cards: [ConjugationCard] = []
    private(set) var currentIndex: Int = 0
    private(set) var state: State = .answering
    private(set) var correctCount: Int = 0

    var currentCard: ConjugationCard? {
        guard currentIndex < cards.count else { return nil }
        return cards[currentIndex]
    }

    var progress: Double {
        guard !cards.isEmpty else { return 0 }
        return Double(currentIndex) / Double(cards.count)
    }

    var isComplete: Bool {
        if case .completed = state { return true }
        return false
    }

    func loadSession(cards: [ConjugationCard]) {
        self.cards = cards
        self.currentIndex = 0
        self.state = .answering
        self.correctCount = 0
    }

    func submitAnswer(_ answer: String) {
        guard let card = currentCard else { return }

        let isCorrect = answer.lowercased().trimmingCharacters(in: .whitespaces) ==
                        card.answer.lowercased()

        if isCorrect {
            correctCount += 1
        }

        // TODO: Update PracticeRecord via SM2Algorithm

        state = .showingResult(userAnswer: answer, isCorrect: isCorrect)
    }

    func continueToNext() {
        currentIndex += 1

        if currentIndex >= cards.count {
            state = .completed
        } else {
            state = .answering
        }
    }
}
```

**Step 2: Create the View**

Create `Via Vereda/Features/Practice/PracticeSessionView.swift`:
```swift
import SwiftUI
import ViaVeredaCore

struct PracticeSessionView: View {
    @State private var viewModel = PracticeSessionViewModel()
    @Environment(\.dismiss) private var dismiss

    let cards: [ConjugationCard]

    var body: some View {
        VStack(spacing: 0) {
            // Progress bar
            ProgressView(value: viewModel.progress)
                .tint(.brazilianGreen)
                .padding()

            // Main content
            Group {
                switch viewModel.state {
                case .answering:
                    if let card = viewModel.currentCard {
                        PracticeCardView(card: card) { answer in
                            viewModel.submitAnswer(answer)
                        }
                    }

                case .showingResult(let userAnswer, let isCorrect):
                    if let card = viewModel.currentCard {
                        PracticeResultView(
                            card: card,
                            userAnswer: userAnswer,
                            isCorrect: isCorrect
                        ) {
                            viewModel.continueToNext()
                        }
                    }

                case .completed:
                    sessionCompleteView
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .navigationBarBackButtonHidden()
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button {
                    dismiss()
                } label: {
                    Image(systemName: "xmark")
                }
            }
        }
        .onAppear {
            viewModel.loadSession(cards: cards)
        }
    }

    private var sessionCompleteView: some View {
        VStack(spacing: 24) {
            Image(systemName: "star.fill")
                .font(.system(size: 64))
                .foregroundStyle(.brazilianYellow)

            Text("session.complete")
                .font(.title.weight(.bold))

            Text("session.score \(viewModel.correctCount) \(viewModel.cards.count)")
                .font(.title3)
                .foregroundStyle(.secondary)

            Button {
                dismiss()
            } label: {
                Text("session.finish")
                    .font(.body.weight(.semibold))
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .frame(height: 50)
                    .background(.brazilianGreen)
                    .clipShape(RoundedRectangle(cornerRadius: 12))
            }
            .padding(.top)
        }
        .padding()
        .frame(maxWidth: 600)
    }
}

#Preview {
    NavigationStack {
        PracticeSessionView(cards: [
            ConjugationCard(id: "1", cefrLevel: .a1, sentence: "Eu ___ português.", translation: "I speak Portuguese.", tense: "presente", answer: "falo", infinitive: "falar"),
            ConjugationCard(id: "2", cefrLevel: .a1, sentence: "Ela ___ aqui.", translation: "She is here.", tense: "presente", answer: "está", infinitive: "estar"),
        ])
    }
}
```

**Step 3: Commit**

```bash
git add -A
git commit -m "feat: add PracticeSessionView with full practice flow"
```

---

### Task 7.6: Settings View

**Files:**
- Create: `Via Vereda/Features/Settings/SettingsView.swift`
- Create: `Via Vereda/Features/Settings/SettingsViewModel.swift`

**Step 1: Create SettingsViewModel**

Create `Via Vereda/Features/Settings/SettingsViewModel.swift`:
```swift
import SwiftUI
import ViaVeredaCore

@Observable
public final class SettingsViewModel {
    var selectedLevels: Set<CEFRLevel> = [.a1, .a2]
    var selectedTenses: Set<String> = ["presente", "pretérito perfeito"]
    var preferTyping: Bool = false

    let allTenses = [
        "presente",
        "pretérito perfeito",
        "pretérito imperfeito",
        "futuro do presente",
        "imperativo",
        "pretérito mais-que-perfeito",
        "futuro do pretérito",
        "presente do subjuntivo",
        "pretérito imperfeito do subjuntivo",
        "futuro do subjuntivo"
    ]

    func toggleLevel(_ level: CEFRLevel) {
        if selectedLevels.contains(level) {
            selectedLevels.remove(level)
        } else {
            selectedLevels.insert(level)
        }
    }

    func toggleTense(_ tense: String) {
        if selectedTenses.contains(tense) {
            selectedTenses.remove(tense)
        } else {
            selectedTenses.insert(tense)
        }
    }
}
```

**Step 2: Create SettingsView**

Create `Via Vereda/Features/Settings/SettingsView.swift`:
```swift
import SwiftUI
import ViaVeredaCore

struct SettingsView: View {
    @State private var viewModel = SettingsViewModel()

    var body: some View {
        NavigationStack {
            List {
                // CEFR Level selection
                Section {
                    ForEach(CEFRLevel.allCases, id: \.self) { level in
                        Button {
                            viewModel.toggleLevel(level)
                        } label: {
                            HStack {
                                Text(level.displayName)
                                    .foregroundStyle(.primary)
                                Spacer()
                                if viewModel.selectedLevels.contains(level) {
                                    Image(systemName: "checkmark")
                                        .foregroundStyle(.brazilianGreen)
                                }
                            }
                        }
                    }
                } header: {
                    Text("settings.levels")
                }

                // Tense selection
                Section {
                    ForEach(viewModel.allTenses, id: \.self) { tense in
                        Button {
                            viewModel.toggleTense(tense)
                        } label: {
                            HStack {
                                Text(tense.capitalized)
                                    .foregroundStyle(.primary)
                                Spacer()
                                if viewModel.selectedTenses.contains(tense) {
                                    Image(systemName: "checkmark")
                                        .foregroundStyle(.brazilianGreen)
                                }
                            }
                        }
                    }
                } header: {
                    Text("settings.tenses")
                }

                // Input mode
                Section {
                    Toggle("settings.prefer.typing", isOn: $viewModel.preferTyping)
                } header: {
                    Text("settings.input.mode")
                } footer: {
                    Text("settings.input.mode.description")
                }
            }
            .navigationTitle("settings.title")
        }
    }
}

#Preview {
    SettingsView()
}
```

**Step 3: Commit**

```bash
git add -A
git commit -m "feat: add SettingsView with CEFR levels, tenses, and input mode"
```

---

## Phase 8: Localization

### Task 8.1: Create Localization Files

**Files:**
- Create: `Via Vereda/Localization/pt-BR.lproj/Localizable.strings`
- Create: `Via Vereda/Localization/en.lproj/Localizable.strings`

**Step 1: Create Portuguese strings**

Create `Via Vereda/Localization/pt-BR.lproj/Localizable.strings`:
```
/* Home */
"cards.due" = "cartões pendentes";
"streak.days" = "dias seguidos";
"practice.button.start" = "Praticar";

/* Practice */
"answer.placeholder" = "Digite sua resposta";
"answer.submit" = "Verificar";

/* Result */
"result.your.answer" = "Sua resposta:";
"result.correct.answer" = "Resposta correta:";
"result.continue" = "Continuar";

/* Session Complete */
"session.complete" = "Sessão completa!";
"session.score %lld %lld" = "%lld de %lld corretas";
"session.finish" = "Finalizar";

/* Settings */
"settings.title" = "Configurações";
"settings.levels" = "Níveis CEFR";
"settings.tenses" = "Tempos Verbais";
"settings.input.mode" = "Modo de Entrada";
"settings.prefer.typing" = "Preferir digitação";
"settings.input.mode.description" = "Quando ativado, você digitará as respostas em vez de escolher entre opções.";
```

**Step 2: Create English strings**

Create `Via Vereda/Localization/en.lproj/Localizable.strings`:
```
/* Home */
"cards.due" = "cards due";
"streak.days" = "day streak";
"practice.button.start" = "Practice";

/* Practice */
"answer.placeholder" = "Type your answer";
"answer.submit" = "Check";

/* Result */
"result.your.answer" = "Your answer:";
"result.correct.answer" = "Correct answer:";
"result.continue" = "Continue";

/* Session Complete */
"session.complete" = "Session complete!";
"session.score %lld %lld" = "%lld of %lld correct";
"session.finish" = "Finish";

/* Settings */
"settings.title" = "Settings";
"settings.levels" = "CEFR Levels";
"settings.tenses" = "Verb Tenses";
"settings.input.mode" = "Input Mode";
"settings.prefer.typing" = "Prefer typing";
"settings.input.mode.description" = "When enabled, you'll type answers instead of choosing from options.";
```

**Step 3: Commit**

```bash
git add -A
git commit -m "feat: add Portuguese and English localization strings"
```

---

## Phase 9: Sample Data

### Task 9.1: Create Initial Conjugation Data

**Files:**
- Create: `Data/cards/conjugations/a1-verbs.json`
- Create: `Data/tenses.json`

**Step 1: Create A1 verb cards**

Create `Data/cards/conjugations/a1-verbs.json`:
```json
[
  {
    "id": "ser-presente-eu",
    "cefrLevel": "a1",
    "sentence": "Eu ___ brasileiro.",
    "translation": "I am Brazilian.",
    "tense": "presente",
    "answer": "sou",
    "infinitive": "ser"
  },
  {
    "id": "ser-presente-voce",
    "cefrLevel": "a1",
    "sentence": "Você ___ muito inteligente.",
    "translation": "You are very intelligent.",
    "tense": "presente",
    "answer": "é",
    "infinitive": "ser"
  },
  {
    "id": "estar-presente-eu",
    "cefrLevel": "a1",
    "sentence": "Eu ___ em casa.",
    "translation": "I am at home.",
    "tense": "presente",
    "answer": "estou",
    "infinitive": "estar"
  },
  {
    "id": "estar-presente-ela",
    "cefrLevel": "a1",
    "sentence": "Ela ___ cansada.",
    "translation": "She is tired.",
    "tense": "presente",
    "answer": "está",
    "infinitive": "estar"
  },
  {
    "id": "ter-presente-eu",
    "cefrLevel": "a1",
    "sentence": "Eu ___ dois irmãos.",
    "translation": "I have two siblings.",
    "tense": "presente",
    "answer": "tenho",
    "infinitive": "ter"
  },
  {
    "id": "ter-presente-nos",
    "cefrLevel": "a1",
    "sentence": "Nós ___ uma casa grande.",
    "translation": "We have a big house.",
    "tense": "presente",
    "answer": "temos",
    "infinitive": "ter"
  },
  {
    "id": "falar-presente-eu",
    "cefrLevel": "a1",
    "sentence": "Eu ___ português todos os dias.",
    "translation": "I speak Portuguese every day.",
    "tense": "presente",
    "answer": "falo",
    "infinitive": "falar"
  },
  {
    "id": "falar-presente-eles",
    "cefrLevel": "a1",
    "sentence": "Eles ___ muito rápido.",
    "translation": "They speak very fast.",
    "tense": "presente",
    "answer": "falam",
    "infinitive": "falar"
  },
  {
    "id": "comer-presente-eu",
    "cefrLevel": "a1",
    "sentence": "Eu ___ frutas no café da manhã.",
    "translation": "I eat fruits for breakfast.",
    "tense": "presente",
    "answer": "como",
    "infinitive": "comer"
  },
  {
    "id": "comer-presente-voce",
    "cefrLevel": "a1",
    "sentence": "Você ___ carne?",
    "translation": "Do you eat meat?",
    "tense": "presente",
    "answer": "come",
    "infinitive": "comer"
  }
]
```

**Step 2: Create tenses metadata**

Create `Data/tenses.json`:
```json
[
  {
    "id": "presente",
    "name": "Presente do Indicativo",
    "cefrLevel": "a1",
    "description": "Present tense for habitual actions and current states"
  },
  {
    "id": "preterito-perfeito",
    "name": "Pretérito Perfeito",
    "cefrLevel": "a1",
    "description": "Simple past for completed actions"
  },
  {
    "id": "preterito-imperfeito",
    "name": "Pretérito Imperfeito",
    "cefrLevel": "a2",
    "description": "Imperfect past for ongoing or habitual past actions"
  },
  {
    "id": "futuro-presente",
    "name": "Futuro do Presente",
    "cefrLevel": "a2",
    "description": "Simple future tense"
  },
  {
    "id": "imperativo",
    "name": "Imperativo",
    "cefrLevel": "a2",
    "description": "Commands and requests"
  }
]
```

**Step 3: Commit**

```bash
git add -A
git commit -m "feat: add initial A1 conjugation cards and tense metadata"
```

---

## Phase 10: Wire Everything Together

### Task 10.1: Create App Dependencies Container

**Files:**
- Create: `Via Vereda/AppDependencies.swift`

**Step 1: Create dependencies container**

Create `Via Vereda/AppDependencies.swift`:
```swift
import SwiftUI
import SwiftData
import ViaVeredaCore

@Observable
final class AppDependencies {
    let modelContainer: ModelContainer
    private(set) var cards: [ConjugationCard] = []
    private(set) var records: [String: PracticeRecord] = [:]

    init() {
        do {
            modelContainer = try ModelContainer(for: PracticeRecordEntity.self)
        } catch {
            fatalError("Failed to create ModelContainer: \(error)")
        }
    }

    @MainActor
    func loadData() async {
        // Load cards from bundled JSON
        if let url = Bundle.main.url(forResource: "a1-verbs", withExtension: "json"),
           let data = try? Data(contentsOf: url),
           let loadedCards = try? CardLoader.loadConjugationCards(from: data) {
            cards = loadedCards
        }

        // Load practice records from SwiftData
        let context = modelContainer.mainContext
        let descriptor = FetchDescriptor<PracticeRecordEntity>()
        if let entities = try? context.fetch(descriptor) {
            records = Dictionary(
                uniqueKeysWithValues: entities.map { ($0.cardId, $0.toPracticeRecord()) }
            )
        }
    }

    @MainActor
    func saveRecord(_ record: PracticeRecord) {
        let context = modelContainer.mainContext

        // Check if entity exists
        let cardId = record.cardId
        var descriptor = FetchDescriptor<PracticeRecordEntity>(
            predicate: #Predicate { $0.cardId == cardId }
        )
        descriptor.fetchLimit = 1

        if let existing = try? context.fetch(descriptor).first {
            existing.update(from: record)
        } else {
            let entity = PracticeRecordEntity(from: record)
            context.insert(entity)
        }

        try? context.save()
        records[record.cardId] = record
    }
}
```

**Step 2: Update ViaVeredaApp**

Update `Via Vereda/ViaVeredaApp.swift`:
```swift
import SwiftUI
import SwiftData

@main
struct ViaVeredaApp: App {
    @State private var dependencies = AppDependencies()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environment(dependencies)
                .task {
                    await dependencies.loadData()
                }
        }
        .modelContainer(dependencies.modelContainer)
    }
}
```

**Step 3: Commit**

```bash
git add -A
git commit -m "feat: add AppDependencies for data management"
```

---

### Task 10.2: Connect Home to Practice Flow

**Files:**
- Modify: `Via Vereda/Features/Home/HomeView.swift`
- Modify: `Via Vereda/Features/Home/HomeViewModel.swift`

**Step 1: Update HomeViewModel**

Update `Via Vereda/Features/Home/HomeViewModel.swift`:
```swift
import SwiftUI
import ViaVeredaCore

@Observable
public final class HomeViewModel {
    var dueCardCount: Int = 0
    var streakDays: Int = 0
    var totalCardsStudied: Int = 0

    func loadStats(cards: [ConjugationCard], records: [String: PracticeRecord]) {
        let dueCards = cards.filter { card in
            guard let record = records[card.id] else { return true }
            return record.isDue
        }
        dueCardCount = dueCards.count
    }

    func getSessionCards(
        allCards: [ConjugationCard],
        records: [String: PracticeRecord],
        levels: Set<CEFRLevel>,
        tenses: Set<String>
    ) -> [ConjugationCard] {
        let selector = CardSelector(cards: allCards, records: records)
        return selector.selectForSession(
            levels: levels,
            tenses: tenses,
            maxCards: 10,
            maxNewCards: 3
        )
    }
}
```

**Step 2: Update HomeView**

Update `Via Vereda/Features/Home/HomeView.swift`:
```swift
import SwiftUI
import ViaVeredaCore

struct HomeView: View {
    @Environment(AppDependencies.self) private var dependencies
    @State private var viewModel = HomeViewModel()
    @State private var showingSettings = false
    @State private var sessionCards: [ConjugationCard] = []
    @State private var isShowingPractice = false

    // User preferences (would come from UserDefaults/Settings)
    @State private var selectedLevels: Set<CEFRLevel> = [.a1]
    @State private var selectedTenses: Set<String> = ["presente"]

    var body: some View {
        NavigationStack {
            VStack(spacing: 32) {
                Spacer()

                statsCard

                Button {
                    sessionCards = viewModel.getSessionCards(
                        allCards: dependencies.cards,
                        records: dependencies.records,
                        levels: selectedLevels,
                        tenses: selectedTenses
                    )
                    isShowingPractice = true
                } label: {
                    practiceButton
                }
                .disabled(dependencies.cards.isEmpty)

                Spacer()
            }
            .padding()
            .navigationTitle("Via Vereda")
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button {
                        showingSettings = true
                    } label: {
                        Image(systemName: "gearshape")
                    }
                }
            }
            .sheet(isPresented: $showingSettings) {
                SettingsView()
            }
            .navigationDestination(isPresented: $isShowingPractice) {
                PracticeSessionView(cards: sessionCards)
            }
        }
        .onAppear {
            viewModel.loadStats(cards: dependencies.cards, records: dependencies.records)
        }
    }

    private var statsCard: some View {
        VStack(spacing: 16) {
            HStack(spacing: 32) {
                statItem(value: "\(viewModel.dueCardCount)", label: "cards.due")
                statItem(value: "\(viewModel.streakDays)", label: "streak.days")
            }
        }
        .padding()
        .background(Color(.systemGray6))
        .clipShape(RoundedRectangle(cornerRadius: 16))
    }

    private func statItem(value: String, label: LocalizedStringKey) -> some View {
        VStack(spacing: 4) {
            Text(value)
                .font(.system(size: 36, weight: .bold, design: .rounded))
                .foregroundStyle(.brazilianGreen)
            Text(label)
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
    }

    private var practiceButton: some View {
        Text("practice.button.start")
            .font(.title2.weight(.semibold))
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity)
            .frame(height: 56)
            .background(.brazilianGreen)
            .clipShape(RoundedRectangle(cornerRadius: 16))
    }
}

#Preview {
    HomeView()
        .environment(AppDependencies())
}
```

**Step 3: Commit**

```bash
git add -A
git commit -m "feat: connect HomeView to practice flow with card selection"
```

---

### Task 10.3: Final Integration and Lock Portrait Mode

**Files:**
- Create: `Via Vereda/Info.plist` (or configure in Xcode)

**Step 1: Create Info.plist with portrait lock**

Create `Via Vereda/Info.plist`:
```xml
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>UISupportedInterfaceOrientations</key>
    <array>
        <string>UIInterfaceOrientationPortrait</string>
    </array>
    <key>UISupportedInterfaceOrientations~ipad</key>
    <array>
        <string>UIInterfaceOrientationPortrait</string>
        <string>UIInterfaceOrientationPortraitUpsideDown</string>
    </array>
</dict>
</plist>
```

**Step 2: Commit**

```bash
git add -A
git commit -m "feat: lock app to portrait orientation"
```

---

## Phase 11: Export Module

### Task 11.1: Create Public Exports

**Files:**
- Create: `Sources/ViaVeredaCore/ViaVeredaCore.swift`

**Step 1: Create module exports**

Create `Sources/ViaVeredaCore/ViaVeredaCore.swift`:
```swift
// Models
@_exported import struct ViaVeredaCore.CEFRLevel
@_exported import protocol ViaVeredaCore.Card
@_exported import enum ViaVeredaCore.CardType
@_exported import struct ViaVeredaCore.ConjugationCard
@_exported import struct ViaVeredaCore.PracticeRecord

// Card Engine
@_exported import struct ViaVeredaCore.CardSelector

// Spaced Repetition
@_exported import enum ViaVeredaCore.SM2Algorithm

// Data
@_exported import enum ViaVeredaCore.CardLoader
@_exported import enum ViaVeredaCore.CardLoaderError
@_exported import class ViaVeredaCore.PracticeRecordEntity
```

**Step 2: Commit**

```bash
git add -A
git commit -m "feat: add public module exports for ViaVeredaCore"
```

---

## Summary

This plan implements Via Vereda BR v1 with:
- **10 phases** covering setup through integration
- **~25 tasks** with TDD approach
- **Core engine** in Swift Package (testable, reusable)
- **SwiftUI app** with Brazilian-inspired design
- **JSON data** for extensible content
- **SM-2 algorithm** for spaced repetition
- **Localization** for PT-BR and EN

Estimated commits: ~20
