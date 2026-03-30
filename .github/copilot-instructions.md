# Via Vereda - GitHub Copilot Instructions

> **Context Triggers:**
> - For general project structure → See "Root Project Guidelines"
> - When working with **scripts/** directory → See "Scripts Directory Guidelines"

---

## Root Project Guidelines

# Via Vereda Project Guidelines

## Project Structure

This project has **no root package.json**. All Node.js tooling lives in the `scripts/` directory.

```
viavereda/
├── scripts/              ← All Node.js work happens here
│   ├── package.json      ← The ONLY package.json
│   ├── CLAUDE.md         ← READ THIS when working on scripts
│   └── *.ts              ← TypeScript scripts
├── data/                 ← Generated data files
└── docs/                 ← Documentation
```

## Working with Scripts

**⚠️ IMPORTANT:** When working with anything in the `scripts/` directory, **read scripts/CLAUDE.md first**. It contains critical information about how to run TypeScript files correctly.

## Key Project Facts

- **Node.js v24.11.0** - Native TypeScript support (no tsx, ts-node, or flags needed)
- **No root package.json** - Don't create one, don't try to install root dependencies
- **scripts/package.json** - All Node.js dependencies and scripts live here
- **Type: module** - This project uses ESM (not CommonJS)

## Common Tasks

- Working on pipeline scripts → `cd scripts/` and read scripts/CLAUDE.md
- Running the full pipeline → `cd scripts && node run-pipeline.ts`
- Testing → `cd scripts && npm test`
- Type checking → `cd scripts && npm run typecheck`

## Before Installing Dependencies

**Always ask the user first.** This project has minimal dependencies by design.

---

## GitHub Copilot Integration

**For Copilot users:** This project includes a `.github/copilot-instructions.md` file that's automatically generated from all CLAUDE.md files in the repository.

- **When updating guidelines:** Edit the relevant CLAUDE.md file(s)
- **Automatic sync:** The pre-commit hook regenerates copilot-instructions.md
- **Manual regeneration:** Run `cd scripts && node build-copilot-instructions.ts`

---

## iOS Development Configuration

### xClaude Plugin Integration

This project is configured for the [xclaude-plugin](https://github.com/conorluddy/xclaude-plugin), which enables Claude to interact with Xcode, iOS Simulator, and build/test workflows.

**Configuration file:** `.mcp.json` (MCP server configuration)
- **Currently enabled:** `xc-ai-assist` (AI-powered development tools)
- **Token usage:** ~1200 tokens per session
- **Features:** Build automation, UI interaction, screenshot capture, accessibility tree

To switch MCP servers, edit `.mcp.json` and enable only ONE server at a time for optimal token efficiency. See comments in the file for available options.

### Xcode Project Structure

- **Workspace:** `viavereda.xcworkspace`
- **Project:** `ViaVeredaApp/ViaVeredaApp.xcodeproj`
- **Primary Scheme:** `ViaVeredaApp` (iOS app)
- **Secondary Scheme:** `ViaVeredaCore` (Swift package library)
- **Minimum iOS Version:** iOS 17.0

### Default Build Configuration

When building or testing with xclaude plugin tools:

- **Scheme:** `ViaVeredaApp`
- **Destination:** `platform=iOS Simulator,name=iPhone 14 Pro`
- **Configuration:** `Debug` (default)
- **SDK:** Auto-resolved from Xcode (iOS 26+)

### Testing

The project includes three test targets:
- `ViaVeredaAppTests` - App-level unit tests
- `ViaVeredaCoreTests` - Core library unit tests
- `ViaVeredaIntegrationTests` - Integration tests for ViaVeredaCore
- `ViaVeredaAppUITests` - UI tests for the app

### Working with iOS Simulator

**Preferred simulator:** iPhone 14 Pro (iOS 26+)

When using xclaude plugin tools:
1. Build: Use scheme `ViaVeredaApp` with iPhone 14 Pro simulator
2. Test: Same configuration as build
3. Launch: App bundle identifier is `com.casadosku.ViaVeredaApp`

---

## SwiftUI Best Practices

### Background Views and Keyboard Avoidance

**CRITICAL:** When using `BackgroundView` (or any view with `.ignoresSafeArea()`) in views that contain text input:

**❌ DON'T use ZStack:**
```swift
var body: some View {
    ZStack {
        BackgroundView()  // .ignoresSafeArea() breaks keyboard avoidance
        VStack { ... textField ... }
    }
}
```

**✅ DO use .background modifier:**
```swift
var body: some View {
    VStack { ... textField ... }
        .background {
            BackgroundView()  // Preserves keyboard avoidance
        }
}
```

**Why:** Views with `.ignoresSafeArea()` in a ZStack interfere with SwiftUI's automatic keyboard avoidance. The `.background { }` modifier keeps the background visible while preserving the parent view's keyboard avoidance behavior.

**Related commit:** c6c0d88 - fix: restore keyboard avoidance in practice view

---

## Agent Harness (Long-Running Work)

This project uses a structured agent harness based on [Anthropic's engineering guidance](https://www.anthropic.com/engineering/effective-harnesses-for-long-running-agents).

### Key Files

| File | Purpose |
|------|---------|
| `docs/features.json` | Feature backlog with status, steps, and dependencies |
| `docs/agent-progress.jsonl` | Append-only session log |
| `docs/agent-constraints.md` | Non-negotiable rules for agents |
| `docs/xcode-journal.jsonl` | Build/test command log |
| `docs/data-summary.md` | Distilled facts from data/ (avoids token-heavy reads) |

### Session Workflow

```
1. Run baseline tests (xcodebuild test)
2. Review recent progress: tail -10 docs/agent-progress.jsonl
3. Get next feature via jq (see agent-constraints.md "Query Before Full Read")
4. Update feature status → "in_progress"
5. Implement (follow steps array)
6. Verify (run tests, check deliverable)
7. Commit with feature ID in message
8. Update feature status → "completed" or "awaiting_review"
9. Append to agent-progress.jsonl
```

**Token-efficient feature selection:**
```bash
# Get next actionable feature (pending + deps satisfied)
jq -r '
  (.features | map(select(.status == "completed")) | map(.id)) as $completed |
  .features | map(select(
    .status == "pending" and
    ((.depends_on // []) | all(. as $dep | $completed | contains([$dep])))
  )) | .[0]
' docs/features.json
```

### Hard Stops

**Stop immediately and await guidance if:**
- Test suite won't compile after 2 attempts
- Same command fails twice
- Uncertain about desired behavior
- Xcode project file changes needed

### Token Efficiency

**Never read raw data/ files.** They are ~7MB+ JSON.

Instead use:
- `docs/data-summary.md` — Key statistics and schema shapes
- `scripts/CLAUDE.md` — Pipeline-specific context

Only read `data/*.json` when explicitly changing the data pipeline.

### One Feature Per Session

Agents work on **one feature at a time**. Do not start another feature until the current one is complete or blocked.

See `docs/agent-constraints.md` for full rules.

---

## Scripts Directory Guidelines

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

---

*🤖 This file is auto-generated from CLAUDE.md files. Do not edit directly.*
*To update: modify CLAUDE.md files and commit them. The pre-commit hook will regenerate this file.*
