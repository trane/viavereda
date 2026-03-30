# Thesaurus/Synonym Lookup for PT-EN Translation Validation

*Created: 2026-01-20*
*Status: Open for discussion*

## Problem Statement

In vocabulary practice (PT-EN direction), users sometimes enter answers that are semantically correct but not in our stored translations. For example:

- **Word:** transitar (context: academic year)
- **Stored translation:** "to advance/progress"
- **User's answer:** "graduate"
- **Result:** Marked wrong

"Graduate" is arguably a valid synonym in the academic year context (students "graduate" or "advance" to the next year), but the current validator has no way to know this.

This is different from the "same translation, multiple contexts" problem (documented in `2026-01-20-same-translation-multiple-contexts.md`) which deals with identical translations across contexts. This document explores how to handle **semantically equivalent but differently-worded answers**.

## Current State Analysis

### Answer Validation Logic

The current validator (`VocabAnswerValidator.swift`) supports:

1. **Exact matching** (case-insensitive, whitespace-normalized)
2. **Inline synonyms** - translations can contain " / " separated alternatives
   - Example: `"free-throw lane / paint"` accepts both "free-throw lane" and "paint"
3. **Infinitive flexibility** - "to blackmail" also accepts "blackmail"
4. **Hyphen normalization** - "free-throw lane" matches "free throw lane"

```swift
public func matchesAnySynonym(answer: String, translation: String) -> Bool {
    let synonyms = translation
        .components(separatedBy: " / ")
        .map { normalizeForSynonymComparison($0) }
    // ... match against any synonym
}
```

### Current Data Structure

From `VocabCard.swift`:

```swift
public struct VocabMeaning: Codable, Sendable, Equatable {
    public let english: String       // e.g., "to advance/progress"
    public let cefrLevel: CEFRLevel
    public let context: String?      // e.g., "academic year"
    public let examples: [String]
}
```

Synonyms are currently embedded in the `english` field using " / " separators. There is no separate synonyms field.

### How Synonyms Enter the System

1. **Pipeline input** (`vocabulary.csv`): Authors can include synonyms directly
   - Example: `transitar,to pass through / to transit,,`

2. **LLM enrichment**: The pipeline can generate additional meanings, but doesn't systematically expand synonyms

3. **Manual data fixes**: Synonyms like "pinky" for "little finger" were added via commits:
   - `vocab-data.json` shows: `"english": "little finger / pinky"`

## The Transitar Case Study

Current data for "transitar" (from `vocab-data.json`):

```json
{
  "id": "transitar-001",
  "baseWord": "transitar",
  "meanings": [
    {
      "english": "to travel/move",
      "context": "vehicles, people"
    },
    {
      "english": "to advance/progress",
      "context": "academic year"
    },
    {
      "english": "to pass through",
      "context": "goods, cargo"
    }
  ]
}
```

In the "academic year" context, "graduate" could reasonably be accepted because:
- Brazilian Portuguese uses "transitar de ano" for advancing/progressing to the next school year
- In English, "to graduate to the next year" is a common colloquial expression
- The semantic intent is the same: moving forward in academic standing

However, "graduate" in English also has the distinct meaning of "completing a program and receiving a diploma", which "transitar" does NOT mean. This illustrates the challenge of context-dependent synonyms.

## Potential Approaches

### Approach A: Expand Inline Synonyms in Data Pipeline

**How it works:**
- During LLM enrichment, prompt the LLM to generate common synonyms
- Store all synonyms in the existing " / " format
- Example: `"to advance / progress / graduate (to next year) / move up"`

**Data structure change:** None - uses existing format

**Implementation:**
1. Update LLM prompts in `scripts/lib/llm-enrichment.ts` to request synonyms
2. Add synonym generation to pipeline flow
3. Optionally add manual synonym lists for common domain terms

**Pros:**
- No iOS code changes needed
- Uses existing validation logic
- Synonyms are version-controlled and reviewable
- Works offline

**Cons:**
- Data size increases (~10-20% per meaning?)
- LLM-generated synonyms may include false positives
- Context-dependent synonyms are hard to express in flat list
- Manual curation required to maintain quality

**Estimated effort:** Low-Medium

---

### Approach B: Add Separate Synonyms Field with Context Markers

**How it works:**
- Add a dedicated `synonyms` field to `VocabMeaning`
- Each synonym can optionally include context notes
- Validator checks both `english` and `synonyms` arrays

**Data structure change:**

```swift
public struct VocabMeaning: Codable, Sendable, Equatable {
    public let english: String
    public let cefrLevel: CEFRLevel
    public let context: String?
    public let examples: [String]
    public let synonyms: [Synonym]?  // NEW
}

public struct Synonym: Codable, Sendable, Equatable {
    public let word: String
    public let note: String?  // e.g., "informal", "colloquial", "Brazilian"
}
```

