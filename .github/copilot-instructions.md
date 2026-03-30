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
- **Destination:** `platform=iOS Simulator,name=iPhone 15`
- **Configuration:** `Debug` (default)
- **SDK:** Auto-resolved from Xcode (iOS 18.0+)

### Testing

The project includes three test targets:
- `ViaVeredaAppTests` - App-level unit tests
- `ViaVeredaCoreTests` - Core library unit tests
- `ViaVeredaIntegrationTests` - Integration tests for ViaVeredaCore
- `ViaVeredaAppUITests` - UI tests for the app

### Working with iOS Simulator

**Preferred simulator:** iPhone 15 (iOS 18.0+)

When using xclaude plugin tools:
1. Build: Use scheme `ViaVeredaApp` with iPhone 15 simulator
2. Test: Same configuration as build
3. Launch: App bundle identifier is `com.casadosku.ViaVeredaApp`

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

---

*🤖 This file is auto-generated from CLAUDE.md files. Do not edit directly.*
*To update: modify CLAUDE.md files and commit them. The pre-commit hook will regenerate this file.*
