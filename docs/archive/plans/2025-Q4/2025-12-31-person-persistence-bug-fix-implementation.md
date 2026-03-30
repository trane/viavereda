# Person Persistence Bug Fix Implementation Plan

> **For Claude:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan task-by-task.

**Goal:** Fix mastery loop person inconsistency by persisting the person/variant from initial failure through mastery retries

**Architecture:** Add `lastReviewedPerson` and `lastReviewedSubjectVariant` to `PracticeRecord`, cache in `SessionState.cardPersonMap` during session, and modify person selection logic to check both cache and persistence layers before falling back to random selection.

**Tech Stack:** Swift 6, SwiftData, Swift Testing

---

## Prerequisites

**Verify environment:**
- Working directory: `/Users/andrewkuhnhausen/code/viavereda`
- Xcode workspace: `viavereda.xcworkspace`
- Test scheme: `ViaVeredaApp`
- Simulator: iPhone 15 (iOS 18.0+)

---

## Task 1: Update PracticeRecord Model

**Files:**
- Modify: `Sources/ViaVeredaCore/Models/PracticeRecord.swift:1-33`

**Step 1: Add person persistence fields**

Add these fields after line 14 (`public var lastPracticedDate: Date?`):

```swift
public var lastReviewedPerson: String?
public var lastReviewedSubjectVariant: String?
```

**Step 2: Remove personMistakeCounts field**

Delete line 15:
```swift
public var personMistakeCounts: [String: Int]      // Future analytics
```

**Step 3: Update initializer**

In the `init` method (starting at line 22), remove the `personMistakeCounts` initialization:

```swift
public init(cardId: String, cardType: CardType, isIrregular: Bool = false) {
    self.id = "\(cardType.rawValue)-\(cardId)"
    self.cardId = cardId
    self.cardType = cardType
    self.easeFactor = isIrregular ? 1.8 : 2.5  // Irregular verb weighting
    self.interval = 0
    self.repetitions = 0
    self.nextDueDate = nil
    self.lastPracticedDate = nil
    self.isIrregularVerb = isIrregular
    self.lastReviewedPerson = nil
    self.lastReviewedSubjectVariant = nil
}
```

**Step 4: Type check**

Run: `cd scripts && npm run typecheck`
Expected: No compilation errors

**Step 5: Commit**

```bash
git add Sources/ViaVeredaCore/Models/PracticeRecord.swift
git commit -m "feat: add person persistence fields to PracticeRecord"
```

---

## Task 2: Update SessionState Model

**Files:**
- Modify: `Sources/ViaVeredaCore/Services/SessionCoordinator.swift:1-51`

**Step 1: Add cardPersonMap to SessionState**

After line 11 (`public var incorrectCardIndices: Set<Int>`), add:

```swift
public var cardPersonMap: [String: (person: Person, variant: String)]  // In-session cache
```

**Step 2: Update SessionState initializer**

In the `init` method (starting at line 33), add the cardPersonMap parameter and initialization:

```swift
public init(
    cards: [ConjugationCard],
    cardRecords: [String: PracticeRecord],
    phase: SessionPhase = .initialPass,
    currentIndex: Int = 0,
    currentPerson: Person? = nil,
    currentSubjectVariant: String? = nil,
    firstAttemptResults: [CardResult] = [],
    incorrectCardIndices: Set<Int> = [],
    cardPersonMap: [String: (person: Person, variant: String)] = [:]
) {
    self.cards = cards
    self.cardRecords = cardRecords
    self.phase = phase
    self.currentIndex = currentIndex
    self.currentPerson = currentPerson
    self.currentSubjectVariant = currentSubjectVariant
    self.firstAttemptResults = firstAttemptResults
    self.incorrectCardIndices = incorrectCardIndices
    self.cardPersonMap = cardPersonMap
}
```

**Step 3: Build to verify**

Run: `xcodebuild -workspace viavereda.xcworkspace -scheme ViaVeredaApp -destination 'platform=iOS Simulator,name=iPhone 15' build`
Expected: Build succeeds

