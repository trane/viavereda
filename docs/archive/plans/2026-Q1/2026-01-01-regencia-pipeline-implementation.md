# Regência Data Pipeline Implementation Plan

> **For Claude:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan task-by-task.

**Goal:** Populate lemma files with regência arrays from the existing curated production file.

**Architecture:** Simple pipeline reading from curated `regencia-production.json` and updating corresponding lemma files with preposition patterns.

**Tech Stack:** TypeScript, Node.js 24.11.0 (native TS), file-based JSON storage

**Note:** The regencia-production.json file has already been manually curated with 59 verbs and their preposition patterns.

---

## Task 1: Verify Production File

**Files:**
- Read: `Data/source/regencia-production.json`

**Step 1: Check production file exists**

Run: `ls -lh Data/source/regencia-production.json`
Expected: File exists

**Step 2: Inspect structure**

Run: `cat Data/source/regencia-production.json | head -20`
Expected: JSON with version, verbs object

**Step 3: Count verbs**

Run: `cat Data/source/regencia-production.json | grep -c "prepositions"`
Expected: Number > 0 (should show 59)

---

## Task 2: Create Lemma Update Script

**Files:**
- Create: `scripts/update-lemma-regencia.ts`

**Step 1: Write failing test**

Create: `scripts/lib/regencia-updater.test.ts`

```typescript
import { describe, test, expect, beforeEach, afterEach } from '@jest/globals';
import { mkdirSync, writeFileSync, readFileSync, rmSync } from 'fs';
import { updateLemmaFiles } from './regencia-updater.js';

describe('updateLemmaFiles', () => {
  const testLemmasDir = 'Data/source/lemmas-test';
  const testProdFile = 'Data/source/regencia-production-test.json';

  beforeEach(() => {
    mkdirSync(testLemmasDir, { recursive: true });

    // Create test production file
    writeFileSync(testProdFile, JSON.stringify({
      version: '1.1',
      verbs: {
        'gostar': { prepositions: ['de'] },
        'assistir': { prepositions: ['a', '—'], note: 'a (watch), — (assist)' }
      }
    }));

    // Create test lemma files
    writeFileSync(
      `${testLemmasDir}/gostar.json`,
      JSON.stringify({
        lemma: 'gostar',
        translation: 'to like',
        tags: ['regular'],
        cefrLevel: 'A1'
      })
    );

    writeFileSync(
      `${testLemmasDir}/assistir.json`,
      JSON.stringify({
        lemma: 'assistir',
        translation: 'to watch/assist',
        tags: ['regular'],
        cefrLevel: 'A2'
      })
    );
  });

  afterEach(() => {
    rmSync(testLemmasDir, { recursive: true, force: true });
    rmSync(testProdFile, { force: true });
  });

  test('adds regencia field to lemma file', async () => {
    const result = await updateLemmaFiles(testProdFile, testLemmasDir);

    const lemmaData = JSON.parse(
      readFileSync(`${testLemmasDir}/gostar.json`, 'utf-8')
    );

    expect(lemmaData.regencia).toEqual(['de']);
    expect(result.updated).toBe(2);
  });

  test('preserves existing lemma fields', async () => {
    await updateLemmaFiles(testProdFile, testLemmasDir);

    const lemmaData = JSON.parse(
      readFileSync(`${testLemmasDir}/gostar.json`, 'utf-8')
    );

    expect(lemmaData.lemma).toBe('gostar');
    expect(lemmaData.translation).toBe('to like');
    expect(lemmaData.tags).toEqual(['regular']);
  });

  test('reports verbs not found in lemmas directory', async () => {
    const testProdWithMissing = 'Data/source/regencia-production-missing-test.json';
    writeFileSync(testProdWithMissing, JSON.stringify({
      version: '1.1',
      verbs: {
        'gostar': { prepositions: ['de'] },
        'nonexistent': { prepositions: ['a'] }
      }
    }));

    const result = await updateLemmaFiles(testProdWithMissing, testLemmasDir);

    expect(result.updated).toBe(1);
    expect(result.notFound).toBe(1);

    rmSync(testProdWithMissing, { force: true });
  });
});
```

**Step 2: Run test to verify failure**

Run: `cd scripts && npm test -- regencia-updater.test.ts`
Expected: FAIL with "Cannot find module"

**Step 3: Create regencia-updater.ts library**

Create: `scripts/lib/regencia-updater.ts`

