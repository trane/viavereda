# Practice Analytics System

**Date:** 2025-12-31  
**Goal:** Add intelligent person selection via practice analytics  
**Prerequisite:** [Person Persistence Bug Fix](2025-12-31-person-persistence-bug-fix.md)

---

## Problem Statement

Person selection is currently random. We can improve learning by tracking user mistakes and intelligently selecting persons/tenses they struggle with.

**Opportunity:**
- Track global error patterns (not just per-card counts)
- Weight person selection by error rates
- Focus practice on weak areas automatically

---

## Solution Overview

**Analytics-Driven Person Selection:**

1. Track three granularity levels:
   - Person-level: "eu" error rate across all tenses/verbs
   - Person+Tense: "eu" + "presente" error rate
   - Person+Tense+Ending: "eu" + "presente" + "-ar verbs" error rate

2. Use layered weighting strategy:
   - Most specific layer with sufficient data (≥3 attempts) wins
   - Within layer, weight by error rate
   - Fall back to random if no analytics data

3. Update analytics only on **first attempts** (not mastery loop retries)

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

**File locations:**
- `Sources/ViaVeredaCore/Models/UserPracticeAnalytics.swift`
- `Sources/ViaVeredaCore/Models/VerbEnding.swift`

---

### Persistence Layer

**PracticeStatEntity (New SwiftData Entity)**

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

**Schema layers (examples):**
- `person="eu", tense=nil, ending=nil` → Layer 3 (person-level)
- `person="eu", tense="presente", ending=nil` → Layer 2 (person+tense)
- `person="eu", tense="presente", ending="ar"` → Layer 1 (person+tense+ending)

**File location:** `Sources/ViaVeredaCore/Data/PracticeStatEntity.swift`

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

**File location:** `Sources/ViaVeredaCore/Services/PracticeAnalyticsService.swift`

**Persistence strategy:**
- **In-memory:** Service keeps `UserPracticeAnalytics` snapshot, always current
- **Reads:** Zero DB queries during person selection (uses snapshot)
- **Writes:** Updates both snapshot + SwiftData rows on each attempt (actor-isolated)
- **Batch save:** `persist()` called on app background/terminate
- **Load:** Single fetch on service init builds snapshot from all user stat rows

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

## Integration with SessionCoordinator

**Add dependency:**
```swift
private let analyticsService: PracticeAnalyticsService
```

**Person selection logic (in `selectPersonForCard`):**
```swift
private func selectPersonForCard(_ card: ConjugationCard) async -> (Person, String) {
    let record = state.cardRecords[card.id]
    
    // 1. Check cache first (for current session)
    if let cached = state.cardPersonMap[card.id] {
        return cached
    }
    
    // 2. Check persisted person (mastery mode - from bug fix)
    if let personStr = record?.lastReviewedPerson,
       let person = Person(rawValue: personStr),
       let variant = record?.lastReviewedSubjectVariant {
        return (person, variant)
    }
    
    // 3. Analytics-weighted selection (NEW!)
    let analytics = await analyticsService.getAnalytics()
    return await cardPresenter.selectPerson(for: card, analytics: analytics)
}
```

**Update submitAnswer() to record analytics:**
```swift
public func submitAnswer(_ userAnswer: String) async -> AnswerResult {
    guard let currentCard = state.currentCard,
          let person = state.currentPerson else {
        // error handling...
    }
    
    let isCorrect = validateAnswer(userAnswer, currentCard, person)
    let isFirstAttempt = !state.incorrectCardIndices.contains(state.currentIndex)
    
    var record = state.cardRecords[currentCard.id] ?? PracticeRecord(...)
    
    // Record analytics on FIRST attempt only (NEW!)
    if isFirstAttempt {
        let verbEnding = extractEnding(from: currentCard.infinitive)
        await analyticsService.recordAttempt(
            person: person,
            tense: currentCard.tense,
            verbEnding: verbEnding,
            isCorrect: isCorrect
        )
    }
    
    // Person persistence logic (from bug fix, unchanged)
    if !isCorrect && isFirstAttempt {
        record.lastReviewedPerson = person.rawValue
        record.lastReviewedSubjectVariant = state.currentSubjectVariant
        state.cardPersonMap[currentCard.id] = (person, state.currentSubjectVariant ?? "")
    }
    
    if isCorrect {
        record.lastReviewedPerson = nil
        record.lastReviewedSubjectVariant = nil
        state.cardPersonMap.removeValue(forKey: currentCard.id)
    }
    
    state.cardRecords[currentCard.id] = record
    // ... rest of SM-2 logic
}
```

**Helper function:**
```swift
private func extractEnding(from infinitive: String) -> VerbEnding {
    if infinitive.hasSuffix("ar") { return .ar }
    if infinitive.hasSuffix("er") { return .er }
    return .ir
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

**3. Integration Tests**
- ✅ Analytics influence next card selection
- ✅ Verb ending extracted correctly for -ar, -er, -ir verbs
- ✅ Analytics only updated on first attempt, not mastery retries
- ✅ Person persistence + analytics work together seamlessly

**4. Performance Tests**
- ✅ Person selection is fast (no DB queries, uses snapshot)
- ✅ Analytics updates don't block UI (actor-isolated background context)

---

## Error Handling

| Scenario | Handling |
|----------|----------|
| Analytics entity missing | Create with default empty analytics |
| Analytics data corrupted | Log error, use empty analytics, continue |
| All error rates are 0% | Fall back to random selection |
| Person selection fails | Fall back to random selection |
| Persistence fails | Log error, continue with in-memory state |
| Verb ending extraction fails | Default to `.ar` (most common) |

---

## Performance Considerations

- **Fast person selection:** Zero DB queries (uses in-memory snapshot)
- **In-memory snapshot always current:** Updated synchronously on every attempt
- **Non-blocking updates:** Actor isolation with background ModelContext prevents UI blocking
- **Efficient writes:** 3 DB rows updated per attempt (actor-isolated, no MainActor hops)
- **Batch save:** Single `modelContext.save()` on app lifecycle events
- **Minimal memory footprint:** Snapshot dictionaries are small (~KB), entities are normalized
- **Type-safe queries:** Direct enum support eliminates string parsing

---

## Success Criteria

**Analytics Enhancement:**
- ✅ Global practice stats tracked accurately
- ✅ Person selection weighted by error patterns
- ✅ No performance degradation
- ✅ All tests pass

**User Experience:**
- ✅ Users practice persons they struggle with more frequently
- ✅ Learning accelerates through targeted practice
- ✅ Analytics feel "smart" without being obvious

**Code Quality:**
- ✅ Actor-isolated for thread safety
- ✅ Clean separation of concerns
- ✅ Comprehensive test coverage
- ✅ No regressions in person persistence functionality

---

## Future Enhancements (Out of Scope)

- Analytics dashboard showing error patterns
- Explicit "focus mode" for weak person+tense combinations
- Adaptive difficulty based on error rates
- Export analytics for external analysis
- Multi-user support (userId already in schema)
- Time-based decay of error rates (recent mistakes weighted more)
