# Via Vereda Verb Dataset Pipeline

Generates Brazilian Portuguese verb data with complete conjugations and sentence templates for the Via Vereda app.

## Quick Start

```bash
cd scripts
export ANTHROPIC_API_KEY="your_key_here"
node run-pipeline.ts
```

Output: `Data/app-data.json` (ready for the app)

## Dataset Architecture

The pipeline uses a two-layer dataset architecture:

### Source Layer (`data/source/`)

Minimal, version-controlled entities:

- `tenses/` - Tense definitions with base CEFR levels
- `lemmas/` - Verb metadata (frequency, transitivity, regência)
- `conjugations/` - Validated forms (simple tenses only)
- `sentences/` - Exercise templates with typed blanks

### Derived Layer (`data/derived/`)

Generated, queryable data:

- `conjugations-expanded/` - Simple + compound tenses
- `forms/` - All forms with computed CEFR levels (lemma × tense × person)

### Cache Layer (`data/cache/`, `data/sources/`)

Downloaded and cached external data:

- `cache/` - HTML pages from conjugacao.com.br (for reference)
- `sources/pt_1000verbs.csv` - Verb list from PT_ConjugationTrainer

See `docs/DATASET_ARCHITECTURE.md` for comprehensive documentation.

## Prerequisites

- Node.js 24+ (native TypeScript support)
- `ANTHROPIC_API_KEY` environment variable

## Pipeline Overview

The pipeline runs these steps automatically:

**Bootstrap** (automatic, cached):

1. Download verb list CSV (if not cached)
2. Cache HTML pages from conjugacao.com.br (incremental)

**Dataset Processing**: 3. Validate source data 4. Generate compound tenses 5. Compute CEFR levels 6. Generate sentences (using Anthropic Sonnet) 7. Integrate sentences into intermediate format 8. Validate sentences

**Optional Quality Pass** (with `--opus-validation`): 9. Opus validation (high-quality error checking) 10. Apply fixes to source files 11. Re-integrate and re-validate

**App Data Generation**: 12. Build `app-data.json` for production

## Usage

### Standard Run (Fast)

```bash
cd scripts
node run-pipeline.ts
```

Uses Anthropic Sonnet for sentence generation. Completes in ~5-10 minutes.

### High-Quality Run (Thorough)

```bash
cd scripts
node run-pipeline.ts --opus-validation
```

Adds Opus validation and fixing. More expensive, higher quality. Completes in ~15-20 minutes.

### Force Refresh Cached Data

```bash
cd scripts
node run-pipeline.ts --force-refresh
```

Re-downloads CSV and HTML cache. Useful after external data changes.

### Combine Flags

```bash
cd scripts
node run-pipeline.ts --opus-validation --force-refresh
```

## Running Individual Steps

Most steps can be run independently:

```bash
# Validate source data
node validate-source.ts

# Generate compound tenses
node generate-compounds.ts

# Compute CEFR levels
node compute-cefr.ts

# Generate sentences
node generate-sentences.ts

# Validate sentences
node validate-sentences.ts

# Build app data
node assemble-app-data.ts
```

## Utility Scripts

Additional tools for specific tasks:

```bash
# Generate coverage report
node generate-coverage-report.ts

# Fix existing sentence warnings
node fix-existing-warnings.ts
```

## Environment Variables

```bash
# Required for sentence generation and Opus validation
export ANTHROPIC_API_KEY="your_key_here"

# Optional: For legacy scripts that use Gemini
export GEMINI_API_KEY="your_key_here"

# Optional: Configure LLM provider (default: anthropic)
export LLM_PROVIDER="anthropic"  # or "local"
export LOCAL_LLM_URL="http://localhost:1234"  # for local provider
export LOCAL_LLM_MODEL="Qwen3-32B"  # model name for logging
```

Set in `.env` file or export directly in your shell.

## LLM Provider Options

The sentence generation script supports multiple LLM providers:

### Using Claude (default)

```bash
export ANTHROPIC_API_KEY=sk-ant-...
node generate-sentences.ts
```

### Using Local LLM (LM Studio)

```bash
# Start LM Studio with Qwen3-32B-Instruct-4bit on localhost:1234
node generate-sentences.ts --local

# Or specify custom URL
node generate-sentences.ts --local --local-url http://localhost:8080
```

### Provider Selection Priority

