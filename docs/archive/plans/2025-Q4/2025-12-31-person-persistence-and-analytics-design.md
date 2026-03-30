# Person Persistence and Practice Analytics Design

**Date:** 2025-12-31  
**Goal:** Fix mastery loop person inconsistency bug + add intelligent person selection via practice analytics

---

## Problem Statement

**Current Bug:** When a user gets a card wrong, the mastery loop shows a different person/variant than what they failed, making practice ineffective.

**Enhancement Opportunity:** Person selection is currently random. We can improve learning by tracking user mistakes and intelligently selecting persons/tenses they struggle with.

---

## Solution Overview

**Two-part solution:**

1. **Person Persistence (Bug Fix):** Store `lastReviewedPerson` on `PracticeRecord`, reuse during mastery loop, clear on success
2. **Analytics-Driven Selection (Enhancement):** Track global practice analytics, use layered weighting to select persons based on error patterns

**Behavior:**
- User gets card wrong with "eu" → Person "eu" persists through mastery loop
- User gets it right → Person cleared, next review uses analytics-weighted selection
- Analytics track: person-level, person+tense, and person+tense+ending error rates
- Selection algorithm: Most specific analytics layer with sufficient data wins

---

## Architecture

### Data Models

**1. UserPracticeAnalytics (In-Memory Snapshot)**

```swift
public struct UserPracticeAnalytics: Codable, Sendable {
    public var userId: String
    
    // Three levels of granularity - in-memory snapshot loaded from PracticeStatEntity
    public var personStats: [String: StatPair]              // "eu" -> (mistakes: 5, total: 20)
    public var personTenseStats: [String: StatPair]         // "eu:preterito" -> (3, 10)
    public var personTenseEndingStats: [String: StatPair]   // "eu:presente:ar" -> (2, 8)
    
    public init(userId: String = "default") {
        self.userId = userId
        self.personStats = [:]
        self.personTenseStats = [:]
        self.personTenseEndingStats = [:]
    }
}

public struct StatPair: Codable, Sendable {
    public var mistakes: Int
    public var totalAttempts: Int
    
    public var errorRate: Double { 
        totalAttempts > 0 ? Double(mistakes) / Double(totalAttempts) : 0.0 
    }
}
```

**2. VerbEnding (New Enum)**

```swift
public enum VerbEnding: String, Codable, Sendable {
    case ar
    case er
    case ir
}
```

**3. PracticeRecord (Modified)**

Add fields:
```swift
public var lastReviewedPerson: String?
public var lastReviewedSubjectVariant: String?
```

Remove field (immediately, no migration):
```swift
// REMOVED: public var personMistakeCounts: [String: Int]  // Replaced by global analytics
```

**4. SessionState (Modified)**

Add field:
```swift
public var cardPersonMap: [String: (person: Person, variant: String)]  // In-session cache
```

**Cache management:**
- Set when person selected for a card
- Cleared when `lastReviewedPerson` cleared (on correct answer)
- Empty on session initialization

---

### Services

**PracticeAnalyticsService (Actor with Owned Context)**

