# Dataset Integration Plan

## Goal

Integrate the new verb dataset architecture with the existing sentence generation pipeline and app consumption, maintaining backward compatibility while enabling the full benefits of the two-layer architecture.

## Current State Analysis

### What We Have Now

**Old Pipeline (`verbs.json`):**
- Monolithic structure with embedded sentences
- Person codes: `eu`, `voce_ele_ela`, `nos`, `voces_eles_elas`
- Tense IDs: `preteritoPerfeito`, `presenteDoSubjuntivo` (camelCase)
- Sentences directly embedded in verb objects

**New Dataset Architecture:**
- Source/derived separation
- Person codes: `1s`, `3s`, `1p`, `3p`
- Tense IDs: `preterito-perfeito`, `presente-do-subjuntivo` (kebab-case)
- 150 verbs with computed CEFR levels
- No sentences yet

**Existing Sentence Generator (`4-generate-sentences.ts`):**
- Uses LLM to generate sentences for verb forms
- Reads from intermediate pipeline files
- Embeds sentences directly into verb objects

### What Needs to Happen

1. **Migrate existing sentences** from old format to new template format
2. **Adapt sentence generator** to work with new architecture
3. **Create app data assembler** to package everything for consumption
4. **Update app code** to read new format with compatibility layer
5. **Extend validation** to cover sentences

## Architecture Decision: Gradual Migration Strategy

### Strategy: Parallel Data Structures

**Why:** Minimize risk, enable gradual app migration

**How:**
1. Keep generating `Data/verbs.json` (old format) during transition
2. Generate new `Data/app-data.json` (new format) in parallel
3. App reads old format initially, switches to new when ready
4. Remove old format generation after full migration

**Timeline:** 2-3 weeks for complete transition

---

## Phase 1: Sentence Template Migration

### Task 1.1: Analyze Existing Sentences

**Goal:** Understand current sentence structure and requirements

**Files to analyze:**
- `Data/verbs.json` - existing sentences
- `scripts/4-generate-sentences.ts` - generation logic

**Key questions:**
- How many sentences per verb?
- What sentence patterns exist?
- Which verbs have sentences?
- What metadata is captured?

### Task 1.2: Create Sentence Migration Script

**File:** `scripts/migrate-sentences-to-templates.ts`

**Input:** `Data/verbs.json`
**Output:** `Data/source/sentences/*.json`

**Transformation logic:**

```typescript
// Old format (in verb object):
{
  "sentences": [
    {
      "portuguese": "Eu sou professor.",
      "english": "I am a teacher.",
      "tense": "presente",
      "person": "eu"
    }
  ]
}

// New format (separate file):
{
  "id": "ser-presente-professor-001",
  "template": "____ professor.",
  "blanks": [
    {
      "position": 1,
      "type": "form",
      "valid": [{ "lemma": "ser", "tense": "presente" }]
    }
  ],
  "vocabLevel": "A1",
  "metadata": {
    "english": "I am a teacher.",
    "generatedFrom": "legacy-migration",
    "originalPerson": "eu"
  }
}
```

**Algorithm:**
1. For each verb in `verbs.json`:
   - Extract all sentences
   - Identify verb form in sentence (regex match)
   - Replace form with `____` to create template
   - Create blank specification
   - Generate unique ID
   - Infer vocabulary level from verb CEFR + sentence complexity
   - Save to `Data/source/sentences/{id}.json`

**Validation:**
- All sentences migrated (count check)
- All blanks are valid (reference existing lemmas/tenses)
- No duplicate IDs

### Task 1.3: Identify Sentences Needing Gender/Number Agreement

**Goal:** Find sentences that need `slots` field

**Heuristic detection:**
- Sentences with adjectives (cansado/cansada, bonito/bonita)
- Sentences with participles used as adjectives
- Sentences with demonstrative pronouns (este/esta)

**Manual review required:**
- Create report of candidate sentences
- User decides which need slots
- Update templates with slot specifications

**Output:** `docs/sentences-needing-slots.md`

---

## Phase 2: Adapt Sentence Generation

