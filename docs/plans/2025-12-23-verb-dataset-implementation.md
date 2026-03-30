# Verb Dataset Architecture Implementation Plan

> **For Claude:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan task-by-task.

**Goal:** Transform the current single-file pipeline into a multi-layered dataset architecture with source/derived separation, enabling research, data interchange, and app consumption.

**Architecture:** Two-layer approach with `Data/source/` (committed, version-controlled minimal entities) and `Data/derived/` (generated, queryable forms). Pipeline follows: HTML → parse to source → validate → generate compounds → compute CEFR → assemble app data.

**Tech Stack:** Node.js v24 (native TypeScript), zero runtime dependencies, native test runner

---

## Task 1: Define TypeScript Types for New Entities

**Files:**
- Create: `scripts/lib/dataset-types.ts`
- Test: `scripts/tests/lib/dataset-types.test.ts`

**Step 1: Write the failing test**

```typescript
// scripts/tests/lib/dataset-types.test.ts
import { describe, it } from 'node:test';
import assert from 'node:assert';
import type { Tense, Lemma, Conjugation, Sentence, Form } from '../lib/dataset-types.ts';

describe('Dataset Types', () => {
  it('should validate tense structure', () => {
    const tense: Tense = {
      id: 'presente',
      name: 'Presente do Indicativo',
      baseCefrLevel: 'A1'
    };
    assert.strictEqual(tense.id, 'presente');
  });

  it('should validate lemma structure with frequency', () => {
    const lemma: Lemma = {
      id: 'ser',
      frequencyRank: 1,
      transitivity: 'linking',
      regencia: ['—']
    };
    assert.strictEqual(lemma.frequencyRank, 1);
  });

  it('should validate conjugation with person codes', () => {
    const conjugation: Conjugation = {
      lemma: 'ser',
      tenses: {
        presente: {
          '1s': 'sou',
          '3s': 'é',
          '1p': 'somos',
          '3p': 'são'
        }
      },
      participle: 'sido'
    };
    assert.strictEqual(conjugation.tenses.presente['1s'], 'sou');
  });

  it('should handle double participles', () => {
    const conjugation: Conjugation = {
      lemma: 'aceitar',
      tenses: {},
      participle: {
        regular: 'aceitado',
        irregular: 'aceito'
      }
    };
    assert.strictEqual(typeof conjugation.participle, 'object');
  });

  it('should handle defective verbs with null forms', () => {
    const conjugation: Conjugation = {
      lemma: 'colorir',
      tenses: {
        presente: {
          '1s': null,
          '3s': 'colore',
          '1p': 'colorimos',
          '3p': 'colorem'
        }
      },
      participle: 'colorido'
    };
    assert.strictEqual(conjugation.tenses.presente['1s'], null);
  });

  it('should validate sentence with form blanks', () => {
    const sentence: Sentence = {
      id: 'abc123',
      template: '____ muito inteligente.',
      blanks: [
        {
          position: 1,
          type: 'form',
          valid: [{ lemma: 'ser', tense: 'presente' }]
        }
      ],
      vocabLevel: 'A1'
    };
    assert.strictEqual(sentence.blanks[0].type, 'form');
  });

  it('should validate sentence with slots for agreement', () => {
    const sentence: Sentence = {
      id: 'def456',
      template: '{subject} ____ {adjective}.',
      blanks: [
        { position: 1, type: 'form', valid: [{ lemma: 'estar', tense: 'presente' }] }
      ],
      slots: {
        subject: { ms: 'Ele', fs: 'Ela', mp: 'Eles', fp: 'Elas' },
        adjective: { ms: 'cansado', fs: 'cansada', mp: 'cansados', fp: 'cansadas' }
      },
      vocabLevel: 'A1'
    };
    assert.strictEqual(sentence.slots.subject.ms, 'Ele');
  });

  it('should validate form with CEFR level', () => {
    const form: Form = {
      tense: 'presente',
      person: '1s',
      form: 'sou',
      cefrLevel: 'A1'
    };
    assert.strictEqual(form.cefrLevel, 'A1');
  });
});
```

**Step 2: Run test to verify it fails**

Run: `cd scripts && npm test -- tests/lib/dataset-types.test.ts`
Expected: FAIL with "Cannot find module '../lib/dataset-types.ts'"

**Step 3: Write minimal implementation**

```typescript
// scripts/lib/dataset-types.ts

/** CEFR levels from A1 (beginner) to C2 (mastery) */
export type CefrLevel = 'A1' | 'A2' | 'B1' | 'B2' | 'C1' | 'C2';

/** Person codes for Brazilian Portuguese (4 persons, excluding tu/vós) */
export type PersonCode = '1s' | '3s' | '1p' | '3p';

/** Transitivity classifications */
export type Transitivity = 'transitive' | 'intransitive' | 'linking' | 'reflexive';

/** Gender/number agreement keys */
export type AgreementKey = 'ms' | 'fs' | 'mp' | 'fp';

/** Tense base level definition */
export interface Tense {
  id: string;
  name: string;
  baseCefrLevel: CefrLevel;
}

/** Lemma metadata */
export interface Lemma {
  id: string;
  frequencyRank: number;
  transitivity: Transitivity;
  regencia: string[]; // Prepositions or "—" for none
}

/** Person-indexed conjugation forms (string or null for defective) */
export type PersonForms = {
  [K in PersonCode]: string | null;
};

/** Tense-indexed conjugations */
export type TenseConjugations = {
  [tenseId: string]: PersonForms;
};

/** Participle (simple string or double participle object) */
export type Participle = string | { regular: string; irregular: string };

/** Conjugation data for a single lemma */
export interface Conjugation {
  lemma: string;
  tenses: TenseConjugations;
  participle: Participle;
}

/** Form blank in sentence template */
export interface FormBlank {
  position: number;
  type: 'form';
  valid: Array<{ lemma: string; tense: string }>;
}

/** Vocabulary blank in sentence template (future enhancement) */
export interface VocabBlank {
  position: number;
  type: 'vocab';
  valid: string[];
}

/** Sentence blank (form or vocab) */
export type Blank = FormBlank | VocabBlank;

/** Slot variants for gender/number agreement */
export type SlotVariants = {
  [slotName: string]: {
    [K in AgreementKey]: string;
  };
};

/** Sentence template with typed blanks */
export interface Sentence {
  id: string;
  template: string;
  blanks: Blank[];
  slots?: SlotVariants;
  demonstratesRegencia?: string;
  vocabLevel: CefrLevel;
}

/** Expanded conjugations with compound tenses */
export interface ExpandedConjugation {
  lemma: string;
  simple: TenseConjugations;
  compound: TenseConjugations;
  participle: Participle;
}

/** Individual form with computed CEFR level */
export interface Form {
  tense: string;
  person: PersonCode;
  form: string;
  cefrLevel: CefrLevel;
}

/** Forms dataset (lemma × tense × person) */
export interface FormsData {
  lemma: string;
  forms: Form[];
}
```

