# Portuguese Verb Dataset Design

## Problem & Goals

The current pipeline scrapes conjugacao.com.br and produces a single `verbs.json` file optimized for app consumption. This approach has three limitations:

1. **Not standalone**: The data serves only the app's immediate needs, lacking structure for research or reuse
2. **No separation of concerns**: Mechanical facts (conjugations, frequency) mix with pedagogical decisions (CEFR levels, sentences)
3. **Poor data interchange**: Other developers cannot easily extract subsets or query across dimensions

This design creates a standalone verb dataset that enables multiple use cases: the Via Vereda app, research analysis, other learning tools, and public data sharing. The dataset separates minimal source entities (tenses, lemmas, conjugations, sentences) from derived data (compound tenses, CEFR-annotated forms), letting consumers choose their level of processing.

## Architecture Overview

The system has two data layers:

```
┌─────────────────────────────────────────────────────┐
│ source/           (committed, version-controlled)   │
│   ├── html/       (raw HTML from conjugacao.com.br) │
│   ├── tenses/     (base CEFR levels)                │
│   ├── lemmas/     (frequency, transitivity, regência)│
│   ├── conjugations/ (validated spelling)            │
│   └── sentences/  (templates with typed blanks)     │
└─────────────────────────────────────────────────────┘
                         ↓
┌─────────────────────────────────────────────────────┐
│ derived/          (generated, also committed)       │
│   ├── conjugations-expanded/ (+ compound tenses)    │
│   └── forms/      (lemma × tense × person + CEFR)  │
└─────────────────────────────────────────────────────┘
```

**Pipeline flow:**

1. Scraper (on-demand) → `source/html/`
2. Parser extracts facts → `source/tenses/`, `source/lemmas/`, `source/conjugations/`
3. Generator builds compound tenses → `derived/conjugations-expanded/`
4. Generator computes CEFR levels → `derived/forms/`

Both source and derived are committed.

### Data Authority Model: Seed & Eject

The dataset uses a **Seed & Eject** authority model:

1. **Initial seed**: HTML from conjugacao.com.br is scraped once and committed to `source/html/` as a historical snapshot (dated in commit message).

2. **Parse to source**: The parser extracts facts into `source/tenses/`, `source/lemmas/`, `source/conjugations/`.

3. **Eject**: After parsing, `source/` files become the **sole authority**. The parser is never re-run on existing verbs. Manual edits go directly into source files.

4. **Discovering new verbs**: Run `scripts/discover-new-verbs.ts` to fetch fresh HTML, compare against existing lemmas, and list candidates. You approve which to add. New verbs go through the parse step once, then eject.

**Why this model:**
- Fixes are permanent—no risk of parser overwriting manual corrections
- HTML remains as forensic reference (git history)
- Clear ownership: humans edit `source/`, scripts generate `derived/`

**Workflow implications:**
- Typo in conjugation? Edit `source/conjugations/ser.json` directly, commit with descriptive message
- New verb needed? Run discover script, approve, parse once, done
- Upstream site changes? Irrelevant unless you're adding new verbs

### Brazilian Portuguese Scope

This dataset targets **Brazilian Portuguese learners**. Design decisions reflect Brazilian usage patterns:

**Person codes:** `1s`, `3s`, `1p`, `3p` (four persons)
- `2s` (tu) is excluded—regional, most Brazilians use "você" (3s)
- `2p` (vós) is excluded—extinct in Brazilian Portuguese

**Reflexive verbs:** Store the colloquial proclitic form directly:
```json
{
  "lemma": "lavar-se",
  "tenses": {
    "presente": {
      "1s": "me lavo",
      "3s": "se lava",
      "1p": "nos lavamos",
      "3p": "se lavam"
    }
  }
}
```

**Out of scope:**
- European Portuguese (mesoclisis, enclisis patterns)
- Formal written register ("lavo-me")
- Regional Brazilian forms (tu conjugations)
- Archaic forms (vós)

**Rationale:** Learners acquire mainstream spoken Brazilian Portuguese first. Regional and formal registers are separate learning goals outside this dataset's purpose.

## Entity Definitions

### Tenses (`source/tenses/`)

Each tense defines a base CEFR level. One file per tense.

**File: `source/tenses/presente.json`**

```json
{
  "id": "presente",
  "name": "Presente do Indicativo",
  "baseCefrLevel": "A1"
}
```

**File: `source/tenses/futuro-do-subjuntivo.json`**

```json
{
  "id": "futuro-do-subjuntivo",
  "name": "Futuro do Subjuntivo",
  "baseCefrLevel": "B1"
}
```