**Step 4: Commit**

```bash
git add Sources/ViaVeredaCore/Services/SessionCoordinator.swift
git commit -m "feat: add cardPersonMap to SessionState for in-session person caching"
```

---

## Task 3: Implement Person Selection Logic in SessionCoordinator

**Files:**
- Modify: `Sources/ViaVeredaCore/Services/SessionCoordinator.swift:74-112`

**Step 1: Extract person selection into helper method**

Add this private method to `DefaultSessionCoordinator` (after line 86, before `createSession`):

```swift
private func selectPersonForCard(
    _ card: ConjugationCard,
    state: SessionState
) -> (Person, String) {
    let record = state.cardRecords[card.id]
    
    // 1. Check session cache first (for current session)
    if let cached = state.cardPersonMap[card.id] {
        return cached
    }
    
    // 2. Check persisted person (mastery mode)
    if let personStr = record?.lastReviewedPerson,
       let person = Person(rawValue: personStr),
       let variant = record?.lastReviewedSubjectVariant {
        return (person, variant)
    }
    
    // 3. Fallback to existing random person selection
    let fallbackRecord = record ?? PracticeRecord(
        cardId: card.id,
        cardType: .conjugation,
        isIrregular: card.isIrregular
    )
    return cardPresenter.selectPerson(for: card, record: fallbackRecord)
}
```

**Step 2: Update createSession to use helper**

Replace the person selection logic in `createSession` (lines 100-107):

```swift
// Select person for the first card
if let firstCard = state.currentCard {
    let (person, variant) = selectPersonForCard(firstCard, state: state)
    state.currentPerson = person
    state.currentSubjectVariant = variant
    // Cache the selection
    state.cardPersonMap[firstCard.id] = (person, variant)
}
```

**Step 3: Build to verify**

Run: `xcodebuild -workspace viavereda.xcworkspace -scheme ViaVeredaApp -destination 'platform=iOS Simulator,name=iPhone 15' build`
Expected: Build succeeds

**Step 4: Commit**

```bash
git add Sources/ViaVeredaCore/Services/SessionCoordinator.swift
git commit -m "feat: extract person selection logic with cache and persistence support"
```

---

## Task 4: Update advanceToNext to Use Person Selection Logic

**Files:**
- Modify: `Sources/ViaVeredaCore/Services/SessionCoordinator.swift:194-246`

**Step 1: Replace person selection in advanceToNext**

Find the person selection logic in `advanceToNext` (around lines 231-240) and replace it:

Before:
```swift
// Select person for the next card
if let nextCard = newState.currentCard {
    let record = newState.cardRecords[nextCard.id] ?? PracticeRecord(
        cardId: nextCard.id,
        cardType: .conjugation,
        isIrregular: nextCard.isIrregular
    )
    let selection = cardPresenter.selectPerson(for: nextCard, record: record)
    newState.currentPerson = selection.person
    newState.currentSubjectVariant = selection.subjectVariant
} else {
    newState.currentPerson = nil
    newState.currentSubjectVariant = nil
}
```

After:
```swift
// Select person for the next card
if let nextCard = newState.currentCard {
    let (person, variant) = selectPersonForCard(nextCard, state: newState)
    newState.currentPerson = person
    newState.currentSubjectVariant = variant
    // Cache the selection
    newState.cardPersonMap[nextCard.id] = (person, variant)
} else {
    newState.currentPerson = nil
    newState.currentSubjectVariant = nil
}
```

**Step 2: Build to verify**

Run: `xcodebuild -workspace viavereda.xcworkspace -scheme ViaVeredaApp -destination 'platform=iOS Simulator,name=iPhone 15' build`
Expected: Build succeeds

**Step 3: Commit**

```bash
git add Sources/ViaVeredaCore/Services/SessionCoordinator.swift
git commit -m "feat: use selectPersonForCard in advanceToNext for consistent person selection"
```

