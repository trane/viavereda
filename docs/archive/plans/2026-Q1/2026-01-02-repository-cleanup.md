# Repository Cleanup Implementation Plan

> **For Claude:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan task-by-task.

**Goal:** Clean up obsolete scripts, consolidate utilities, and integrate useful functionality into the pipeline

**Architecture:** Simple deletion of one-off scripts, moving library code to lib/, integrating conjugation auto-fetch into pipeline bootstrap, and adding quality analysis to sentence validation

**Tech Stack:** TypeScript, Node.js v24 (native TypeScript), existing pipeline architecture

---

## Task 1: Delete Obsolete Root-Level Ruby Scripts

**Files:**
- Delete: `add_theme_to_project.rb`
- Delete: `add_test_files.rb`
- Delete: `fix_test_paths.rb`
- Delete: `fix_test_paths2.rb`

**Step 1: Verify files exist and are not in use**

```bash
ls -la *.rb
git log --all --oneline --since="6 months ago" -- "*.rb"
```

Expected: 4 Ruby files exist, minimal/no recent git activity

**Step 2: Delete Ruby scripts**

```bash
rm add_theme_to_project.rb add_test_files.rb fix_test_paths.rb fix_test_paths2.rb
```

**Step 3: Verify deletion**

```bash
ls -la *.rb 2>&1
```

Expected: "No such file or directory"

**Step 4: Commit**

```bash
git add -u
git commit -m "chore: delete obsolete Ruby Xcode manipulation scripts"
```

---

## Task 2: Delete Obsolete Debug/Test Scripts

**Files:**
- Delete: `scripts/test-regex.ts`
- Delete: `scripts/test-parser.ts`
- Delete: `scripts/debug-parser.ts`
- Delete: `scripts/debug-full-parser.ts`
- Delete: `scripts/test-gemini-auth.ts`

**Step 1: Verify files exist**

```bash
cd scripts
ls -la test-regex.ts test-parser.ts debug-parser.ts debug-full-parser.ts test-gemini-auth.ts
```

Expected: All 5 files exist

**Step 2: Delete debug scripts**

```bash
rm test-regex.ts test-parser.ts debug-parser.ts debug-full-parser.ts test-gemini-auth.ts
```

**Step 3: Verify deletion**

```bash
ls -la test-regex.ts 2>&1
```

Expected: "No such file or directory"

**Step 4: Commit**

```bash
git add -u
git commit -m "chore: delete obsolete debug and test scripts"
```

---

## Task 3: Delete One-Time Data Scripts

**Files:**
- Delete: `scripts/complete-conjugations.ts`
- Delete: `scripts/test-backup-flow.ts`

**Step 1: Verify files exist**

```bash
cd scripts
ls -la complete-conjugations.ts test-backup-flow.ts
```

Expected: Both files exist

**Step 2: Delete scripts**

```bash
rm complete-conjugations.ts test-backup-flow.ts
```

**Step 3: Verify deletion**

```bash
ls -la complete-conjugations.ts 2>&1
```

Expected: "No such file or directory"

**Step 4: Commit**

```bash
git add -u
git commit -m "chore: delete one-time data fix scripts"
```

---

## Task 4: Move transform-presets to lib/

**Files:**
- Move: `scripts/transform-presets.ts` → `scripts/lib/transform-presets.ts`
- Modify: `scripts/assemble-app-data.ts`
- Modify: `scripts/tests/transform-presets.test.ts`

**Step 1: Create lib version without CLI entry point**

Read the current file:

```bash
cd scripts
cat transform-presets.ts
```

**Step 2: Write lib version**

Create `scripts/lib/transform-presets.ts`:

```typescript
// scripts/lib/transform-presets.ts
import { readFile } from 'node:fs/promises';
import { join } from 'node:path';
import { fileURLToPath } from 'node:url';
import { dirname } from 'node:path';
import { displayNameToId } from './tense-mappings.ts';

const __filename = fileURLToPath(import.meta.url);
const __dirname = dirname(__filename);

export interface SourcePreset {
  preset: string;
  tenses: string[];
  verbs?: string[];
}

export interface OutputPreset {
  id: string;
  name: string;
  tenses: string[];
  verbs: string[] | null;
  persons: string[] | null;
}

function nameToId(name: string): string {
  return name
    .toLowerCase()
    .replace(/\s+-\s+/g, '-')
    .replace(/\s+/g, '-');
}

export function transformPresets(source: SourcePreset[]): OutputPreset[] {
  return source.map(preset => {
    const tenses = preset.tenses.map(displayName => {
      const id = displayNameToId(displayName);
      if (!id) {
        throw new Error(`Unknown tense: ${displayName}`);
      }
      return id;
    });

    return {
      id: nameToId(preset.preset),
      name: preset.preset,
      tenses,
      verbs: preset.verbs ?? null,
      persons: null
    };
  });
}

export async function loadAndTransformPresets(): Promise<OutputPreset[]> {
  const sourcePath = join(__dirname, '../../Data/sources/cefr_presets.json');
  const content = await readFile(sourcePath, 'utf-8');
  const source: SourcePreset[] = JSON.parse(content);
  return transformPresets(source);
}
```

**Step 3: Update import in assemble-app-data.ts**

In `scripts/assemble-app-data.ts`, change:

```typescript
import { loadAndTransformPresets } from './transform-presets.ts';
```

To:

```typescript
import { loadAndTransformPresets } from './lib/transform-presets.ts';
```

**Step 4: Update import in test file**

In `scripts/tests/transform-presets.test.ts`, change:

```typescript
import { transformPresets, type SourcePreset, type OutputPreset } from '../transform-presets.ts';
```

To:

```typescript
import { transformPresets, type SourcePreset, type OutputPreset } from '../lib/transform-presets.ts';
```

**Step 5: Run tests to verify**

```bash
npm test -- tests/transform-presets.test.ts
```

Expected: All tests pass

**Step 6: Delete old file**

```bash
rm transform-presets.ts
```

**Step 7: Commit**

```bash
git add lib/transform-presets.ts assemble-app-data.ts tests/transform-presets.test.ts
git add -u
git commit -m "refactor: move transform-presets to lib/"
```

---

## Task 5: Add Conjugation Auto-Fetch to Bootstrap

**Files:**
- Modify: `scripts/run-pipeline.ts`
- Create: `scripts/lib/conjugation-bootstrap.ts`

**Step 1: Create conjugation bootstrap library**

Create `scripts/lib/conjugation-bootstrap.ts`:

```typescript
import { readdir } from 'node:fs/promises';
import { join } from 'node:path';
import { existsSync } from 'node:fs';
import { datasetPaths } from './dataset-paths.ts';
import { fetchConjugationFromWebsite } from './conjugacao-scraper.ts';
import { writeFile } from 'node:fs/promises';
import type { Conjugation } from './dataset-types.ts';

/**
 * Check for missing conjugation files and fetch them automatically
 * Returns the number of conjugations fetched
 */
export async function fetchMissingConjugations(): Promise<number> {
  console.log('🔍 Checking for missing conjugation files...');

  // Get all lemma files
  const lemmaFiles = await readdir(datasetPaths.source.lemmas);
  const lemmaIds = lemmaFiles
    .filter((f) => f.endsWith('.json'))
    .map((f) => f.replace('.json', ''));

  // Check which ones are missing conjugation files
  const missing: string[] = [];
  for (const lemmaId of lemmaIds) {
    const conjugationPath = join(datasetPaths.source.conjugations, `${lemmaId}.json`);
    if (!existsSync(conjugationPath)) {
      missing.push(lemmaId);
    }
  }

  if (missing.length === 0) {
    console.log('✓ All conjugation files present\n');
    return 0;
  }

  console.log(`📥 Fetching ${missing.length} missing conjugation files...\n`);

  let created = 0;
  let failed = 0;

  for (const lemmaId of missing) {
    console.log(`  Fetching "${lemmaId}"...`);

    try {
      const result = await fetchConjugationFromWebsite(lemmaId);

      if (!result || !result.conjugations) {
        console.log(`    ✗ Failed to fetch\n`);
        failed++;
        continue;
      }

      const { tenses, participle } = result.conjugations;

      const conjugation: Conjugation = {
        lemma: lemmaId,
        tenses,
        participle,
      };

      const outputPath = join(datasetPaths.source.conjugations, `${lemmaId}.json`);
      await writeFile(outputPath, JSON.stringify(conjugation, null, 2) + '\n', 'utf-8');

      console.log(`    ✓ Created\n`);
      created++;

      // Rate limit: wait 1 second between requests
      if (created < missing.length) {
        await new Promise((resolve) => setTimeout(resolve, 1000));
      }
    } catch (error) {
      console.error(`    ✗ Error: ${error instanceof Error ? error.message : String(error)}\n`);
      failed++;
    }
  }

  console.log(`📊 Fetched ${created} conjugations (${failed} failed)\n`);
  return created;
}
```

