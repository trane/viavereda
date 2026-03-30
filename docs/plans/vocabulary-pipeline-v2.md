# Vocabulary Pipeline V2 Specification

## Overview

Complete restructuring of the vocabulary data pipeline and data structures to support richer pedagogical features: context-aware meanings, embedded gender articles, and LLM-generated examples.

## Key Design Decisions

| Decision | Choice | Rationale |
|----------|--------|-----------|
| Gender representation | Embed article with word (e.g., `o capital`, `a capital`) | Different articles = different meanings; tests both vocabulary and gender |
| Multi-meaning display | Progressive card: show word + context₁, user answers, reveal context₂, repeat | Single pass/fail for whole card; encourages learning all meanings |
| Example sentences | Portuguese only, per context-meaning, CEFR-matched | Immersive learning, appropriate difficulty |
| CEFR scope | Per context-meaning pair | `banco` (bench) can be A1 while `banco` (bank) is A2 |
| Meaning limit | Max 5 meanings per word | LLM curates to common Brazilian Portuguese usage |
| Context order | Random each time card appears | Prevents pattern memorization |
| Verbs | Never infinitive; use participle/noun form | `escrever` → `escrito` |
| Part of speech | Keep in data | Enables filtering and UI hints |

## Data Pipeline Architecture

### Input Format

Flexible CSV that accepts varied, incomplete inputs. Multiple source files can use this format.

```csv
word,translation,context,example,cefr,pos
a quadra,court,basketball,Os atletas entraram na quadra,A2,noun
a quadra,,,,,
rapido/rapida,fast,,,A2,adjective
escrito,written,,,B1,adjective
```

**Input flexibility:**
- `word` - Required. Include article for nouns (o/a), slash notation for adjective gender (rapido/rapida), bare word for non-nouns
- `translation` - Optional. Pipeline enriches from dictionary + LLM
- `context` - Optional. Pipeline discovers from dictionary
- `example` - Optional. Pipeline generates via LLM if missing
- `cefr` - Optional. Pipeline infers if missing
- `pos` - Optional. Pipeline infers from article presence and dictionary

### Output Format

Flat CSV with one row per (word, context, meaning) tuple.

```csv
word,translation,context,example,cefr,pos
a quadra,court,basketball,Os atletas entraram distraídos em quadra e perderam,A2,noun
a quadra,season,time,A quadra natalícia é especial para a família,B1,noun
a quadra,block,geography,O restaurante fica a duas quadras da escola,A2,noun
o capital,capital (money),finance,O capital foi investido em ações,B1,noun
a capital,capital (city),geography,Brasília é a capital do Brasil,A2,noun
rapido/rapida,fast,general,,A2,adjective
sempre,always,general,Eu sempre acordo cedo,A2,adverb
```

**Output requirements:**
- One row per unique (word, context, meaning) combination
- All fields populated (no empty required fields)
- Article embedded in word for nouns
- Bare word for non-nouns (adverbs, prepositions, conjunctions)
- Slash notation preserved for gender-variable adjectives

### Pipeline Stages

```
┌─────────────────┐
│  Source CSVs    │  (vocabulary.csv, user additions)
└────────┬────────┘
         │
         ▼
┌─────────────────┐
│  Input Parser   │  Normalize, validate minimal structure
└────────┬────────┘
         │
         ▼
┌─────────────────┐
│  Dictionary     │  macOS Português-Inglês dictionary extraction
│  Enrichment     │  - Contexts and meanings
└────────┬────────┘  - Example sentences (where available)
         │
         ▼
┌─────────────────┐
│  LLM Curation   │  - Select top 5 Brazilian Portuguese meanings
│  & Generation   │  - Generate missing examples (CEFR-matched)
└────────┬────────┘  - Infer missing CEFR levels
         │
         ▼
┌─────────────────┐
│  Validation     │  FAIL if any word missing required enrichment
└────────┬────────┘
         │
         ▼
┌─────────────────┐
│  Output JSON    │  data/vocabulary.json for iOS consumption
└─────────────────┘
```

### Dictionary Extraction

**SPIKE COMPLETE:** Bundle parsing is the winning approach.

**Method:** Parse `.dictionary` bundle files directly
- Location: `/System/Library/AssetsV2/.../Portuguese - English.dictionary`
- Format: zlib-compressed XHTML blocks in `Body.data`
- Coverage: ~73,000 entries (Oxford Portuguese Dictionary)

