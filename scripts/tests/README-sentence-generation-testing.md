# Sentence Generation Testing Guide

## Overview

This guide explains how to test and iterate on sentence generation prompts for the Via Vereda pipeline.

## Current State (Baseline)

Both `buildLocalPrompt` and `buildClaudePrompt` are currently **identical** to establish a baseline for comparison. This allows us to:

1. Validate that the prompt structure produces good sentences
2. Identify any issues in the current prompt design
3. Create a baseline before optimizing for local models

## Running Tests

```bash
# Run just sentence generation tests
cd scripts && node --test tests/generate-sentences.test.ts

# Run all tests
cd scripts && npm test
```

## Test Coverage

The tests validate:

- ✅ Prompt structure (required elements, examples, guidance)
- ✅ Sentence structure (single blank, no pronouns, correct length)
- ✅ Sentence quality (punctuation, single sentence, context)
- ✅ Batch consistency (count matching, all forms covered)
- ✅ Integration scenarios (A1 presente, B1 subjuntivo, mixed CEFR, etc.)

## Iterating on Prompts

### Phase 1: Baseline Testing (Current)

```typescript
// Both functions are identical
buildLocalPrompt === buildClaudePrompt
```

**Goal:** Validate current prompt produces good sentences for both providers

**Actions:**
1. Run tests to ensure prompt structure is correct
2. If tests fail, improve the shared prompt
3. Run with `--test --local` to test local model output
4. Manually review generated sentences for quality

### Phase 2: Optimization (Future)

Once baseline is validated, optimize buildLocalPrompt for local models:

```typescript
// buildLocalPrompt can diverge
function buildLocalPrompt(...) {
  // Simpler structure for local models
  // Fewer examples, clearer formatting
  // More explicit instructions
}
```

**Actions:**
1. Modify buildLocalPrompt based on local model behavior
2. Run tests - some will fail (expected, prompts differ)
3. Update test: `test('buildLocalPrompt matches buildClaudePrompt')` → skip or remove
4. Add new tests for local-specific optimizations
5. Validate output quality matches Claude despite different prompt

## Manual Testing Workflow

```bash
# Test with Claude (baseline)
cd scripts
node generate-sentences.ts --test --limit 5

# Test with local model
node generate-sentences.ts --test --limit 5 --local

# Compare outputs
# Check Data/source/sentences/ for generated files
# Validate sentences match requirements
```

## Validation Criteria

Every generated sentence must:

- [x] Contain exactly one `____` blank (4 underscores)
- [x] Be 7-15 words long
- [x] NOT include explicit subject pronouns (Eu, Ele, Nós, etc.)
- [x] Match CEFR level vocabulary
- [x] End with proper punctuation
- [x] Be a single sentence (no multiple sentences)
- [x] Provide sufficient context around the blank

## Common Issues and Fixes

### Issue: Local model produces explicit subjects

**Symptoms:**
```json
{"sentence": "Eu ____ feliz hoje."}  // ❌ Has "Eu"
```

**Fix:** Strengthen prohibition in buildLocalPrompt:
```typescript
"CRITICAL: Never start with or include Eu, Você, Ele, Ela, Nós, etc."
```

### Issue: Local model generates multiple sentences

**Symptoms:**
```json
{"sentence": "____ feliz. Trabalho muito."}  // ❌ Two sentences
```

**Fix:** Add explicit single-sentence rule:
```typescript
"Generate ONE sentence only. Do not use periods except at the end."
```

### Issue: Count mismatch

**Symptoms:**
```
Expected 5 sentences, got 3
```

**Fix:** Emphasize count more prominently:
```typescript
`CRITICAL: You must return EXACTLY ${count} objects. Count them: ${count}.`
```

## Future Enhancements

- [ ] Add actual LLM integration tests (call real APIs)
- [ ] Benchmark local vs Claude quality
- [ ] A/B test different prompt variations
- [ ] Add regression tests for common failures
- [ ] Create golden dataset of perfect sentences for comparison

## Resources

- Main implementation: `scripts/generate-sentences.ts`
- Test suite: `scripts/tests/generate-sentences.test.ts`
- Validation logic: `scripts/validate-sentences.ts`
- Pipeline integration: `scripts/run-pipeline.ts`
