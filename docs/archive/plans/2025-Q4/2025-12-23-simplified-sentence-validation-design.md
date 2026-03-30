# Simplified Sentence Validation Design

**Date:** 2025-12-23
**Status:** Approved

## Problem

The current sentence generation validation flow has three issues:
- Initial generation prompts lack CEFR-specific guidance, causing validation failures
- Fix attempts regenerate all 10 sentences, sometimes breaking correct ones
- The system has no mechanism to preserve validated sentences

## Solution Overview

Three key improvements enhance the validation process:

1. **Enhanced initial generation prompt** - Add CEFR-specific guidance and template rules to improve quality from the start
2. **Smart merge logic** - After fix attempts, compare initial and fixed validation results per-tense and keep the better version of each sentence
3. **Minimal API overhead** - Adds only 1 validation call per fix attempt

## Architecture

### Flow

```
1. Generate sentences (with enhanced prompt)
2. Validate initial sentences
3. If issues found:
   a. Store initial validation results
   b. Fix attempt (regenerate all 10 sentences)
   c. Validate fixed sentences (1 API call)
   d. Merge best per-tense from initial/fixed
   e. If merged result has zero issues → success
   f. If merged result still has issues → flag for manual review
```

### Key Changes

**Current flow:**
- Initial validation → Fix → Re-validate entire result

**New flow:**
- Initial validation → Fix → Validate fix → Merge best per-tense

**API call impact:**
- Current: 2 validation calls per fix (initial, re-validate)
- New: 2 validation calls per fix (initial, validate fixed)
- Net result: Same call count, better outcomes

## Implementation Details

### 1. Enhanced Initial Generation Prompt

**Location:** `scripts/4-generate-sentences.ts` lines 238-255

**Add to prompt:**
```
Requirements:
- Use "____" (4 underscores) as placeholder for conjugation
- Sentences must work with any grammatical person (eu, você/ele/ela, nós, vocês/eles/elas)
- DO NOT include explicit subject pronouns like "Eu", "Ele", "Nós" in templates
- 5-10 words per sentence
- Natural, contextually appropriate
- For reflexive verbs, the placeholder includes the reflexive pronoun

CEFR Level Guidelines:
${getCefrGuidance(verb.cefrLevel)}

Examples of CORRECT templates:
✓ "____ muito feliz hoje."
✓ "Ontem ____ ao mercado."
✓ "____ de mais tempo."

Examples of INCORRECT templates:
✗ "Eu ____ feliz." (has explicit subject)
✗ "____ ____ duas vezes." (multiple blanks)
```

**CEFR Guidance Function:**
```typescript
function getCefrGuidance(level: string): string {
  const guidance: Record<string, string> = {
    'A1': 'A1: Use simple daily contexts (eating, sleeping, basic emotions). Use common vocabulary only. Avoid complex grammar.',
    'A2': 'A2: Familiar contexts (work, family, shopping). Simple conditionals OK. Varied vocabulary.',
    'B1': 'B1: Complex contexts OK (opinions, experiences). Can use subjunctive. Sophisticated vocabulary.',
    'B2': 'B2: Abstract concepts, detailed arguments, nuanced opinions. Complex grammar structures expected. Advanced vocabulary.',
    'C1': 'C1: Sophisticated expression, subtle meanings, implicit ideas. Flexible language use. Wide range of idiomatic expressions.',
    'C2': 'C2: Mastery level. Complex texts, precise distinctions, stylistic nuance. Native-like proficiency expected.'
  };

  return guidance[level] || '';
}
```

### 2. Merge Logic Implementation

**New helper function in `scripts/4-generate-sentences.ts`:**

```typescript
function mergeBestSentences(
  initialSentences: Record<string, string>,
  fixedSentences: Record<string, string>,
  initialIssues: Issue[],
  fixedIssues: Issue[]
): Record<string, string> {
  const TENSES = [
    'presente', 'preteritoPerfeito', 'preteritoImperfeito',
    'futuroDoPresente', 'futuroDoPreterito', 'presenteDoSubjuntivo',
    'preteritoImperfeitoDoSubjuntivo', 'futuroDoSubjuntivo',
    'imperativo', 'gerundioParticipio'
  ];

  const merged: Record<string, string> = {};

  for (const tense of TENSES) {
    const initialTenseIssues = initialIssues.filter(i =>
      i.field.includes(tense)
    );
    const fixedTenseIssues = fixedIssues.filter(i =>
      i.field.includes(tense)
    );

    // Compare: fewer errors wins
    const initialErrorCount = initialTenseIssues.filter(i => i.severity === 'error').length;
    const fixedErrorCount = fixedTenseIssues.filter(i => i.severity === 'error').length;

    if (fixedErrorCount < initialErrorCount) {
      merged[tense] = fixedSentences[tense];
    } else if (fixedErrorCount > initialErrorCount) {
      merged[tense] = initialSentences[tense];
    } else {
      // Tied on errors, compare total issue count
      if (fixedTenseIssues.length <= initialTenseIssues.length) {
        merged[tense] = fixedSentences[tense];
      } else {
        merged[tense] = initialSentences[tense];
      }
    }
  }

  return merged;
}
```