```typescript
import { readFileSync, writeFileSync, existsSync } from 'fs';
import path from 'path';

interface ProductionData {
  version: string;
  lastUpdated?: string;
  note: string;
  verbs: Record<string, {
    prepositions: string[];
    note?: string;
  }>;
}

interface LemmaFile {
  lemma: string;
  translation: string;
  regencia?: string[];
  tags: string[];
  cefrLevel: string;
  [key: string]: unknown;
}

interface UpdateResult {
  updated: number;
  notFound: number;
  notFoundVerbs: string[];
}

/**
 * Update all lemma files with regência data from production
 */
export async function updateLemmaFiles(
  productionPath: string = 'Data/source/regencia-production.json',
  lemmasDir: string = 'Data/source/lemmas'
): Promise<UpdateResult> {
  const production: ProductionData = JSON.parse(
    readFileSync(productionPath, 'utf-8')
  );

  let updated = 0;
  const notFoundVerbs: string[] = [];

  for (const [lemma, data] of Object.entries(production.verbs)) {
    const lemmaPath = path.join(lemmasDir, `${lemma}.json`);

    if (!existsSync(lemmaPath)) {
      console.warn(`⚠ Lemma file not found: ${lemma}.json`);
      notFoundVerbs.push(lemma);
      continue;
    }

    const lemmaFile: LemmaFile = JSON.parse(readFileSync(lemmaPath, 'utf-8'));

    // Add or update regencia field
    lemmaFile.regencia = data.prepositions;

    writeFileSync(lemmaPath, JSON.stringify(lemmaFile, null, 2), 'utf-8');
    updated++;
  }

  return {
    updated,
    notFound: notFoundVerbs.length,
    notFoundVerbs
  };
}
```

**Step 4: Run test to verify pass**

Run: `cd scripts && npm test -- regencia-updater.test.ts`
Expected: All tests PASS

**Step 5: Commit library**

```bash
git add scripts/lib/regencia-updater.ts scripts/lib/regencia-updater.test.ts
git commit -m "feat(regencia): add library to update lemma files with regência data"
```

---

## Task 3: Create CLI Script

**Files:**
- Create: `scripts/update-lemma-regencia.ts`

**Step 1: Write CLI wrapper**

```typescript
import { updateLemmaFiles } from './lib/regencia-updater.js';

/**
 * CLI script to update lemma files with regência data
 */
async function main(): Promise<void> {
  console.log('Loading regência production data...');

  const result = await updateLemmaFiles();

  console.log('');
  console.log('✓ Update complete');
  console.log(`  Updated: ${result.updated} lemma files`);

  if (result.notFound > 0) {
    console.log(`  Not found: ${result.notFound} verbs`);
    console.log('');
    console.log('  Verbs not found in lemmas directory:');
    result.notFoundVerbs.forEach(v => console.log(`    - ${v}`));
  }

  console.log('');
  console.log('Commit changes:');
  console.log('  git add Data/source/lemmas/');
  console.log('  git commit -m "feat(regencia): populate lemma files with regência arrays"');
}

// CLI entry point
if (import.meta.url === `file://${process.argv[1]}`) {
  main();
}
```

**Step 2: Test CLI script**

Run: `cd scripts && node update-lemma-regencia.ts --help || node update-lemma-regencia.ts`
Expected: Shows loading message (but may error if lemmas don't exist yet - that's OK)

**Step 3: Commit CLI script**

```bash
git add scripts/update-lemma-regencia.ts
git commit -m "feat(regencia): add CLI script to update lemma files"
```

---

## Task 4: Run Lemma Update

**Files:**
- Modify: `Data/source/lemmas/*.json` (multiple files)

**Step 1: Verify lemmas directory exists**

Run: `ls Data/source/lemmas/ | head -10`
Expected: Shows .json files for verbs

**Step 2: Run update script**

Run: `cd scripts && node update-lemma-regencia.ts`
Expected: Output shows "Updated X lemma files"

**Step 3: Verify specific lemma updated**

Run: `cat Data/source/lemmas/gostar.json`
Expected: Contains `"regencia": ["de"]` field

**Step 4: Check another verb with multiple prepositions**

Run: `cat Data/source/lemmas/assistir.json`
Expected: Contains `"regencia": ["a", "—"]`

**Step 5: Commit updated lemmas**

```bash
git add Data/source/lemmas/
git commit -m "feat(regencia): populate lemma files with regência arrays from production data"
```

---

## Task 5: Create Validation Script

**Files:**
- Create: `scripts/validate-lemma-regencia.ts`

**Step 1: Write validation implementation**

```typescript
import { readFileSync, existsSync } from 'fs';
import path from 'path';

interface ProductionData {
  version: string;
  verbs: Record<string, { prepositions: string[] }>;
}

interface LemmaFile {
  lemma: string;
  regencia?: string[];
}

interface ValidationResult {
  valid: boolean;
  errors: string[];
  totalChecked: number;
}

/**
 * Validate lemma files match production regência data
 */
