# Verb Content Generation Pipeline Design

**Date:** 2025-12-20
**Goal:** Generate 150 Brazilian Portuguese verbs with complete conjugations and sentence templates for Via Vereda

---

## Overview

This pipeline transforms open-source Portuguese verb data into Via Vereda's production format: 150 verbs × 10 tenses × contextual sentence templates = ~1,500 practice cards.

**Data Sources:**
- **PT_ConjugationTrainer_Anki**: 1,000 verbs with 7 tenses (CC0 license)
- **Existing verbs.json**: 20 verbs with complete conjugations as reference examples
- **AI (Claude)**: Missing tense generation, CEFR classification, and sentence generation
- **Conjugue**: Optional reference for manual validation (no parsing required)

**Output:** `Data/verbs.json` matching existing `Verb` model format

---

## Pipeline Architecture

### Stage 1: Data Acquisition
Download and prepare source data files.

**Actions:**
- Download PT_ConjugationTrainer CSV (1,000 frequency-ranked verbs)
- Load existing `Data/verbs.json` as reference for irregular verb patterns
- Verify file integrity

**Output:** Raw data in `Data/sources/`

---

### Stage 2: Conjugation Parsing & Generation
Parse PT_ConjugationTrainer CSV and use LLM to generate missing tenses.

**PT_ConjugationTrainer (Primary):**
- Frequency-ranked verbs (take top 150)
- 7 tenses: presente, pretérito perfeito, pretérito imperfeito, futuro do presente, subjuntivo presente, subjuntivo pretérito imperfeito, subjuntivo futuro
- Irregular flag from 'type' column

**LLM Generation (Missing Tenses):**
- Generate 3 missing tenses: futuro do pretérito, imperativo, gerúndio/particípio
- Use existing 20-verb dataset as reference examples for irregular verbs
- Apply regular conjugation rules for regular verbs
- Batch process 20 verbs at a time

**Person Mapping:**
```
CSV → Via Vereda Person enum
"eu" → eu
"você/ele/ela" → voce_ele_ela
"nós" → nos
"vocês/eles/elas" → voces_eles_elas
Skip "tu" and "vós" (not used in Brazilian Portuguese)
```

**Validation:**
- Cross-check irregular verbs against existing 20-verb dataset
- Optional: Manual spot-check against Conjugue (reference only, no parsing)

**Output:** `Data/intermediate/intermediate-verbs.json`
- 150 verbs with all 10 tenses
- `missingData` array flags gaps for manual review

---

### Stage 3: CEFR Classification
Use LLM to assign pedagogical levels based on frequency and semantic complexity.

**Target Distribution:**
- A1: 25 verbs (essential daily verbs)
- A2: 25 verbs (common activities)
- B1: 30 verbs (opinions, experiences)
- B2: 35 verbs (abstract concepts, professional contexts)
- C1: 25 verbs (nuanced meanings, formal language)
- C2: 10 verbs (literary, specialized)

**Process:**
1. Send verb list to Claude with CEFR assignment prompt (include target distribution)
2. Parse JSON response
3. Validate distribution matches targets (25/25/30/35/25/10)
4. **If distribution doesn't match**: Run rebalancing
   - Promote/demote verbs based on frequency rank to meet exact targets
   - Verbs near CEFR boundaries are easiest to adjust
   - Example: If A1 has 27 and A2 has 23, move 2 least-frequent A1 verbs to A2
5. Allow manual overrides via `cefr-overrides.json`

**Output:** `Data/intermediate/intermediate-verbs-with-cefr.json`

---

### Stage 4: Sentence Template Generation
Use LLM to create natural, contextually appropriate sentence templates.

**Requirements:**
- 1,500 templates total (150 verbs × 10 tenses)
- Use "____" (4 underscores) as conjugation placeholder (matches existing app code)
- Sentences work with any grammatical person
- 5-10 words per sentence
- Brazilian Portuguese

**Dual-Form Verbs (Reflexive):**
- Generate templates for both reflexive and non-reflexive uses
- Example: "chamar" (to call) vs "chamar-se" (to be named)

**Batch Processing:**
- Process 20 verbs at a time (75 LLM calls)
- Validate each template (has "____", reasonable length, Portuguese only)
- Flag failures for manual review