### Task 2.1: Refactor Sentence Generator

**File:** `scripts/generate-sentences.ts` (refactor existing `4-generate-sentences.ts`)

**New architecture:**

```typescript
// Read from:
import { datasetPaths } from './lib/dataset-paths.ts';
import type { Form, FormsData } from './lib/dataset-types.ts';

// Input: Data/derived/forms/ (CEFR-tagged forms)
// Output: Data/source/sentences/ (editable templates)

async function generateSentences() {
  const forms = await loadAllForms();

  // Group forms by CEFR level
  const formsByLevel = groupByCefr(forms);

  // Generate sentences for each level
  for (const [level, levelForms] of Object.entries(formsByLevel)) {
    // Prioritize forms that lack sentences
    const formsNeedingSentences = await findFormsWithoutSentences(levelForms);

    // Generate in batches to avoid rate limits
    for (const batch of chunk(formsNeedingSentences, 10)) {
      const sentences = await generateSentenceBatch(batch, level);
      await saveSentences(sentences);
    }
  }
}
```

**LLM prompt changes:**

```typescript
const prompt = `Generate a Portuguese sentence using this verb form:

Verb: ${form.lemma}
Tense: ${form.tense}
Person: ${form.person}
Form: ${form.form}
CEFR Level: ${form.cefrLevel}

Requirements:
- Use the EXACT form "${form.form}" naturally in the sentence
- Match vocabulary difficulty to ${form.cefrLevel} level
- Keep sentence simple and clear
- Include context that makes the tense/usage clear
- Return ONLY the Portuguese sentence, no other text

Example for "ser" in presente:
"Eu sou professor de português."`;
```

**Post-processing:**
1. Extract verb form from generated sentence
2. Verify it matches expected form exactly
3. Create template with blank
4. Generate unique ID
5. Assign vocabulary level
6. Save to source directory

### Task 2.2: Sentence Quality Validation

**File:** `scripts/validate-sentences.ts`

**Checks:**
1. **Structural validation:**
   - Template has correct number of blanks
   - Blank positions match template
   - Referenced lemmas exist
   - Referenced tenses exist

2. **Quality validation:**
   - Sentence length (5-20 words ideal)
   - Vocabulary level consistency
   - No English words (unless intentional)
   - Proper Portuguese punctuation

3. **Coverage validation:**
   - Forms without sentences (gap report)
   - Sentences per verb distribution
   - CEFR level distribution

**Output:** Validation report with actionable items

### Task 2.3: Add Sentence Generation to Pipeline

**File:** `scripts/run-dataset-pipeline.ts`

```typescript
async function runPipeline() {
  console.log('=== Dataset Pipeline ===\n');

  // Step 1: Validate source data
  const validation = await validateSource();
  if (validation.errors.length > 0) {
    console.error('Validation failed!');
    process.exit(1);
  }

  // Step 2: Generate compound tenses
  await generateCompounds();

  // Step 3: Compute CEFR levels
  await computeCefr();

  // Step 4: Generate sentences (NEW)
  console.log('Step 4: Generating sentences...');
  await generateSentences();
  console.log('✓ Sentences generated\n');

  // Step 5: Validate sentences (NEW)
  console.log('Step 5: Validating sentences...');
  const sentenceValidation = await validateSentences();
  if (sentenceValidation.errors.length > 0) {
    console.warn('Sentence validation warnings:', sentenceValidation.warnings);
  }
  console.log('✓ Sentences validated\n');

  console.log('=== Pipeline Complete ===');
}
```

---

## Phase 3: App Data Assembly

### Task 3.1: Design App Data Format

**Decision point:** Choose between two formats

**Option A: Legacy-Compatible Format**

Pros:
- Minimal app changes
- Faster migration
- Lower risk

Cons:
- Doesn't leverage new architecture fully
- Technical debt remains

```json
{
  "verbs": [
    {
      "id": "ser",
      "infinitive": "ser",
      "frequencyRank": 1,
      "cefrLevel": "A1",
      "conjugations": {
        "presente": {
          "1s": "sou",
          "3s": "é",
          "1p": "somos",
          "3p": "são"
        }
      },
      "sentences": [
        {
          "id": "ser-presente-001",
          "template": "____ professor.",
          "blanks": [...],
          "vocabLevel": "A1"
        }
      ]
    }
  ]
}
```

