# Warning Handling Design

**Date:** 2025-12-26
**Purpose:** Enable Sonnet-based warning fixes with one-time cleanup script

## Problem

The pipeline currently has 142 warnings (mostly "sentence too short") that are ignored. Opus validation only handles errors. We want to:
- Fix existing warnings once with Sonnet (cost-effective)
- Keep Opus focused on critical errors (quality-focused)

## Architecture

### Two-Tier Validation System

**Tier 1: Errors (Opus)** - Current behavior, no changes
- Critical quality issues
- Uses Claude Opus 4.5
- Already implemented in `opus-validate-and-fix.ts`

**Tier 2: Warnings (Sonnet)** - New one-time script
- Non-critical quality issues (length, complexity, etc.)
- Uses Claude Sonnet 4.5 (10x cheaper than Opus)
- New script: `fix-existing-warnings.ts`

### Key Principle

The pipeline stays unchanged. This is a one-time cleanup for the existing 142 warnings, not a permanent pipeline addition.

## Implementation

### 1. ClaudeValidationClient Extension

**Current behavior:**
- Uses Opus exclusively
- Methods: `validateSentences()`, `regenerateSentencesToSourceFiles()`

**Extension:**
```typescript
constructor(apiKey: string, debug: boolean, model: 'opus' | 'sonnet' = 'opus')
```

**Model mapping:**
- `'opus'` → `'claude-opus-4-5-20251101'`
- `'sonnet'` → `'claude-sonnet-4-5-20250929'`

**Improved Sonnet prompt:**
When regenerating with Sonnet, add explicit constraint emphasis:

```
CRITICAL CONSTRAINTS (you violated these before):
- Minimum 5 words, ideal 5-20 words
- Must be natural and conversational
- Must demonstrate the verb form clearly
- Avoid overly simple constructions like "Eu sou feliz" (only 3 words!)

Previous attempt was rejected for: [specific warning message]
```

This addresses the root cause: Sonnet ignored length constraints in the initial generation.

### 2. One-Time Script: fix-existing-warnings.ts

**Workflow:**

1. **Load and identify**
   - Load `intermediate-verbs-complete.json`
   - Run `validateSentences()` structural validation
   - Extract verbs with warnings (filter `severity === 'warning'`)
   - Show count and preview

2. **Process each verb**
   - Create Sonnet client: `new ClaudeValidationClient(apiKey, debug, 'sonnet')`
   - For each verb with warnings:
     - Get specific warning issues
     - Call `regenerateSentencesToSourceFiles(verb, warnings)`
     - Rate limit: 1 second between requests
     - Log progress

3. **Re-integrate and validate**
   - Call `integrateSentences()` to sync fixes
   - Run `validateSentences()` for final report
   - Show before/after stats

**CLI flags:**
- `--dry-run` → preview what would be fixed without making changes

**Output format:**
```
🔍 Warning Fix (Sonnet)

📖 Loaded 150 verbs
🔎 Running validation...
   Found 55 verbs with 142 warnings

🤖 Fixing warnings with Claude Sonnet...

[1/55] estar...
  ⚠️  Found 5 warnings
     - [presente] Sentence too short (4 words)
     - [preteritoPerfeito] Sentence too short (4 words)
     ... and 3 more
  🔧 Regenerating with improved prompt...
  ✅ Fixed and wrote 5 sentences to source files

...

📊 SUMMARY
Total verbs processed: 55
Total warnings fixed: 142
Failed: 0
```

### 3. Error Handling

**API failures:**
- Single verb fails → log error, continue with others
- Track failed verbs, report at end
- Don't fail entire script

**Partial fixes:**
- Verb has 3 warnings, Sonnet fixes 2 → count as success
- Final validation shows improvement

**No warnings:**
- Script detects 0 warnings → exit early
- "✅ No warnings found, nothing to fix"

**No conflicts:**
- This script: verbs with warnings only
- Opus script: verbs with errors only
- No overlap possible

**Rate limiting:**
- 1 second between API calls
- Prevents rate limit errors
- ~55 verbs = ~1 minute runtime

## Files

**To modify:**
- `scripts/lib/claude-validation-client.ts` - Add model parameter

**To create:**
- `scripts/fix-existing-warnings.ts` - One-time cleanup script

**Unchanged:**
- `scripts/opus-validate-and-fix.ts` - Stays error-focused
- `scripts/run-dataset-pipeline.ts` - No changes needed

## Cost Analysis

**Current state:**
- 55 verbs with 142 warnings
- Average ~2.5 warnings per verb

**Sonnet costs (estimated):**
- ~55 API calls (one per verb)
- Sonnet: ~$3 per million tokens
- Estimated total: <$0.50 for one-time fix

**Opus equivalent:**
- Opus: ~$15 per million tokens
- Would cost ~$2.50 for same work

**Savings:** ~80% cost reduction vs Opus

## Future Considerations

**If Sonnet quality is poor:**
- Could upgrade to Opus for warnings (simple model parameter change)
- Keep as one-time script, not in pipeline

**If we want warnings in pipeline:**
- Add `--fix-warnings` flag to `opus-validate-and-fix.ts`
- Use Sonnet tier for warnings during regular runs

**Root cause fix:**
- Improve initial Sonnet generation prompt in `generate-sentences.ts`
- Add explicit length constraints to prevent warnings
- Separate effort, not part of this design