**JSON example:**

```json
{
  "english": "to advance/progress",
  "context": "academic year",
  "synonyms": [
    { "word": "graduate", "note": "colloquial - to next year only" },
    { "word": "move up", "note": null },
    { "word": "pass", "note": "informal" }
  ]
}
```

**Pros:**
- Clean separation of primary vs alternate translations
- Context notes help curators understand why synonym is valid
- Backward compatible (synonyms field optional)
- Enables richer feedback to users ("You said 'graduate' - that works! The more precise term is...")

**Cons:**
- Requires iOS code changes (loader, validator, tests)
- More complex data structure
- Still requires curation effort
- Increases JSON size

**Estimated effort:** Medium

---

### Approach C: Runtime Thesaurus Lookup via External API

**How it works:**
- When user answer doesn't match stored translations, query a thesaurus API
- Check if user's answer is a synonym of any stored translation
- Accept if thesaurus confirms semantic equivalence

**Potential APIs:**
- **WordNet** (via Princeton): Academic, comprehensive, free
- **Datamuse API**: Fast, free tier, modern REST API
- **Big Huge Thesaurus**: Free tier available
- **Words API**: Comprehensive but paid

**Example flow:**

```
User enters: "graduate"
Stored translation: "to advance"

1. No exact match found
2. Query thesaurus: GET /words/advance/synonyms
3. Response includes: ["progress", "proceed", "move forward", ...]
4. "graduate" not in synonyms for "advance"
5. Query reverse: GET /words/graduate/synonyms
6. Response includes: ["advance", "progress", ...]
7. Match found! Accept answer.
```

**Pros:**
- No data curation needed
- Comprehensive synonym coverage
- Adapts to language evolution
- Minimal data size impact