```swift
public actor PracticeAnalyticsService {
    private let modelContext: ModelContext  // Background context, actor-isolated
    private var analytics: UserPracticeAnalytics  // In-memory snapshot for fast reads
    private let userId: String
    
    // Load analytics from SwiftData on init
    public init(modelContext: ModelContext, userId: String = "default") async {
        self.modelContext = modelContext
        self.userId = userId
        self.analytics = await Self.loadAnalytics(from: modelContext, userId: userId)
    }
    
    // FAST: Returns snapshot, no DB query
    public func getAnalytics() -> UserPracticeAnalytics {
        return analytics
    }
    
    // Called by SessionCoordinator on FIRST attempt only
    public func recordAttempt(
        person: Person,
        tense: Tense,
        verbEnding: VerbEnding,
        isCorrect: Bool
    ) {
        // Update in-memory snapshot first (always current)
        updatePersonStats(person, isCorrect)
        updatePersonTenseStats(person, tense, isCorrect)
        updatePersonTenseEndingStats(person, tense, verbEnding, isCorrect)
        
        // Update SwiftData entities (3 rows)
        updateEntity(person: person, tense: nil, ending: nil, isCorrect: isCorrect)
        updateEntity(person: person, tense: tense, ending: nil, isCorrect: isCorrect)
        updateEntity(person: person, tense: tense, ending: verbEnding, isCorrect: isCorrect)
    }
    
    // Batch save on app background/terminate
    public func persist() throws {
        try modelContext.save()
    }
    
    // MARK: - Private Helpers
    
    private func updatePersonStats(_ person: Person, _ isCorrect: Bool) {
        let key = person.rawValue
        var stat = analytics.personStats[key] ?? StatPair(mistakes: 0, totalAttempts: 0)
        stat.totalAttempts += 1
        if !isCorrect { stat.mistakes += 1 }
        analytics.personStats[key] = stat
    }
    
    private func updatePersonTenseStats(_ person: Person, _ tense: Tense, _ isCorrect: Bool) {
        let key = "\(person.rawValue):\(tense.rawValue)"
        var stat = analytics.personTenseStats[key] ?? StatPair(mistakes: 0, totalAttempts: 0)
        stat.totalAttempts += 1
        if !isCorrect { stat.mistakes += 1 }
        analytics.personTenseStats[key] = stat
    }
    
    private func updatePersonTenseEndingStats(
        _ person: Person, 
        _ tense: Tense, 
        _ verbEnding: VerbEnding, 
        _ isCorrect: Bool
    ) {
        let key = "\(person.rawValue):\(tense.rawValue):\(verbEnding.rawValue)"
        var stat = analytics.personTenseEndingStats[key] ?? StatPair(mistakes: 0, totalAttempts: 0)
        stat.totalAttempts += 1
        if !isCorrect { stat.mistakes += 1 }
        analytics.personTenseEndingStats[key] = stat
    }
    
    private func updateEntity(person: Person, tense: Tense?, ending: VerbEnding?, isCorrect: Bool) {
        let key = PracticeStatEntity.makeKey(userId: userId, person: person, tense: tense, ending: ending)
        let predicate = #Predicate<PracticeStatEntity> { $0.id == key }
        
        if let entity = try? modelContext.fetch(FetchDescriptor(predicate: predicate)).first {
            entity.totalAttempts += 1
            if !isCorrect { entity.mistakes += 1 }
        } else {
            let newEntity = PracticeStatEntity(userId: userId, person: person, tense: tense, ending: ending)
            newEntity.totalAttempts = 1
            newEntity.mistakes = isCorrect ? 0 : 1
            modelContext.insert(newEntity)
        }
    }
    
    private static func loadAnalytics(from context: ModelContext, userId: String) -> UserPracticeAnalytics {
        let predicate = #Predicate<PracticeStatEntity> { $0.userId == userId }
        let entities = (try? context.fetch(FetchDescriptor(predicate: predicate))) ?? []
        
        var analytics = UserPracticeAnalytics(userId: userId)
        for entity in entities {
            let stat = StatPair(mistakes: entity.mistakes, totalAttempts: entity.totalAttempts)
            let key = PracticeStatEntity.makeKey(userId: userId, person: entity.person, tense: entity.tense, ending: entity.ending)
            
            if entity.ending != nil {
                analytics.personTenseEndingStats[key] = stat
            } else if entity.tense != nil {
                analytics.personTenseStats[key] = stat
            } else {
                analytics.personStats[entity.person.rawValue] = stat
            }
        }
        return analytics
    }
}
```

---

### Person Selection Algorithm

**Updated CardPresenter Protocol:**

```swift
public protocol CardPresenter: Sendable {
    func selectPerson(
        for card: ConjugationCard,
        analytics: UserPracticeAnalytics
    ) async -> (person: Person, subjectVariant: String)
}
```

**Layered Weighting Strategy:**

1. **Layer 1 (Most Specific):** Person + Tense + Ending stats
   - Key: `"{person}:{tense}:{ending}"` (e.g., "eu:presente:ar")
   - Use if any person has ≥3 total attempts at this layer
   
2. **Layer 2:** Person + Tense stats
   - Key: `"{person}:{tense}"` (e.g., "eu:preterito")
   - Use if Layer 1 insufficient and ≥3 attempts at this layer
   
3. **Layer 3:** Person-level stats
   - Key: `"{person}"` (e.g., "eu")
   - Use if Layer 2 insufficient and ≥3 attempts at this layer
   
4. **Layer 4 (Fallback):** Pure random
   - No analytics data or all layers below threshold

**Weighting Formula:**

Within the selected layer, use error rates to weight selection:
```
For each person P:
  weight(P) = errorRate(P)
  
probability(P) = weight(P) / sum(all weights)
```

**Example:**
- "eu": 40% error rate → 40% selection probability
- "você": 30% error rate → 30% selection probability  
- "nós": 20% error rate → 20% selection probability
- "eles": 10% error rate → 10% selection probability

**Special case:** If all error rates are 0%, fall back to random selection.

---

## Mastery Loop Person Persistence Flow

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
    Reuse person      Call selectPerson()
    (mastery mode)    with analytics
           ↓                 ↓
    Set state.currentPerson
           ↓
    Cache in cardPersonMap
```

### On Incorrect Answer (First Attempt)

```
submitAnswer() detects isCorrect=false, isFirstAttempt=true
    ↓