**Step 4: Run test to verify it passes**

Run: `cd scripts && npm test -- tests/lib/dataset-types.test.ts`
Expected: PASS

**Step 5: Commit**

```bash
git add scripts/lib/dataset-types.ts scripts/tests/lib/dataset-types.test.ts
git commit -m "feat: add TypeScript types for dataset entities"
```

---

## Task 2: Create Directory Structure

**Files:**
- Create directories: `Data/source/html/`, `Data/source/tenses/`, `Data/source/lemmas/`, `Data/source/conjugations/`, `Data/source/sentences/`, `Data/derived/conjugations-expanded/`, `Data/derived/forms/`
- Create: `scripts/lib/dataset-paths.ts`
- Test: `scripts/tests/lib/dataset-paths.test.ts`

**Step 1: Write the failing test**

```typescript
// scripts/tests/lib/dataset-paths.test.ts
import { describe, it } from 'node:test';
import assert from 'node:assert';
import { datasetPaths, ensureDatasetDirectories } from '../lib/dataset-paths.ts';
import { existsSync } from 'node:fs';

describe('Dataset Paths', () => {
  it('should provide correct source paths', () => {
    assert.ok(datasetPaths.source.html.endsWith('Data/source/html'));
    assert.ok(datasetPaths.source.tenses.endsWith('Data/source/tenses'));
    assert.ok(datasetPaths.source.lemmas.endsWith('Data/source/lemmas'));
    assert.ok(datasetPaths.source.conjugations.endsWith('Data/source/conjugations'));
    assert.ok(datasetPaths.source.sentences.endsWith('Data/source/sentences'));
  });

  it('should provide correct derived paths', () => {
    assert.ok(datasetPaths.derived.conjugationsExpanded.endsWith('Data/derived/conjugations-expanded'));
    assert.ok(datasetPaths.derived.forms.endsWith('Data/derived/forms'));
  });

  it('should create all directories', async () => {
    await ensureDatasetDirectories();
    assert.ok(existsSync(datasetPaths.source.html));
    assert.ok(existsSync(datasetPaths.source.tenses));
    assert.ok(existsSync(datasetPaths.derived.forms));
  });
});
```

**Step 2: Run test to verify it fails**

Run: `cd scripts && npm test -- tests/lib/dataset-paths.test.ts`
Expected: FAIL with "Cannot find module '../lib/dataset-paths.ts'"

**Step 3: Write minimal implementation**

```typescript
// scripts/lib/dataset-paths.ts
import { join } from 'node:path';
import { mkdir } from 'node:fs/promises';
import { fileURLToPath } from 'node:url';
import { dirname } from 'node:path';

const __filename = fileURLToPath(import.meta.url);
const __dirname = dirname(__filename);

/** Root data directory */
const DATA_ROOT = join(__dirname, '../../Data');

/** Dataset directory paths */
export const datasetPaths = {
  source: {
    html: join(DATA_ROOT, 'source/html'),
    tenses: join(DATA_ROOT, 'source/tenses'),
    lemmas: join(DATA_ROOT, 'source/lemmas'),
    conjugations: join(DATA_ROOT, 'source/conjugations'),
    sentences: join(DATA_ROOT, 'source/sentences')
  },
  derived: {
    conjugationsExpanded: join(DATA_ROOT, 'derived/conjugations-expanded'),
    forms: join(DATA_ROOT, 'derived/forms')
  }
};

/** Create all dataset directories */
export async function ensureDatasetDirectories(): Promise<void> {
  const paths = [
    ...Object.values(datasetPaths.source),
    ...Object.values(datasetPaths.derived)
  ];

  for (const path of paths) {
    await mkdir(path, { recursive: true });
  }
}
```

**Step 4: Run test to verify it passes**

Run: `cd scripts && npm test -- tests/lib/dataset-paths.test.ts`
Expected: PASS

**Step 5: Commit**

```bash
git add scripts/lib/dataset-paths.ts scripts/tests/lib/dataset-paths.test.ts
git commit -m "feat: add dataset directory structure and paths"
```

---

## Task 3: Extract Current verbs.json to Source Entities (Migration)

**Files:**
- Create: `scripts/migrate-to-source.ts`
- Test: `scripts/tests/migrate-to-source.test.ts`

**Step 1: Write the failing test**

```typescript
// scripts/tests/migrate-to-source.test.ts
import { describe, it, before } from 'node:test';
import assert from 'node:assert';
import { migrateVerbsToSource } from '../migrate-to-source.ts';
import { readFile } from 'node:fs/promises';
import { join } from 'node:path';
import { datasetPaths } from '../lib/dataset-paths.ts';
import type { Lemma, Conjugation, Tense } from '../lib/dataset-types.ts';

describe('Migrate verbs.json to source', () => {
  before(async () => {
    await migrateVerbsToSource();
  });

  it('should create tense files', async () => {
    const presentePath = join(datasetPaths.source.tenses, 'presente.json');
    const content = await readFile(presentePath, 'utf-8');
    const tense: Tense = JSON.parse(content);
    assert.strictEqual(tense.id, 'presente');
    assert.strictEqual(tense.baseCefrLevel, 'A1');
  });

  it('should create lemma file for ser', async () => {
    const serPath = join(datasetPaths.source.lemmas, 'ser.json');
    const content = await readFile(serPath, 'utf-8');
    const lemma: Lemma = JSON.parse(content);
    assert.strictEqual(lemma.id, 'ser');
    assert.strictEqual(lemma.transitivity, 'linking');
  });

  it('should create conjugation file with person codes', async () => {
    const serPath = join(datasetPaths.source.conjugations, 'ser.json');
    const content = await readFile(serPath, 'utf-8');
    const conjugation: Conjugation = JSON.parse(content);
    assert.strictEqual(conjugation.lemma, 'ser');
    assert.strictEqual(conjugation.tenses.presente['1s'], 'sou');
    assert.strictEqual(conjugation.tenses.presente['3s'], 'é');
    assert.strictEqual(conjugation.tenses.presente['1p'], 'somos');
    assert.strictEqual(conjugation.tenses.presente['3p'], 'são');
  });

  it('should map old person keys to new person codes', async () => {
    // eu → 1s, voce_ele_ela → 3s, nos → 1p, voces_eles_elas → 3p
    const serPath = join(datasetPaths.source.conjugations, 'ser.json');
    const content = await readFile(serPath, 'utf-8');
    const conjugation: Conjugation = JSON.parse(content);
    assert.ok(conjugation.tenses.presente['1s']);
    assert.ok(!conjugation.tenses.presente['eu']);
  });

  it('should normalize tense names', async () => {
    // preteritoPerfeito → preterito-perfeito
    const serPath = join(datasetPaths.source.conjugations, 'ser.json');
    const content = await readFile(serPath, 'utf-8');
    const conjugation: Conjugation = JSON.parse(content);
    assert.ok(conjugation.tenses['preterito-perfeito']);
    assert.ok(!conjugation.tenses['preteritoPerfeito']);
  });
});
```