---

## Task 5: Persist Person on Incorrect Answer in submitAnswer

**Files:**
- Modify: `Sources/ViaVeredaCore/Services/SessionCoordinator.swift:114-193`

**Step 1: Add person persistence logic**

After the SM-2 update logic (around line 184, after `record = progressTracker.updatePersonMistakes(...)`), add:

```swift
// Persist person + cache on incorrect first attempt
if !isCorrect && isFirstAttempt {
    record.lastReviewedPerson = person.rawValue
    record.lastReviewedSubjectVariant = subjectVariant
    newState.cardPersonMap[currentCard.id] = (person, subjectVariant)
}

// Clear person + cache on correct answer
if isCorrect {
    record.lastReviewedPerson = nil
    record.lastReviewedSubjectVariant = nil
    newState.cardPersonMap.removeValue(forKey: currentCard.id)
}
```

**Note:** Remove the call to `updatePersonMistakes` since we're removing `personMistakeCounts`:

Delete this line (around line 184):
```swift
record = progressTracker.updatePersonMistakes(record, person: person, wasIncorrect: !isCorrect)
```

**Step 2: Build to verify**

Run: `xcodebuild -workspace viavereda.xcworkspace -scheme ViaVeredaApp -destination 'platform=iOS Simulator,name=iPhone 15' build`
Expected: Build succeeds

**Step 3: Commit**

```bash
git add Sources/ViaVeredaCore/Services/SessionCoordinator.swift
git commit -m "feat: persist person on incorrect answer and clear on correct answer"
```

---

## Task 6: Update ProgressTracker to Remove personMistakeCounts

**Files:**
- Modify: `Sources/ViaVeredaCore/Services/ProgressTracker.swift`

**Step 1: Find and remove updatePersonMistakes method**

Run: `grep -n "updatePersonMistakes" Sources/ViaVeredaCore/Services/ProgressTracker.swift`
Expected: Shows the line number of the method

**Step 2: Delete the updatePersonMistakes method**

Delete the entire method including its signature and implementation.

**Step 3: Build to verify**

Run: `xcodebuild -workspace viavereda.xcworkspace -scheme ViaVeredaApp -destination 'platform=iOS Simulator,name=iPhone 15' build`
Expected: Build succeeds

**Step 4: Commit**

```bash
git add Sources/ViaVeredaCore/Services/ProgressTracker.swift
git commit -m "refactor: remove updatePersonMistakes method"
```

---

## Task 7: Update PracticeRecordEntity for SwiftData

**Files:**
- Modify: `Sources/ViaVeredaCore/Data/PracticeRecordEntity.swift:1-60`

**Step 1: Add person persistence fields**

After line 15 (`public var personMistakeCounts: [String: Int]`), add:

```swift
public var lastReviewedPerson: String?
public var lastReviewedSubjectVariant: String?
```

**Step 2: Remove personMistakeCounts field**

Delete line 15:
```swift
public var personMistakeCounts: [String: Int]
```

**Step 3: Update init(from:) method**

Update the initializer (around lines 17-30) to include new fields and remove personMistakeCounts:

```swift
public init(from record: PracticeRecord) {
    self.id = record.id
    self.cardId = record.cardId
    self.cardTypeRaw = record.cardType.rawValue
    self.easeFactor = record.easeFactor
    self.interval = record.interval
    self.repetitions = record.repetitions
    self.nextDueDate = record.nextDueDate
    self.lastPracticedDate = record.lastPracticedDate
    self.isIrregularVerb = record.isIrregularVerb
    self.lastReviewedPerson = record.lastReviewedPerson
    self.lastReviewedSubjectVariant = record.lastReviewedSubjectVariant
}
```

**Step 4: Update toPracticeRecord() method**

Update the conversion method (around lines 32-46):