**Optimization Tips:**
- Request minified JSON array output to maximize token efficiency across 75 LLM calls
- Include one reflexive verb example in prompt to ensure correct "____" placeholder handling for both reflexive and non-reflexive forms
- Example prompt output format: `[{"presente":"____ português.","preteritoPerfeito":"____ português ontem."}]`

**Output:**
- `Data/intermediate/intermediate-verbs-complete.json`
- `Data/intermediate/review-needed.json` (validation failures)

---

### Stage 5: Final Assembly
Transform intermediate format to production `Verb` model.

**Transformations:**
- Match existing `Verb` struct fields
- Ensure all required fields present
- Sort by CEFR level, then frequency

**Output:** `Data/verbs.json` (production-ready)

---

### Stage 6: Validation
Run automated quality checks.

**Checks:**
- 150 verbs present
- All 10 tenses per verb
- All persons per tense (4-6 persons depending on tense)
- No missing sentence templates
- CEFR distribution matches targets
- Irregular flags are boolean
- Optional: Spot-check conjugations against verbecc library

**Output:** Validation report (pass/fail + issue list)

---

## Implementation Details

### Technology Stack
- **Node.js 24+** with native TypeScript support
- **Zero dependencies** except unavoidable:
  - Native `fetch()` for LLM API calls
  - Native `fs`, `path`, `child_process` modules

### Directory Structure
```
viavereda/
├── Data/
│   ├── sources/           # Raw data (gitignored)
│   ├── intermediate/      # Generated files (gitignored)
│   └── verbs.json        # Final output (committed)
├── scripts/
│   ├── 1-fetch-sources.ts
│   ├── 2-parse-verb-data.ts
│   ├── 3-assign-cefr-levels.ts
│   ├── 4-generate-sentences.ts
│   ├── 5-build-final-json.ts
│   ├── 6-validate-verbs.ts
│   ├── run-all.ts        # Execute full pipeline
│   ├── lib/
│   │   ├── csv-parser.ts
│   │   ├── llm-client.ts
│   │   └── types.ts
│   ├── config.json
│   └── README.md
└── .env                  # API keys
```

### Running the Pipeline
```bash
# Full pipeline
node scripts/run-all.ts

# Individual stages
node scripts/1-fetch-sources.ts
node scripts/2-parse-verb-data.ts
# ... etc
```

### Configuration
**`scripts/config.json`:**
```json
{
  "sources": {
    "ptConjugationTrainer": "https://raw.githubusercontent.com/Troyciv/PT_ConjugationTrainer_Anki/main/pt_1000verbs.csv",
    "existingVerbs": "Data/verbs.json"
  },
  "targetVerbCount": 150,
  "cefrDistribution": {
    "a1": 25,
    "a2": 25,
    "b1": 30,
    "b2": 35,
    "c1": 25,
    "c2": 10
  },
  "reflexiveVerbs": [
    "chamar-se",
    "vestir-se",
    "sentir-se",
    "lembrar-se",
    "esquecer-se"
  ]
}
```

**`.env`:**
```bash
ANTHROPIC_API_KEY=your_key_here
```

---

## Data Model

### Intermediate Format
```typescript
interface IntermediateVerb {
  infinitive: string;
  translation: string;
  frequencyRank: number;
  isIrregular: boolean;
  isReflexive?: boolean;
  cefrLevel?: string;
  conjugations: {
    [tense: string]: {
      [person: string]: string;
    };
  };
  sentenceTemplates?: {
    [tense: string]: string;
  };
  missingData?: string[];
}
```

### Final Format (Production)
Matches existing `Verb` Swift struct:
```json
{
  "verbs": [
    {
      "id": "falar",
      "infinitive": "falar",
      "translation": "to speak",
      "isIrregular": false,
      "isReflexive": false,
      "cefrLevel": "a1",
      "conjugations": {
        "presente": {
          "eu": "falo",
          "voce_ele_ela": "fala",
          "nos": "falamos",
          "voces_eles_elas": "falam"
        },
        ...9 more tenses
      },
      "sentenceTemplates": {
        "presente": "____ português todos os dias.",
        ...9 more tenses
      }
    }
  ]
}
```

---

## Execution Plan

### Phase 1: Setup & Data Acquisition (30 min)
1. Create directory structure
2. Set up `config.json` and `.env`
3. Implement shared utilities (`types.ts`, `llm-client.ts`, `csv-parser.ts`)
4. Build and run `1-fetch-sources.ts`