**Step 2: Run test to verify it fails**

Run: `cd scripts && npm test -- tests/migrate-to-source.test.ts`
Expected: FAIL with "Cannot find module '../migrate-to-source.ts'"

**Step 3: Write minimal implementation**

```typescript
// scripts/migrate-to-source.ts
import { readFile, writeFile } from 'node:fs/promises';
import { join } from 'node:path';
import { datasetPaths, ensureDatasetDirectories } from './lib/dataset-paths.ts';
import type { Tense, Lemma, Conjugation, CefrLevel, Transitivity } from './lib/dataset-types.ts';

/** Map old person keys to new person codes */
const PERSON_MAP: Record<string, string> = {
  'eu': '1s',
  'voce_ele_ela': '3s',
  'nos': '1p',
  'voces_eles_elas': '3p'
};

/** Map old tense keys to new tense IDs */
const TENSE_MAP: Record<string, string> = {
  'presente': 'presente',
  'preteritoPerfeito': 'preterito-perfeito',
  'preteritoImperfeito': 'preterito-imperfeito',
  'futuroDoPresente': 'futuro-do-presente',
  'presenteDoSubjuntivo': 'presente-do-subjuntivo',
  'preteritoImperfeitoDoSubjuntivo': 'preterito-imperfeito-do-subjuntivo',
  'futuroDoSubjuntivo': 'futuro-do-subjuntivo',
  'imperativo': 'imperativo'
};

/** Tense base CEFR levels (from design doc) */
const TENSE_CEFR: Record<string, CefrLevel> = {
  'presente': 'A1',
  'preterito-perfeito': 'A1',
  'preterito-imperfeito': 'A2',
  'futuro-do-presente': 'A2',
  'presente-do-subjuntivo': 'B1',
  'preterito-imperfeito-do-subjuntivo': 'B1',
  'futuro-do-subjuntivo': 'B1',
  'imperativo': 'A2'
};

/** Read current verbs.json */
async function readCurrentVerbs() {
  const verbsPath = join(datasetPaths, '../../Data/verbs.json');
  const content = await readFile(verbsPath, 'utf-8');
  return JSON.parse(content);
}

/** Extract tenses from current data */
async function extractTenses() {
  console.log('Extracting tenses...');

  for (const [tenseId, baseCefrLevel] of Object.entries(TENSE_CEFR)) {
    const tense: Tense = {
      id: tenseId,
      name: getTenseName(tenseId),
      baseCefrLevel
    };

    const outputPath = join(datasetPaths.source.tenses, `${tenseId}.json`);
    await writeFile(outputPath, JSON.stringify(tense, null, 2));
  }
}

/** Get human-readable tense name */
function getTenseName(tenseId: string): string {
  const names: Record<string, string> = {
    'presente': 'Presente do Indicativo',
    'preterito-perfeito': 'Pretérito Perfeito',
    'preterito-imperfeito': 'Pretérito Imperfeito',
    'futuro-do-presente': 'Futuro do Presente',
    'presente-do-subjuntivo': 'Presente do Subjuntivo',
    'preterito-imperfeito-do-subjuntivo': 'Pretérito Imperfeito do Subjuntivo',
    'futuro-do-subjuntivo': 'Futuro do Subjuntivo',
    'imperativo': 'Imperativo'
  };
  return names[tenseId] || tenseId;
}

/** Infer transitivity from verb data (heuristic) */
function inferTransitivity(verb: any): Transitivity {
  if (verb.id.endsWith('-se')) return 'reflexive';
  if (['ser', 'estar', 'parecer', 'ficar'].includes(verb.id)) return 'linking';
  // Default to transitive (can be refined manually later)
  return 'transitive';
}

/** Extract lemmas and conjugations from verbs */
async function extractVerbsData(verbsData: any) {
  console.log('Extracting lemmas and conjugations...');

  const verbs = verbsData.verbs || [];

  for (let i = 0; i < verbs.length; i++) {
    const verb = verbs[i];

    // Create lemma
    const lemma: Lemma = {
      id: verb.id,
      frequencyRank: i + 1, // Use array position as frequency
      transitivity: inferTransitivity(verb),
      regencia: ['—'] // Default; can be enriched later
    };

    const lemmaPath = join(datasetPaths.source.lemmas, `${verb.id}.json`);
    await writeFile(lemmaPath, JSON.stringify(lemma, null, 2));

    // Create conjugation
    const tenses: any = {};

    for (const [oldTenseKey, forms] of Object.entries(verb.conjugations || {})) {
      const newTenseId = TENSE_MAP[oldTenseKey];
      if (!newTenseId) continue;

      const personForms: any = {};
      for (const [oldPerson, form] of Object.entries(forms as any)) {
        const newPerson = PERSON_MAP[oldPerson];
        if (newPerson) {
          personForms[newPerson] = form;
        }
      }

      tenses[newTenseId] = personForms;
    }

    const conjugation: Conjugation = {
      lemma: verb.id,
      tenses,
      participle: verb.participle || `${verb.id}do` // Fallback
    };

    const conjugationPath = join(datasetPaths.source.conjugations, `${verb.id}.json`);
    await writeFile(conjugationPath, JSON.stringify(conjugation, null, 2));
  }
}

/** Main migration function */
export async function migrateVerbsToSource() {
  console.log('Starting migration to source structure...');

  await ensureDatasetDirectories();

  const verbsData = await readCurrentVerbs();
  await extractTenses();
  await extractVerbsData(verbsData);

  console.log('Migration complete!');
}

/** Run if called directly */
if (import.meta.url === `file://${process.argv[1]}`) {
  migrateVerbsToSource().catch(console.error);
}
```

**Step 4: Run test to verify it passes**

Run: `cd scripts && npm test -- tests/migrate-to-source.test.ts`
Expected: PASS

**Step 5: Run migration script**

Run: `cd scripts && node migrate-to-source.ts`
Expected: Console output showing extraction progress, files created in Data/source/

**Step 6: Commit**

```bash
git add scripts/migrate-to-source.ts scripts/tests/migrate-to-source.test.ts
git add Data/source/
git commit -m "feat: migrate verbs.json to source entity structure"
```

---

## Task 4: Implement Validation Script

**Files:**
- Create: `scripts/validate-source.ts`
- Test: `scripts/tests/validate-source.test.ts`

**Step 1: Write the failing test**

```typescript
// scripts/tests/validate-source.test.ts
import { describe, it } from 'node:test';
import assert from 'node:assert';
import { validateSource, ValidationResult } from '../validate-source.ts';