**Cons:**
- **Requires network connectivity** (problematic for offline learning)
- API rate limits and costs
- Latency adds to response time
- Context-agnostic (thesaurus doesn't know "academic year" context)
- May accept inappropriate synonyms (false positives)
- Privacy concerns (sending user answers to third party)

**Estimated effort:** Medium-High

---

### Approach D: Local Synonym Database (WordNet/SQLite)

**How it works:**
- Bundle a subset of WordNet or similar thesaurus data with the app
- Query locally at runtime
- Use word sense disambiguation to handle context

**Implementation:**
1. Extract relevant WordNet synsets for educational vocabulary
2. Convert to SQLite or custom binary format
3. Bundle with app (estimated 5-15MB compressed)
4. Query at validation time

**Pros:**
- Works offline
- Fast local lookups
- No API costs or rate limits
- More control over synonym quality

**Cons:**
- Significant bundle size increase
- WordNet data may be dated or overly academic
- Requires building/maintaining extraction pipeline
- Word sense disambiguation is hard
- Still context-agnostic without additional work

**Estimated effort:** High

---

### Approach E: AI-Assisted Synonym Generation During Pipeline

**How it works:**
- During vocabulary pipeline, use LLM to generate context-aware synonyms
- LLM receives: word, translation, context, example sentences
- LLM generates: synonyms appropriate for that specific context
- Store generated synonyms in data (like Approach A or B)

**Example prompt:**

```
Word: transitar
Translation: to advance/progress
Context: academic year
Examples:
- "O aluno no transitou de ano por faltar muito s aulas."
- "Ela transita para o ensino mdio este ano."

Generate 3-5 English synonyms that a learner might naturally use
for this specific context. Include both formal and colloquial options.
Mark any that are only valid in this specific context.
```

**Expected output:**

```json
{
  "synonyms": [
    { "word": "progress", "universally_valid": true },
    { "word": "advance", "universally_valid": true },
    { "word": "move up", "universally_valid": true },
    { "word": "graduate", "universally_valid": false, "note": "only for year-to-year advancement" },
    { "word": "pass", "universally_valid": false, "note": "informal, may imply just passing exams" }
  ]
}
```

**Pros:**
- Context-aware synonyms (LLM sees examples)
- Can distinguish universal vs context-specific
- One-time cost during pipeline (not runtime)
- Human-reviewable output
- Works offline in app

**Cons:**
- LLM may hallucinate invalid synonyms
- Requires manual review/curation
- Increases pipeline complexity
- Cost per word during generation

**Estimated effort:** Medium

## Comparison Matrix

| Approach | Offline | Context-Aware | Curation Effort | iOS Changes | Data Size | Accuracy Risk |
|----------|---------|---------------|-----------------|-------------|-----------|---------------|
| A: Inline expansion | Yes | No | High | None | +10-20% | Medium (LLM hallucination) |
| B: Synonyms field | Yes | Partial | High | Medium | +10-20% | Low (curated) |
| C: External API | No | No | None | Medium | None | High (overmatch) |
| D: Local WordNet | Yes | No | Low | High | +5-15MB | Medium (sense ambiguity) |
| E: Pipeline LLM | Yes | Yes | Medium | Low-Medium | +10-20% | Medium (needs review) |

## Data Structure Considerations

### If Adding a Synonyms Field (Approaches B, E)

The current `VocabMeaning` has `english: String` that supports " / " separators. Options:

1. **Keep " / " format, add separate `synonyms` array for additional terms**
   - `english`: "to advance/progress" (primary, displayed)
   - `synonyms`: ["graduate", "move up"] (hidden, validation only)

2. **Migrate to explicit `primaryTranslation` + `alternates` + `synonyms`**
   - Cleaner but bigger migration

3. **Use `english` for primary only, move all alternates to `synonyms`**
   - Breaking change, needs loader update

**Recommendation:** Option 1 is most backward-compatible.

### Schema Change Proposal

```typescript
// In vocabulary.jsonl / VocabMeaning
interface JSONLMeaning {
  translation: string;         // Primary translation (may contain " / ")
  synonyms?: string[];         // Additional accepted answers
  synonymNotes?: Record<string, string>;  // Optional notes per synonym
  examples: string[];
  cefr: string;
  context?: string;
}
```

iOS model change:

```swift
public struct VocabMeaning: Codable, Sendable, Equatable {
    public let english: String
    public let cefrLevel: CEFRLevel
    public let context: String?
    public let examples: [String]
    public let synonyms: [String]?  // NEW - optional array
}
```

Validator change:

```swift
public func validatePtToEnAnswer(card: VocabCard, answer: String) -> Bool {
    return card.meanings.contains { meaning in
        // Check primary translation (with existing " / " support)
        if matchesAnySynonym(answer: answer, translation: meaning.english) {
            return true
        }
        // Check synonyms array
        if let synonyms = meaning.synonyms {
            return synonyms.contains { matchesAnySynonym(answer: answer, translation: $0) }
        }
        return false
    }
}
```

## Open Questions

### Pedagogical Questions

1. **Should we tell users when they used a synonym?**
   - "Correct! 'Graduate' works here. The primary term is 'to advance'."
   - Pro: Educational
   - Con: May feel pedantic

2. **Should synonym acceptance be configurable?**
   - "Strict mode": Only accept primary translations
   - "Lenient mode": Accept all synonyms
   - User preference in Settings?

3. **How do we handle partial synonyms?**
   - "to pass" partially overlaps with "to advance" in academic contexts
   - Accept or reject?

### Technical Questions

4. **How do we prevent synonym explosion?**
   - "house" could have dozens of synonyms (home, dwelling, residence, abode, domicile...)
   - Should we limit to common/learner-appropriate synonyms?

5. **How do we handle multi-word synonyms?**
   - "move up a grade" vs "advance" vs "graduate to the next year"
   - Phrase matching is harder than word matching

6. **Should synonyms be CEFR-tagged?**
   - "abode" is less common than "home"
   - Accept simpler synonym at A1 but require precise term at B2?

### Process Questions

7. **Who curates synonyms?**
   - Automated only (LLM)?
   - Manual review required?
   - Community contribution?

8. **How do we discover missing synonyms?**
   - Log rejected answers that are close to correct?
   - User feedback mechanism?

## Recommended Next Steps

### Short-term (Quick Win)

1. **Audit current data for obvious missing synonyms**
   - Look at common words where users might naturally use alternatives
   - Add to existing " / " format
   - Example: `"to advance/progress"` -> `"to advance / progress / move up"`

2. **Add logging for near-miss rejections** (if not already present)
   - Track when users enter answers that are semantically close
   - Use data to prioritize synonym additions

### Medium-term (Structured Solution)

3. **Implement Approach E (Pipeline LLM synonyms)** with:
   - New `synonyms` field in data model
   - LLM-generated synonyms during pipeline
   - Manual review step before merging
   - Validator update to check synonyms

4. **Add user feedback mechanism**
   - "Your answer wasn't accepted. Was it correct?" button
   - Feeds into synonym review queue

### Long-term (Aspirational)

5. **Context-aware synonym matching**
   - Use sentence context to disambiguate
   - Weight synonyms by context appropriateness
   - ML-based semantic similarity (requires significant infrastructure)

## Related Work

- `docs/ideas/2026-01-20-same-translation-multiple-contexts.md` - Related UX issue with identical translations
- `docs/plans/vocabulary-pipeline-v2.md` - Bug 4 mentions synonym validation as a known issue
- Commit `9a2baee` - Added "pinky" as synonym for "little finger" (example of manual fix)

---

*Document status: Open for discussion*
*Related features: Vocabulary practice, Answer validation, Data pipeline*