**Working implementation:** `scripts/lib/dictionary-lookup.ts`

**Extracted data per word:**
- All meanings with context labels (Sport, Finance, Medicine, etc.)
- Example sentences with English translations
- Part of speech and gender
- Regional labels (Brazil vs Portugal)
- Pronunciation (IPA)

**Sample output for "quadra":**
```json
{
  "word": "quadra",
  "meanings": [
    { "context": "Brazil - Sport (área)", "translation": "court", "example": "os atletas entraram distraídos em quadra" },
    { "context": "Brazil (época)", "translation": "season", "example": "a quadra natalícia" },
    { "context": "Brazil (quarteirão)", "translation": "block", "example": "o restaurante fica a duas quadras" },
    { "context": "Brazil - Literature", "translation": "quartet (stanza)" }
  ]
}
```

### Word Normalization

**SPIKE COMPLETE:** Normalization achieves 85% single-word coverage.

**Working implementation:** `scripts/lib/normalize-portuguese.ts`

**Normalization rules:**
| Type | Example | Dictionary finds |
|------|---------|------------------|
| Plural → singular | rédeas → rédea | ✓ |
| Feminine → masculine | grosseira → grosseiro | ✓ |
| Diminutive → base | bonequinha → boneco | ✓ |
| Verb conjugation → infinitive | conduziu → conduzir | ✓ |
| Participle → infinitive | prestigiado → prestigiar | ✓ |
| Accent variants | necessaire → nécessaire | ✓ |

**Coverage on vocabulary.csv (340 words):**
- 85.3% found via dictionary + normalization (290/340)
- 14.7% require LLM generation (50 words)
  - 34 multi-word phrases (Olympics sports, idioms)
  - 9 single words (slang, rare terms)
  - 6 loanwords (softbol, taekwondo)
  - 1 compound (gira-gira)

**Licensing note:** Dictionary contains Oxford content. Pipeline uses dictionary as *context for LLM generation*, not direct copy - LLM generates fresh translations and examples informed by dictionary data.

### LLM Curation Rules

1. **Meaning selection:** Given dictionary meanings, select ≤5 most common for Brazilian Portuguese
2. **Example generation:** Portuguese only, match word's CEFR level
3. **CEFR inference:** Based on word frequency and complexity
4. **Brazilian focus:** Prefer Brazilian Portuguese usage over European

### Validation Rules

Pipeline **fails** (does not produce output) if:
- Any word cannot be found in dictionary
- Any word has no meanings after LLM curation
- Any meaning is missing a translation
- Any meaning is missing an example (after LLM generation attempt)

## iOS App Integration

### Data Delivery

- Output: `data/vocabulary.json` (same pattern as current)
- Format: JSON array of vocabulary entries

```json
[
  {
    "word": "a quadra",
    "pos": "noun",
    "meanings": [
      {
        "translation": "court",
        "context": "basketball",
        "example": "Os atletas entraram distraídos em quadra",
        "cefr": "A2"
      },
      {
        "translation": "block",
        "context": "geography",
        "example": "O restaurante fica a duas quadras da escola",
        "cefr": "A2"
      }
    ]
  }
]
```

### Practice UI: Multi-Context Progressive Card

**Portuguese → English flow:**
1. Display word (e.g., `a quadra`)
2. Show first context (randomly selected): "basketball"
3. User types translation → validate "court"
4. If correct: slide context/answer to "completed" area, show next context
5. If wrong: reveal correct answer, mark card as failed, continue to next context
6. After all contexts: card passes only if ALL correct

**English → Portuguese flow:**
1. Display English word + context: "court (basketball)"
2. User must type exact Portuguese: `a quadra`
3. Progressive through all context-meanings

**Touch-to-reveal examples:**
- Tap/long-press on context to reveal example sentence
- Example shown in Portuguese only

### SRS Tracking

- One SRS entry per word (not per meaning)
- Pass/fail based on entire multi-context card
- All meanings must be correct for pass

## Migration Plan

1. **Delete** `Data/source/vocab.csv` (deprecated)
2. **Keep** `Data/source/vocabulary.csv` as initial seed data
3. **No migration** of old data - fresh start with new pipeline

## Implementation Phases