async function validateLemmaRegencia(): Promise<ValidationResult> {
  const production: ProductionData = JSON.parse(
    readFileSync('Data/source/regencia-production.json', 'utf-8')
  );
  const lemmasDir = 'Data/source/lemmas';

  const errors: string[] = [];
  let totalChecked = 0;

  for (const [lemma, prodData] of Object.entries(production.verbs)) {
    const lemmaPath = path.join(lemmasDir, `${lemma}.json`);

    // Skip if lemma file doesn't exist (already reported by update script)
    if (!existsSync(lemmaPath)) continue;

    totalChecked++;

    const lemmaFile: LemmaFile = JSON.parse(readFileSync(lemmaPath, 'utf-8'));

    // Check regencia field exists
    if (!lemmaFile.regencia) {
      errors.push(`${lemma}: Missing regencia field`);
      continue;
    }

    // Check arrays match
    const prodPreps = prodData.prepositions.sort();
    const lemmaPreps = lemmaFile.regencia.sort();

    if (JSON.stringify(prodPreps) !== JSON.stringify(lemmaPreps)) {
      errors.push(
        `${lemma}: Regencia mismatch\n` +
        `  Production: ${prodPreps.join(', ')}\n` +
        `  Lemma file: ${lemmaPreps.join(', ')}`
      );
    }
  }

  return {
    valid: errors.length === 0,
    errors,
    totalChecked
  };
}

/**
 * Main CLI function
 */
async function main(): Promise<void> {
  console.log('Validating lemma regência data...');
  console.log('');

  const result = await validateLemmaRegencia();

  if (!result.valid) {
    console.error('❌ Validation errors found:');
    console.error('');
    result.errors.forEach(e => console.error(e));
    console.error('');
    console.error(`Checked ${result.totalChecked} lemma files, found ${result.errors.length} errors`);
    process.exit(1);
  }

  console.log('✓ All lemma files match production regência data');
  console.log(`  Validated ${result.totalChecked} lemma files`);
}

// CLI entry point
if (import.meta.url === `file://${process.argv[1]}`) {
  main();
}
```

**Step 2: Run validation**

Run: `cd scripts && node validate-lemma-regencia.ts`
Expected: Output shows "All lemma files match production regência data"

**Step 3: Commit validation script**

```bash
git add scripts/validate-lemma-regencia.ts
git commit -m "test(regencia): add validation script for lemma/production consistency"
```

---

## Task 6: Add npm Scripts

**Files:**
- Modify: `scripts/package.json`

**Step 1: Add convenience scripts**

Add to the `scripts` section in `scripts/package.json`:

```json
{
  "scripts": {
    "regencia:update": "node update-lemma-regencia.ts",
    "regencia:validate": "node validate-lemma-regencia.ts"
  }
}
```

**Step 2: Test npm scripts**

Run: `cd scripts && npm run regencia:validate`
Expected: Validation passes

**Step 3: Commit package.json update**

```bash
git add scripts/package.json
git commit -m "chore(regencia): add npm scripts for update and validation"
```

---

## Task 7: Documentation

**Files:**
- Modify: `scripts/CLAUDE.md`

**Step 1: Add regência section to CLAUDE.md**

Add after the existing content in `scripts/CLAUDE.md`:

```markdown
## Regência Data Management

The regência system manages Portuguese verb preposition patterns (regência verbal).

### Data Files

- **Source:** `Data/source/regencia-production.json` - Curated preposition patterns for 59 verbs
- **Target:** `Data/source/lemmas/*.json` - Individual lemma files with `regencia` arrays

### Usage

**Update lemma files from production:**

```bash
cd scripts
npm run regencia:update
# or
node update-lemma-regencia.ts
```

**Validate consistency:**

```bash
cd scripts
npm run regencia:validate
# or
node validate-lemma-regencia.ts
```

### Data Structure

**regencia-production.json:**
```json
{
  "version": "1.1",
  "verbs": {
    "gostar": {
      "prepositions": ["de"]
    },
    "assistir": {
      "prepositions": ["a", "—"],
      "note": "a (watch), — (assist)"
    }
  }
}
```

**Lemma file (gostar.json):**
```json
{
  "lemma": "gostar",
  "translation": "to like",
  "regencia": ["de"],
  "tags": ["regular"],
  "cefrLevel": "A1"
}
```

### Preposition Marker

- **`—`** indicates direct object (no preposition)
- Example: `fazer` → `"prepositions": ["—"]` → "Eu faço o trabalho" (not "Eu faço *de* o trabalho")
```

**Step 2: Commit documentation**

```bash
git add scripts/CLAUDE.md
git commit -m "docs(regencia): document regência data management system"
```

---

## Success Criteria

- [x] Production file verified (59 verbs)
- [ ] Update library created with tests
- [ ] All tests passing
- [ ] CLI script created
- [ ] All lemma files updated with regencia arrays
- [ ] Validation script created and passing
- [ ] npm scripts added
- [ ] Documentation complete
- [ ] All changes committed with descriptive messages

## Statistics

After completion, you should have:
- **59 lemma files** with `regencia` arrays
- **2 new TypeScript scripts** (update, validate)
- **1 new library module** (regencia-updater.ts)
- **Test coverage** for the updater library
- **~7 commits** with descriptive messages

## Next Steps After Completion

1. Use regência data in sentence generation (Corpus-Guided Prompting)
2. Generate quality reports showing regência coverage (Sentence Quality Analysis)
3. Build sentences demonstrating each preposition pattern
4. Ensure blank replacement respects regência patterns