```swift
public func toPracticeRecord() -> PracticeRecord {
    var record = PracticeRecord(
        cardId: cardId,
        cardType: CardType(rawValue: cardTypeRaw) ?? .conjugation,
        isIrregular: isIrregularVerb
    )
    record.easeFactor = easeFactor
    record.interval = interval
    record.repetitions = repetitions
    record.nextDueDate = nextDueDate
    record.lastPracticedDate = lastPracticedDate
    record.lastReviewedPerson = lastReviewedPerson
    record.lastReviewedSubjectVariant = lastReviewedSubjectVariant
    return record
}
```

**Step 5: Update update(from:) method**

Update the update method (around lines 48-55):

```swift
public func update(from record: PracticeRecord) {
    self.easeFactor = record.easeFactor
    self.interval = record.interval
    self.repetitions = record.repetitions
    self.nextDueDate = record.nextDueDate
    self.lastPracticedDate = record.lastPracticedDate
    self.lastReviewedPerson = record.lastReviewedPerson
    self.lastReviewedSubjectVariant = record.lastReviewedSubjectVariant
}
```

**Step 6: Build to verify**

Run: `xcodebuild -workspace viavereda.xcworkspace -scheme ViaVeredaApp -destination 'platform=iOS Simulator,name=iPhone 15' build`
Expected: Build succeeds (SwiftData will auto-migrate optional fields)

**Step 7: Commit**

```bash
git add Sources/ViaVeredaCore/Data/PracticeRecordEntity.swift
git commit -m "feat: update PracticeRecordEntity for person persistence"
```

---

## Task 8: Write Test - Person Persists Through Mastery Loop

**Files:**
- Modify: `Tests/ViaVeredaCoreTests/Services/SessionCoordinatorTests.swift`

**Step 1: Write failing test**

Add this test at the end of the file (before the final closing brace):

```swift
@Test("person persists through mastery loop when card answered incorrectly")
func personPersistsThroughMasteryLoop() {
    let coordinator = DefaultSessionCoordinator(cardPresenter: MockCardPresenter())
    let cards = makeTestCards(count: 3)
    let records: [String: PracticeRecord] = [:]
    var session = coordinator.createSession(cards: cards, practiceRecords: records)
    
    // Initial pass: answer card 0 incorrectly
    let initialPerson = session.currentPerson
    let initialVariant = session.currentSubjectVariant
    
    let (state1, _) = coordinator.submitAnswer("wrong", to: session)
    session = coordinator.advanceToNext(state1)
    
    // Answer remaining cards correctly
    let (state2, _) = coordinator.submitAnswer("form1_eu", to: session)
    session = coordinator.advanceToNext(state2)
    
    let (state3, _) = coordinator.submitAnswer("form2_eu", to: session)
    session = coordinator.advanceToNext(state3)
    
    // Should be in mastery loop now
    #expect(session.phase == .masteryLoop)
    
    // Person should be the same as initial failure
    #expect(session.currentPerson == initialPerson)
    #expect(session.currentSubjectVariant == initialVariant)
    
    // Verify it's persisted in the record
    let card0Record = session.cardRecords["card0"]
    #expect(card0Record?.lastReviewedPerson == initialPerson?.rawValue)
    #expect(card0Record?.lastReviewedSubjectVariant == initialVariant)
}
```

**Step 2: Run test to verify it fails**