**Option B: Optimized New Format**

Pros:
- Efficient for filtering/querying
- Enables future features
- Clean architecture

Cons:
- Requires more app changes
- More complex migration

```json
{
  "version": "2.0",
  "metadata": {
    "generated": "2025-12-23T...",
    "verbCount": 150,
    "formCount": 6600,
    "sentenceCount": 2000
  },
  "lemmas": [
    {
      "id": "ser",
      "frequencyRank": 1,
      "transitivity": "linking"
    }
  ],
  "forms": [
    {
      "id": "ser-presente-1s",
      "lemma": "ser",
      "tense": "presente",
      "person": "1s",
      "form": "sou",
      "cefrLevel": "A1"
    }
  ],
  "sentences": [
    {
      "id": "ser-presente-001",
      "template": "____ professor.",
      "blanks": [...],
      "vocabLevel": "A1",
      "tags": ["occupation", "identity"]
    }
  ],
  "index": {
    "formsByLemma": { "ser": ["ser-presente-1s", ...] },
    "formsByCefr": { "A1": [...] },
    "sentencesByForm": { "ser-presente-1s": [...] }
  }
}
```

**Recommendation:** Start with Option A, migrate to Option B in phase 2

### Task 3.2: Create Assembly Script

**File:** `scripts/assemble-app-data.ts`

```typescript
import { readdir, readFile, writeFile } from 'node:fs/promises';
import { join } from 'node:path';
import { datasetPaths } from './lib/dataset-paths.ts';

interface AppDataV1 {
  version: string;
  verbs: AppVerb[];
}

interface AppVerb {
  id: string;
  frequencyRank: number;
  cefrLevel: string;
  conjugations: Record<string, Record<string, string>>;
  sentences: AppSentence[];
}

async function assembleAppData() {
  console.log('Assembling app data...');

  const verbs: AppVerb[] = [];

  // Load all lemmas to get frequency order
  const lemmaFiles = await readdir(datasetPaths.source.lemmas);
  const lemmas = await Promise.all(
    lemmaFiles
      .filter(f => f.endsWith('.json'))
      .map(async f => {
        const content = await readFile(join(datasetPaths.source.lemmas, f), 'utf-8');
        return JSON.parse(content);
      })
  );

  // Sort by frequency
  lemmas.sort((a, b) => a.frequencyRank - b.frequencyRank);

  // For each verb
  for (const lemma of lemmas) {
    // Load forms
    const formsPath = join(datasetPaths.derived.forms, `${lemma.id}.json`);
    const formsContent = await readFile(formsPath, 'utf-8');
    const formsData = JSON.parse(formsContent);

    // Load conjugations
    const conjugationsPath = join(datasetPaths.source.conjugations, `${lemma.id}.json`);
    const conjugationsContent = await readFile(conjugationsPath, 'utf-8');
    const conjugationsData = JSON.parse(conjugationsContent);

    // Find sentences for this verb
    const sentences = await findSentencesForVerb(lemma.id);

    // Compute verb-level CEFR (minimum of all forms)
    const verbCefr = computeVerbCefr(formsData.forms);

    // Build verb object
    verbs.push({
      id: lemma.id,
      frequencyRank: lemma.frequencyRank,
      cefrLevel: verbCefr,
      conjugations: conjugationsData.tenses,
      sentences: sentences
    });
  }

  // Write output
  const appData: AppDataV1 = {
    version: '1.0',
    verbs
  };

  await writeFile(
    join(__dirname, '../Data/app-data.json'),
    JSON.stringify(appData, null, 2)
  );

  console.log(`Assembled data for ${verbs.length} verbs`);
}
```

### Task 3.3: Maintain Legacy Format During Transition

**File:** `scripts/assemble-legacy-format.ts`

**Purpose:** Generate old `verbs.json` format for backward compatibility