**Note:** Futuro do Subjuntivo is B1 in Brazilian Portuguese (daily usage: "quando eu _chegar_"), not C1.

### Lemmas (`source/lemmas/`)

Metadata about each verb. One file per lemma.

**File: `source/lemmas/ser.json`**

```json
{
  "id": "ser",
  "frequencyRank": 1,
  "transitivity": "linking",
  "regencia": ["—"]
}
```

**File: `source/lemmas/assistir.json`**

```json
{
  "id": "assistir",
  "frequencyRank": 234,
  "transitivity": "transitive",
  "regencia": ["a", "—"]
}
```

**File: `source/lemmas/lavar-se.json`**

```json
{
  "id": "lavar-se",
  "frequencyRank": 456,
  "transitivity": "reflexive",
  "regencia": ["—"]
}
```

**Reflexive verbs:** `lavar` and `lavar-se` are separate lemmas. No `isReflexive` boolean exists; the `-se` suffix identifies reflexive verbs.

**Regência:** Lists prepositions only. `"—"` means no preposition (direct object or intransitive). Meaning comes through sentences tagged with `demonstratesRegencia`.

**Transitivity values:** `transitive`, `intransitive`, `linking`, `reflexive`

### Conjugations (`source/conjugations/`)

Validated spelling of each form. One file per lemma.

**File: `source/conjugations/ser.json`**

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

**Double participles:**

**File: `source/conjugations/aceitar.json`**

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

**Person codes:** `1s` = first person singular (eu), `3s` = third person singular (ele/ela/você), `1p` = first person plural (nós), `3p` = third person plural (eles/elas/vocês)

**Defective verbs:** Verbs missing specific forms use explicit `null` values:

**File: `source/conjugations/colorir.json`**

```json
{
  "lemma": "colorir",
  "tenses": {
    "presente": {
      "1s": null,
      "3s": "colore",
      "1p": "colorimos",
      "3p": "colorem"
    },
    "preterito-perfeito": {
      "1s": "colori",
      "3s": "coloriu",
      "1p": "colorimos",
      "3p": "coloriram"
    }
  },
  "participle": "colorido"
}
```

**Semantics:**
- `null` = form does not exist in Portuguese (defective)
- Key absent = data not yet populated (error, needs fixing)

**Validation:** A complete conjugation file has all four person keys (`1s`, `3s`, `1p`, `3p`) for every tense—values are either a string or `null`.

### Compound Tenses (`derived/conjugations-expanded/`)

Generated by concatenating auxiliary verb + participle. One file per lemma.

**Algorithm:**

```
for each simple tense T in { presente, preterito-imperfeito, ... }:
  compound_tense = "T do indicativo composto"
  for each person P:
    form = ter[T][P] + " " + participle
```

**Example forms:**

- Pretérito Perfeito Composto: "tenho sido", "tem sido", "temos sido", "têm sido"
- Mais-que-Perfeito Composto: "tinha sido", "tinha sido", "tínhamos sido", "tinham sido"
- Futuro Composto: "terei sido", "terá sido", "teremos sido", "terão sido"

**File: `derived/conjugations-expanded/ser.json`**

```json
{
  "lemma": "ser",
  "simple": { /* copied from source */ },
  "compound": {
    "preterito-perfeito-composto": {
      "1s": "tenho sido",
      "3s": "tem sido",
      "1p": "temos sido",
      "3p": "têm sido"
    },
    "mais-que-perfeito-composto": {
      "1s": "tinha sido",
      "3s": "tinha sido",
      "1p": "tínhamos sido",
      "3p": "tinham sido"
    }
  },
  "participle": "sido"
}
```

**Double participle handling:** For compound tenses with verbs like "aceitar", use the irregular form ("aceito") preferentially. Both forms remain available in the expanded file for reference.

### Sentences (`source/sentences/`)

Templates with typed blanks. One file per sentence.

**File: `source/sentences/abc123.json`**

```json
{
  "id": "abc123",
  "template": "____ muito inteligente em ____.",
  "blanks": [
    {
      "position": 1,
      "type": "form",
      "valid": [
        { "lemma": "ser", "tense": "presente" }
      ]
    },
    {
      "position": 2,
      "type": "vocab",
      "valid": ["a escola", "física", "matemática"]
    }
  ],
  "vocabLevel": "A1"
}
```

**At runtime:** App picks "matemática" from position 2, looks up "ser" in "presente" for the user's selected person (e.g., 3s → "é"), assembles "É muito inteligente em matemática."

**Regência demonstration:**

**File: `source/sentences/xyz789.json`**

