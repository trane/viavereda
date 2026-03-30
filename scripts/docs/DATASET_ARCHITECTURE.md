# Dataset Architecture

This document describes the verb dataset architecture implemented as of 2025-12-23.

## Overview

The dataset uses a two-layer architecture:
- **Source layer** (`Data/source/`): Minimal, version-controlled entities
- **Derived layer** (`Data/derived/`): Generated, queryable forms

This separation enables:
- Manual corrections to source data without regeneration overhead
- Algorithmic generation of compound tenses
- Multi-factor CEFR level computation
- Clear data lineage and version control
- Research-friendly interchange formats

## Directory Structure

```
Data/
  source/                     ← committed, version-controlled
    html/                     ← raw HTML from conjugacao.com.br (forensic reference)
    tenses/                   ← tense definitions with base CEFR levels
    lemmas/                   ← verb metadata (frequency, transitivity, regência)
    conjugations/             ← validated spelling of each form
    sentences/                ← templates with typed blanks
  derived/                    ← generated, also committed
    conjugations-expanded/    ← simple + compound tenses
    forms/                    ← lemma × tense × person with CEFR
```

### Source Entities

#### Tenses (`Data/source/tenses/`)
One file per tense, defines:
- Tense ID (e.g., `presente`, `preterito-perfeito`)
- Human-readable name
- Base CEFR level (starting point for computation)

Example: `presente.json`
```json
{
  "id": "presente",
  "name": "Presente do Indicativo",
  "baseCefrLevel": "A1"
}
```

#### Lemmas (`Data/source/lemmas/`)
One file per verb, defines:
- Verb ID (infinitive form)
- Frequency rank (corpus-based)
- Transitivity classification
- Regência (preposition requirements)

Example: `ser.json`
```json
{
  "id": "ser",
  "frequencyRank": 1,
  "transitivity": "linking",
  "regencia": ["—"]
}
```

#### Conjugations (`Data/source/conjugations/`)
One file per verb, defines:
- All simple tense forms
- Person codes: `1s`, `3s`, `1p`, `3p` (Brazilian Portuguese 4-person system)
- Participles (simple string or double participle object)
- Defective verbs use `null` for missing forms

Example: `ser.json`
```json
{
  "lemma": "ser",
  "tenses": {
    "presente": {
      "1s": "sou",
      "3s": "é",
      "1p": "somos",
      "3p": "são"
    },
    "preterito-perfeito": {
      "1s": "fui",
      "3s": "foi",
      "1p": "fomos",
      "3p": "foram"
    }
  },
  "participle": "sido"
}
```

Double participle example: `aceitar.json`
```json
{
  "lemma": "aceitar",
  "tenses": { ... },
  "participle": {
    "regular": "aceitado",
    "irregular": "aceito"
  }
}
```

#### Sentences (`Data/source/sentences/`)
Exercise templates with typed blanks:
- Form blanks: require specific lemma + tense
- Vocab blanks: require vocabulary selection (future)
- Slots: gender/number agreement variants
- Vocabulary level: ceiling for CEFR computation

Example: `sentence-001.json`
```json
{
  "id": "sentence-001",
  "template": "____ muito inteligente.",
  "blanks": [
    {
      "position": 1,
      "type": "form",
      "valid": [{ "lemma": "ser", "tense": "presente" }]
    }
  ],
  "vocabLevel": "A1"
}
```

With slots for agreement:
```json
{
  "id": "sentence-002",
  "template": "{subject} ____ {adjective}.",
  "blanks": [
    {
      "position": 1,
      "type": "form",
      "valid": [{ "lemma": "estar", "tense": "presente" }]
    }
  ],
  "slots": {
    "subject": { "ms": "Ele", "fs": "Ela", "mp": "Eles", "fp": "Elas" },
    "adjective": { "ms": "cansado", "fs": "cansada", "mp": "cansados", "fp": "cansadas" }
  },
  "vocabLevel": "A1"
}
```

### Derived Data

#### Expanded Conjugations (`Data/derived/conjugations-expanded/`)
One file per verb, includes:
- All simple tenses (copied from source)
- Generated compound tenses
- Participle

