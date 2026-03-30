# Idea: Sentence-Based Vocabulary + Conjugation Learning

## Concept

Combine vocabulary and conjugation practice into unified sentence-based cards where a single sentence tests both skills simultaneously. Instead of isolated vocabulary flashcards or conjugation-only blanks, present sentences with multiple blanks that require both correct conjugation and correct vocabulary.

## Example

**Card Display:**
```
Eu ___(1)___ na ___(2)___ com minha familia.
```

**Expected Answers:**
1. "moro" (conjugation: morar, presente, eu)
2. "casa" (vocabulary: house)

**Context shown:** "I live in the house with my family."

## Why This Matters

### Current Limitations
- Conjugation practice happens in sentences but vocabulary is rote (word↔word)
- Vocabulary learned in isolation doesn't transfer well to real communication
- Users see the same sentence templates repeatedly (only the verb blank changes)

### Benefits of Combined Approach
- **Contextual vocabulary:** Words learned within sentence structures
- **Integrated practice:** Mimics real language use where you need both skills simultaneously
- **Varied sentences:** Each vocab word × verb combination creates unique cards
- **Deeper encoding:** Multiple retrieval demands per card strengthen memory

## Design Considerations

### Card Generation
- Could leverage existing 4,500 sentence templates
- Extract non-verb vocabulary from existing sentences
- Generate new sentences that pair vocabulary words with conjugation targets
- Example: Given vocab "a casa" and verb "morar", generate sentence with both blanks

### Difficulty Calibration
- A sentence with 2 blanks is harder than 1 blank
- Need to consider combined CEFR levels of both components
- If vocab is A1 and verb is B2, what CEFR is the combined card?

### Session Flow Questions
- Should combined cards have their own session type?
- Or mix with single-blank cards in existing sessions?
- How does mastery work - must both blanks be correct?

### SM2 Tracking
- One record per sentence? Per blank? Per word/verb?
- If user knows "moro" but not "casa", how is progress tracked?
- Risk of conflating conjugation weakness with vocabulary weakness

### Answer Entry UX
- Multiple input fields (one per blank)?
- Single input field that detects position?
- Tab between blanks?

## Potential Implementation Approaches

### Approach A: Sentence Templates with Slot Types
Extend existing sentence templates with typed slots:
```json
{
  "template": "Eu {verb:morar:presente:eu} na {vocab:casa} com minha familia.",
  "translation": "I live in the house with my family."
}
```
Pipeline generates cards from templates that have both slot types.

### Approach B: Compositional Generation
Given:
- A vocabulary word with CEFR level
- A verb with CEFR level
- A grammatical pattern

Generate sentences that naturally include both. Could use templates or LLM generation.

### Approach C: Retrofit Existing Sentences
Parse existing 4,500 sentences to extract vocabulary words that could become blanks. Mark existing nouns/adjectives as additional slot candidates.

## Questions to Explore

1. **Cognitive load:** Is 2+ blanks per card too demanding? Research on optimal retrieval practice.

2. **Blank selection:** If a sentence has 5 potential blanks, which 2 do we test? Random? Adaptive based on weakness?

3. **Partial credit:** User gets verb right but vocab wrong. How does feedback/scoring work?

4. **Data requirements:** Do we need new sentence templates, or can we derive from existing?

5. **Progression:** Should users master single-blank cards before combined cards are introduced?

6. **Answer order:** Does it matter which blank is answered first? Should there be a forced order?

7. **Hint system:** If one blank is wrong, should we show the correct answer for that blank and let them retry the other?

## Related Work

- **Cloze deletion systems:** Anki, SuperMemo support multiple cloze deletions
- **Language learning apps:** Duolingo sometimes tests multiple words per sentence
- **Research:** Spacing effect, interleaving, retrieval practice literature

## Next Steps

1. Review existing sentence templates for vocabulary extraction potential
2. Prototype combined card generation in pipeline
3. User test cognitive load with 2-blank cards
4. Design SM2 tracking strategy for multi-component cards
5. Interview for detailed UX decisions

---

## Dependencies

- Standalone vocabulary feature (see `docs/plans/2026-01-14-vocab-mastery-feature.md`)
- Vocabulary data pipeline established
- Understanding of sentence template structure

## Status

**Idea stage** - not yet designed in detail. This document captures the concept for future exploration via interview.