1. CLI flags (`--local`, `--provider`)
2. Environment variable (`LLM_PROVIDER`)
3. Default (`anthropic`)

### Benefits of Local LLM

- **No API costs**: Free generation with local models
- **No rate limits**: Generate sentences as fast as your hardware allows
- **Privacy**: All data stays on your machine
- **Offline**: Works without internet connection

**Recommended model**: Qwen3-32B-Instruct-4bit (MLX format for Mac, GGUF for other platforms)

## Sentence Generation with Auto-Validation

Sentence generation now includes automatic validation and retry with feedback:

### Generate Sentences with Cloud Provider (default)

```bash
# Generate sentences with Anthropic Claude and auto-validation
node generate-sentences.ts

# Test mode (first 5 forms only)
node generate-sentences.ts --test
```

### Generate Sentences with Local LLM

```bash
# Start LM Studio with model loaded on localhost:1234
node generate-sentences.ts --local

# Test mode with local LLM
node generate-sentences.ts --test --local
```

### Auto-Validation Features

- **Quality checks**: Punctuation, length (7-15 words), English word detection, subject pronoun detection
- **Automatic retry**: Failed sentences are regenerated with validation feedback
- **Local LLM guardrails**: Includes prompts to prevent thinking tags and markdown output
- **Progressive improvement**: Retries until no issues remain or no improvement detected (max 3 retries)

### Provider Configuration

**Cloud (default):**

- Requires `ANTHROPIC_API_KEY`
- Uses Claude Sonnet for generation
- Best for production/final quality
- Maximum accuracy on difficult edge cases

**Local:**

- Requires LM Studio running on `localhost:1234`
- Set `LOCAL_LLM_URL` to override endpoint
- Set `LOCAL_LLM_MODEL` to customize model name in logs
- Free, cost-effective for large batches
- Good for development iteration and testing

### Running the Full Pipeline

```bash
# Full pipeline with cloud providers (default)
node run-pipeline.ts

# Full pipeline with local LLM for generation and validation
node run-pipeline.ts --local

# With cloud validation quality pass
node run-pipeline.ts --opus-validation

# Local generation + cloud validation quality pass
node run-pipeline.ts --local --opus-validation
```

The `--local` flag applies to both:

- Sentence generation (Step 4)
- Validation & fixing (Step 6, if triggered)

The `--opus-validation` flag enables an optional quality pass using Claude Opus.

## Output Files

- `data/app-data.json` - Final production data (JSON format for app)
- `data/intermediate/intermediate-verbs-complete.json` - Intermediate format with integrated sentences
- `data/derived/*` - Generated compound tenses and CEFR-annotated forms
- `data/cache/*` - Cached HTML pages (reference only)

## Incremental Processing

The pipeline is fully incremental:

- **Bootstrap**: Only downloads missing files
- **HTML cache**: Only fetches verbs not already cached
- **Sentence generation**: Only generates for verbs without sentences
- **Validation**: Only validates changed data

This means re-running the pipeline is fast and safe.

## Configuration

Edit `config.json` to modify:

- Target verb count
- CEFR distribution
- Source URLs
- Reflexive verb list

## Troubleshooting

### API Key Errors

```
Error: ANTHROPIC_API_KEY not set
```

Solution: `export ANTHROPIC_API_KEY="your_key"`

### Network Errors

```
Failed to download CSV / HTML
```

Solution: Check internet connection, try `--force-refresh`

### Validation Failures

```
Validation found issues
```

Solution: Review error messages, run with `--opus-validation` for auto-fix

### Out of Date Cache

```
Verbs seem incorrect
```

Solution: Run with `--force-refresh` to re-download external data

## Development

### Running Tests

```bash
npm test
```

### Type Checking

```bash
npm run typecheck
```

### Linting

```bash
npm run lint
```

## Pipeline Design Principles

1. **Incremental**: Only process what changed
2. **Cacheable**: Download external data once
3. **Resumable**: Pipeline can be interrupted and resumed
4. **Validatable**: Every step includes validation
5. **Transparent**: Clear logging of all operations

## Architecture Notes

- **No transpilation**: Node.js 24 runs TypeScript natively
- **ESM modules**: Uses `import`/`export`, not `require`
- **Functional**: Most steps are pure functions
- **Type-safe**: Full TypeScript coverage with strict mode