Compound tenses generated algorithmically:
- `preterito-perfeito-composto` = ter (presente) + participle
- `mais-que-perfeito-composto` = ter (pretérito imperfeito) + participle
- `futuro-composto` = ter (futuro do presente) + participle

Example: `ser.json`
```json
{
  "lemma": "ser",
  "simple": {
    "presente": { "1s": "sou", "3s": "é", "1p": "somos", "3p": "são" }
  },
  "compound": {
    "preterito-perfeito-composto": {
      "1s": "tenho sido",
      "3s": "tem sido",
      "1p": "temos sido",
      "3p": "têm sido"
    }
  },
  "participle": "sido"
}
```

#### Forms (`Data/derived/forms/`)
One file per verb, flattens to: lemma × tense × person with computed CEFR level.

Example: `ser.json`
```json
{
  "lemma": "ser",
  "forms": [
    { "tense": "presente", "person": "1s", "form": "sou", "cefrLevel": "A1" },
    { "tense": "presente", "person": "3s", "form": "é", "cefrLevel": "A1" },
    { "tense": "preterito-perfeito", "person": "1s", "form": "fui", "cefrLevel": "A1" }
  ]
}
```

## Pipeline

```
1. HTML (cached) → Data/source/html/
2. Parse → Data/source/{tenses,lemmas,conjugations}/
3. Validate → Check completeness and correctness
4. Generate compounds → Data/derived/conjugations-expanded/
5. Compute CEFR → Data/derived/forms/
```

### Pipeline Commands

```bash
# Full pipeline
cd scripts && node run-dataset-pipeline.ts

# Individual steps
cd scripts && node validate-source.ts
cd scripts && node generate-compounds.ts
cd scripts && node compute-cefr.ts
```

## CEFR Computation

CEFR levels are computed using a multi-factor algorithm:

```
effective_level = max(
  tense.base_level + frequency_modifier(verb.rank),
  sentence.vocabulary_level
)
```

### Frequency Modifiers

- **Top 100** (ranks 1-100): -1 level (easier than base)
- **Middle** (ranks 101-500): no change
- **Rare** (ranks 501+): +1 level (harder than base)

### Example Computation