### Phase 1: Dictionary Extraction ✅ COMPLETE
- ~~Explore DictionaryServices API access~~ → Limited (monolingual only)
- ~~Explore .dictionary bundle parsing~~ → **Winner: full bilingual data**
- ~~Build prototype~~ → `scripts/lib/dictionary-lookup.ts`
- ~~Word normalization~~ → `scripts/lib/normalize-portuguese.ts` (85% coverage)

### Phase 2: LLM Enrichment & Pipeline ✅ COMPLETE
- ~~Finalize input/output schemas~~ → `scripts/lib/vocabulary-types.ts`
- ~~Build LLM integration~~ → `scripts/lib/llm-enrichment.ts`
  - Two prompt strategies: curation (with dictionary) and generation (without)
  - "Authoritative" prompt when CSV provides hints (translation/context)
  - Few-shot examples for unknown words
  - 65 unit tests, all passing
- ~~Build pipeline orchestrator~~ → `scripts/vocabulary-pipeline.ts`
  - Supports `--local`, `--dry-run`, `--max`, `--resume` flags
  - Retry logic for local LLM (batch size 1, 3 retries)
  - 87% dictionary coverage, 13% LLM generation

### Phase 3: iOS UI ✅ COMPLETE
- ~~Build multi-context progressive card component~~ → `MultiContextVocabCardView.swift` (44 tests)
- ~~Implement touch-to-reveal examples~~ → Added to `VocabCardView.swift`
- ~~Update VocabCard model~~ → Added `context` and `examples` fields to `VocabMeaning`
- ~~Update VocabCardLoader~~ → Backward-compatible parsing of new fields
- ~~Integrate with real data~~ → App loads from `Data/vocab-data.json`

**Note:** `MultiContextVocabCardView` is built but not yet wired into the practice flow. Current practice uses `VocabCardView` with touch-to-reveal. Multi-context progressive flow can be integrated later.

### Phase 4: Full Pipeline Run & Data Generation 🔄 IN PROGRESS
- ~~Create JSONL to JSON conversion script~~ → `scripts/convert-vocab-jsonl.ts`
- Pipeline running on vocabulary.csv (25/340 words processed so far)
- Review and fix any generation issues
- Generate final `data/vocabulary.json` via conversion script

## Open Questions

1. ~~**Dictionary access feasibility:**~~ ✅ Solved - bundle parsing works reliably
2. ~~**LLM model choice:**~~ ✅ Solved - qwen3-32b-8bit (dense) via LM Studio
3. **Context normalization:** Free-form strings may lead to inconsistency - monitor and adjust
4. ~~**Multi-word phrases:**~~ ✅ Solved - LLM generation with authoritative hints from CSV

## LLM Model Comparison Spikes (Jan 2026)

### Spike 1: qwen3-32b-8bit vs qwen3-next-80b-4bit

Compared **qwen3-32b-8bit (dense)** vs **qwen3-next-80b-4bit (MoE/sparse)** on 6 basketball vocabulary words.

| Criterion | 32b Dense | 80b MoE |
|-----------|-----------|---------|
| Speed | ~111s/word | ~6s/word |
| CSV hint compliance | Better - respects priority hints | Often ignores hints |
| Meaning conciseness | Good (3-4 meanings) | Over-generates synonyms (5+) |
| Example quality | Good, one sport terminology error | Better basketball-specific examples |

**Decision: Use qwen3-32b-8bit** - Better prompt compliance outweighs speed.

### Spike 2: qwen3-32b-8bit vs Qwen3-30B-A3B-Thinking-2507

Compared **qwen3-32b-8bit (dense)** vs **Qwen3-30B-A3B-Thinking-2507 (8-bit MoE)** on same 6 words.

| Criterion | 32b Dense | 30B Thinking |
|-----------|-----------|--------------|
| Speed | ~183s/word | ~39s/word (4.7x faster) |
| CSV hint compliance | Good (4/5 basketball terms) | Poor (3/5, missed Garrafão) |
| Meaning conciseness | Slight over-generation | Better |
| Example quality | Good | Good |

**Critical failure:** The Thinking model completely missed "Garrafão = the paint (basketball)" despite explicit CSV hint - only produced "water bottle" and "demijohn".

**Decision: Stick with qwen3-32b-8bit** - Speed doesn't compensate for missing domain-specific meanings.

**Note:** Both models failed on "Infiltrar" (basketball "cutter" meaning) - suggests authoritative prompt may need strengthening for domain-specific slang.

## Files to Delete

- `Data/source/vocab.csv` - Replaced by new system

## Files Created