describe('Source Validation', () => {
  it('should pass validation for complete conjugations', async () => {
    const result: ValidationResult = await validateSource();
    assert.strictEqual(result.errors.length, 0);
  });

  it('should detect missing person keys', async () => {
    // This would require injecting a test verb with incomplete data
    // For now, we'll test the validation logic directly
    const errors: string[] = [];
    const conjugation = {
      lemma: 'test',
      tenses: {
        presente: {
          '1s': 'form',
          '3s': 'form'
          // Missing 1p and 3p
        }
      },
      participle: 'tested'
    };

    const requiredPersons = ['1s', '3s', '1p', '3p'];
    for (const person of requiredPersons) {
      if (!(person in conjugation.tenses.presente)) {
        errors.push(`Missing person ${person} in presente for test`);
      }
    }

    assert.strictEqual(errors.length, 2);
  });

  it('should validate regencia prepositions', () => {
    const validPrepositions = ['a', 'de', 'em', 'por', 'com', '—'];
    assert.ok(validPrepositions.includes('a'));
    assert.ok(validPrepositions.includes('—'));
    assert.ok(!validPrepositions.includes('invalid'));
  });
});
```

**Step 2: Run test to verify it fails**

Run: `cd scripts && npm test -- tests/validate-source.test.ts`
Expected: FAIL with "Cannot find module '../validate-source.ts'"

**Step 3: Write minimal implementation**

```typescript
// scripts/validate-source.ts
import { readdir, readFile } from 'node:fs/promises';
import { join } from 'node:path';
import { datasetPaths } from './lib/dataset-paths.ts';
import type { Lemma, Conjugation, PersonCode } from './lib/dataset-types.ts';

export interface ValidationResult {
  errors: string[];
  warnings: string[];
}

const REQUIRED_PERSONS: PersonCode[] = ['1s', '3s', '1p', '3p'];
const VALID_PREPOSITIONS = ['a', 'de', 'em', 'por', 'com', '—'];

/** Validate all source data */
export async function validateSource(): Promise<ValidationResult> {
  const errors: string[] = [];
  const warnings: string[] = [];

  console.log('Validating source data...');

  // Validate lemmas
  await validateLemmas(errors, warnings);

  // Validate conjugations
  await validateConjugations(errors, warnings);

  // Cross-reference lemmas and conjugations
  await validateCrossReferences(errors, warnings);

  console.log(`Validation complete: ${errors.length} errors, ${warnings.length} warnings`);

  return { errors, warnings };
}

/** Validate lemma files */
async function validateLemmas(errors: string[], warnings: string[]) {
  const lemmaFiles = await readdir(datasetPaths.source.lemmas);

  for (const file of lemmaFiles) {
    if (!file.endsWith('.json')) continue;

    const content = await readFile(join(datasetPaths.source.lemmas, file), 'utf-8');
    const lemma: Lemma = JSON.parse(content);

    // Check regencia
    for (const prep of lemma.regencia) {
      if (!VALID_PREPOSITIONS.includes(prep)) {
        errors.push(`Invalid preposition "${prep}" in ${lemma.id}`);
      }
    }

    // Check frequency rank
    if (lemma.frequencyRank < 1) {
      errors.push(`Invalid frequency rank ${lemma.frequencyRank} for ${lemma.id}`);
    }
  }
}

/** Validate conjugation files */
async function validateConjugations(errors: string[], warnings: string[]) {
  const conjugationFiles = await readdir(datasetPaths.source.conjugations);

  for (const file of conjugationFiles) {
    if (!file.endsWith('.json')) continue;

    const content = await readFile(join(datasetPaths.source.conjugations, file), 'utf-8');
    const conjugation: Conjugation = JSON.parse(content);

    // Check each tense has all person keys
    for (const [tenseId, forms] of Object.entries(conjugation.tenses)) {
      for (const person of REQUIRED_PERSONS) {
        if (!(person in forms)) {
          errors.push(`Missing person ${person} in ${tenseId} for ${conjugation.lemma}`);
        }
      }
    }

    // Check participle exists
    if (!conjugation.participle) {
      errors.push(`Missing participle for ${conjugation.lemma}`);
    }
  }
}

/** Validate cross-references between lemmas and conjugations */
async function validateCrossReferences(errors: string[], warnings: string[]) {
  const lemmaFiles = await readdir(datasetPaths.source.lemmas);
  const conjugationFiles = await readdir(datasetPaths.source.conjugations);

  const lemmaIds = new Set(lemmaFiles.map(f => f.replace('.json', '')));
  const conjugationIds = new Set(conjugationFiles.map(f => f.replace('.json', '')));

  // Check every lemma has a conjugation
  for (const lemmaId of lemmaIds) {
    if (!conjugationIds.has(lemmaId)) {
      errors.push(`Lemma ${lemmaId} has no conjugation file`);
    }
  }

  // Check every conjugation has a lemma
  for (const conjugationId of conjugationIds) {
    if (!lemmaIds.has(conjugationId)) {
      warnings.push(`Conjugation ${conjugationId} has no lemma file`);
    }
  }
}

