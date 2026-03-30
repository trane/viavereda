# Repository Cleanup Design

**Date:** 2026-01-02
**Goal:** Clean up one-off scripts, consolidate utilities, and integrate useful functionality into the pipeline

## Overview

The repository contains 11 obsolete scripts (Ruby Xcode tools, debug scripts, one-time data fixes) and 3 scripts with useful functionality that should be integrated into the pipeline. This cleanup will delete 14 files total, integrate valuable features, and improve maintainability.

## Files to Delete (11 obsolete scripts)

### Root-Level Ruby Scripts (4 files)
- `add_theme_to_project.rb` - One-off Xcode project manipulation
- `add_test_files.rb` - One-off Xcode project manipulation
- `fix_test_paths.rb` - One-off Xcode project manipulation
- `fix_test_paths2.rb` - One-off Xcode project manipulation

**Rationale:** These were temporary scripts for Xcode project setup. No recent git activity. No longer needed.

### Debug/Test Scripts (5 files)
- `scripts/test-regex.ts` - Tested regex patterns for HTML parsing
- `scripts/test-parser.ts` - Debug HTML parser
- `scripts/debug-parser.ts` - Debug HTML parser
- `scripts/debug-full-parser.ts` - Debug HTML parser
- `scripts/test-gemini-auth.ts` - Tested Gemini authentication methods

**Rationale:** Temporary debugging tools. The actual tests are in the `tests/` directory. These served their purpose.

### One-Time Data Scripts (2 files)
- `scripts/complete-conjugations.ts` - One-time fix with hardcoded data for 18 verbs
- `scripts/test-backup-flow.ts` - E2E test for backup system (tests exist in `tests/`)

**Rationale:** One-time fixes that have already been applied. Real tests are in the test suite.

## Scripts to Consolidate (3 integrations)

### 1. Generate Missing Conjugations → Pipeline Bootstrap

**Current:** `scripts/generate-missing-conjugations.ts` (standalone script)

**Integration:** Add bootstrap step to `run-pipeline.ts` before Step 1

**Why:** If conjugation files are missing for any lemmas, the pipeline should automatically fetch them before starting validation. This ensures data completeness without manual intervention.

**Implementation:**
- Add new bootstrap phase in `run-pipeline.ts`
- Check for missing conjugation files by comparing lemma files to conjugation files
- Use existing `lib/conjugacao-scraper.ts` to fetch missing conjugations
- Runs before "validate-source" step
- Delete `generate-missing-conjugations.ts` after integration

### 2. Sentence Analysis → Validation Integration

**Current:** `scripts/analyze-sentences.ts` (standalone analysis tool)

**Integration:** Integrate quality analysis into `validate-sentences.ts`

**Why:** Quality analysis (length, trigger saturation, verb placement) should be part of normal sentence validation, not a separate manual step. The analysis library already exists in `lib/sentence-analyzer.ts`.

**Implementation:**
- Import analysis functions from `lib/sentence-analyzer.ts` into `validate-sentences.ts`
- Add quality analysis to the validation report
- Generate markdown summaries alongside structural validation
- Output quality reports to `Data/analysis/` and `docs/analysis/`
- Delete `analyze-sentences.ts` after integration

### 3. Transform Presets → Library Only

**Current:** `scripts/transform-presets.ts` (script with CLI and library exports)

**Integration:** Move to `lib/transform-presets.ts` as pure library

**Why:** This is a utility function used by other scripts, not a standalone tool. It should live in lib/ without a CLI entry point.

**Implementation:**
- Move file to `scripts/lib/transform-presets.ts`
- Remove CLI entry point (`if (import.meta.url === ...)` block)
- Keep exported functions for use by other scripts
- Update imports in any scripts that use it
- Delete `scripts/transform-presets.ts` after migration

## Documentation Updates

### scripts/CLAUDE.md
- Add new bootstrap step to pipeline documentation
- Update pipeline step descriptions
- Remove references to deleted scripts
- Document that conjugation auto-fetch happens in bootstrap

### Root CLAUDE.md
- No changes needed (scripts/ work is already documented to reference scripts/CLAUDE.md)

## Final Structure

**After cleanup, scripts/ will contain:**

**Core Pipeline (9 scripts):**
- `run-pipeline.ts` - Main orchestrator (with new bootstrap step)
- `validate-source.ts` - Step 1
- `generate-compounds.ts` - Step 2
- `compute-cefr.ts` - Step 3
- `generate-sentences.ts` - Step 4
- `integrate-sentences.ts` - Step 5
- `validate-sentences.ts` - Step 6 (with integrated quality analysis)
- `validate-and-fix.ts` - Step 7 (Opus validation)
- `assemble-app-data.ts` - Step 8

**Utilities (8 scripts):**
- `build-copilot-instructions.ts` - Git hook integration
- `update-lemma-regencia.ts` - Regencia management
- `validate-lemma-regencia.ts` - Regencia validation
- `list-backup-runs.ts` - Backup system
- `review-backups.ts` - Backup system
- `cleanup-backups.ts` - Backup system
- `generate-coverage-report.ts` - Coverage analysis
- `fix-existing-warnings.ts` - Fix sentence warnings

**Libraries (lib/):**
- All existing libraries
- `transform-presets.ts` (newly moved)

**Tests (tests/):**
- All existing test files

## Success Criteria

- 14 files deleted
- Bootstrap step successfully fetches missing conjugations
- Quality analysis runs during sentence validation
- Transform presets works as library
- All tests pass
- Pipeline runs successfully end-to-end
- Documentation reflects new structure

## Benefits

- **Cleaner repository:** 11 obsolete files removed
- **Better automation:** Conjugation fetching happens automatically
- **Integrated quality:** Analysis is part of validation, not separate
- **Clearer organization:** Libraries in lib/, utilities clearly identified
- **Easier maintenance:** Less duplication, better integration
