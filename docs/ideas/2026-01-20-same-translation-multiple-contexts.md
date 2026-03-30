# Same Translation, Multiple Contexts - UX Design Discussion

## Problem Statement

Via Vereda's vocabulary system includes rich contextual information for Portuguese words, tracking different meanings and usage contexts. However, this granularity creates UX challenges when the same English translation appears across multiple contexts, or when subtle English distinctions may not be pedagogically valuable.

Two specific issues have surfaced:

1. **Redundant practice for identical translations** - Words like "rédeas" translate to "reins" in both horseriding and management contexts. Asking users to type "reins" twice provides no learning value.

2. **Subtle synonym distinctions** - Words like "enxergar" have multiple meanings ("to see", "to see", "to glimpse") where some are effectively identical and others differ subtly. It's unclear whether enforcing these distinctions helps or hinders learning.

## Current Behavior

### Multi-Context Cards
The app currently supports multi-context vocabulary cards that display a single Portuguese term with multiple meanings/contexts. Each context can have:
- A category tag (e.g., "horseriding", "management")
- An English translation
- Example sentences
- Usage notes

### Practice Flow (PT→EN)
When practicing Portuguese-to-English:
1. User sees the Portuguese word
2. User types the English translation
3. Answer is validated against expected translation(s)

**Problem:** If "rédeas" appears with two contexts both translating to "reins", the system may:
- Ask for the same answer twice (wasteful)
- Mark "reins" wrong if it expected context-specific phrasing
- Confuse users about what's being tested

### Practice Flow (EN→PT)
When practicing English-to-Portuguese:
- "reins" could validly map to "rédeas" regardless of context
- The context distinction becomes irrelevant for basic recall

## Proposed Solutions

### Option A: Collapse Same-Translation Contexts at Practice Time

**Approach:** During practice, merge contexts that share identical English translations into a single card.

**How it works:**
- "rédeas" (horseriding: "reins") + "rédeas" (management: "reins") → Single card
- Display shows: `rédeas` with tags `[horseriding] [management]`
- User answers once: "reins"
- After reveal, show both contexts with their respective examples

**Pros:**
- Eliminates redundant answers
- Preserves contextual richness for learning
- Simple mental model: one answer, multiple contexts shown after

**Cons:**
- Loses granular tracking of which context the user "knows"
- May oversimplify when contexts have meaningfully different usage patterns
- Requires logic to detect and merge at practice time

### Option B: Single Answer, Multiple Context Tags (UI Refinement)

**Approach:** Keep contexts separate in data, but redesign the card UI to handle same-translation cases gracefully.

**How it works:**
- Card displays Portuguese term prominently
- Below, shows all context tags: `horseriding · management`
- Single answer input
- On reveal: accordion/tabs showing examples per context
- Progressive disclosure: basic meaning first, tap to explore contexts

**Pros:**
- Rich information hierarchy
- User controls depth of exploration
- Data model unchanged
- Contexts remain separately trackable

**Cons:**
- More complex UI
- May overwhelm beginners
- Doesn't address the "asked twice" issue unless we also dedupe

### Option C: Accept Any Valid Translation (Fuzzy Matching)

**Approach:** For words with multiple contexts, accept any of the valid translations as correct.

**How it works:**
- "rédeas" has translations: ["reins"]
- "enxergar" has translations: ["to see", "to glimpse"]
- User types any valid translation → marked correct
- After reveal, show all translations with context notes

**Pros:**
- Forgiving to users
- Reduces frustration from near-miss answers
- Focuses on "do you know this word?" not "do you know the exact context?"

**Cons:**
- May not teach contextual nuance
- "to see" and "to glimpse" have different English connotations lost
- Could feel too easy for advanced learners

### Option D: Contextual Hints with Universal Acceptance (Hybrid)

**Approach:** Show context as a hint, accept any valid translation, but track which contexts the user demonstrates understanding of.

