# Incremental LLM Validation with Auto-Fix

**Date:** 2025-12-22
**Status:** Design Complete

## Overview

Each generation script validates its output immediately after processing each batch, attempts automatic fixes, and flags unresolvable issues for manual review. The system tracks generation progress, validation status, and manual review flags separately, enabling safe re-runs of the entire pipeline.

## Architecture

### Incremental Processing Model

Each generation script (2, 4) handles:
1. **Generation with progress tracking** - Resumes from last position
2. **Inline batch validation** - Validates immediately after each batch
3. **Auto-fix with LLM regeneration** - One attempt per batch failure
4. **Flag for manual review** - When auto-fix fails

### State Files

- `../Data/intermediate/intermediate-verbs.json` - Script 2 output (conjugations progress)
- `../Data/intermediate/intermediate-verbs-complete.json` - Script 4 output (sentences progress)
- `../Data/intermediate/validation-state.json` - Centralized validation metadata (NEW)
- `../Data/verbs.json` - Final output (script 5)

### Validation State Structure

**Verb-centric with component tracking:**

```typescript
interface ValidationState {
  lastRun: string; // ISO timestamp
  verbs: {
    [verbId: string]: {
      conjugations: ComponentValidationState;
      sentences: ComponentValidationState;
      metadata?: ComponentValidationState; // future extensibility
    };
  };
}

interface ComponentValidationState {
  hash: string; // SHA-256 of component data
  lastValidated: string; // ISO timestamp
  issues: Issue[];
  needsManualReview: boolean;
  fixAttempts: number;
  lastFixAttempt?: string; // ISO timestamp
  previousHash?: string; // for loop detection
}

interface Issue {
  type: 'conjugation' | 'sentence' | 'metadata';
  field: string; // e.g., "preteritoPerfeito.eu" or "sentenceTemplates.presente"
  severity: 'error';
  message: string; // Full LLM critique
}
```

## Enhanced Script Workflow

### Scripts 2 and 4 Execution Flow

```
1. Load existing progress (generation output)
2. Load validation state (centralized)
3. Identify incomplete items (no data OR has needsManualReview flag)
4. For each batch (5 items):
   a. Generate/regenerate the batch
   b. Update progress file (save generated data)
   c. Compute hashes for changed items
   d. Validate batch with LLM
   e. For each validation failure:
      - Collect issues
      - Attempt LLM regeneration (with validation feedback)
      - Recompute hash
      - If hash unchanged → mark needsManualReview
      - If hash changed → re-validate
      - If re-validation fails → mark needsManualReview
   f. Update validation state
   g. Continue to next batch
5. Report summary (generated, fixed, needs manual review)
```

**Key Benefits:**
- Scripts validate during execution, not after
- Scripts validate each batch before moving to the next
- Scripts skip completed verbs automatically
- `run-all.ts` can run safely multiple times

## Change Detection

### Hash Computation per Component

```typescript
// Script 2: Conjugations hash
function computeConjugationsHash(verb: IntermediateVerb): string {
  const hashInput = {
    infinitive: verb.infinitive,
    isIrregular: verb.isIrregular,
    isReflexive: verb.isReflexive,
    conjugations: verb.conjugations,
  };
  return crypto.createHash('sha256')
    .update(JSON.stringify(hashInput))
    .digest('hex');
}

// Script 4: Sentences hash
function computeSentencesHash(verb: IntermediateVerb): string {
  const hashInput = {
    infinitive: verb.infinitive,
    cefrLevel: verb.cefrLevel,
    isReflexive: verb.isReflexive,
    sentenceTemplates: verb.sentenceTemplates,
  };
  return crypto.createHash('sha256')
    .update(JSON.stringify(hashInput))
    .digest('hex');
}
```

### Determining What Needs Processing

