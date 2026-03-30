# Scripts Directory - Node.js Execution Guidelines

## CRITICAL: Node.js v24 Native TypeScript Support

This project uses **Node.js v24.11.0** which has **native TypeScript support**. No additional tools, flags, or dependencies are needed.

## Execution Rules

### DO ✓

- **Run TypeScript files directly:**

  ```bash
  node run-pipeline.ts
  node validate-source.ts
  ```

- **Use existing npm scripts from package.json:**

  ```bash
  npm test
  npm run typecheck
  npm run lint
  ```

- **Always work from the scripts/ directory:**
  ```bash
  cd scripts && node run-pipeline.ts
  ```

### DON'T ✗

- **NEVER add package.json to project root** - package.json already exists in scripts/
- **NEVER install ANY dependencies** without explicit user permission
- **NEVER use flags** like `--loader`, `--experimental-strip-types`, `--require`, etc.

## Correct Command Patterns

```bash
# Running the full pipeline
cd scripts && node run-pipeline.ts

# Running with Opus validation
cd scripts && node run-pipeline.ts --opus-validation

# Running tests
cd scripts && npm test

# Type checking
cd scripts && npm run typecheck

# Linting
cd scripts && npm run lint
```

## Project Structure

```
scripts/
├── package.json              ← Only package.json (type: module)
├── run-pipeline.ts           ← Main pipeline orchestrator
│
├── Core Pipeline Steps:
├── validate-source.ts        ← Step 1: Validate source data
├── generate-compounds.ts     ← Step 2: Generate compound tenses
├── compute-cefr.ts           ← Step 3: Compute CEFR levels
├── generate-sentences.ts     ← Step 4: Generate sentences (with auto-validation & retry)
├── integrate-sentences.ts    ← Step 5: Integrate sentences
├── validate-sentences.ts     ← Step 6: Final validation check
├── assemble-app-data.ts      ← Step 7: Build app-data.json
│
├── Utility Scripts:
├── generate-coverage-report.ts    ← Generate coverage analysis
├── fix-existing-warnings.ts       ← Fix sentence warnings
│
├── lib/                      ← Shared libraries
└── tests/                    ← Test files
```

## Pipeline Usage

### Full Pipeline (Recommended)

```bash
cd scripts && node run-pipeline.ts
```

This runs the complete end-to-end pipeline:

1. Bootstrap (download/cache external data)
2. Dataset processing (validate, generate, compute CEFR)
3. Sentence generation with auto-validation and retry
4. App data generation

### With Local LLM

```bash
cd scripts && node run-pipeline.ts --local
```

Uses a local LLM server (e.g., LM Studio) instead of Anthropic Claude.

Adds expensive but thorough Opus validation and fixing.

### Force Refresh Cache

```bash
cd scripts && node run-pipeline.ts --force-refresh
```

Re-downloads CSV and HTML cache.

### Individual Steps

Most steps can be run independently:

```bash
cd scripts && node validate-source.ts
cd scripts && node generate-compounds.ts
cd scripts && node compute-cefr.ts
```

## Dependencies

- **Runtime dependencies:** NONE (empty object in package.json)
- **Dev dependencies:** Only tooling (types, linters, formatters)
- **Installation:** ASK before installing anything

## Why This Works

Node.js v24 natively strips TypeScript types at runtime. No transpilation, no additional tools, no configuration needed. Just `node file.ts` works perfectly.

## Environment Variables

```bash
# Required for pipeline
export ANTHROPIC_API_KEY="your_key"

# Optional: For legacy scripts
export GEMINI_API_KEY="your_key"
```

## Sampled Data for Test Builds

The pipeline generates `app-data-sampled.json` alongside the full `app-data.json`. This sampled version contains ~40 verbs (10 from each conjugation pattern: -ar, -er, -ir, irregular) for faster test builds.

**Size comparison:**

- Full: ~7MB, 173 lemmas, 12k forms, 4.5k sentences
- Sampled: ~1.6MB, 40 lemmas, 2.8k forms, 1k sentences

**Using sampled data:**

1. **Via compile flag:** Add `-D USE_SAMPLED_DATA` to Swift Compiler Flags in build settings
2. **Via environment variable:** Set `USE_SAMPLED_DATA=1` in scheme environment

**Generation:**

```bash
# Runs automatically as part of pipeline
cd scripts && node run-pipeline.ts

# Or run directly
cd scripts && node assemble-app-data.ts
```