**How it works:**
- Card shows: `rédeas` with hint `[context: horseriding]`
- User types "reins" → correct
- System notes: user knows rédeas in horseriding context
- Next session: same word appears with `[context: management]`
- User types "reins" → correct, now knows both contexts
- Future: word is fully "learned" across all contexts

**Pros:**
- Spaced repetition can target weak contexts
- User still learns contextual variety over time
- Single correct answer per card
- Gradual exposure to nuance

**Cons:**
- More complex tracking logic
- User may find repeated "reins" answers tedious
- Context hint may feel artificial for non-idiomatic words

## The "enxergar" Problem: Handling Near-Synonyms

### The Specific Case
"enxergar" appears with these meanings:
- "to see" (general vision)
- "to see" (perception/understanding)
- "to glimpse" (brief or partial seeing)

### Pedagogical Questions

1. **Is "to glimpse" distinct enough to test separately?**
   - In English: "glimpse" implies brevity or incompleteness
   - Does Portuguese "enxergar" carry this nuance, or is it an artifact of translation?

2. **Should we accept "to see" for all contexts?**
   - Pro: Reduces frustration, focuses on Portuguese recognition
   - Con: User never learns the "glimpse" nuance exists

3. **Should we surface nuance only at higher levels?**
   - Beginner: Accept "to see" for everything
   - Intermediate: Start asking for more precise translations
   - Advanced: Require contextual awareness

### Proposed Approach for Near-Synonyms

**Tiered acceptance with progressive disclosure:**

1. **Recognition phase:** Accept any valid translation
2. **Refinement phase:** After N correct answers, show "Did you know?" with nuanced meanings
3. **Mastery phase:** Optionally test finer distinctions for users who want depth

This respects different learner goals:
- Casual learners: "I just want to understand Portuguese"
- Serious learners: "I want to speak with nuance"

## Open Questions

### Data Model Questions
1. Should we deduplicate translations in `vocab-data.json` preprocessing?
2. How do we mark translations as "equivalent" vs "subtly different"?
3. Should context categories influence translation equivalence?

### UX Questions
4. How do we communicate to users that a word has multiple valid translations?
5. Should the reveal screen always show all contexts, or only relevant ones?
6. How do we handle EN→PT when multiple Portuguese words share an English translation?

### Pedagogical Questions
7. At what point do subtle distinctions become valuable to learners?
8. Should we let users configure "strict" vs "lenient" matching?
9. How do we track partial knowledge (knows 2 of 3 contexts)?

### Technical Questions
10. How expensive is real-time translation deduplication?
11. Should this logic live in the data pipeline or the app?
12. How do we handle this in spaced repetition scheduling?

## Related Examples from Data

### Identical Translations Across Contexts
```
rédeas (horseriding) → reins
rédeas (management) → reins
```

### Near-Synonym Translations
```
enxergar → to see, to see, to glimpse
```

### Truly Distinct Meanings (for contrast)
```
banco (furniture) → bench
banco (finance) → bank
```
Note: "banco" is NOT this problem—the English translations are different, so each context is testable independently.

## Next Steps

### Decisions Needed
1. Choose primary approach (A, B, C, or D) for same-translation contexts
2. Define policy for near-synonyms: accept all vs. progressive strictness
3. Decide where deduplication logic lives (data vs. runtime)

### Research Needed
1. Survey language learning apps for precedent (Duolingo, Babbel, Anki)
2. Review linguistics literature on testing translation equivalence
3. User testing: do learners find repeated identical answers tedious?

### Implementation Phases
1. **Phase 1:** Accept any valid translation (quick win, Option C)
2. **Phase 2:** UI refinement for multi-context cards (Option B elements)
3. **Phase 3:** Context-aware spaced repetition (Option D sophistication)

---

*Document created: 2026-01-20*
*Status: Open for discussion*
*Related features: Multi-context vocabulary cards, Practice mode, Spaced repetition*