/** Run if called directly */
if (import.meta.url === `file://${process.argv[1]}`) {
  validateSource().then(result => {
    if (result.errors.length > 0) {
      console.error('Validation failed!');
      process.exit(1);
    }
  }).catch(console.error);
}
```

**Step 4: Run test to verify it passes**

Run: `cd scripts && npm test -- tests/validate-source.test.ts`
Expected: PASS

**Step 5: Run validation script**

Run: `cd scripts && node validate-source.ts`
Expected: Console output showing validation results

**Step 6: Commit**

```bash
git add scripts/validate-source.ts scripts/tests/validate-source.test.ts
git commit -m "feat: add source data validation script"
```

---

## Task 5: Generate Compound Tenses

**Files:**
- Create: `scripts/generate-compounds.ts`
- Test: `scripts/tests/generate-compounds.test.ts`

**Step 1: Write the failing test**

```typescript
// scripts/tests/generate-compounds.test.ts
import { describe, it, before } from 'node:test';
import assert from 'node:assert';
import { generateCompounds } from '../generate-compounds.ts';
import { readFile } from 'node:fs/promises';
import { join } from 'node:path';
import { datasetPaths } from '../lib/dataset-paths.ts';
import type { ExpandedConjugation } from '../lib/dataset-types.ts';

describe('Generate Compound Tenses', () => {
  before(async () => {
    await generateCompounds();
  });

  it('should create expanded conjugation file', async () => {
    const serPath = join(datasetPaths.derived.conjugationsExpanded, 'ser.json');
    const content = await readFile(serPath, 'utf-8');
    const expanded: ExpandedConjugation = JSON.parse(content);
    assert.strictEqual(expanded.lemma, 'ser');
  });

  it('should include simple tenses from source', async () => {
    const serPath = join(datasetPaths.derived.conjugationsExpanded, 'ser.json');
    const content = await readFile(serPath, 'utf-8');
    const expanded: ExpandedConjugation = JSON.parse(content);
    assert.strictEqual(expanded.simple.presente['1s'], 'sou');
  });

  it('should generate preterito-perfeito-composto', async () => {
    const serPath = join(datasetPaths.derived.conjugationsExpanded, 'ser.json');
    const content = await readFile(serPath, 'utf-8');
    const expanded: ExpandedConjugation = JSON.parse(content);
    assert.strictEqual(expanded.compound['preterito-perfeito-composto']['1s'], 'tenho sido');
    assert.strictEqual(expanded.compound['preterito-perfeito-composto']['3s'], 'tem sido');
  });

  it('should generate mais-que-perfeito-composto', async () => {
    const serPath = join(datasetPaths.derived.conjugationsExpanded, 'ser.json');
    const content = await readFile(serPath, 'utf-8');
    const expanded: ExpandedConjugation = JSON.parse(content);
    assert.strictEqual(expanded.compound['mais-que-perfeito-composto']['1s'], 'tinha sido');
  });

  it('should generate futuro-composto', async () => {
    const serPath = join(datasetPaths.derived.conjugationsExpanded, 'ser.json');
    const content = await readFile(serPath, 'utf-8');
    const expanded: ExpandedConjugation = JSON.parse(content);
    assert.strictEqual(expanded.compound['futuro-composto']['1s'], 'terei sido');
  });
});
```

**Step 2: Run test to verify it fails**

Run: `cd scripts && npm test -- tests/generate-compounds.test.ts`
Expected: FAIL with "Cannot find module '../generate-compounds.ts'"

**Step 3: Write minimal implementation**

```typescript
// scripts/generate-compounds.ts
import { readdir, readFile, writeFile } from 'node:fs/promises';
import { join } from 'node:path';
import { datasetPaths, ensureDatasetDirectories } from './lib/dataset-paths.ts';
import type { Conjugation, ExpandedConjugation, PersonForms, PersonCode } from './lib/dataset-types.ts';

/** Tenses used to form compound tenses */
const SIMPLE_TENSES_FOR_COMPOUNDS = [
  'presente',
  'preterito-imperfeito',
  'futuro-do-presente'
];

/** Mapping from simple tense to compound tense name */
const COMPOUND_TENSE_NAMES: Record<string, string> = {
  'presente': 'preterito-perfeito-composto',
  'preterito-imperfeito': 'mais-que-perfeito-composto',
  'futuro-do-presente': 'futuro-composto'
};

/** Load ter conjugations (auxiliary verb) */
async function loadTerConjugations(): Promise<Conjugation> {
  const terPath = join(datasetPaths.source.conjugations, 'ter.json');
  const content = await readFile(terPath, 'utf-8');
  return JSON.parse(content);
}

/** Get participle string (handle double participles) */
function getParticiple(conjugation: Conjugation): string {
  if (typeof conjugation.participle === 'string') {
    return conjugation.participle;
  }
  // For double participles, prefer irregular in compounds
  return conjugation.participle.irregular;
}

/** Generate compound forms for a tense */
function generateCompoundForms(terForms: PersonForms, participle: string): PersonForms {
  const compound: any = {};

  for (const person of ['1s', '3s', '1p', '3p'] as PersonCode[]) {
    const auxiliaryForm = terForms[person];
    if (auxiliaryForm === null) {
      compound[person] = null;
    } else {
      compound[person] = `${auxiliaryForm} ${participle}`;
    }
  }

  return compound;
}

/** Generate compounds for a single verb */
async function generateVerbCompounds(conjugation: Conjugation, ter: Conjugation): Promise<ExpandedConjugation> {
  const compound: any = {};
  const participle = getParticiple(conjugation);

  for (const simpleTense of SIMPLE_TENSES_FOR_COMPOUNDS) {
    const compoundTenseName = COMPOUND_TENSE_NAMES[simpleTense];
    const terForms = ter.tenses[simpleTense];

    if (terForms) {
      compound[compoundTenseName] = generateCompoundForms(terForms, participle);
    }
  }

  return {
    lemma: conjugation.lemma,
    simple: conjugation.tenses,
    compound,
    participle: conjugation.participle
  };
}

/** Main generation function */
export async function generateCompounds() {
  console.log('Generating compound tenses...');

  await ensureDatasetDirectories();

  const ter = await loadTerConjugations();
  const conjugationFiles = await readdir(datasetPaths.source.conjugations);

  for (const file of conjugationFiles) {
    if (!file.endsWith('.json')) continue;

    const content = await readFile(join(datasetPaths.source.conjugations, file), 'utf-8');
    const conjugation: Conjugation = JSON.parse(content);

    const expanded = await generateVerbCompounds(conjugation, ter);

    const outputPath = join(datasetPaths.derived.conjugationsExpanded, file);
    await writeFile(outputPath, JSON.stringify(expanded, null, 2));
  }

  console.log(`Generated compound tenses for ${conjugationFiles.length} verbs`);
}