**Strategy:**
- Run both assembly scripts in pipeline
- App reads `verbs.json` (old format) initially
- New format available at `app-data.json`
- Switch app to new format when ready
- Remove legacy assembly script after migration

---

## Phase 4: App Code Updates

### Task 4.1: Create Compatibility Layer

**File (app):** `src/lib/dataCompatibility.ts`

```typescript
// Person code mapping
export const PERSON_CODE_MAP = {
  '1s': 'eu',
  '3s': 'voce_ele_ela',
  '1p': 'nos',
  '3p': 'voces_eles_elas'
} as const;

export const REVERSE_PERSON_MAP = {
  'eu': '1s',
  'voce_ele_ela': '3s',
  'nos': '1p',
  'voces_eles_elas': '3p'
} as const;

// Tense ID mapping
export const TENSE_ID_MAP = {
  'presente': 'presente',
  'preterito-perfeito': 'preteritoPerfeito',
  'preterito-imperfeito': 'preteritoImperfeito',
  'futuro-do-presente': 'futuroDoPresente',
  'futuro-do-preterito': 'futuroDoPreterito',
  'presente-do-subjuntivo': 'presenteDoSubjuntivo',
  'preterito-imperfeito-do-subjuntivo': 'preteritoImperfeitoDoSubjuntivo',
  'futuro-do-subjuntivo': 'futuroDoSubjuntivo',
  'imperativo': 'imperativo'
} as const;

export const REVERSE_TENSE_MAP = Object.fromEntries(
  Object.entries(TENSE_ID_MAP).map(([k, v]) => [v, k])
);

// Convert new person code to old format
export function personToLegacy(person: string): string {
  return PERSON_CODE_MAP[person as keyof typeof PERSON_CODE_MAP] || person;
}

// Convert old person code to new format
export function personFromLegacy(person: string): string {
  return REVERSE_PERSON_MAP[person as keyof typeof REVERSE_PERSON_MAP] || person;
}

// Convert new tense ID to old format
export function tenseToLegacy(tense: string): string {
  return TENSE_ID_MAP[tense as keyof typeof TENSE_ID_MAP] || tense;
}

// Convert old tense ID to new format
export function tenseFromLegacy(tense: string): string {
  return REVERSE_TENSE_MAP[tense] || tense;
}
```

### Task 4.2: Update Sentence Rendering

**File (app):** `src/lib/sentenceRenderer.ts`

```typescript
import type { Sentence, Blank } from './types';

interface RenderOptions {
  person: string; // '1s', '3s', '1p', '3p'
  gender?: 'masculine' | 'feminine';
}

export function renderSentence(
  sentence: Sentence,
  conjugations: Record<string, Record<string, string>>,
  options: RenderOptions
): { portuguese: string; blanks: string[] } {
  let text = sentence.template;
  const filledBlanks: string[] = [];

  // Process each blank
  for (const blank of sentence.blanks) {
    if (blank.type === 'form') {
      // Get verb form from conjugations
      const { lemma, tense } = blank.valid[0];
      const form = conjugations[tense]?.[options.person];

      if (!form) {
        console.warn(`Missing form: ${lemma} ${tense} ${options.person}`);
        continue;
      }

      // Replace blank with form
      text = text.replace('____', form);
      filledBlanks.push(form);
    }

    if (blank.type === 'vocab') {
      // Pick random vocabulary option
      const vocab = blank.valid[Math.floor(Math.random() * blank.valid.length)];
      text = text.replace('____', vocab);
      filledBlanks.push(vocab);
    }
  }

  // Process slots for gender/number agreement
  if (sentence.slots) {
    const number = options.person.includes('p') ? 'p' : 's';
    const gender = options.gender || 'masculine';
    const agreementKey = `${gender[0]}${number}` as 'ms' | 'fs' | 'mp' | 'fp';

    for (const [slotName, variants] of Object.entries(sentence.slots)) {
      const variant = variants[agreementKey];
      text = text.replaceAll(`{${slotName}}`, variant);
    }
  }

  return { portuguese: text, blanks: filledBlanks };
}
```