analyticsService.recordAttempt(person, tense, ending, isCorrect: false)
    ↓
record.lastReviewedPerson = person.rawValue
record.lastReviewedSubjectVariant = variant
    ↓
Add to incorrectCardIndices
```

### During Mastery Loop

```
advanceToNext() in mastery loop
    ↓
Check record.lastReviewedPerson → FOUND
    ↓
Reuse same person (no new selection)
    ↓
User sees identical question
```

### On Correct Answer

```
submitAnswer() detects isCorrect=true
    ↓
If isFirstAttempt: analyticsService.recordAttempt(..., isCorrect: true)
    ↓
Clear person for variety on next review:
record.lastReviewedPerson = nil
record.lastReviewedSubjectVariant = nil
```

---

## Persistence Layer

### New Files

1. **`Sources/ViaVeredaCore/Models/UserPracticeAnalytics.swift`**
   - Value type: `UserPracticeAnalytics` (in-memory snapshot)
   - Value type: `StatPair`

2. **`Sources/ViaVeredaCore/Models/VerbEnding.swift`**
   - Enum: `VerbEnding` (.ar, .er, .ir)

3. **`Sources/ViaVeredaCore/Data/PracticeStatEntity.swift`**
   - SwiftData entity (normalized schema)

4. **`Sources/ViaVeredaCore/Services/PracticeAnalyticsService.swift`**
   - Actor-isolated service with owned ModelContext

### SwiftData Entity (Normalized Schema)

```swift
@Model
public final class PracticeStatEntity {
    let userId: String
    let person: Person              // Direct enum support!
    let tense: Tense?              // nil = person-only stat (Layer 3)
    let ending: VerbEnding?        // nil = no ending scope (Layer 2)
    
    var mistakes: Int
    var totalAttempts: Int
    
    @Attribute(.unique) var id: String  // Composite key: "userId:person:tense?:ending?"
    
    var errorRate: Double {
        totalAttempts > 0 ? Double(mistakes) / Double(totalAttempts) : 0.0
    }
    
    init(userId: String, person: Person, tense: Tense?, ending: VerbEnding?) {
        self.userId = userId
        self.person = person
        self.tense = tense
        self.ending = ending
        self.mistakes = 0
        self.totalAttempts = 0
        self.id = Self.makeKey(userId: userId, person: person, tense: tense, ending: ending)
    }
    