**Checkpoint:** Raw data downloaded to `Data/sources/`

---

### Phase 2: Data Parsing & Conjugation Generation (2 hours + 20 min LLM)
1. Implement `2-parse-verb-data.ts`
2. Parse CSV for 7 tenses
3. Use LLM to generate 3 missing tenses (batched by 20 verbs)
4. Validate generated conjugations against existing verbs.json patterns
5. Generate `intermediate-verbs.json`

**Checkpoint:** Review structure, check `missingData` flags, spot-check irregular verbs

---

### Phase 3: CEFR Classification (30 min + 5 min LLM)
1. Implement `3-assign-cefr-levels.ts`
2. Run LLM classification
3. Review distribution, adjust outliers if needed
4. Generate `intermediate-verbs-with-cefr.json`

**Checkpoint:** Verify CEFR distribution (25/25/30/35/25/10)

---

### Phase 4: Sentence Generation (1.5 hours + 30-60 min LLM)
1. Implement `4-generate-sentences.ts`
2. Batch process 20 verbs at a time
3. Generate 1,500 templates
4. Validate templates
5. Generate `intermediate-verbs-complete.json` + `review-needed.json`

**Checkpoint:** Manual review of flagged templates (<5%)

---

### Phase 5: Final Assembly (30 min)
1. Implement `5-build-final-json.ts`
2. Transform to production format
3. Generate `Data/verbs.json`

**Checkpoint:** File exists, valid JSON

---

### Phase 6: Validation (30 min)
1. Implement `6-validate-verbs.ts`
2. Run comprehensive checks
3. Fix issues
4. Optional: Spot-check 10 verbs against verbecc

**Checkpoint:** All validations pass

---

### Phase 7: Integration Testing (1 hour)
1. Update app to load new `verbs.json`
2. Test card generation with random person selection
3. Verify all tenses working
4. Check CEFR filtering

**Final Checkpoint:** App loads and displays cards correctly

---

## Estimated Timeline
- Script development: 3-4 hours (simplified without Conjugue parser)
- Data processing: 1.5-2 hours (LLM calls for missing tenses + sentences + CEFR)
- Review & refinement: 2-3 hours
- **Total: 6.5-9 hours**

---

## Key Design Decisions

### Decision 1: PT_ConjugationTrainer Primary Source
**Why:** Clean CSV format, frequency-ranked, proper licensing (CC0), marks irregular verbs.

**Trade-off:** Missing 3 tenses, requires LLM generation.

---

### Decision 2: LLM-Generated Missing Tenses (Not Conjugue Parsing)
**Why:** Simpler than building 200-400 LOC parser for paradigm-based format. Leverages existing 20-verb dataset as reference examples.

**Trade-off:** Requires validation against known-good conjugations. Less "authoritative" than parsed data, but practical given complexity.

---

### Decision 3: AI-Generated Sentence Templates
**Why:** Natural, contextually appropriate sentences at scale.

**Trade-off:** Requires manual review of ~5% flagged templates.

---

### Decision 4: AI-Assisted CEFR Classification
**Why:** Balances frequency data with semantic complexity considerations.

**Trade-off:** Less pedagogically rigorous than cross-referencing textbooks, but far more efficient.

---

### Decision 5: Dual-Form Reflexive Verbs
**Why:** Shows learners both reflexive and non-reflexive uses where semantically different.

**Trade-off:** More complex sentence generation logic.

---

### Decision 6: Node.js TypeScript (Zero Dependencies)
**Why:** Fast development, native JSON handling, minimal setup with Node 24+ TypeScript support.

**Trade-off:** Adds Node.js as project dependency (but likely already present).

---

## Deliverables

- ✅ `Data/verbs.json` - 150 verbs, 10 tenses, ~1,500 templates
- ✅ `scripts/` - Reusable pipeline for future updates
- ✅ `scripts/README.md` - Pipeline usage documentation

---

## Future Enhancements

1. **Frequency validation**: Cross-check verb selection against Corpus do Português
2. **Conjugation accuracy**: Automated checking against verbecc library
3. **Sentence variety**: Multiple templates per verb-tense (v2 feature)
4. **Audio generation**: TTS for pronunciation practice (v2 feature)
5. **Regional variations**: PT-PT vs PT-BR flag (v2 feature)