### Task 4.3: Update Data Loading

**File (app):** `src/lib/dataLoader.ts`

```typescript
// Phase 1: Load old format with compatibility helpers
export async function loadVerbData() {
  const response = await fetch('/data/verbs.json');
  const data = await response.json();

  // Add compatibility wrappers if needed
  return {
    ...data,
    // Helper methods for new code
    getFormByNewCodes(lemma: string, tense: string, person: string) {
      const verb = data.verbs.find(v => v.id === lemma);
      const legacyTense = tenseToLegacy(tense);
      const legacyPerson = personToLegacy(person);
      return verb?.conjugations[legacyTense]?.[legacyPerson];
    }
  };
}

// Phase 2: Load new format (after migration)
export async function loadAppData() {
  const response = await fetch('/data/app-data.json');
  return await response.json();
}
```

### Task 4.4: Update Exercise Generation

**File (app):** `src/lib/exerciseGenerator.ts`

```typescript
import { renderSentence } from './sentenceRenderer';

export function generateExercise(verb: Verb, person: string) {
  // Pick a random sentence for this verb
  const sentence = verb.sentences[
    Math.floor(Math.random() * verb.sentences.length)
  ];

  // Render with user's selected person
  const { portuguese, blanks } = renderSentence(
    sentence,
    verb.conjugations,
    { person }
  );

  return {
    prompt: portuguese.replace(blanks[0], '____'),
    answer: blanks[0],
    sentence: portuguese,
    hints: {
      lemma: verb.id,
      tense: sentence.blanks[0].valid[0].tense,
      person: person
    }
  };
}
```

---

## Phase 5: Extended Validation

### Task 5.1: Sentence-Form Cross-Validation

**File:** `scripts/validate-sentences.ts`

```typescript
export async function validateSentences(): Promise<ValidationResult> {
  const errors: string[] = [];
  const warnings: string[] = [];

  // Load all necessary data
  const sentences = await loadAllSentences();
  const forms = await loadAllForms();
  const lemmas = await loadAllLemmas();

  for (const sentence of sentences) {
    // Validate structure
    if (!sentence.template.includes('____')) {
      errors.push(`Sentence ${sentence.id} has no blanks`);
    }

    // Validate blanks reference valid forms
    for (const blank of sentence.blanks) {
      if (blank.type === 'form') {
        for (const { lemma, tense } of blank.valid) {
          if (!lemmas.has(lemma)) {
            errors.push(`Sentence ${sentence.id} references unknown lemma: ${lemma}`);
          }

          const verbForms = forms.get(lemma);
          const hasForm = verbForms?.forms.some(f => f.tense === tense);
          if (!hasForm) {
            errors.push(`Sentence ${sentence.id} references unknown tense: ${tense} for ${lemma}`);
          }
        }
      }
    }

    // Validate slots
    if (sentence.slots) {
      for (const [slotName, variants] of Object.entries(sentence.slots)) {
        const keys = Object.keys(variants);
        const requiredKeys = ['ms', 'fs', 'mp', 'fp'];

        for (const required of requiredKeys) {
          if (!keys.includes(required)) {
            errors.push(`Sentence ${sentence.id} slot ${slotName} missing ${required}`);
          }
        }
      }
    }

    // Validate vocabulary level consistency
    const formLevel = getFormCefrLevel(sentence.blanks[0]);
    if (sentence.vocabLevel < formLevel) {
      warnings.push(`Sentence ${sentence.id} vocab level (${sentence.vocabLevel}) lower than form level (${formLevel})`);
    }
  }

  return { errors, warnings };
}
```

### Task 5.2: Coverage Reports

**File:** `scripts/generate-coverage-report.ts`

```typescript
// Generate reports on dataset coverage
export async function generateCoverageReport() {
  const forms = await loadAllForms();
  const sentences = await loadAllSentences();

  // Forms without sentences
  const formsWithoutSentences = findFormsWithoutSentences(forms, sentences);

  // Sentences per CEFR level
  const sentencesByCefr = groupBy(sentences, s => s.vocabLevel);

  // Verbs without enough sentences (target: 10+ per verb)
  const verbSentenceCounts = countSentencesPerVerb(sentences);
  const verbsNeedingSentences = Object.entries(verbSentenceCounts)
    .filter(([_, count]) => count < 10)
    .map(([lemma, count]) => ({ lemma, count }));

  // Write report
  const report = `