### Phase 1: Dictionary Extraction
| File | Purpose |
|------|---------|
| `scripts/lib/dictionary-lookup.ts` | Dictionary extraction with caching |
| `scripts/lib/normalize-portuguese.ts` | Word normalization (plurals, gender, diminutives, verbs) |
| `scripts/dictionary-extract-spike.ts` | CLI tool for testing dictionary lookups |
| `scripts/test-vocabulary-coverage.ts` | Coverage testing against vocabulary.csv |

### Phase 2: LLM Enrichment & Pipeline
| File | Purpose |
|------|---------|
| `scripts/lib/llm-enrichment.ts` | LLM curation & generation with authoritative prompts |
| `scripts/lib/vocabulary-types.ts` | TypeScript interfaces and validation |
| `scripts/vocabulary-pipeline.ts` | Main pipeline orchestrator |
| `scripts/llm-enrichment-spike.ts` | Prompt strategy testing (Few-Shot vs Structured vs Native) |
| `scripts/spike-context-prompt.ts` | Authoritative prompt spike for CSV hints |
| `scripts/tests/lib/llm-enrichment.test.ts` | 65 unit tests for LLM module |

### Phase 3: iOS UI
| File | Purpose |
|------|---------|
| `Packages/ViaVeredaCore/Sources/Models/VocabCard.swift` | Updated `VocabMeaning` with `context` and `examples` fields |
| `Packages/ViaVeredaCore/Sources/Repositories/VocabCardLoader.swift` | Updated to parse new fields (backward compatible) |
| `ViaVeredaApp/Sources/Features/Practice/VocabCardView.swift` | Added touch-to-reveal examples |
| `ViaVeredaApp/Sources/Features/Practice/MultiContextVocabCardView.swift` | Progressive multi-context card (not yet integrated) |
| `ViaVeredaApp/Tests/UnitTests/MultiContextVocabCardViewTests.swift` | 44 ViewInspector tests |

### Phase 4: Data Generation
| File | Purpose |
|------|---------|
| `scripts/convert-vocab-jsonl.ts` | Converts JSONL → JSON for iOS app |
| `Data/vocabulary.jsonl` | Pipeline output (incremental, version controlled) |
| `Data/vocabulary.json` | Converted output for iOS |
| `Data/vocab-data.json` | Symlinked into app bundle |

## Files to Create (Remaining)

- Wire `MultiContextVocabCardView` into practice flow (optional enhancement)

## How to Run Pipeline

```bash
# Dry run (no LLM calls, test data flow)
cd scripts && node vocabulary-pipeline.ts --dry-run

# Test with local LLM (first 10 words)
cd scripts && node vocabulary-pipeline.ts --local --max=10

# Full run with local LLM
cd scripts && node vocabulary-pipeline.ts --local

# Full run with Anthropic API
cd scripts && node vocabulary-pipeline.ts

# Convert JSONL to JSON for iOS app
cd scripts && node convert-vocab-jsonl.ts

# Update vocab-data.json (copy vocabulary.json content)
cp Data/vocabulary.json Data/vocab-data.json
```

## Current Progress (Jan 2026)

- **Pipeline output:** `Data/vocabulary.jsonl` (25 words processed)
- **iOS data:** `Data/vocab-data.json` (loaded by app)
- **Tests:** 409 Core tests + 44 MultiContextVocabCardView tests passing

## Follow-up Bug Fixes (Jan 2026)

### Bug 1: Missing Context Hint on Practice Cards

**Symptom:** Practice cards show word + CEFR level but NO context (e.g., "basketball", "finance"). Users can't know which meaning is being tested for multi-meaning words like "titular".

**Root Cause:** `VocabCardView.swift` doesn't display the `context` field from `VocabMeaning`, even though the data model supports it. The spec-compliant `MultiContextVocabCardView` exists but isn't wired into the practice flow.

**Files involved:**
| File | Issue |
|------|-------|
| `ViaVeredaApp/Sources/Features/Practice/VocabCardView.swift` | Never accesses or displays `meaning.context` |
| `ViaVeredaApp/Sources/Features/Practice/VocabCardHeaderView` (lines 140-160) | Only shows CEFR badge, no context tag |
| `MultiContextVocabCardView.swift` | Has context display (lines 307-319) but not used in practice |

**Fix options:**
1. **Quick fix:** Add context tag to `VocabCardView` header next to CEFR badge
2. **Full fix:** Wire `MultiContextVocabCardView` into practice flow (recommended, see Bug 2)