For "ser" (rank 1) in presente (base A1):
1. Base level: A1
2. Frequency modifier: -1 (top 100)
3. Adjusted level: A1 - 1 = A1 (clamped, can't go below A1)
4. Sentence ceiling: none
5. **Final level: A1**

For "colorir" (rank 800) in presente (base A1):
1. Base level: A1
2. Frequency modifier: +1 (rare)
3. Adjusted level: A1 + 1 = A2
4. Sentence ceiling: none
5. **Final level: A2**

For "ser" (rank 1) used in B2 sentence:
1. Base level: A1
2. Frequency modifier: -1
3. Adjusted level: A1
4. Sentence ceiling: B2
5. **Final level: B2** (ceiling wins)

### Compound Tense CEFR

Compound tenses are typically one level higher than their simple counterpart:
- `preterito-perfeito-composto` = presente (A1) + 1 = A2
- `mais-que-perfeito-composto` = preterito-imperfeito (A2) + 1 = B1
- `futuro-composto` = futuro-do-presente (A2) + 1 = B1

## Validation

The validation script (`validate-source.ts`) checks:

### Structural Checks
- All person keys present (`1s`, `3s`, `1p`, `3p`)
- Person keys may have `null` values (for defective verbs)
- Participles exist (string or double participle object)

### Content Checks
- Valid regência prepositions: `a`, `de`, `em`, `por`, `com`, `—`
- Frequency ranks are positive integers
- Tense IDs match known tenses

### Cross-References
- Every lemma has a conjugation file
- Every conjugation has a lemma file
- Warnings (not errors) for conjugations without lemmas

### Running Validation

```bash
cd scripts && node validate-source.ts
```

Output:
```
Validating source data...
Validation complete: 0 errors, 2 warnings
```

If errors found, exit code 1. Warnings are informational only.

## Adding New Verbs

### Discovery

Check if verbs are already in dataset:

```bash
cd scripts && node discover-new-verbs.ts fazer poder dizer
```

Output shows which verbs are new vs. existing.

### Manual Addition

1. **Fetch HTML** (forensic reference):
   ```bash
   curl "https://www.conjugacao.com.br/verbo-fazer/" > Data/source/html/verbo-fazer.html
   ```

2. **Create lemma file** (`Data/source/lemmas/fazer.json`):
   ```json
   {
     "id": "fazer",
     "frequencyRank": 15,
     "transitivity": "transitive",
     "regencia": ["—"]
   }
   ```

3. **Create conjugation file** (`Data/source/conjugations/fazer.json`):
   ```json
   {
     "lemma": "fazer",
     "tenses": {
       "presente": {
         "1s": "faço",
         "3s": "faz",
         "1p": "fazemos",
         "3p": "fazem"
       }
     },
     "participle": "feito"
   }
   ```

4. **Run pipeline** to generate derived data:
   ```bash
   cd scripts && node run-dataset-pipeline.ts
   ```

5. **Commit**:
   ```bash
   git add Data/source/lemmas/fazer.json Data/source/conjugations/fazer.json
   git add Data/derived/
   git commit -m "feat: add fazer conjugation"
   ```

## Manual Edits

To fix a typo or enrich data:

1. **Edit source file** (`Data/source/conjugations/ser.json`)
2. **Run pipeline** to regenerate derived data:
   ```bash
   cd scripts && node run-dataset-pipeline.ts
   ```
3. **Commit with descriptive message**:
   ```bash
   git add Data/source/conjugations/ser.json Data/derived/
   git commit -m "fix: correct 'sou' spelling in ser conjugation"
   ```

## Testing

Run all tests:
```bash
cd scripts && npm test
```

Run specific test:
```bash
cd scripts && npm test -- tests/lib/dataset-types.test.ts
```

Test files follow naming convention: `tests/**/*.test.ts`

## Design Rationale

### Why Two Layers?

**Source layer benefits:**
- Manual edits without regeneration overhead
- Clear data lineage (HTML → entities)
- Version control friendly (small, focused files)
- Research interchange (standard JSON)

**Derived layer benefits:**
- Algorithmic compound generation (consistent, maintainable)
- Multi-factor CEFR computation (transparent, reproducible)
- Query-optimized formats (app consumption)
- Reproducible from source (pipeline re-run)

### Why Commit Derived Data?

1. **Reproducibility**: Exact dataset used in production is versioned
2. **Transparency**: CEFR levels are visible in diffs
3. **Speed**: No regeneration needed for fresh clones
4. **Forensics**: Can trace when a form's level changed

### Why Brazilian Portuguese 4-Person System?

Brazilian Portuguese uses 4 persons:
- `1s`: eu (I)
- `3s`: você/ele/ela (you-informal/he/she)
- `1p`: nós (we)
- `3p`: vocês/eles/elas (you-plural/they)

Tu (2s) and vós (2p) are excluded:
- Tu: regional (South/Northeast), not universal
- Vós: archaic, unused in contemporary speech

This scope matches Via Vereda's target: universal Brazilian Portuguese for learners.

## File Format

All files use:
- **JSON** with 2-space indentation
- **UTF-8** encoding
- **LF** line endings (not CRLF)

TypeScript types defined in: `scripts/lib/dataset-types.ts`

## Future Enhancements

1. **Sentence migration**: Convert existing sentences to typed template format
2. **Regência enrichment**: Parse regencia-verbal.html for preposition mappings
3. **Frequency import**: Replace rank placeholders with corpus data
4. **Manual review**: Top 100 verbs accuracy verification
5. **App integration**: Update app to consume `Data/derived/forms/`
6. **Vocab blanks**: Implement vocabulary selection blanks in sentences
7. **Compound subjunctive**: Add perfect subjunctive tenses (B2+)

## References

- Implementation plan: `docs/plans/2025-12-23-verb-dataset-implementation.md`
- Design document: `docs/2025-12-20-portuguese-verb-dataset-design.md`
- Type definitions: `scripts/lib/dataset-types.ts`
- Pipeline runner: `scripts/run-dataset-pipeline.ts`