# Dataset Coverage Report

Generated: ${new Date().toISOString()}

## Summary
- Total forms: ${forms.length}
- Total sentences: ${sentences.length}
- Forms without sentences: ${formsWithoutSentences.length}

## Sentences by CEFR Level
${Object.entries(sentencesByCefr).map(([level, sents]) =>
  `- ${level}: ${sents.length} sentences`
).join('\n')}

## Verbs Needing More Sentences
${verbsNeedingSentences.map(({ lemma, count }) =>
  `- ${lemma}: ${count} sentences (need ${10 - count} more)`
).join('\n')}

## Forms Without Sentences (Top 20)
${formsWithoutSentences.slice(0, 20).map(form =>
  `- ${form.lemma} ${form.tense} ${form.person} (${form.cefrLevel})`
).join('\n')}
`;

  await writeFile('docs/coverage-report.md', report);
  console.log('Coverage report written to docs/coverage-report.md');
}
```

---

## Implementation Timeline

### Week 1: Foundation
- **Day 1-2:** Analyze existing sentences, create migration script
- **Day 3:** Run migration, validate output
- **Day 4-5:** Refactor sentence generator to new architecture

### Week 2: Generation & Assembly
- **Day 1-2:** Test sentence generation with new pipeline
- **Day 3:** Create app data assembly script
- **Day 4-5:** Test complete pipeline end-to-end

### Week 3: App Integration
- **Day 1-2:** Create compatibility layer
- **Day 3:** Update sentence rendering
- **Day 4:** Update exercise generation
- **Day 5:** Testing and bug fixes

### Week 4: Validation & Polish
- **Day 1-2:** Extended validation, coverage reports
- **Day 3:** Generate missing sentences
- **Day 4:** Final testing
- **Day 5:** Documentation and deployment

---

## Success Criteria

### Pipeline Success
- [ ] All existing sentences migrated to new format
- [ ] Sentence generator creates valid templates
- [ ] Pipeline runs without errors
- [ ] Coverage report shows <10% gaps
- [ ] All validation checks pass

### App Success
- [ ] App loads new data format
- [ ] Exercises render correctly
- [ ] Person/tense codes translate properly
- [ ] Gender/number agreement works
- [ ] No regression in existing features

### Quality Metrics
- [ ] At least 10 sentences per verb
- [ ] Even distribution across CEFR levels
- [ ] All verb forms have at least 1 sentence
- [ ] Sentence quality maintained (manual review sample)

---

## Risk Mitigation

### Risk 1: Data Loss During Migration
**Mitigation:**
- Keep original `verbs.json` as backup
- Version control all changes
- Extensive validation before deletion

### Risk 2: Sentence Quality Degradation
**Mitigation:**
- Manual review sample of generated sentences
- A/B testing with users
- Rollback capability

### Risk 3: App Compatibility Issues
**Mitigation:**
- Gradual rollout with feature flags
- Comprehensive testing suite
- Parallel format support during transition

### Risk 4: LLM Rate Limits
**Mitigation:**
- Batch generation with delays
- Cache generated sentences
- Manual fallback for critical verbs

---

## Next Steps

After creating this plan, the recommended execution order is:

1. **Review and approve this plan** - Discuss any changes needed
2. **Task 1.1-1.2:** Migrate existing sentences (2-3 hours)
3. **Task 2.1:** Refactor sentence generator (3-4 hours)
4. **Task 3.1-3.2:** Create assembly script (2-3 hours)
5. **Test complete pipeline** - Validate end-to-end (1-2 hours)
6. **Task 4.1-4.4:** Update app code (4-6 hours)
7. **Deploy and monitor** - Gradual rollout

**Total estimated time:** 2-3 weeks (with buffer for testing and refinement)