### 3. Final Issues Calculation

**Helper function to determine remaining issues after merge:**

```typescript
function getFinalIssuesAfterMerge(
  mergedTemplates: Record<string, string>,
  initialSentences: Record<string, string>,
  fixedSentences: Record<string, string>,
  initialIssues: Issue[],
  fixedIssues: Issue[]
): Issue[] {
  const finalIssues: Issue[] = [];

  for (const [tense, sentence] of Object.entries(mergedTemplates)) {
    // Which version did we pick?
    if (sentence === fixedSentences[tense]) {
      // We picked fixed version, use its issues
      finalIssues.push(...fixedIssues.filter(i => i.field.includes(tense)));
    } else {
      // We picked initial version, use its issues
      finalIssues.push(...initialIssues.filter(i => i.field.includes(tense)));
    }
  }

  return finalIssues;
}
```

### 4. Updated validateAndFixSentences Function

**Modified flow in `scripts/4-generate-sentences.ts` lines 72-185:**

```typescript
async function validateAndFixSentences(
  verb: IntermediateVerb,
  validationClient: ClaudeValidationClient
): Promise<ComponentValidationState> {
  // 1. Validate initial
  const initialIssues = await validationClient.validateSentences(verb);

  if (initialIssues.length === 0) {
    return {
      hash: computeSentencesHash(verb),
      issues: [],
      needsManualReview: false,
      fixAttempts: 0,
      lastValidated: new Date().toISOString(),
    };
  }

  // 2. Log issues and store initial state
  console.log(`  ⚠️  Found ${initialIssues.length} issues:`);
  for (const issue of initialIssues.slice(0, 2)) {
    const icon = issue.severity === 'error' ? '❌' : '⚠️';
    console.log(
      `     ${icon} [${issue.field}] ${issue.message.substring(0, 80)}${
        issue.message.length > 80 ? '...' : ''
      }`
    );
  }
  if (initialIssues.length > 2) {
    console.log(`     ... and ${initialIssues.length - 2} more`);
  }

  console.log(`  → Attempting auto-fix...`);
  const initialSentences = { ...verb.sentenceTemplates };
  const previousHash = computeSentencesHash(verb);

  // 3. Attempt fix
  try {
    await validationClient.regenerateSentences(verb, initialIssues);
  } catch (error) {
    console.log(
      `  ⚠️  Auto-fix failed: ${
        error instanceof Error ? error.message : String(error)
      }`
    );
    return {
      hash: previousHash,
      issues: initialIssues,
      needsManualReview: true,
      previousHash,
      fixAttempts: 1,
      lastFixAttempt: new Date().toISOString(),
      lastValidated: new Date().toISOString(),
    };
  }

  // 4. Validate fixed version
  const fixedIssues = await validationClient.validateSentences(verb);
  const fixedSentences = { ...verb.sentenceTemplates };

  // 5. Merge best per-tense
  const mergedTemplates = mergeBestSentences(
    initialSentences,
    fixedSentences,
    initialIssues,
    fixedIssues
  );

  verb.sentenceTemplates = mergedTemplates;
  const newHash = computeSentencesHash(verb);

  // 6. Determine final issues from merge
  const finalIssues = getFinalIssuesAfterMerge(
    mergedTemplates,
    initialSentences,
    fixedSentences,
    initialIssues,
    fixedIssues
  );

  if (finalIssues.length === 0) {
    console.log(`  ✓ Auto-fix successful!`);
    return {
      hash: newHash,
      issues: [],
      needsManualReview: false,
      previousHash,
      fixAttempts: 1,
      lastFixAttempt: new Date().toISOString(),
      lastValidated: new Date().toISOString(),
    };
  }

  console.log(`  ⚠️  Auto-fix partial, needs manual review`);
  console.log(`  ⚠️  ${finalIssues.length} issues remain after merge`);

  return {
    hash: newHash,
    issues: finalIssues,
    needsManualReview: true,
    previousHash,
    fixAttempts: 1,
    lastFixAttempt: new Date().toISOString(),
    lastValidated: new Date().toISOString(),
  };
}
```

## Validation Prompts

**No changes to:**
- `validateSentences()` prompt (lines 166-232) - Detailed validation methodology remains unchanged
- `regenerateSentences()` prompt (lines 305-390) - Detailed fix instructions remain unchanged

The existing prompts work well and require no modifications.

## Expected Outcomes

1. **Fewer verbs require fixes** - Better initial prompts generate higher quality sentences
2. **Fixes preserve correct work** - Merge logic prevents regressions
3. **Higher success rates** - Per-tense comparison provides value even for partial fixes
4. **No API cost increase** - Validation still uses 2 calls per fix attempt

## Files Modified

1. `scripts/4-generate-sentences.ts` - Add CEFR guidance, merge logic, update validateAndFixSentences
2. `scripts/lib/claude-validation-client.ts` - No changes; validation/fix prompts remain unchanged

## Testing Strategy

1. Run on small batch of verbs (5-10) with known issues
2. Verify merge logic preserves correct sentences
3. Check that CEFR guidance produces appropriate complexity
4. Compare success rate before and after changes
