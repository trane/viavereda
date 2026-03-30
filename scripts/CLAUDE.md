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
├── generate-sentences.ts     ← Step 4: Generate sentences
├── integrate-sentences.ts    ← Step 5: Integrate sentences
├── validate-sentences.ts     ← Step 6: Validate sentences
├── opus-validate-and-fix.ts  ← Step 7: Opus quality pass (optional)
├── assemble-app-data.ts      ← Step 8: Build app-data.json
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
3. Sentence generation and validation
4. App data generation

### With Opus Validation (High Quality)

```bash
cd scripts && node run-pipeline.ts --opus-validation
```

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

## Data Directory Structure

```
data/
├── app-data.json           ← Final production output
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

<- Add non-null assertion for Test change -->