Process a verb if:
1. **No data exists** (first run), OR
2. **Hash changed** (data was modified), OR
3. **needsManualReview flag is true** (previous run couldn't fix it)

```typescript
function needsProcessing(
  verb: IntermediateVerb,
  validationState: ValidationState,
  component: 'conjugations' | 'sentences'
): boolean {
  const componentData = verb[component];
  if (!componentData) return true; // No data yet

  const state = validationState.verbs[verb.infinitive]?.[component];
  if (!state) return true; // Never validated

  if (state.needsManualReview) return true; // Flagged for retry

  const currentHash = component === 'conjugations'
    ? computeConjugationsHash(verb)
    : computeSentencesHash(verb);

  return currentHash !== state.hash; // Data changed
}
```

## LLM Validation

### Gemini API Configuration

- **Model:** `gemini-2.0-flash-exp`
- **Temperature:** 0.1 (deterministic)
- **Response format:** JSON mode
- **Environment variable:** `GEMINI_API_KEY`
- **Retry:** 3 attempts with exponential backoff

### Validation Prompts

**For Conjugations:**
```typescript
const prompt = `You are an expert Brazilian Portuguese linguist validating verb conjugations.

Verb: ${verb.infinitive} (${verb.translation})
Irregular: ${verb.isIrregular}
Reflexive: ${verb.isReflexive}

CONJUGATIONS:
${JSON.stringify(verb.conjugations, null, 2)}

VALIDATION TASKS:
1. Verify each conjugation is grammatically correct
2. Check irregular forms match the isIrregular flag
3. Verify reflexive pronouns if isReflexive is true
4. Ensure consistency across all tenses

Return ONLY valid JSON:
{
  "issues": [
    {
      "type": "conjugation",
      "field": "tense.person",
      "severity": "error",
      "message": "Clear explanation"
    }
  ]
}

If no issues: {"issues": []}`;
```

**For Sentences:**
```typescript
const prompt = `You are an expert Brazilian Portuguese linguist validating sentence templates.

Verb: ${verb.infinitive} (${verb.translation})
CEFR Level: ${verb.cefrLevel}
Reflexive: ${verb.isReflexive}

SENTENCE TEMPLATES:
${JSON.stringify(verb.sentenceTemplates, null, 2)}

VALIDATION TASKS:
1. Grammar: sentences must be grammatically correct
2. Naturalness: must sound natural to native speakers
3. Context: must suit verb meaning and CEFR level
4. Pedagogy: must clearly demonstrate tense usage
5. Placeholder: must contain exactly one "____"

Return ONLY valid JSON:
{
  "issues": [
    {
      "type": "sentence",
      "field": "sentenceTemplates.tense",
      "severity": "error",
      "message": "Clear explanation"
    }
  ]
}

If no issues: {"issues": []}`;
```

### Batch Strategy

**One verb per validation request:**
- Reports errors most precisely
- Isolates issues easily
- Requires typically 0-5 requests per run with changed-only validation
- Batch size: 5 verbs per generation batch

## Auto-Fix System

### LLM Regeneration Strategy

Both conjugations and sentences use LLM regeneration when validation fails:
- **Conjugations** → Regenerate via Gemini with validation feedback
- **Sentences** → Regenerate via Gemini with validation feedback

### Auto-Fix Workflow

```typescript
async function validateAndFix(
  verb: IntermediateVerb,
  component: 'conjugations' | 'sentences',
  geminiClient: GeminiClient
): Promise<ComponentValidationState> {

  // 1. Validate
  const issues = await geminiClient.validate(verb, component);

  if (issues.length === 0) {
    return {
      hash: computeHash(verb, component),
      issues: [],
      needsManualReview: false,
      fixAttempts: 0,
      lastValidated: new Date().toISOString()
    };
  }

  // 2. Attempt fix
  console.log(`  ⚠️  Found ${issues.length} issues, attempting auto-fix...`);
  const previousHash = computeHash(verb, component);

  await geminiClient.regenerate(verb, component, issues);

  // 3. Check for loop
  const newHash = computeHash(verb, component);
  if (newHash === previousHash) {
    console.log(`  ⚠️  Fix produced identical output, needs manual review`);
    return {
      hash: newHash,
      issues,
      needsManualReview: true,
      previousHash,
      fixAttempts: 1,
      lastFixAttempt: new Date().toISOString(),
      lastValidated: new Date().toISOString()
    };
  }

  // 4. Re-validate
  const revalidatedIssues = await geminiClient.validate(verb, component);

  if (revalidatedIssues.length === 0) {
    console.log(`  ✓ Auto-fix successful!`);
    return {
      hash: newHash,
      issues: [],
      needsManualReview: false,
      previousHash,
      fixAttempts: 1,
      lastFixAttempt: new Date().toISOString(),
      lastValidated: new Date().toISOString()
    };
  }

  console.log(`  ⚠️  Auto-fix failed, needs manual review`);
  return {
    hash: newHash,
    issues: revalidatedIssues,
    needsManualReview: true,
    previousHash,
    fixAttempts: 1,
    lastFixAttempt: new Date().toISOString(),
    lastValidated: new Date().toISOString()
  };
}
```

### Regeneration Prompts

**Conjugation Regeneration:**
```typescript
const prompt = `You are an expert Brazilian Portuguese linguist. Regenerate correct conjugations for this verb.

Verb: ${verb.infinitive} (${verb.translation})
Irregular: ${verb.isIrregular}
Reflexive: ${verb.isReflexive}

PREVIOUS CONJUGATIONS (HAD ERRORS):
${JSON.stringify(verb.conjugations, null, 2)}

VALIDATION FEEDBACK:
${issues.map(i => `- [${i.field}] ${i.message}`).join('\n')}

Your task: Generate corrected conjugations that address ALL feedback above.

Return ONLY valid JSON with this structure:
{
  "presente": {"eu": "...", "voce_ele_ela": "...", "nos": "...", "voces_eles_elas": "..."},
  "preteritoPerfeito": {...},
  "preteritoImperfeito": {...},
  "futuroDoPresente": {...},
  "futuroDoPreterito": {...},
  "presenteDoSubjuntivo": {...},
  "preteritoImperfeitoDoSubjuntivo": {...},
  "futuroDoSubjuntivo": {...},
  "imperativo": {...},
  "gerundioParticipio": {...}
}`;
```

**Sentence Regeneration:**
```typescript
const prompt = `You are an expert Brazilian Portuguese linguist. Generate corrected sentence templates.

Verb: ${verb.infinitive} (${verb.translation})
CEFR Level: ${verb.cefrLevel}
Reflexive: ${verb.isReflexive}

PREVIOUS SENTENCES (HAD ERRORS):
${JSON.stringify(verb.sentenceTemplates, null, 2)}

VALIDATION FEEDBACK:
${issues.map(i => `- [${i.field}] ${i.message}`).join('\n')}

Your task: Generate corrected sentence templates that address ALL feedback above.

Requirements:
- Use "____" (4 underscores) as placeholder for conjugation
- Sentences must work with any grammatical person
- 5-10 words per sentence
- Natural, contextually appropriate for CEFR ${verb.cefrLevel}
- For reflexive verbs, placeholder includes reflexive pronoun

Return ONLY valid JSON:
{
  "presente": "sentence with ____",
  "preteritoPerfeito": "sentence with ____",
  "preteritoImperfeito": "sentence with ____",
  "futuroDoPresente": "sentence with ____",
  "futuroDoPreterito": "sentence with ____",
  "presenteDoSubjuntivo": "sentence with ____",
  "preteritoImperfeitoDoSubjuntivo": "sentence with ____",
  "futuroDoSubjuntivo": "sentence with ____",
  "imperativo": "sentence with ____",
  "gerundioParticipio": "sentence with ____"
}`;
```

### Limits and Loop Prevention

**Attempt limits:**
- Scripts 2 & 4: Exactly 1 auto-fix attempt per verb per batch
- Script 7: User-controlled (interactive)

**Loop detection:**
```typescript
if (newHash === previousHash) {
  // Generated same output again, stuck in loop
  verb.needsManualReview = true;
  console.log(`  ⚠️  Fix produced identical output, needs manual review`);
}
```

## Script Modifications

### Script 2: parse-verb-data.ts

**Add after conjugation parsing:**
```typescript
// After parsing each batch of 5 verbs:
1. Save progress to intermediate-verbs.json
2. Load validation state
3. For each verb in batch:
   - Compute conjugations hash
   - Compare with validation state
   - If changed/new/needsManualReview:
     * Validate with Gemini
     * If issues found: regenerate → re-validate → flag if still failing
   - Update validation state conjugations component
4. Save validation state
5. Continue to next batch
```

### Script 4: generate-sentences.ts

**Modify existing batch loop (lines 80-154):**
```typescript
// After generating sentences for batch:
1. Save progress (already does this at line 152)
2. Load validation state
3. For each verb in batch:
   - Compute sentences hash
   - Compare with validation state
   - If changed/new/needsManualReview:
     * Validate with Gemini
     * If issues found: regenerate → re-validate → flag if still failing
   - Update validation state sentences component
4. Save validation state
5. Continue to next batch
```

### Script 6: validate-verbs.ts

**Simplify to structural validation only:**

Keep only:
- Verb count check
- CEFR distribution check
- Field presence check (conjugations, sentences exist)
- Placeholder check (contains "____")
- Data type checks (booleans, strings)

**Add manual review flag check:**
```typescript
// After structural validation:
const validationState = loadValidationState();
const manualReviewNeeded = [];

for (const verb of data.verbs) {
  const state = validationState.verbs[verb.infinitive];
  if (state?.conjugations?.needsManualReview) {
    manualReviewNeeded.push({
      verb: verb.infinitive,
      component: 'conjugations',
      issues: state.conjugations.issues
    });
  }
  if (state?.sentences?.needsManualReview) {
    manualReviewNeeded.push({
      verb: verb.infinitive,
      component: 'sentences',
      issues: state.sentences.issues
    });
  }
}

if (manualReviewNeeded.length > 0) {
  console.log(`\n⚠️  ${manualReviewNeeded.length} items need manual review`);
  console.log(`Run './scripts/7-repair-verbs.ts' to fix manually.`);
  process.exit(1);
}
```

### Script 7: repair-verbs.ts (NEW)

Interactive tool for verbs with `needsManualReview: true`.

**Workflow:**
1. Load validation state
2. Find verbs with `needsManualReview: true`
3. For each verb:
   - Display verb info, issues, current data
   - Present options:
     1. Retry LLM fix (Gemini with validation feedback)
     2. Skip this verb (leave flagged)
     3. Edit manually (open in editor)
   - Execute chosen action
   - Re-validate if option 1 or 3
   - Update validation state

**Command-line usage:**
```bash
./scripts/7-repair-verbs.ts              # Interactive mode, all flagged verbs
./scripts/7-repair-verbs.ts falar comer  # Target specific verbs
./scripts/7-repair-verbs.ts --batch      # Auto-retry all (option 1)
```

## Console Output

### Enhanced Script Output (Scripts 2 & 4)

```
💬 Stage 4: Generating sentence templates...

Loaded existing progress with 95 verbs
Found 5 verbs needing processing (90 already complete, 5 new/changed)

Batch 1/1 (5 verbs):
  Generating sentences for: falar, comer, ter, fazer, ir...
  ✓ Generated 5 sentence templates

  Validating batch with Gemini...
  ✓ falar - no issues
  ✓ comer - no issues
  ⚠️  ter - 1 issue found
    → Attempting auto-fix (sentences)...
    → Re-validating... ✓ Fixed!
  ⚠️  fazer - 2 issues found
    → Attempting auto-fix (sentences)...
    → Re-validating... ✗ Still failing
    → Marked for manual review
  ✓ ir - no issues

  Batch Summary:
    • 5 verbs processed
    • 2 had issues
    • 1 auto-fixed
    • 1 needs manual review

✅ Stage 4 complete

Summary:
  • 95 verbs total (90 previously complete + 5 processed)
  • 1 verb needs manual review: fazer
```

### Simplified Script 6 Output

```
✅ Stage 6: Validating verbs...

✓ Verb count: 100
✓ CEFR Distribution: [existing output]
✓ All verbs have complete conjugations and templates

Checking validation state...
⚠️  1 item needs manual review:
  fazer (sentences):
    - [sentenceTemplates.futuroDoSubjuntivo] Sentence is too complex for A1 level

==================================================
❌ VALIDATION FAILED

Run './scripts/7-repair-verbs.ts' to fix manually.
==================================================
```

### Script 7 Output Example

```
🔧 Stage 7: Manual Verb Repair...

Found 1 verb needing manual review

━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
Verb: fazer (to do/make) - A1 level

Component: sentences
Issues (2):
  - [sentenceTemplates.futuroDoSubjuntivo]
    Sentence is too complex for A1 level (uses subordinate clause)
  - [sentenceTemplates.presenteDoSubjuntivo]
    Unnatural phrasing for this context

Current sentences:
  futuroDoSubjuntivo: "Quando eu ____ o trabalho, vou descansar."
  presenteDoSubjuntivo: "É importante que eu ____ isso agora."

Options:
  1. Retry LLM fix (Gemini with validation feedback)
  2. Skip this verb (leave flagged)
  3. Edit manually (opens in $EDITOR)

Choice [1-3]: _
```

## Error Handling

### Gemini API Errors

```typescript
try {
  const issues = await geminiClient.validate(verb, component);
} catch (error) {
  if (error.status === 429) {
    console.log(`  ⚠️  Rate limit hit, retrying with backoff...`);
    // Exponential backoff with jitter
  } else if (error.message.includes('JSON')) {
    console.log(`  ⚠️  Malformed response, retrying...`);
    // Retry up to 3 times
  } else {
    console.log(`  ⚠️  Validation failed: ${error.message}`);
    // Mark as needsManualReview, don't crash the script
  }
}
```

### Validation State Corruption

```typescript
try {
  const state = readJSON('validation-state.json');
} catch (error) {
  console.log('⚠️  Validation state corrupted, starting fresh');
  const state = { lastRun: new Date().toISOString(), verbs: {} };
}
```

### Edge Cases

1. **First run (no validation state)** → Create fresh state, validate all verbs
2. **No verbs need processing** → Skip validation entirely, fast-path exit
3. **API key missing** → Clear error message, exit before processing
4. **Validation state out of sync** → Trust current data hashes, re-validate on mismatch
5. **Loop detection false positive** → `previousHash` prevents infinite retries

## Implementation Files

### New Files

1. **`scripts/lib/gemini-client.ts`** - Gemini API wrapper
   - `validate(verb, component)` - Returns issues array
   - `regenerate(verb, component, issues)` - Returns updated data
   - JSON mode, temperature 0.1, retry logic

2. **`scripts/lib/validation-state.ts`** - State management utilities
   - `loadValidationState()` - Load with corruption handling
   - `saveValidationState(state)` - Atomic write
   - `computeConjugationsHash(verb)` - SHA-256 hash
   - `computeSentencesHash(verb)` - SHA-256 hash
   - `needsProcessing(verb, state, component)` - Change detection

3. **`scripts/7-repair-verbs.ts`** - Interactive repair tool
   - List verbs with `needsManualReview: true`
   - Options: retry LLM fix, skip, manual edit
   - Re-validate after repairs

### Modified Files

1. **`scripts/2-parse-verb-data.ts`** - Add validation after parsing batches
2. **`scripts/4-generate-sentences.ts`** - Add validation after generation batches
3. **`scripts/6-validate-verbs.ts`** - Simplify to structural only + check manual review flags
4. **`scripts/lib/types.ts`** - Add `ValidationState` and `ComponentValidationState` interfaces

### Data Files

- **`../Data/intermediate/validation-state.json`** - NEW, add to `.gitignore`

## Environment Variables

- `GEMINI_API_KEY` - Required for LLM validation (add to `.env`)
- `ANTHROPIC_API_KEY` - Already required

## Performance and Cost

### Optimization Strategies

- **Caching:** Validation state persists across runs
- **Changed-only:** Typically 0-5 verbs per run (after first run)
- **Batch size:** 5 verbs per generation batch
- **One-verb validation:** Precise errors, manageable with changed-only

### Cost Estimates

**Gemini Flash pricing:**
- ~1000 tokens per validation request
- ~1500 tokens per regeneration request
- Full validation (100 verbs): 100 × ~$0.0001 = ~$0.01
- Full validation + regeneration (20% failure rate): 100 × $0.0001 + 20 × $0.00015 = ~$0.013
- Incremental runs (0-5 verbs): negligible

## Implementation Order

1. Add `ValidationState` interfaces to `types.ts`
2. Implement `validation-state.ts` utilities
3. Implement `gemini-client.ts` wrapper
4. Enhance script 2 with inline validation
5. Enhance script 4 with inline validation
6. Simplify script 6 to structural only
7. Implement script 7 interactive repair tool
8. Test with sample verbs
9. Update `.gitignore` and README

## Summary

This incremental validation design:
- **Validates immediately** after each generation batch
- **Auto-fixes** validation failures with LLM regeneration
- **Flags** unresolvable issues for manual review
- **Tracks state** across runs for safe re-execution
- **Maintains separation** between generation (scripts 2, 4) and validation metadata (centralized state)
- **Simplifies script 6** to structural checks only
- **Provides script 7** for interactive manual repair