Run: `xcodebuild test -workspace viavereda.xcworkspace -scheme ViaVeredaApp -destination 'platform=iOS Simulator,name=iPhone 15' -only-testing:ViaVeredaCoreTests/SessionCoordinatorTests/personPersistsThroughMasteryLoop`
Expected: Test exists but fails (because we haven't implemented the caching in cache yet)

**Step 3: Commit**

```bash
git add Tests/ViaVeredaCoreTests/Services/SessionCoordinatorTests.swift
git commit -m "test: add person persistence through mastery loop test"
```

---

## Task 9: Write Test - Person Cleared on Correct Answer

**Files:**
- Modify: `Tests/ViaVeredaCoreTests/Services/SessionCoordinatorTests.swift`

**Step 1: Write failing test**

Add this test after the previous one:

```swift
@Test("person cleared when card answered correctly in mastery loop")
func personClearedOnCorrectAnswer() {
    let coordinator = DefaultSessionCoordinator(cardPresenter: MockCardPresenter())
    let cards = makeTestCards(count: 3)
    let records: [String: PracticeRecord] = [:]
    var session = coordinator.createSession(cards: cards, practiceRecords: records)
    
    // Initial pass: answer card 0 incorrectly
    let (state1, _) = coordinator.submitAnswer("wrong", to: session)
    session = coordinator.advanceToNext(state1)
    
    // Answer remaining cards correctly
    let (state2, _) = coordinator.submitAnswer("form1_eu", to: session)
    session = coordinator.advanceToNext(state2)
    
    let (state3, _) = coordinator.submitAnswer("form2_eu", to: session)
    session = coordinator.advanceToNext(state3)
    
    // Should be in mastery loop with person persisted
    #expect(session.phase == .masteryLoop)
    let card0Record = session.cardRecords["card0"]
    #expect(card0Record?.lastReviewedPerson != nil)
    
    // Answer correctly in mastery loop
    let (state4, _) = coordinator.submitAnswer("form0_eu", to: session)
    session = coordinator.advanceToNext(state4)
    
    // Person should be cleared from record
    let updatedRecord = session.cardRecords["card0"]
    #expect(updatedRecord?.lastReviewedPerson == nil)
    #expect(updatedRecord?.lastReviewedSubjectVariant == nil)
    
    // Cache should be cleared
    #expect(session.cardPersonMap["card0"] == nil)
}
```

**Step 2: Run test to verify it fails initially**

Run: `xcodebuild test -workspace viavereda.xcworkspace -scheme ViaVeredaApp -destination 'platform=iOS Simulator,name=iPhone 15' -only-testing:ViaVeredaCoreTests/SessionCoordinatorTests/personClearedOnCorrectAnswer`
Expected: Test fails (not implemented yet)

**Step 3: Commit**

```bash
git add Tests/ViaVeredaCoreTests/Services/SessionCoordinatorTests.swift
git commit -m "test: add person cleared on correct answer test"
```

---

## Task 10: Write Test - Session Cache Works Correctly

**Files:**
- Modify: `Tests/ViaVeredaCoreTests/Services/SessionCoordinatorTests.swift`

**Step 1: Write test**

Add this test:

```swift
@Test("cardPersonMap cache avoids redundant person selection")
func cardPersonMapCacheWorks() {
    let coordinator = DefaultSessionCoordinator(cardPresenter: MockCardPresenter())
    let cards = makeTestCards(count: 2)
    let records: [String: PracticeRecord] = [:]
    var session = coordinator.createSession(cards: cards, practiceRecords: records)
    
    // First card should have person selected and cached
    #expect(session.currentCard?.id == "card0")
    let firstPerson = session.currentPerson
    let firstVariant = session.currentSubjectVariant
    #expect(session.cardPersonMap["card0"] != nil)
    #expect(session.cardPersonMap["card0"]?.person == firstPerson)
    #expect(session.cardPersonMap["card0"]?.variant == firstVariant)
    
    // Answer incorrectly to persist
    let (state1, _) = coordinator.submitAnswer("wrong", to: session)
    session = coordinator.advanceToNext(state1)
    
    // Move through second card
    let (state2, _) = coordinator.submitAnswer("form1_eu", to: session)
    session = coordinator.advanceToNext(state2)
    
    // In mastery loop, should reuse cached person for card0
    #expect(session.phase == .masteryLoop)
    #expect(session.currentCard?.id == "card0")
    #expect(session.currentPerson == firstPerson)
    #expect(session.currentSubjectVariant == firstVariant)
}
```

**Step 2: Run test**

Run: `xcodebuild test -workspace viavereda.xcworkspace -scheme ViaVeredaApp -destination 'platform=iOS Simulator,name=iPhone 15' -only-testing:ViaVeredaCoreTests/SessionCoordinatorTests/cardPersonMapCacheWorks`
Expected: Test passes (implementation already done)

**Step 3: Commit**

```bash
git add Tests/ViaVeredaCoreTests/Services/SessionCoordinatorTests.swift
git commit -m "test: add cache validation test"
```

---

## Task 11: Write Test - Multiple Mastery Loop Iterations

**Files:**
- Modify: `Tests/ViaVeredaCoreTests/Services/SessionCoordinatorTests.swift`

**Step 1: Write test**

Add this test:

```swift
@Test("person stays consistent through multiple mastery loop iterations")
func personConsistentThroughMultipleMasteryIterations() {
    let coordinator = DefaultSessionCoordinator(cardPresenter: MockCardPresenter())
    let cards = makeTestCards(count: 2)
    let records: [String: PracticeRecord] = [:]
    var session = coordinator.createSession(cards: cards, practiceRecords: records)
    
    // Initial pass: answer card 0 incorrectly
    let initialPerson = session.currentPerson
    let initialVariant = session.currentSubjectVariant
    
    let (state1, _) = coordinator.submitAnswer("wrong", to: session)
    session = coordinator.advanceToNext(state1)
    
    let (state2, _) = coordinator.submitAnswer("form1_eu", to: session)
    session = coordinator.advanceToNext(state2)
    
    // Mastery loop iteration 1: answer incorrectly again
    #expect(session.phase == .masteryLoop)
    #expect(session.currentPerson == initialPerson)
    
    let (state3, _) = coordinator.submitAnswer("wrong", to: session)
    session = coordinator.advanceToNext(state3)
    
    // Mastery loop iteration 2: still same person
    #expect(session.phase == .masteryLoop)
    #expect(session.currentCard?.id == "card0")
    #expect(session.currentPerson == initialPerson)
    #expect(session.currentSubjectVariant == initialVariant)
    
    // Finally answer correctly
    let (state4, _) = coordinator.submitAnswer("form0_eu", to: session)
    session = coordinator.advanceToNext(state4)
    
    #expect(session.phase == .complete)
    #expect(session.cardRecords["card0"]?.lastReviewedPerson == nil)
}
```

**Step 2: Run test**

Run: `xcodebuild test -workspace viavereda.xcworkspace -scheme ViaVeredaApp -destination 'platform=iOS Simulator,name=iPhone 15' -only-testing:ViaVeredaCoreTests/SessionCoordinatorTests/personConsistentThroughMultipleMasteryIterations`
Expected: Test passes

**Step 3: Commit**

```bash
git add Tests/ViaVeredaCoreTests/Services/SessionCoordinatorTests.swift
git commit -m "test: add multiple mastery iterations test"
```

---

## Task 12: Run Full Test Suite

**Files:** N/A

**Step 1: Run all SessionCoordinator tests**

Run: `xcodebuild test -workspace viavereda.xcworkspace -scheme ViaVeredaApp -destination 'platform=iOS Simulator,name=iPhone 15' -only-testing:ViaVeredaCoreTests/SessionCoordinatorTests`
Expected: All tests pass

**Step 2: Run all ViaVeredaCore tests**

Run: `xcodebuild test -workspace viavereda.xcworkspace -scheme ViaVeredaApp -destination 'platform=iOS Simulator,name=iPhone 15' -only-testing:ViaVeredaCoreTests`
Expected: All tests pass

**Step 3: Run integration tests**

Run: `xcodebuild test -workspace viavereda.xcworkspace -scheme ViaVeredaApp -destination 'platform=iOS Simulator,name=iPhone 15' -only-testing:ViaVeredaIntegrationTests`
Expected: All tests pass

**Step 4: Document any failures**

If tests fail, document failures and investigate before proceeding.

---

## Task 13: Manual Verification - Build and Test in Simulator

**Files:** N/A

**Step 1: Build the app**

Run: `xcodebuild -workspace viavereda.xcworkspace -scheme ViaVeredaApp -destination 'platform=iOS Simulator,name=iPhone 15' build`
Expected: Build succeeds with no warnings

**Step 2: Launch simulator and test manually**

1. Open Xcode
2. Select iPhone 15 simulator
3. Run the app (Cmd+R)
4. Navigate to practice session
5. Answer a card incorrectly
6. Complete initial pass
7. Verify mastery loop shows same person/variant
8. Answer correctly
9. Start new session with same card
10. Verify person is randomized again

**Step 3: Document findings**

Create notes on manual testing results.

---

## Task 14: Update Documentation

**Files:**
- Create: `docs/testing/person-persistence-verification.md`

**Step 1: Create verification document**

```markdown
# Person Persistence Bug Fix - Verification Results

**Date:** [Current Date]
**Build:** [Build Number]
**Simulator:** iPhone 15 (iOS 18.0)

## Automated Test Results

- ✅ All SessionCoordinatorTests pass
- ✅ All ViaVeredaCoreTests pass  
- ✅ All ViaVeredaIntegrationTests pass

## Manual Verification

### Test Case 1: Person Persists in Mastery Loop
- **Steps:** Answer card incorrectly, complete initial pass, enter mastery loop
- **Expected:** Same person shown as initial failure
- **Result:** [Pass/Fail]

### Test Case 2: Person Cleared After Correct
- **Steps:** Complete mastery loop with correct answer, start new session
- **Expected:** Person randomized for next session
- **Result:** [Pass/Fail]

### Test Case 3: Multiple Mastery Iterations
- **Steps:** Answer incorrectly multiple times in mastery loop
- **Expected:** Person stays consistent across all iterations
- **Result:** [Pass/Fail]

## Known Issues

[Document any issues found]

## Migration Notes

SwiftData automatically migrated the schema:
- Added: `lastReviewedPerson: String?`
- Added: `lastReviewedSubjectVariant: String?`
- Removed: `personMistakeCounts: [String: Int]`

No data migration issues encountered.
```

**Step 2: Commit**

```bash
git add docs/testing/person-persistence-verification.md
git commit -m "docs: add person persistence verification results"
```

---

## Task 15: Final Cleanup and Review

**Files:** N/A

**Step 1: Check for unused code**

Search for any remaining references to `personMistakeCounts`:

Run: `grep -r "personMistakeCounts" Sources/ Tests/`
Expected: No results (all removed)

**Step 2: Run linter**

Run: `cd scripts && npm run lint`
Expected: No linting issues

**Step 3: Review all changes**

Run: `git log --oneline | head -20`
Expected: See all commits from this implementation

**Step 4: Create summary commit**

```bash
git commit --allow-empty -m "feat: person persistence bug fix complete

- Added lastReviewedPerson and lastReviewedSubjectVariant to PracticeRecord
- Added cardPersonMap cache to SessionState
- Implemented person selection with cache and persistence layers
- Person persists through mastery loop iterations
- Person cleared on correct answer for next session variety
- Removed deprecated personMistakeCounts field
- All tests passing
- Manual verification complete"
```

---

## Success Criteria

**Bug Fix:**
- ✅ Mastery loop shows same person as initial failure
- ✅ Person persists across multiple mastery attempts
- ✅ Person cleared after correct answer
- ✅ Session cache prevents redundant lookups

**Code Quality:**
- ✅ All tests passing (SessionCoordinator, Core, Integration)
- ✅ No compiler warnings
- ✅ No linting issues
- ✅ Clean separation of concerns (selection logic extracted)

**Performance:**
- ✅ No performance degradation
- ✅ Cache reduces redundant person selection calls

**Documentation:**
- ✅ Verification document created
- ✅ Manual testing results documented

---

## Notes

- SwiftData auto-migration handles optional field additions
- No custom migration code needed
- Old `personMistakeCounts` data is discarded (acceptable per design doc)
- Future analytics system will build up data naturally during practice