```json
{
  "id": "xyz789",
  "template": "Eu ____ ____ o filme ontem.",
  "blanks": [
    {
      "position": 1,
      "type": "form",
      "valid": [
        { "lemma": "assistir", "tense": "preterito-perfeito" }
      ]
    },
    {
      "position": 2,
      "type": "vocab",
      "valid": ["a"]
    }
  ],
  "demonstratesRegencia": "a",
  "vocabLevel": "A2"
}
```

**Blank types:**

- `form`: Verb form (lemma + tense). App looks up conjugation for selected person.
- `vocab`: Fixed vocabulary. App picks one option randomly. *(Future enhancement — not yet implemented)*

**Current scope:** Sentences currently support only `form` blanks for verb conjugation exercises. Vocabulary blanks are a future enhancement.

### Gender/Number Agreement

Sentences support adjective and participle agreement through **slots with variants**:

**File: `source/sentences/def456.json`**

```json
{
  "id": "def456",
  "template": "{subject} ____ {adjective}.",
  "blanks": [
    { "position": 1, "type": "form", "valid": [{"lemma": "estar", "tense": "presente"}] }
  ],
  "slots": {
    "subject": { "ms": "Ele", "fs": "Ela", "mp": "Eles", "fp": "Elas" },
    "adjective": { "ms": "cansado", "fs": "cansada", "mp": "cansados", "fp": "cansadas" }
  },
  "vocabLevel": "A1"
}
```

**Agreement keys:** `ms` (masculine singular), `fs` (feminine singular), `mp` (masculine plural), `fp` (feminine plural)

**Runtime behavior:**
- **Number** is derived from verb person: `1s`/`3s` → singular, `1p`/`3p` → plural
- **Gender** is randomized per exercise (or user-configurable in app)
- App selects matching variant from all slots, assembles sentence

**First-person constraint:** Sentences with `1s`/`1p` verb blanks should avoid adjectives requiring subject agreement. Use constructions like "Eu preciso ____" or "Nós queremos ____" where no adjective agrees with the implicit subject.

**Sentences without agreement:** If a sentence has no gendered slots, omit the `slots` field entirely:

```json
{
  "id": "ghi789",
  "template": "Estudar ____ importante.",
  "blanks": [{ "position": 1, "type": "form", "valid": [{"lemma": "ser", "tense": "presente"}] }],
  "vocabLevel": "A1"
}
```

### Forms (`derived/forms/`)

Intersection of lemma × tense × person with computed CEFR level. One file per lemma.

**File: `derived/forms/ser.json`**

```json
{
  "lemma": "ser",
  "forms": [
    {
      "tense": "presente",
      "person": "1s",
      "form": "sou",
      "cefrLevel": "A1"
    },
    {
      "tense": "presente",
      "person": "3s",
      "form": "é",
      "cefrLevel": "A1"
    },
    {
      "tense": "presente",
      "person": "1p",
      "form": "somos",
      "cefrLevel": "A1"
    },
    {
      "tense": "presente",
      "person": "3p",
      "form": "são",
      "cefrLevel": "A1"
    }
  ]
}
```

**CEFR computation:** See next section.

## CEFR Calculation

Each form receives a CEFR level based on three factors:

```
effective_level = max(
  tense.base_level + frequency_modifier(verb.rank),
  sentence.vocabulary_level
)
```

**Tense base level:** Defined in `source/tenses/`

**Frequency modifier:**

- Top 100 verbs: lower level by one step (e.g., B1 → A2)
- Verbs ranked 101-500: no change
- Verbs ranked 501+: raise level by one step (e.g., A2 → B1)

**Sentence vocabulary ceiling:** If a sentence uses the form and has `vocabLevel: "B2"`, the form's level cannot be lower than B2.

**Example:**

- Verb: "ser" (rank 1, top 100)
- Tense: "futuro do subjuntivo" (base B1)
- Calculation: B1 - 1 step = A2
- No sentences with higher vocab level
- **Result: A2**

**Example:**

- Verb: "pontificar" (rank 8000, very rare)
- Tense: "presente" (base A1)
- Calculation: A1 + 1 step = A2
- Sentence uses this form and has `vocabLevel: "C1"`
- **Result: max(A2, C1) = C1**

**CEFR steps:** C2 > C1 > B2 > B1 > A2 > A1

## Pipeline Changes

**Current pipeline:**

```
cache/ → intermediate/ → verbs.json
```

**New pipeline:**

```
1. Scrape (on-demand): conjugacao.com.br → source/html/
2. Parse: source/html/ → source/tenses/, source/lemmas/, source/conjugations/
3. Validate: Check spelling, frequency ranks, tense coverage
4. Generate compounds: source/conjugations/ → derived/conjugations-expanded/
5. Compute CEFR: source/* + sentences/ → derived/forms/
6. Assemble app data: derived/* → verbs.json (for app consumption)
```

