# Person Persistence Bug Fix

**Date:** 2025-12-31  
**Goal:** Fix mastery loop person inconsistency bug  
**Related:** [Practice Analytics Design](2025-12-31-practice-analytics-system.md) (future enhancement)

---

## Problem Statement

**Current Bug:** When a user gets a card wrong, the mastery loop shows a different person/variant than what they failed, making practice ineffective.

**Example:**
1. User sees "eu falo" and answers incorrectly
2. Card goes to mastery queue
3. User encounters the same verb again but sees "nós falamos" instead
4. User can't learn from their specific mistake with "eu"

---

## Solution Overview

Store `lastReviewedPerson` and `lastReviewedSubjectVariant` on `PracticeRecord`. When a card is answered incorrectly:
- Persist the person/variant used
- Reuse that same person/variant throughout the mastery loop
- Clear the stored person when answered correctly

This ensures users practice the exact form they got wrong until they master it.

---

## Data Model Changes

### PracticeRecord (Modified)

Add fields:
```swift
public var lastReviewedPerson: String?
public var lastReviewedSubjectVariant: String?
```

Remove field (immediately, no migration needed):
```swift
// REMOVED: public var personMistakeCounts: [String: Int]  
// Reason: Local per-card counts being replaced by global analytics in future enhancement
```

### SessionState (Modified)

Add field:
```swift
public var cardPersonMap: [String: (person: Person, variant: String)]  // In-session cache
```

**Cache management:**
- Set when person selected for a card
- Cleared when `lastReviewedPerson` cleared (on correct answer)
- Empty on session initialization

**Purpose:** Avoid re-selecting person multiple times during same session, even before persistence.

---

## Person Persistence Flow

### Initial Card Presentation

```
createSession() or advanceToNext() encounters card
    ↓
Check record.lastReviewedPerson
    ↓
┌─────────────────────────────────────┐
│ lastReviewedPerson is set?          │
└──────────┬──────────────────┬───────┘
          YES               NO
           ↓                 ↓
    Reuse person      selectPerson()
    (mastery mode)    (random or analytics*)
           ↓                 ↓
    Set state.currentPerson
           ↓
    Cache in cardPersonMap
```

_*Analytics-based selection is a future enhancement. For this bug fix, use existing random selection._

### On Incorrect Answer (First Attempt)

```
submitAnswer() detects isCorrect=false, isFirstAttempt=true
    ↓
record.lastReviewedPerson = person.rawValue
record.lastReviewedSubjectVariant = variant
    ↓
Cache in cardPersonMap[currentCard.id]
    ↓
Add to incorrectCardIndices (existing SM-2 logic)
```

### During Mastery Loop

```
advanceToNext() in mastery loop
    ↓
Check record.lastReviewedPerson → FOUND
    ↓
Reuse same person (no new selection)
    ↓
User sees identical question with same person
```

### On Correct Answer

```
submitAnswer() detects isCorrect=true
    ↓
Clear person for variety on next review:
record.lastReviewedPerson = nil
record.lastReviewedSubjectVariant = nil
    ↓
Clear cache: cardPersonMap.removeValue(forKey: currentCard.id)
```

---

## Implementation Details

### SessionCoordinator Changes

**Person selection logic (shared by createSession & advanceToNext):**
```swift
private func selectPersonForCard(_ card: ConjugationCard) async -> (Person, String) {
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
    
    // 3. Fallback to existing person selection
    // NOTE: Future enhancement will use analytics-weighted selection here
    return await cardPresenter.selectPerson(for: card)
}
```

**Update submitAnswer() with persistence and cache management:**
```swift
public func submitAnswer(_ userAnswer: String) async -> AnswerResult {
    guard let currentCard = state.currentCard,
          let person = state.currentPerson else {
        // error handling...
    }
    
    let isCorrect = validateAnswer(userAnswer, currentCard, person)
    let isFirstAttempt = !state.incorrectCardIndices.contains(state.currentIndex)
    
    var record = state.cardRecords[currentCard.id] ?? PracticeRecord(...)
    
    // Persist person + cache on incorrect first attempt
    if !isCorrect && isFirstAttempt {
        record.lastReviewedPerson = person.rawValue
        record.lastReviewedSubjectVariant = state.currentSubjectVariant
        state.cardPersonMap[currentCard.id] = (person, state.currentSubjectVariant ?? "")
    }
    
    // Clear person + cache on correct answer
    if isCorrect {
        record.lastReviewedPerson = nil
        record.lastReviewedSubjectVariant = nil
        state.cardPersonMap.removeValue(forKey: currentCard.id)
    }
    
    state.cardRecords[currentCard.id] = record
    // ... rest of existing SM-2 logic
}
```

---

## Persistence Layer

### SwiftData Changes

**PracticeRecordEntity modifications:**
1. **Add fields:**
   - `lastReviewedPerson: String?` (nil default)
   - `lastReviewedSubjectVariant: String?` (nil default)
   
2. **Remove field:**
   - `personMistakeCounts: [String: Int]` ← Deleted immediately (see Migration Strategy)

**Auto-migration:** SwiftData handles new optional fields automatically (nil defaults). No custom migration code needed.

---

## Migration Strategy

**Fresh Start - No Data Migration**

**Rationale for removing `personMistakeCounts` without migration:**
- Old data was local per-card mistake counts
- New system will use global analytics (future enhancement)
- Data structures not comparable or worth migrating
- Analytics will build up naturally during practice

**Impact:**
- Existing users: Mastery loop behavior improves immediately
- Person selection: Falls back to random (unchanged from current behavior)
- No data loss: SM-2 scheduling data (intervals, ease factor, etc.) preserved

---

## Testing Strategy

### Unit Tests

**1. Mastery Loop Persistence Tests**
- ✅ Person sticks through multiple mastery loop iterations
- ✅ Person cleared on correct answer
- ✅ Person persists across simulated session restart
- ✅ Cache (`cardPersonMap`) works correctly for same-session lookups

**2. Session Cache Tests**
- ✅ Cache hit avoids redundant person selection
- ✅ Cache cleared when person persistence cleared
- ✅ Cache empty on new session initialization

**3. Integration Tests**
- ✅ Full flow: wrong answer → mastery loop → same person → correct → cleared
- ✅ Multiple incorrect attempts show consistent person
- ✅ Correct answer allows person variety on next review

---

## Error Handling

| Scenario | Handling |
|----------|----------|
| Person string invalid (can't parse to enum) | Fall back to random selection, log warning |
| Person persistence fails | Log error, continue with in-memory state |
| Cache corruption | Clear cache, continue with persisted person |
| Both cache and persistence fail | Fall back to random selection |

---

## Success Criteria

**Bug Fix:**
- ✅ Mastery loop shows same person as initial failure
- ✅ Person persists across multiple mastery attempts
- ✅ Person cleared after correct answer
- ✅ Session cache prevents redundant lookups

**Code Quality:**
- ✅ Clean separation of concerns
- ✅ Comprehensive test coverage
- ✅ No regressions in existing SM-2 functionality

**Performance:**
- ✅ No performance degradation
- ✅ Cache reduces redundant person selection calls

---

## Future Enhancements

This bug fix provides the foundation for the [Practice Analytics System](2025-12-31-practice-analytics-system.md), which will:
- Track global error patterns by person/tense/ending
- Use analytics to intelligently select persons users struggle with
- Replace random selection with weighted error-rate selection

The person persistence mechanism implemented here will work seamlessly with analytics-driven selection.