---

### Bug 2: All Meanings Joined as Single Answer

**Symptom:** For "o titular", the card shows ALL meanings joined: "starter (sports player) / holder (of account) / minister (government official) / full (complete version)". User types ONE answer, card passes, other meanings never tested.

**Expected (from spec lines 203-209):** Progressive multi-context card - show word + context₁, user answers, show context₂, user answers, etc. Card passes only if ALL contexts correct.

**Root Cause:** Practice flow uses `VocabCardView` which joins all meanings (line 44):
```swift
return card.meanings.map(\.english).joined(separator: " / ")
```

The spec-compliant `MultiContextVocabCardView` with progressive testing exists but isn't integrated.

**Files involved:**
| File | Issue |
|------|-------|
| `VocabCardView.swift` (line 44) | `acceptedAnswers` joins ALL meanings into one string |
| `PracticeSessionView.swift` (lines 107-137) | Uses `VocabCardView`, not `MultiContextVocabCardView` |
| `VocabPracticeSessionViewModel.swift` | Tracks whole card, not per-context state |
| `VocabSessionCoordinator.swift` (line 194-205) | `buildCorrectAnswers()` returns all meanings at once |

**Fix:** Wire `MultiContextVocabCardView` into practice flow:
1. Update `PracticeSessionView` to use `MultiContextVocabCardView` for vocab practice
2. Adapt `VocabPracticeSessionViewModel` to use `MultiContextState` instead of `VocabCardState`
3. Convert `VocabMeaning` objects to `ContextMeaning` for the view
4. Update coordinator to track per-context progression

---

### Bug 3: Plural Article Inference ("a roubadas" → "as roubadas")

**Symptom:** "roubadas" (plural, steals) displays as "a roubadas" instead of "as roubadas".

**Root Cause:** Two-part failure:
1. **Pipeline:** JSONL stores `"word":"roubadas"` without article (should be `"as roubadas"`)
2. **iOS:** `Gender.article` only returns singular articles ("a"/"o"), never plural ("as"/"os")

**Data flow:**
```
JSONL: {"word":"roubadas","gender":"feminine",...}
       ↓
Convert: baseWord="roubadas", gender="feminine" (no article extracted)
       ↓
iOS: Gender.feminine.article → "a"
       ↓
Display: "a roubadas" ← WRONG (should be "as roubadas")
```

**Files involved:**
| File | Issue |
|------|-------|
| `Data/vocabulary.jsonl` | Plural nouns missing plural articles |
| `scripts/convert-vocab-jsonl.ts` (lines 97-112) | Can't extract article if none present |
| `VocabCard.swift` (lines 10-17) | `Gender.article` only returns singular forms |

**Fix options:**
1. **Pipeline fix:** Ensure JSONL always stores plural nouns with plural articles (`"as roubadas"`)
2. **Schema fix:** Add `plurality` field to track singular/plural, update iOS to use plural articles

---

### Bug 4: Synonym Validation ("paint" rejected for garrafão)

**Symptom:** User answers "paint" for garrafão (basketball context) but it's rejected. "paint" is basketball slang for "free-throw lane" (the stored translation).

**Root Cause:** Data only stores primary translation, not synonyms. Validator checks exact match against stored translations.

**Data:**
```json
{
  "english": "free-throw lane",  // Only this is stored
  "context": "basketball"
}
// "paint" is a valid synonym but not stored
```

**Files involved:**
| File | Issue |
|------|-------|
| `Data/vocabulary.jsonl` | No synonyms field in schema |
| `VocabAnswerValidator.swift` (lines 46-58) | Only checks against `meaning.english`, no synonym support |

**Fix options:**
1. **Data fix:** Include synonyms in translation: `"free-throw lane / paint"`
2. **Schema fix:** Add `synonyms: [String]?` field to `VocabMeaning`, update validator to check synonyms

---

### Priority Order

| Bug | Severity | Effort | Recommendation |
|-----|----------|--------|----------------|
| Bug 2: Meanings joined | High | Medium | Wire MultiContextVocabCardView (fixes Bug 1 too) |
| Bug 1: Missing context | High | Low | Fixed by Bug 2, or quick add context tag |
| Bug 3: Plural articles | Medium | Low | Fix JSONL data, consider schema change |
| Bug 4: Synonym validation | Medium | Medium | Add synonyms to data, update validator |