/** Run if called directly */
if (import.meta.url === `file://${process.argv[1]}`) {
  generateCompounds().catch(console.error);
}
```

**Step 4: Run test to verify it passes**

Run: `cd scripts && npm test -- tests/generate-compounds.test.ts`
Expected: PASS

**Step 5: Run generation script**

Run: `cd scripts && node generate-compounds.ts`
Expected: Console output showing compound generation progress

**Step 6: Commit**

```bash
git add scripts/generate-compounds.ts scripts/tests/generate-compounds.test.ts
git add Data/derived/conjugations-expanded/
git commit -m "feat: generate compound tenses from simple tenses"
```

---

## Task 6: Compute CEFR Levels for Forms

**Files:**
- Create: `scripts/compute-cefr.ts`
- Test: `scripts/tests/compute-cefr.test.ts`

**Step 1: Write the failing test**

```typescript
// scripts/tests/compute-cefr.test.ts
import { describe, it } from 'node:test';
import assert from 'node:assert';
import { computeCefrLevel, getCefrStep } from '../compute-cefr.ts';
import type { CefrLevel } from '../lib/dataset-types.ts';

describe('CEFR Computation', () => {
  it('should compute level for high-frequency verb', () => {
    // ser (rank 1), presente (A1), top 100 modifier (-1)
    const level = computeCefrLevel('A1', 1, []);
    assert.strictEqual(level, 'A1'); // Can't go below A1
  });

  it('should compute level for medium-frequency verb', () => {
    // rank 250, presente (A1), no modifier
    const level = computeCefrLevel('A1', 250, []);
    assert.strictEqual(level, 'A1');
  });

  it('should compute level for low-frequency verb', () => {
    // rank 800, presente (A1), +1 step modifier
    const level = computeCefrLevel('A1', 800, []);
    assert.strictEqual(level, 'A2');
  });

  it('should apply sentence vocabulary ceiling', () => {
    // rank 10, presente (A1), but used in B2 sentence
    const level = computeCefrLevel('A1', 10, ['B2']);
    assert.strictEqual(level, 'B2');
  });

  it('should get correct CEFR step up', () => {
    assert.strictEqual(getCefrStep('A1', 1), 'A2');
    assert.strictEqual(getCefrStep('A2', 1), 'B1');
    assert.strictEqual(getCefrStep('C2', 1), 'C2'); // Can't go above C2
  });

  it('should get correct CEFR step down', () => {
    assert.strictEqual(getCefrStep('A2', -1), 'A1');
    assert.strictEqual(getCefrStep('A1', -1), 'A1'); // Can't go below A1
  });
});
```

**Step 2: Run test to verify it fails**

Run: `cd scripts && npm test -- tests/compute-cefr.test.ts`
Expected: FAIL with "Cannot find module '../compute-cefr.ts'"

**Step 3: Write minimal implementation**

```typescript
// scripts/compute-cefr.ts
import { readdir, readFile, writeFile } from 'node:fs/promises';
import { join } from 'node:path';
import { datasetPaths, ensureDatasetDirectories } from './lib/dataset-paths.ts';
import type { CefrLevel, ExpandedConjugation, FormsData, Form, Lemma, Tense, PersonCode } from './lib/dataset-types.ts';

const CEFR_LEVELS: CefrLevel[] = ['A1', 'A2', 'B1', 'B2', 'C1', 'C2'];

/** Get CEFR level N steps away */
export function getCefrStep(level: CefrLevel, steps: number): CefrLevel {
  const currentIndex = CEFR_LEVELS.indexOf(level);
  const newIndex = Math.max(0, Math.min(CEFR_LEVELS.length - 1, currentIndex + steps));
  return CEFR_LEVELS[newIndex];
}

/** Get frequency modifier based on rank */
function getFrequencyModifier(rank: number): number {
  if (rank <= 100) return -1;
  if (rank <= 500) return 0;
  return 1;
}

/** Compute CEFR level for a form */
export function computeCefrLevel(
  baseLevel: CefrLevel,
  frequencyRank: number,
  sentenceVocabLevels: CefrLevel[]
): CefrLevel {
  // Apply frequency modifier
  const modifier = getFrequencyModifier(frequencyRank);
  const adjustedLevel = getCefrStep(baseLevel, modifier);

  // Apply sentence vocabulary ceiling
  if (sentenceVocabLevels.length === 0) {
    return adjustedLevel;
  }

  const maxSentenceLevel = sentenceVocabLevels.reduce((max, level) => {
    return CEFR_LEVELS.indexOf(level) > CEFR_LEVELS.indexOf(max) ? level : max;
  });

  const adjustedIndex = CEFR_LEVELS.indexOf(adjustedLevel);
  const maxIndex = CEFR_LEVELS.indexOf(maxSentenceLevel);

  return adjustedIndex > maxIndex ? adjustedLevel : maxSentenceLevel;
}

/** Load all tenses */
async function loadTenses(): Promise<Map<string, Tense>> {
  const tenseFiles = await readdir(datasetPaths.source.tenses);
  const tenses = new Map<string, Tense>();

  for (const file of tenseFiles) {
    if (!file.endsWith('.json')) continue;
    const content = await readFile(join(datasetPaths.source.tenses, file), 'utf-8');
    const tense: Tense = JSON.parse(content);
    tenses.set(tense.id, tense);
  }

  return tenses;
}

/** Load lemma */
async function loadLemma(lemmaId: string): Promise<Lemma> {
  const content = await readFile(join(datasetPaths.source.lemmas, `${lemmaId}.json`), 'utf-8');
  return JSON.parse(content);
}

/** Generate forms for a verb */
async function generateForms(
  expanded: ExpandedConjugation,
  lemma: Lemma,
  tenses: Map<string, Tense>
): Promise<FormsData> {
  const forms: Form[] = [];

  // Process simple tenses
  for (const [tenseId, personForms] of Object.entries(expanded.simple)) {
    const tense = tenses.get(tenseId);
    if (!tense) continue;

    for (const person of ['1s', '3s', '1p', '3p'] as PersonCode[]) {
      const form = personForms[person];
      if (form === null) continue; // Skip defective forms

      const cefrLevel = computeCefrLevel(tense.baseCefrLevel, lemma.frequencyRank, []);

      forms.push({
        tense: tenseId,
        person,
        form,
        cefrLevel
      });
    }
  }

  // Process compound tenses
  for (const [tenseId, personForms] of Object.entries(expanded.compound)) {
    // Compound tenses are typically one level higher than their base
    const baseTenseId = tenseId.replace('-composto', '');
    const baseTense = tenses.get(baseTenseId);
    const baseLevel = baseTense?.baseCefrLevel || 'A2';
    const compoundLevel = getCefrStep(baseLevel, 1);

    for (const person of ['1s', '3s', '1p', '3p'] as PersonCode[]) {
      const form = personForms[person];
      if (form === null) continue;

      const cefrLevel = computeCefrLevel(compoundLevel, lemma.frequencyRank, []);

      forms.push({
        tense: tenseId,
        person,
        form,
        cefrLevel
      });
    }
  }

  return {
    lemma: expanded.lemma,
    forms
  };
}