**Step 2: Add to bootstrap in run-pipeline.ts**

In `scripts/run-pipeline.ts`, add import at top:

```typescript
import { fetchMissingConjugations } from './lib/conjugation-bootstrap.ts';
```

**Step 3: Add conjugation check to bootstrap function**

In the `bootstrap()` function, after the HTML cache check (around line 108), add:

```typescript
  // Check for missing conjugation files and fetch them
  await fetchMissingConjugations();
```

**Step 4: Test bootstrap**

```bash
cd scripts
node run-pipeline.ts --help
```

Expected: No errors, help text shows or pipeline starts

**Step 5: Commit**

```bash
git add lib/conjugation-bootstrap.ts run-pipeline.ts
git commit -m "feat: auto-fetch missing conjugations in bootstrap"
```

---

## Task 6: Delete generate-missing-conjugations.ts

**Files:**
- Delete: `scripts/generate-missing-conjugations.ts`

**Step 1: Verify functionality is now in bootstrap**

```bash
cd scripts
grep -n "fetchMissingConjugations" run-pipeline.ts
grep -n "fetchMissingConjugations" lib/conjugation-bootstrap.ts
```

Expected: Function is imported and called in run-pipeline.ts

**Step 2: Delete the standalone script**

```bash
rm generate-missing-conjugations.ts
```

**Step 3: Commit**

```bash
git add -u
git commit -m "chore: delete generate-missing-conjugations (now in bootstrap)"
```

---

## Task 7: Integrate Quality Analysis into Sentence Validation

**Files:**
- Modify: `scripts/validate-sentences.ts`

**Step 1: Add imports for analysis functions**

At the top of `scripts/validate-sentences.ts`, after the existing imports, add:

```typescript
import {
  analyzeLengths,
  analyzeTriggers,
  analyzeVerbPlacement,
  type SentenceData,
  type QualityReport as AnalysisQualityReport,
  type Recommendation,
  type TriggerAnalysis as AnalysisTriggerAnalysis,
  type VerbPlacementAnalysis,
} from './lib/sentence-analyzer.ts';
import { generateMarkdownSummary } from './lib/markdown-reporter.ts';
import { writeJSON } from './lib/file-utils.ts';
import { readFileSync, writeFileSync, mkdirSync } from 'node:fs';
import { dirname } from 'node:path';
```

**Step 2: Add quality analysis after structural validation**

In the `validateSentences()` function, after the structural validation loop (around line 300), add:

```typescript
  // QUALITY ANALYSIS
  console.log('\n=== Quality Analysis ===\n');

  // Convert IntermediateVerb[] to SentenceData[]
  const sentenceDataList: SentenceData[] = [];
  for (const verb of verbs) {
    if (!verb.sentenceTemplates) continue;

    for (const [tenseId, template] of Object.entries(verb.sentenceTemplates)) {
      if (typeof template === 'string') {
        sentenceDataList.push({
          lemma: verb.infinitive,
          tenseId,
          template,
          blanks: [],
        });
      }
    }
  }

  const uniqueLemmas = new Set(sentenceDataList.map((s) => s.lemma));
  const uniqueTenses = new Set(sentenceDataList.map((s) => s.tenseId));

  console.log('Running length analysis...');
  const lengthAnalysis = analyzeLengths(sentenceDataList);

  console.log('Running trigger analysis...');
  const SUBJUNCTIVE_TENSES = [
    'presente-do-subjuntivo',
    'imperfeito-do-subjuntivo',
    'futuro-do-subjuntivo',
  ];
  const triggerAnalysis: Record<string, AnalysisTriggerAnalysis> = {};
  for (const tenseId of SUBJUNCTIVE_TENSES) {
    triggerAnalysis[tenseId] = analyzeTriggers(sentenceDataList, tenseId);
  }

  console.log('Running verb placement analysis...');
  const verbPlacementAnalysis: Record<string, VerbPlacementAnalysis> = {};
  for (const tenseId of SUBJUNCTIVE_TENSES) {
    verbPlacementAnalysis[tenseId] = analyzeVerbPlacement(sentenceDataList, tenseId);
  }

  // Generate recommendations
  const recommendations: Recommendation[] = [];

  // High priority: Too-short sentences (< 7 words)
  for (const sentence of lengthAnalysis.tooShort) {
    recommendations.push({
      type: 'replace',
      reason: 'too-short',
      target: sentence,
      details: `Sentence has fewer than 7 words. Consider replacing with a longer sentence.`,
      priority: 'high',
    });
  }

  // Medium priority: Trigger saturation (> 30% in a tense)
  for (const [tenseId, analysis] of Object.entries(triggerAnalysis)) {
    for (const [trigger, data] of Object.entries(analysis.triggerDistribution)) {
      if (data.percentage > 30) {
        const sentence = data.sentences[0];
        recommendations.push({
          type: 'add',
          reason: 'trigger-saturation',
          target: sentence,
          details: `Trigger "${trigger}" appears in ${data.percentage}% of ${tenseId} sentences (${data.count}/${analysis.totalSentences}). Consider adding sentences with other triggers.`,
          priority: 'medium',
        });
      }
    }
  }

  const qualityReport: AnalysisQualityReport = {
    metadata: {
      generatedAt: new Date().toISOString(),
      totalSentences: sentenceDataList.length,
      totalLemmas: uniqueLemmas.size,
      totalTenses: uniqueTenses.size,
    },
    lengthAnalysis,
    triggerAnalysis,
    verbPlacementAnalysis,
    recommendations,
  };

  // Write quality reports
  const analysisDir = '../Data/analysis';
  const docsAnalysisDir = '../docs/analysis';

  mkdirSync(analysisDir, { recursive: true });
  mkdirSync(docsAnalysisDir, { recursive: true });

  const qualityJsonPath = `${analysisDir}/quality-report.json`;
  const qualityMdPath = `${docsAnalysisDir}/quality-summary.md`;

  console.log('Writing quality reports...');
  writeJSON(qualityJsonPath, qualityReport);
  console.log(`✓ Wrote ${qualityJsonPath}`);

  const markdownContent = generateMarkdownSummary(qualityReport);
  writeFileSync(qualityMdPath, markdownContent, 'utf-8');
  console.log(`✓ Wrote ${qualityMdPath}`);

  // Print quality summary
  console.log('\n--- Quality Summary ---');
  console.log(`Too-short sentences: ${lengthAnalysis.tooShort.length}`);
  console.log(`High priority recommendations: ${recommendations.filter(r => r.priority === 'high').length}`);
  console.log(`Medium priority recommendations: ${recommendations.filter(r => r.priority === 'medium').length}`);
  console.log(`Low priority recommendations: ${recommendations.filter(r => r.priority === 'low').length}`);
```

**Step 3: Test the integration**

```bash
cd scripts
node validate-sentences.ts
```

Expected: Script runs, shows quality analysis section, writes quality-report.json and quality-summary.md

**Step 4: Verify output files exist**

```bash
ls -la ../Data/analysis/quality-report.json
ls -la ../docs/analysis/quality-summary.md
```

Expected: Both files exist

**Step 5: Commit**

```bash
git add validate-sentences.ts
git commit -m "feat: integrate quality analysis into sentence validation"
```

---

## Task 8: Delete analyze-sentences.ts

**Files:**
- Delete: `scripts/analyze-sentences.ts`

**Step 1: Verify functionality is now in validate-sentences**

```bash
cd scripts
grep -n "analyzeLengths\|analyzeTriggers\|analyzeVerbPlacement" validate-sentences.ts
```

Expected: All three analysis functions are imported and used

**Step 2: Delete the standalone script**

```bash
rm analyze-sentences.ts
```

**Step 3: Commit**

```bash
git add -u
git commit -m "chore: delete analyze-sentences (now in validate-sentences)"
```

---

## Task 9: Update scripts/CLAUDE.md Documentation

**Files:**
- Modify: `scripts/CLAUDE.md`

**Step 1: Update bootstrap section**

In `scripts/CLAUDE.md`, find the bootstrap section (around line 7-10) and update it to:

```markdown
## CRITICAL: Node.js v24 Native TypeScript Support

This project uses **Node.js v24.11.0** which has **native TypeScript support**. No additional tools, flags, or dependencies are needed.

## Execution Rules
```

After the Project Structure section (around line 80), add:

```markdown
## Pipeline Bootstrap

The pipeline automatically checks and fetches missing data before running:

**Auto-fetch missing conjugations:**
- Compares lemma files to conjugation files
- Fetches any missing conjugations from conjugacao.com.br
- Runs automatically in bootstrap phase (before Step 1)
- No manual intervention needed

**CSV and HTML cache:**
- Downloads verb list CSV if missing or `--force-refresh` flag used
- Creates HTML cache directory if needed
- HTML pages cached incrementally as needed

```

**Step 2: Update pipeline steps section**

Find the "Core Pipeline Steps" section (around line 60) and update to:

```markdown
├── Core Pipeline Steps:
├── validate-source.ts        ← Step 1: Validate source data
├── generate-compounds.ts     ← Step 2: Generate compound tenses
├── compute-cefr.ts           ← Step 3: Compute CEFR levels
├── generate-sentences.ts     ← Step 4: Generate sentences
├── integrate-sentences.ts    ← Step 5: Integrate sentences
├── validate-sentences.ts     ← Step 6: Validate sentences (includes quality analysis)
├── validate-and-fix.ts       ← Step 7: Opus validation and fixes (optional)
├── assemble-app-data.ts      ← Step 8: Build app-data.json
```

**Step 3: Update utilities section**

Find or add a utilities section:

```markdown
├── Utility Scripts:
├── generate-coverage-report.ts    ← Generate coverage analysis
├── fix-existing-warnings.ts       ← Fix sentence warnings
├── build-copilot-instructions.ts  ← Build GitHub Copilot instructions
├── update-lemma-regencia.ts       ← Update regência data in lemmas
├── validate-lemma-regencia.ts     ← Validate regência consistency
├── list-backup-runs.ts            ← List backup runs
├── review-backups.ts              ← Review backup run interactively
├── cleanup-backups.ts             ← Delete reviewed backup runs
```

**Step 4: Add quality analysis section**

After the "Backup and Review System" section, add:

```markdown
## Quality Analysis

Sentence quality analysis runs automatically during Step 6 (validate-sentences).

**Analysis includes:**
- Length analysis - Identifies too-short sentences (< 7 words)
- Trigger analysis - Checks subjunctive trigger distribution
- Verb placement - Analyzes blank position in templates

**Output files:**
- `Data/analysis/quality-report.json` - Detailed JSON report
- `docs/analysis/quality-summary.md` - Human-readable markdown summary

**Recommendations:**
- High priority: Too-short sentences needing replacement
- Medium priority: Trigger saturation (>30% in a tense)
- Low priority: Minor improvements

```

**Step 5: Verify markdown syntax**

```bash
cd scripts
head -100 CLAUDE.md | tail -20
```

Expected: Clean markdown formatting

**Step 6: Commit**

```bash
git add CLAUDE.md
git commit -m "docs: update CLAUDE.md with bootstrap and quality analysis"
```

---

## Task 10: Run Full Pipeline Test

**Files:**
- Test: All pipeline scripts

**Step 1: Run typecheck**

```bash
cd scripts
npm run typecheck
```

Expected: No type errors

**Step 2: Run tests**

```bash
npm test
```

Expected: All tests pass

**Step 3: Run pipeline (dry run check)**

```bash
node run-pipeline.ts --help
```

Expected: No errors, shows usage

**Step 4: Verify file structure**

```bash
find . -name "*.rb" 2>/dev/null | wc -l
find . -name "test-*.ts" -o -name "debug-*.ts" | grep -v tests/ | wc -l
ls -la lib/transform-presets.ts
ls -la lib/conjugation-bootstrap.ts
```

Expected:
- 0 Ruby files
- 0 debug/test scripts (outside tests/)
- lib files exist

**Step 5: Final commit (if any loose ends)**

```bash
git status
```

Expected: Clean working directory

---

## Success Criteria

- [ ] 11 obsolete files deleted (4 Ruby, 5 debug, 2 one-time)
- [ ] 3 files consolidated (transform-presets moved, 2 deleted after integration)
- [ ] All tests pass (`npm test`)
- [ ] Typecheck passes (`npm run typecheck`)
- [ ] Bootstrap auto-fetches missing conjugations
- [ ] Quality analysis runs during sentence validation
- [ ] Documentation updated in scripts/CLAUDE.md
- [ ] Clean git status (all changes committed)

---

## Rollback Plan

If issues arise:

```bash
git log --oneline -10
git revert <commit-hash>
```

Each task is committed separately, so individual tasks can be reverted without affecting others.