**New scripts:**

- `scripts/parse-to-source.ts`: Extract minimal entities from source/html/
- `scripts/discover-new-verbs.ts`: Fetch fresh HTML, compare against existing lemmas, list candidates
- `scripts/validate-source.ts`: Check for missing data, spelling errors
- `scripts/generate-compounds.ts`: Build compound tenses
- `scripts/compute-cefr.ts`: Calculate levels for all forms
- `scripts/assemble-app-data.ts`: Package derived/ into verbs.json for app

**Validation checks:**

- All top 100 verbs have conjugations
- All four person keys (`1s`, `3s`, `1p`, `3p`) present for each tense (values are string or `null`)
- Regência prepositions are valid (a, de, em, por, com, —)
- Sentences reference existing lemmas and tenses
- Vocabulary in sentences is tagged with CEFR level
- Sentence slots have all four agreement keys (`ms`, `fs`, `mp`, `fp`) if present

## Directory Structure

```
data/
  source/                      ← committed, version-controlled
    html/                      ← raw HTML from conjugacao.com.br
      verbo-ser.html
      verbo-estar.html
      verbo-ter.html
      regencia-verbal.html
      ...
    tenses/
      presente.json
      preterito-perfeito.json
      futuro-do-subjuntivo.json
      ...
    lemmas/
      ser.json
      estar.json
      ter.json
      ...
    conjugations/
      ser.json
      estar.json
      ter.json
      ...
    sentences/
      abc123.json
      xyz789.json
      ...

  derived/                     ← generated, also committed
    conjugations-expanded/     ← simple + compound tenses
      ser.json
      estar.json
      ter.json
      ...
    forms/                     ← lemma × tense × person with CEFR
      ser.json
      estar.json
      ter.json
      ...
```

**Version control:**

- Commit both `source/` and `derived/`
- `source/html/` is a historical snapshot; `source/` files (lemmas, conjugations, etc.) are authoritative after initial seed
- Committing derived data lets consumers use the dataset without running the pipeline
- Git diffs on derived/ reveal which generated forms changed after source edits

## Migration Path

**From current `verbs.json` to new structure:**

1. **Extract tenses:**
   - Create `source/tenses/*.json` for each tense in verbs.json
   - Assign base CEFR levels from domain knowledge

2. **Extract lemmas:**
   - Create `source/lemmas/*.json` for each verb
   - Populate frequency ranks from existing data
   - Mark transitivity

3. **Extract conjugations:**
   - Create `source/conjugations/*.json` with tense/person/form mappings
   - Use four persons only: `1s`, `3s`, `1p`, `3p`
   - Use `null` for defective forms
   - Include participle for compound tense generation

4. **Extract sentences:**
   - Convert existing sentences to template format
   - Create typed blanks (form vs vocab)
   - Add `slots` for gender/number agreement where needed
   - Tag with vocabulary CEFR level

5. **Generate derived data:**
   - Run `generate-compounds.ts` to create expanded conjugations
   - Run `compute-cefr.ts` to build forms with levels

6. **Validate:**
   - Compare new `derived/forms/` against old verbs.json
   - Check for missing verbs, forms, or level discrepancies

7. **Update app:**
   - Change app to read from `derived/forms/` instead of verbs.json
   - Remove verbs.json after confirming app works

## Future Enhancements Enabled

**Research and analysis:**

- Query: "Which verbs have irregular preterite forms?"
- Query: "What percentage of A1 forms use top 100 verbs?"
- Query: "Which tenses appear in fewest sentences?"

**Data interchange:**

- Export subset: "All A1-A2 forms for top 100 verbs" (flashcard app)
- Export format: CSV, Anki deck, Quizlet import
- Public dataset: Publish on GitHub as learning resource

**Other apps:**

- Browser extension: Hover over Portuguese verb → show conjugation table
- Quiz generator: Random sentence generation with blank selection
- Conjugation practice: Drill specific tense/person combinations

**Dataset versioning:**

- Tag releases: `v1.0.0` = 1000 verbs, 500 sentences
- Changelog: Track new verbs, corrected spelling, added sentences
- Semantic versioning: Breaking changes (schema), additions (verbs), fixes (spelling)

**Community contributions:**

- Sentence additions via pull request
- Spelling corrections with validation
- Frequency rank updates from corpus analysis

**Sentence enhancements:**

- Vocabulary blanks (not yet implemented)
- Multi-sentence exercises with context

**Machine learning:**

- Training data for verb prediction models
- CEFR level prediction based on form features
- Sentence generation with controlled difficulty