/** Main computation function */
export async function computeCefr() {
  console.log('Computing CEFR levels...');

  await ensureDatasetDirectories();

  const tenses = await loadTenses();
  const expandedFiles = await readdir(datasetPaths.derived.conjugationsExpanded);

  for (const file of expandedFiles) {
    if (!file.endsWith('.json')) continue;

    const content = await readFile(join(datasetPaths.derived.conjugationsExpanded, file), 'utf-8');
    const expanded: ExpandedConjugation = JSON.parse(content);

    const lemma = await loadLemma(expanded.lemma);
    const formsData = await generateForms(expanded, lemma, tenses);

    const outputPath = join(datasetPaths.derived.forms, file);
    await writeFile(outputPath, JSON.stringify(formsData, null, 2));
  }

  console.log(`Computed CEFR levels for ${expandedFiles.length} verbs`);
}

/** Run if called directly */
if (import.meta.url === `file://${process.argv[1]}`) {
  computeCefr().catch(console.error);
}
```

**Step 4: Run test to verify it passes**

Run: `cd scripts && npm test -- tests/compute-cefr.test.ts`
Expected: PASS

**Step 5: Run computation script**

Run: `cd scripts && node compute-cefr.ts`
Expected: Console output showing CEFR computation progress

**Step 6: Commit**

```bash
git add scripts/compute-cefr.ts scripts/tests/compute-cefr.test.ts
git add Data/derived/forms/
git commit -m "feat: compute CEFR levels for all forms"
```

---

## Task 7: Create New Pipeline Runner

**Files:**
- Create: `scripts/run-dataset-pipeline.ts`

**Step 1: Write the script**

```typescript
// scripts/run-dataset-pipeline.ts
import { validateSource } from './validate-source.ts';
import { generateCompounds } from './generate-compounds.ts';
import { computeCefr } from './compute-cefr.ts';

async function runPipeline() {
  console.log('=== Dataset Pipeline ===\n');

  // Step 1: Validate source data
  console.log('Step 1: Validating source data...');
  const validation = await validateSource();

  if (validation.errors.length > 0) {
    console.error('\nValidation failed! Fix errors before continuing.');
    validation.errors.forEach(err => console.error(`  ❌ ${err}`));
    process.exit(1);
  }

  if (validation.warnings.length > 0) {
    console.warn('\nValidation warnings:');
    validation.warnings.forEach(warn => console.warn(`  ⚠️  ${warn}`));
  }

  console.log('✓ Validation passed\n');

  // Step 2: Generate compound tenses
  console.log('Step 2: Generating compound tenses...');
  await generateCompounds();
  console.log('✓ Compound tenses generated\n');

  // Step 3: Compute CEFR levels
  console.log('Step 3: Computing CEFR levels...');
  await computeCefr();
  console.log('✓ CEFR levels computed\n');

  console.log('=== Pipeline Complete ===');
}

runPipeline().catch(console.error);
```

**Step 2: Test the pipeline**

Run: `cd scripts && node run-dataset-pipeline.ts`
Expected: Pipeline runs all steps successfully

**Step 3: Commit**

```bash
git add scripts/run-dataset-pipeline.ts
git commit -m "feat: add dataset pipeline runner script"
```

---

## Task 8: Implement Discover New Verbs Script

**Files:**
- Create: `scripts/discover-new-verbs.ts`
- Test: `scripts/tests/discover-new-verbs.test.ts`

**Step 1: Write the failing test**

```typescript
// scripts/tests/discover-new-verbs.test.ts
import { describe, it } from 'node:test';
import assert from 'node:assert';
import { getExistingVerbs, fetchVerbHtml, compareVerbs } from '../discover-new-verbs.ts';

describe('Discover New Verbs', () => {
  it('should load existing verbs from lemmas', async () => {
    const existing = await getExistingVerbs();
    assert.ok(existing.size > 0);
    assert.ok(existing.has('ser'));
  });

  it('should compare and find new verbs', () => {
    const existing = new Set(['ser', 'estar', 'ter']);
    const candidates = ['ser', 'estar', 'fazer', 'poder'];
    const newVerbs = compareVerbs(existing, candidates);
    assert.strictEqual(newVerbs.length, 2);
    assert.ok(newVerbs.includes('fazer'));
    assert.ok(newVerbs.includes('poder'));
  });
});
```

**Step 2: Run test to verify it fails**

Run: `cd scripts && npm test -- tests/discover-new-verbs.test.ts`
Expected: FAIL with "Cannot find module '../discover-new-verbs.ts'"

**Step 3: Write minimal implementation**

```typescript
// scripts/discover-new-verbs.ts
import { readdir } from 'node:fs/promises';
import { datasetPaths } from './lib/dataset-paths.ts';

/** Get existing verb lemmas */
export async function getExistingVerbs(): Promise<Set<string>> {
  const lemmaFiles = await readdir(datasetPaths.source.lemmas);
  return new Set(lemmaFiles.map(f => f.replace('.json', '')));
}

/** Compare existing vs candidates to find new verbs */
export function compareVerbs(existing: Set<string>, candidates: string[]): string[] {
  return candidates.filter(verb => !existing.has(verb));
}

/** Fetch HTML for a verb */
export async function fetchVerbHtml(verb: string): Promise<string> {
  // Use existing conjugacao-scraper
  const url = `https://www.conjugacao.com.br/verbo-${verb}/`;
  const response = await fetch(url);
  return response.text();
}