    static func makeKey(userId: String, person: Person, tense: Tense?, ending: VerbEnding?) -> String {
        var parts = [userId, person.rawValue]
        if let t = tense { parts.append(t.rawValue) }
        if let e = ending { parts.append(e.rawValue) }
        return parts.joined(separator: ":")
    }
}
```

**Schema layers:**
- `person="eu", tense=nil, ending=nil` → Layer 3 (person-level)
- `person="eu", tense="presente", ending=nil` → Layer 2 (person+tense)
- `person="eu", tense="presente", ending="ar"` → Layer 1 (person+tense+ending)

### Persistence Strategy

- **In-memory:** `PracticeAnalyticsService` keeps `UserPracticeAnalytics` snapshot, always current
- **Reads:** Zero DB queries during person selection (uses snapshot)
- **Writes:** Updates both snapshot + SwiftData rows on each attempt (actor-isolated)
- **Batch save:** `persist()` called on app background/terminate
- **Load:** Single fetch on service init builds snapshot from all user stat rows

---

## Modified Files

### SessionCoordinator Changes

**Add dependency:**
```swift
private let analyticsService: PracticeAnalyticsService
```

**Person selection logic (shared by createSession & advanceToNext):**
```swift
private func selectPersonForCard(_ card: ConjugationCard) async -> (Person, String) {
    let record = state.cardRecords[card.id]
    
    // 1. Check cache first (for current session)
    if let cached = state.cardPersonMap[card.id] {
        return cached
    }
    
    // 2. Check persisted person (mastery mode)
    if let personStr = record?.lastReviewedPerson,
       let person = Person(rawValue: personStr),
       let variant = record?.lastReviewedSubjectVariant {
        return (person, variant)
    }
    
    // 3. Analytics-weighted selection
    let analytics = await analyticsService.getAnalytics()
    return await cardPresenter.selectPerson(for: card, analytics: analytics)
}
```

**Update submitAnswer() with cache management:**
```swift
public func submitAnswer(_ userAnswer: String) async -> AnswerResult {
    guard let currentCard = state.currentCard,
          let person = state.currentPerson else {
        // error handling...
    }
    
    let isCorrect = validateAnswer(userAnswer, currentCard, person)
    let isFirstAttempt = !state.incorrectCardIndices.contains(state.currentIndex)
    
    var record = state.cardRecords[currentCard.id] ?? PracticeRecord(...)
    
    // Record analytics on FIRST attempt only
    if isFirstAttempt {
        let verbEnding = extractEnding(from: currentCard.infinitive)
        await analyticsService.recordAttempt(
            person: person,
            tense: currentCard.tense,
            verbEnding: verbEnding,
            isCorrect: isCorrect
        )
    }
    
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
        state.cardPersonMap.removeValue(forKey: currentCard.id)  // Cache cleanup
    }
    
    state.cardRecords[currentCard.id] = record
    // ... rest of SM-2 logic
}
```

---

## Testing Strategy

### Unit Tests

**1. Analytics Service Tests**
- ✅ Recording first-attempt mistake increments all three stat levels
- ✅ Recording first-attempt success increments totals, not mistakes
- ✅ Error rate calculation correct
- ✅ Concurrent updates handled safely (actor isolation)
- ✅ Persist and load round-trip

**2. Person Selection Tests**
- ✅ Layer 1 (ending-specific) used when ≥3 attempts available
- ✅ Falls back to Layer 2 (tense-specific) when Layer 1 insufficient
- ✅ Falls back to Layer 3 (person-level) when Layer 2 insufficient
- ✅ Falls back to random when no analytics data
- ✅ Weighted selection favors higher error rates
- ✅ All-zero error rates fall back to random

**3. Mastery Loop Persistence Tests**
- ✅ Person sticks through multiple mastery loop iterations
- ✅ Person cleared on correct answer
- ✅ Person persists across simulated app restart
- ✅ Cache (`cardPersonMap`) works correctly
- ✅ Analytics only updated on first attempt, not mastery retries

**4. Integration Tests**
- ✅ Full flow: wrong answer → mastery loop → same person → correct → cleared
- ✅ Analytics influence next card selection
- ✅ Verb ending extracted correctly for -ar, -er, -ir verbs

---

## Error Handling

| Scenario | Handling |
|----------|----------|
| Analytics entity missing | Create with default empty analytics |
| Analytics data corrupted | Log error, use empty analytics, continue |
| All error rates are 0% | Fall back to random selection |
| Person selection fails | Fall back to random selection |
| Persistence fails | Log error, continue with in-memory state |

---

## Migration Strategy

**Fresh Start Analytics - No Data Migration**

**Existing `personMistakeCounts` removal:**
- ❌ No migration of old data
- ✅ Remove immediately from `PracticeRecord` and `PracticeRecordEntity`
- **Rationale:** Old data was per-card local counts, new system is global error-rate analytics. Not comparable or worth migrating.
- **Impact:** Analytics start empty, build up naturally during practice sessions

**SwiftData schema changes:**
1. **Add to PracticeRecordEntity:**
   - `lastReviewedPerson: String?` (nil default)
   - `lastReviewedSubjectVariant: String?` (nil default)
   
2. **Remove from PracticeRecordEntity:**
   - `personMistakeCounts: [String: Int]` ← Deleted immediately
   
3. **New entity:**
   - `PracticeStatEntity` with composite unique key
   - Empty on first launch, populated as users practice

**Auto-migration:** SwiftData handles new optional fields automatically (nil defaults). No custom migration code needed.

---

## Performance Considerations

- **Fast person selection:** Zero DB queries (uses in-memory snapshot)
- **In-memory snapshot always current:** Updated synchronously on every attempt
- **Non-blocking updates:** Actor isolation with background ModelContext prevents UI blocking
- **Efficient writes:** 3 DB rows updated per attempt (actor-isolated, no MainActor hops)
- **Batch save:** Single `modelContext.save()` on app lifecycle events
- **Minimal memory footprint:** Snapshot dictionaries are small (~KB), entities are normalized
- **Session caching:** `cardPersonMap` avoids repeated person selection lookups
- **Type-safe queries:** Direct enum support eliminates string parsing

---

## Future Enhancements (Out of Scope)

- Analytics dashboard showing error patterns
- Explicit "focus mode" for weak person+tense combinations
- Adaptive difficulty based on error rates
- Export analytics for external analysis
- Multi-user support (userId already in schema)

---

## Success Criteria

**Bug Fix:**
- ✅ Mastery loop shows same person as initial failure
- ✅ Person persists across multiple mastery attempts
- ✅ Person cleared after correct answer

**Analytics Enhancement:**
- ✅ Global practice stats tracked accurately
- ✅ Person selection weighted by error patterns
- ✅ No performance degradation
- ✅ All tests pass

**Code Quality:**
- ✅ Actor-isolated for thread safety
- ✅ Clean separation of concerns
- ✅ Comprehensive test coverage
- ✅ No regressions in existing functionality