## Data Directory Structure

```
data/
├── app-data.json           ← Final production output
├── app-data-sampled.json   ← Sampled output for test builds (~77% smaller)
├── cache/                  ← Cached HTML from conjugacao.com.br
├── sources/                ← Downloaded CSV files
├── source/                 ← Source of truth (version controlled)
│   ├── lemmas/
│   ├── conjugations/
│   ├── sentences/
│   └── tenses/
├── derived/                ← Generated data
│   ├── conjugations-expanded/
│   └── forms/
└── intermediate/           ← Intermediate processing files
    └── intermediate-verbs-complete.json
```

## Regência Data Management

The regência system manages Portuguese verb preposition patterns (regência verbal).

### Data Files

- **Source:** `Data/source/regencia-production.json` - Curated preposition patterns for 64 verbs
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
      "note": "a (watch/see), — (help/assist)"
    }
  }
}
```

**Lemma file (gostar.json):**

```json
{
  "id": "gostar",
  "frequencyRank": 23,
  "transitivity": "transitive",
  "regencia": ["de"]
}
```

### Preposition Marker

- **`—`** indicates direct object (no preposition)
- Example: `abrir` → `"prepositions": ["—"]` → "Eu abro a porta" (not "Eu abro _de_ a porta")

<- Add non-null assertion for Test change -->

## Blank Replacement System

**Two-Step Generation Process:**

1. **LLM generates complete sentence** - Verb is spelled out, no blanks
2. **TypeScript replaces verb with blank** - Deterministic, reliable

**Why this works:**

- LLMs excel at generating grammatically correct sentences
- LLMs struggle with meta-tasks like placing special character sequences
- String replacement is trivial for TypeScript but hard for LLMs

**Usage:**

```typescript
import { extractAndReplaceVerb, validateVerbPlacement } from './lib/blank-replacement.ts';

// Generate complete sentence
const completeSentence = await llm.generate('Generate sentence using "fizer"');

// Replace verb with blank
const { template, metadata } = extractAndReplaceVerb(completeSentence, 'fizer');

// Validate
validateVerbPlacement(template, metadata, { minWordCount: 7 });
```

**Debug mode:**

```bash
DEBUG_BLANK_REPLACEMENT=true node generate-sentences.ts
```

## Backup and Review System

The backup system provides safety for sentence regeneration operations by tracking all changes before they happen.

### Core Concepts

- **Backup Run** - A single regeneration session with a unique run ID
- **Sentence Backup** - Individual backup record for a sentence (replacement or addition)
- **Review** - Interactive approval/rejection of backed-up changes
- **Cleanup** - Delete reviewed backup runs to free disk space

### File Structure

```
.backups/
└── 2026-01-01-fix-too-short-sentences-001/
    ├── manifest.json              ← Run metadata and stats
    ├── replacements/              ← Sentence replacements
    │   └── sentence-id-001.json
    └── additions/                 ← New sentences
        └── sentence-id-002.json
```

### Basic Workflow

1. **Create backups during regeneration:**

```typescript
import { createSentenceBackup, generateRunId } from './lib/backup-system.ts';

const runId = generateRunId("Fix too-short sentences");

const backup: SentenceBackup = {
  sentenceId: "fizer-conditional-1s-001",
  action: "replace",
  reason: "too-short",
  details: { originalWordCount: 4 },
  original: { template: "Eu ___ isso.", blanks: [...], vocabLevel: "A1" },
  new: { template: "Eu ___ isso sem problemas.", blanks: [...], vocabLevel: "A1" },
  targetFile: "../Data/source/sentences/A1/fizer.json",
  backupFile: `${runId}/replacements/${sentenceId}.json`,
};

createSentenceBackup(backup, runId, ".backups", "Fix too-short sentences");
```

2. **Review backups interactively:**

```bash
cd scripts
node list-backup-runs.ts              # List all backup runs
node review-backups.ts <runId>        # Review specific run
```

3. **Clean up reviewed runs:**

```bash
cd scripts
node cleanup-backups.ts <runId>       # Delete a backup run
```

### CLI Commands

- `list-backup-runs.ts` - Display all backup runs with stats
- `review-backups.ts <runId>` - Interactive review session
- `cleanup-backups.ts <runId>` - Delete reviewed backup run

### Integration Example

See `lib/backup-integration-example.ts` for detailed examples of integrating the backup system into regeneration workflows.

**Key principle:** Create backup BEFORE modifying files, not after.