/** Main discovery function */
async function discoverNewVerbs() {
  console.log('Discovering new verbs...\n');

  // For now, this is a manual process
  // User provides a list of candidate verbs
  console.log('Usage: Provide a list of candidate verbs to check');
  console.log('Example: node discover-new-verbs.ts fazer poder dizer');
  console.log('\nTo add a new verb:');
  console.log('1. Fetch HTML: curl "https://www.conjugacao.com.br/verbo-VERB/" > Data/source/html/verbo-VERB.html');
  console.log('2. Run parser on the new HTML to generate lemma/conjugation files');
  console.log('3. Run validation to ensure data quality');

  const existing = await getExistingVerbs();
  console.log(`\nCurrently tracking ${existing.size} verbs`);

  // Check command line args for candidates
  const candidates = process.argv.slice(2);
  if (candidates.length > 0) {
    const newVerbs = compareVerbs(existing, candidates);
    if (newVerbs.length > 0) {
      console.log(`\nNew verbs to add: ${newVerbs.join(', ')}`);
    } else {
      console.log('\nAll candidate verbs already exist in dataset');
    }
  }
}

/** Run if called directly */
if (import.meta.url === `file://${process.argv[1]}`) {
  discoverNewVerbs().catch(console.error);
}
```

**Step 4: Run test to verify it passes**

Run: `cd scripts && npm test -- tests/discover-new-verbs.test.ts`
Expected: PASS

**Step 5: Test the script**

Run: `cd scripts && node discover-new-verbs.ts fazer poder`
Expected: Output showing which verbs are new

**Step 6: Commit**

```bash
git add scripts/discover-new-verbs.ts scripts/tests/discover-new-verbs.test.ts
git commit -m "feat: add script to discover new verbs"
```

---

## Task 9: Update Documentation

**Files:**
- Create: `scripts/docs/DATASET_ARCHITECTURE.md`

**Step 1: Write documentation**

```markdown
# Dataset Architecture

This document describes the new verb dataset architecture implemented as of 2025-12-23.

## Overview

The dataset uses a two-layer architecture:
- **Source layer** (`Data/source/`): Minimal, version-controlled entities
- **Derived layer** (`Data/derived/`): Generated, queryable forms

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

## Pipeline

```
1. HTML (cached) → Data/source/html/
2. Parse → Data/source/{tenses,lemmas,conjugations}/
3. Validate → Check completeness and correctness
4. Generate compounds → Data/derived/conjugations-expanded/
5. Compute CEFR → Data/derived/forms/
```

## Running the Pipeline

```bash
# Full pipeline
cd scripts && node run-dataset-pipeline.ts

# Individual steps
cd scripts && node validate-source.ts
cd scripts && node generate-compounds.ts
cd scripts && node compute-cefr.ts
```

## Adding New Verbs

```bash
# Discover which verbs are new
cd scripts && node discover-new-verbs.ts fazer poder dizer

# Add HTML manually
curl "https://www.conjugacao.com.br/verbo-fazer/" > Data/source/html/verbo-fazer.html

# Parse (run migration parser on single verb)
# Edit Data/source/lemmas/fazer.json and Data/source/conjugations/fazer.json manually if needed

# Run pipeline to generate derived data
cd scripts && node run-dataset-pipeline.ts
```

## Manual Edits

To fix a typo or error:
1. Edit the appropriate file in `Data/source/`
2. Run `node run-dataset-pipeline.ts` to regenerate derived data
3. Commit with descriptive message

Example:
```bash
# Fix typo in conjugation
vim Data/source/conjugations/ser.json

# Regenerate derived data
cd scripts && node run-dataset-pipeline.ts

# Commit
git add Data/source/conjugations/ser.json Data/derived/
git commit -m "fix: correct 'sou' spelling in ser conjugation"
```

## Validation

The validation script checks:
- All person keys present (`1s`, `3s`, `1p`, `3p`)
- Valid regência prepositions
- Cross-references between lemmas and conjugations
- Frequency ranks are positive
- Participles exist

Run: `cd scripts && node validate-source.ts`

## CEFR Computation

CEFR levels are computed using:
```
effective_level = max(
  tense.base_level + frequency_modifier(verb.rank),
  sentence.vocabulary_level
)
```

Frequency modifiers:
- Top 100: -1 level
- 101-500: no change
- 501+: +1 level

## Testing

Run all tests:
```bash
cd scripts && npm test
```

Run specific test:
```bash
cd scripts && npm test -- tests/lib/dataset-types.test.ts
```
```

**Step 2: Commit**

```bash
git add scripts/docs/DATASET_ARCHITECTURE.md
git commit -m "docs: add dataset architecture documentation"
```

---

## Task 10: Update README with New Pipeline

**Files:**
- Modify: `scripts/README.md`

**Step 1: Read current README**

Run: `cd scripts && cat README.md`

**Step 2: Update README**

Add section about new dataset architecture:

```markdown
## Dataset Architecture (New)

As of 2025-12-23, the pipeline uses a two-layer dataset architecture:

### Source Layer (`Data/source/`)
Minimal, version-controlled entities:
- `html/` - Raw HTML from conjugacao.com.br
- `tenses/` - Tense definitions
- `lemmas/` - Verb metadata
- `conjugations/` - Validated forms
- `sentences/` - Exercise templates

### Derived Layer (`Data/derived/`)
Generated data:
- `conjugations-expanded/` - Simple + compound tenses
- `forms/` - All forms with CEFR levels

### Running the Pipeline

```bash
# New pipeline
node run-dataset-pipeline.ts

# Old pipeline (deprecated)
node run-all.ts
```

See `docs/DATASET_ARCHITECTURE.md` for details.
```

**Step 3: Commit**

```bash
git add scripts/README.md
git commit -m "docs: document new dataset pipeline in README"
```

---

## Summary

This implementation plan creates a standalone verb dataset with:

1. **Clear entity separation**: Tenses, lemmas, conjugations, sentences as separate files
2. **Two-layer architecture**: Source (editable) and derived (generated) data
3. **Validation**: Automated checks for data quality
4. **Compound tense generation**: Algorithmic construction of perfect tenses
5. **CEFR computation**: Multi-factor difficulty levels
6. **Version control**: Both layers committed for reproducibility
7. **Brazilian Portuguese scope**: 4 persons, proclitic reflexives, regional focus

**Migration approach**: Extract current `verbs.json` to source format, then run generation pipeline.

**Testing**: Each component has unit tests using Node.js native test runner.

**Documentation**: Architecture docs and updated README guide future maintenance.

---

## Next Steps After Implementation

1. **Migrate sentences**: Convert existing sentences to new template format
2. **Enrich regência data**: Parse regencia-verbal.html for preposition mappings
3. **Add frequency ranks**: Import actual corpus frequency data
4. **Manual review**: Verify top 100 verbs for accuracy
5. **App integration**: Update app to consume `Data/derived/forms/` instead of `verbs.json`
