# Deterministic Blank Replacement Implementation Plan

> **For Claude:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan task-by-task.

**Goal:** Eliminate LLM blank placement errors by having LLMs generate complete sentences and using TypeScript to deterministically replace the target verb with `____`.

**Architecture:** Two-step process: (1) LLM generates complete sentence with verb spelled out, (2) TypeScript finds verb and replaces with blank, validates placement.

**Tech Stack:** TypeScript, Node.js 24.11.0, string manipulation, regex, validation functions

---

## Task 1: Create Blank Replacement Module

**Files:**
- Create: `scripts/lib/blank-replacement.ts`

**Step 1: Write interface definitions**

```typescript
export interface BlankMetadata {
  verbPosition: number;        // 1-indexed position
  wordCount: number;            // Total words in sentence
  triggerWord: string | null;   // Detected trigger (quando, se, etc.)
  clausePosition: 'dependent' | 'main' | 'unknown';
}

export interface BlankReplacementResult {
  template: string;
  metadata: BlankMetadata;
}

export class ValidationError extends Error {
  constructor(message: string) {
    super(message);
    this.name = 'ValidationError';
  }
}
```

**Step 2: Commit interfaces**

```bash
git add scripts/lib/blank-replacement.ts
git commit -m "feat(blanking): add TypeScript interfaces for blank replacement"
```

---

## Task 2: Implement Verb Finding and Replacement

**Files:**
- Modify: `scripts/lib/blank-replacement.ts`

**Step 1: Write failing test**

Create: `scripts/lib/blank-replacement.test.ts`

```typescript
import { describe, test, expect } from '@jest/globals';
import { extractAndReplaceVerb, ValidationError } from './blank-replacement.js';

describe('extractAndReplaceVerb', () => {
  test('replaces verb with blank', () => {
    const result = extractAndReplaceVerb(
      'Quando você fizer isso, me avise.',
      'fizer'
    );

    expect(result.template).toBe('Quando você ____ isso, me avise.');
    expect(result.metadata.verbPosition).toBe(3);
    expect(result.metadata.wordCount).toBe(6);
  });

  test('preserves punctuation after verb', () => {
    const result = extractAndReplaceVerb(
      'Avise quando você fizer, por favor.',
      'fizer'
    );

    expect(result.template).toBe('Avise quando você ____, por favor.');
  });

  test('is case insensitive', () => {
    const result = extractAndReplaceVerb(
      'Fizer o trabalho amanhã.',
      'fizer'
    );

    expect(result.template).toBe('____ o trabalho amanhã.');
  });

  test('throws error when verb not found', () => {
    expect(() => {
      extractAndReplaceVerb(
        'Eu vou fazer o trabalho.',
        'fizer'
      );
    }).toThrow('missing target verb form');
  });
});
```

**Step 2: Run test to verify failure**

Run: `cd scripts && npm test -- blank-replacement.test.ts`
Expected: FAIL with "Cannot find module"

**Step 3: Implement verb replacement**

Add to `scripts/lib/blank-replacement.ts`:

```typescript
/**
 * Extract verb form and replace with blank
 * Core function used by ALL sentence generation paths
 */
export function extractAndReplaceVerb(
  sentence: string,
  targetForm: string,
  context?: {
    triggerWord?: string;
  }
): BlankReplacementResult {

  // Step 1: Tokenize sentence
  const words = sentence.split(/\s+/);

  // Step 2: Find target verb form (case-insensitive, punctuation-tolerant)
  const verbIndex = words.findIndex(word => {
    const cleaned = word.toLowerCase().replace(/[,.:;!?¿¡]/g, '');
    return cleaned === targetForm.toLowerCase();
  });

  if (verbIndex === -1) {
    throw new Error(
      `Generated sentence missing target verb form: "${targetForm}"\n` +
      `Sentence: ${sentence}\n` +
      `This usually means the LLM didn't follow instructions.`
    );
  }

  // Step 3: Replace verb with blank (preserve punctuation)
  const originalWord = words[verbIndex];
  const punctuation = originalWord.match(/[,.:;!?¿¡]+$/)?.[0] || '';
  words[verbIndex] = '____' + punctuation;

  const template = words.join(' ');

  // Step 4: Extract metadata
  const metadata: BlankMetadata = {
    verbPosition: verbIndex + 1,  // 1-indexed
    wordCount: words.length,
    triggerWord: context?.triggerWord || detectTriggerWord(sentence),
    clausePosition: analyzeClausePlacement(
      sentence,
      verbIndex,
      context?.triggerWord
    )
  };

  return { template, metadata };
}

/**
 * Detect trigger word in sentence
 */
function detectTriggerWord(sentence: string): string | null {
  const lowerSentence = sentence.toLowerCase();

  const triggers = [
    'assim que', 'logo que', 'depois que',  // Multi-word first
    'mesmo que', 'ainda que', 'embora',
    'para que', 'a fim de que',
    'antes que', 'até que', 'sem que',
    'tomara que', 'caso',
    'quando', 'se', 'talvez', 'oxalá', 'quem dera'
  ];

  // Sort by length (longest first) to match multi-word triggers first
  const sortedTriggers = triggers.sort((a, b) => b.length - a.length);

  for (const trigger of sortedTriggers) {
    if (lowerSentence.includes(trigger)) {
      return trigger;
    }
  }

  return null;
}

/**
 * Analyze which clause contains the verb
 */
function analyzeClausePlacement(
  sentence: string,
  verbIndex: number,
  triggerWord: string | null | undefined
): 'dependent' | 'main' | 'unknown' {

  if (!triggerWord) {
    return 'unknown';
  }

  const lowerSentence = sentence.toLowerCase();
  const triggerIndex = lowerSentence.indexOf(triggerWord);

  if (triggerIndex === -1) {
    return 'unknown';
  }

  // Find verb position in original sentence (approximate)
  const words = sentence.split(/\s+/);
  let charPosition = 0;
  for (let i = 0; i < verbIndex; i++) {
    charPosition += words[i].length + 1;  // +1 for space
  }

  // Verb after trigger = dependent clause
  if (charPosition > triggerIndex + triggerWord.length) {
    return 'dependent';
  }

  // Verb before trigger = main clause
  return 'main';
}
```

**Step 4: Run test to verify pass**

Run: `cd scripts && npm test -- blank-replacement.test.ts`
Expected: All tests PASS

**Step 5: Commit replacement implementation**

```bash
git add scripts/lib/blank-replacement.ts scripts/lib/blank-replacement.test.ts
git commit -m "feat(blanking): implement deterministic verb extraction and replacement"
```

---

## Task 3: Implement Validation Function

**Files:**
- Modify: `scripts/lib/blank-replacement.ts`

**Step 1: Write failing test**

Add to `scripts/lib/blank-replacement.test.ts`:

```typescript
import { validateVerbPlacement } from './blank-replacement.js';

describe('validateVerbPlacement', () => {
  test('accepts valid sentence', () => {
    expect(() => {
      validateVerbPlacement(
        'Quando você ____ isso, me avise por favor.',
        {
          verbPosition: 3,
          wordCount: 7,
          triggerWord: 'quando',
          clausePosition: 'dependent'
        },
        {
          minWordCount: 7,
          requireDependentClause: true
        }
      );
    }).not.toThrow();
  });

  test('rejects too short', () => {
    expect(() => {
      validateVerbPlacement(
        'Quando você ____.',
        {
          verbPosition: 3,
          wordCount: 3,
          triggerWord: 'quando',
          clausePosition: 'dependent'
        },
        { minWordCount: 7 }
      );
    }).toThrow(ValidationError);
  });

  test('rejects wrong clause', () => {
    expect(() => {
      validateVerbPlacement(
        'Você ____ quando chegar.',
        {
          verbPosition: 2,
          wordCount: 5,
          triggerWord: 'quando',
          clausePosition: 'main'
        },
        { requireDependentClause: true }
      );
    }).toThrow(ValidationError);
  });
});
```

**Step 2: Run test to verify failure**

Run: `cd scripts && npm test -- blank-replacement.test.ts`
Expected: FAIL - function not found

**Step 3: Implement validation**

Add to `scripts/lib/blank-replacement.ts`:

```typescript
/**
 * Validate verb placement meets requirements
 * Throws ValidationError on failure (triggers retry)
 */
export function validateVerbPlacement(
  template: string,
  metadata: BlankMetadata,
  config?: {
    minWordCount?: number;
    requireDependentClause?: boolean;
    verbPlacement?: { early: number; late: number };
  }
): void {

  const errors: string[] = [];

  // 1. Universal minimum length
  const minWords = config?.minWordCount || 7;
  if (metadata.wordCount < minWords) {
    errors.push(
      `Sentence too short: ${metadata.wordCount} words (minimum ${minWords})`
    );
  }

  // 2. Clause placement (for subjunctive/conditional)
  if (config?.requireDependentClause && metadata.triggerWord) {
    if (metadata.clausePosition !== 'dependent') {
      errors.push(
        `Verb not in dependent clause introduced by "${metadata.triggerWord}"\n` +
        `Template: ${template}`
      );
    }
  }

  // 3. Position distribution (allow some variance)
  if (config?.verbPlacement) {
    const isEarly = metadata.verbPosition <= 3;
    const targetLate = config.verbPlacement.late;

    // If this tense should have 60%+ late placement,
    // randomly reject early placements to maintain distribution
    if (targetLate > 0.6 && isEarly && Math.random() > 0.4) {
      errors.push(
        `Verb placement too early for this tense (position ${metadata.verbPosition})\n` +
        `This tense prefers late placement (${targetLate * 100}%)`
      );
    }
  }

  if (errors.length > 0) {
    throw new ValidationError(errors.join('\n'));
  }
}
```

**Step 4: Run test to verify pass**

Run: `cd scripts && npm test -- blank-replacement.test.ts`
Expected: All tests PASS

**Step 5: Commit validation implementation**

```bash
git add scripts/lib/blank-replacement.ts scripts/lib/blank-replacement.test.ts
git commit -m "feat(blanking): add validation for verb placement and sentence quality"
```

---

## Task 4: Update Prompt Builder to Remove Blank Instructions

**Files:**
- Modify: `scripts/lib/prompt-builder.ts`

**Step 1: Read current prompt builder**

Run: `cat scripts/lib/prompt-builder.ts | head -50`
Expected: Shows current prompt generation logic

**Step 2: Identify blank-related instructions**

Search for any mentions of `____` or "blank" in prompts.

Run: `grep -n "____" scripts/lib/prompt-builder.ts`
Expected: Shows line numbers with blank references

**Step 3: Update buildLocalPrompt to remove blank instructions**

Modify the prompt to ask for complete sentences:

```typescript
export function buildLocalPrompt(
  representativeForms: FormWithLemma[],
  formsForPrompt: FormData[],
  corpusConfig?: TenseConfig,
  currentStats?: UsageStats
): { prompt: string; systemPrompt: string } {

  const targetForm = formsForPrompt[0].form;
  const lemma = formsForPrompt[0].lemma;

  const prompt = `Generate exactly ONE natural Brazilian Portuguese sentence using the verb form [${targetForm}] from the lemma "${lemma}".

CRITICAL INSTRUCTIONS:
- The verb form [${targetForm}] MUST appear exactly once in the sentence
- Generate a COMPLETE sentence with the verb spelled out (do NOT use blanks or underscores)
- The sentence should be grammatically correct and natural
- Minimum 7 words total

CEFR Level Guidance:
${buildCefrGuidance(formsForPrompt[0].cefrLevel)}

Output ONLY the sentence, nothing else.`;

  const systemPrompt = `You are a Brazilian Portuguese language expert creating example sentences for language learners.
Focus on natural, conversational Brazilian Portuguese.
Always include the specified verb form exactly as given.`;

  return { prompt, systemPrompt };
}
```

**Step 4: Verify no blank instructions remain**

Run: `grep -i "blank\|____" scripts/lib/prompt-builder.ts`
Expected: No matches (or only in comments)

**Step 5: Commit prompt builder update**

```bash
git add scripts/lib/prompt-builder.ts
git commit -m "refactor(blanking): remove blank instructions from LLM prompts"
```

---

## Task 5: Integrate Blanking into Generation Flow

**Files:**
- Modify: `scripts/generate-sentences.ts`

**Step 1: Read current generation script**

Run: `cat scripts/generate-sentences.ts | grep -A 20 "async function generate"`
Expected: Shows current generation function

**Step 2: Add blank replacement after LLM generation**

Update generation function to use two-step process:

```typescript
import { extractAndReplaceVerb, validateVerbPlacement, ValidationError } from './lib/blank-replacement.js';

async function generateSentenceWithBlanking(
  form: FormData,
  corpusConfig?: TenseConfig,
  stats?: UsageStats,
  maxRetries = 3
): Promise<SentenceData> {

  let lastError: Error | null = null;

  for (let attempt = 1; attempt <= maxRetries; attempt++) {
    try {
      // Step 1: Build prompt (asks for complete sentence with verb form)
      const prompt = buildLocalPrompt(
        representativeForms,
        [form],
        corpusConfig,
        stats
      );

      // Step 2: Generate complete sentence
      const completeSentence = await generateWithLLM(prompt);

      // Step 3: Deterministic blank replacement
      const { template, metadata } = extractAndReplaceVerb(
        completeSentence,
        form.form,
        {
          triggerWord: corpusConfig?.selectedTrigger
        }
      );

      // Step 4: Validate (throws on failure)
      validateVerbPlacement(template, metadata, {
        minWordCount: 7,
        requireDependentClause: corpusConfig?.triggers != null,
        verbPlacement: corpusConfig?.verbPlacement
      });

      // Step 5: Build sentence data
      return {
        template,
        blanks: [{
          correctAnswer: form.form,
          position: metadata.verbPosition,
          person: form.person,
          number: form.number,
          tense: form.tense
        }],
        vocabLevel: form.cefrLevel,
        metadata: {
          wordCount: metadata.wordCount,
          triggerWord: metadata.triggerWord,
          clausePosition: metadata.clausePosition,
          verbPosition: metadata.verbPosition,
          generatedAt: new Date().toISOString()
        }
      };

    } catch (error) {
      lastError = error as Error;

      if (error instanceof ValidationError && attempt < maxRetries) {
        console.log(`Attempt ${attempt} failed validation, retrying...`);
        console.log(`  Reason: ${error.message}`);
        continue;
      }

      throw error;
    }
  }

  throw new Error(
    `Failed to generate valid sentence after ${maxRetries} attempts\n` +
    `Last error: ${lastError?.message}`
  );
}
```

**Step 3: Run test generation**

Run: `cd scripts && node generate-sentences.ts --test-mode --count 5`
Expected: Generates 5 sentences successfully with blanks

**Step 4: Verify blanks are correct**

Inspect generated sentences to ensure:
- Blank is in correct position
- Punctuation preserved
- No hallucinated blanks

**Step 5: Commit integration**

```bash
git add scripts/generate-sentences.ts
git commit -m "feat(blanking): integrate deterministic blank replacement into generation"
```

---

## Task 6: Update Validation Script

**Files:**
- Modify: `scripts/validate-and-fix.ts`

**Step 1: Read current validation script**

Run: `cat scripts/validate-and-fix.ts | head -50`
Expected: Shows current validation logic

**Step 2: Update to use same blank replacement logic**

When regenerating broken sentences, use the same two-step process:

```typescript
import { extractAndReplaceVerb, validateVerbPlacement } from './lib/blank-replacement.js';

async function regenerateBrokenSentence(
  sentence: SentenceData,
  form: FormData
): Promise<SentenceData> {
  // Generate complete sentence
  const completeSentence = await generateWithLLM(buildPrompt(form));

  // Replace verb with blank
  const { template, metadata } = extractAndReplaceVerb(
    completeSentence,
    form.form
  );

  // Validate
  validateVerbPlacement(template, metadata, { minWordCount: 7 });

  return {
    ...sentence,
    template,
    metadata: {
      ...sentence.metadata,
      wordCount: metadata.wordCount,
      verbPosition: metadata.verbPosition
    }
  };
}
```

**Step 3: Test validation script**

Run: `cd scripts && node validate-and-fix.ts --dry-run`
Expected: Shows what would be fixed without making changes

**Step 4: Commit validation update**

```bash
git add scripts/validate-and-fix.ts
git commit -m "refactor(blanking): use deterministic replacement in validation script"
```

---

## Task 7: Add Debugging Support

**Files:**
- Modify: `scripts/lib/blank-replacement.ts`

**Step 1: Add debug logging**

Add conditional logging to help debug issues:

```typescript
function extractAndReplaceVerb(
  sentence: string,
  targetForm: string,
  context?: { triggerWord?: string }
): BlankReplacementResult {

  const debug = process.env.DEBUG_BLANK_REPLACEMENT === 'true';

  if (debug) {
    console.log('\n--- Blank Replacement Debug ---');
    console.log(`Input: ${sentence}`);
    console.log(`Target: ${targetForm}`);
    console.log(`Context:`, context);
  }

  const words = sentence.split(/\s+/);
  const verbIndex = words.findIndex(word => {
    const cleaned = word.toLowerCase().replace(/[,.:;!?¿¡]/g, '');
    return cleaned === targetForm.toLowerCase();
  });

  if (debug) {
    console.log(`Found at index: ${verbIndex}`);
    console.log(`Words:`, words);
  }

  if (verbIndex === -1) {
    throw new Error(
      `Generated sentence missing target verb form: "${targetForm}"\n` +
      `Sentence: ${sentence}`
    );
  }

  const originalWord = words[verbIndex];
  const punctuation = originalWord.match(/[,.:;!?¿¡]+$/)?.[0] || '';
  words[verbIndex] = '____' + punctuation;
  const template = words.join(' ');

  const metadata: BlankMetadata = {
    verbPosition: verbIndex + 1,
    wordCount: words.length,
    triggerWord: context?.triggerWord || detectTriggerWord(sentence),
    clausePosition: analyzeClausePlacement(sentence, verbIndex, context?.triggerWord)
  };

  if (debug) {
    console.log(`Output: ${template}`);
    console.log(`Metadata:`, metadata);
    console.log('--- End Debug ---\n');
  }

  return { template, metadata };
}
```

**Step 2: Test debug mode**

Run: `DEBUG_BLANK_REPLACEMENT=true cd scripts && node generate-sentences.ts --test-mode --count 1`
Expected: Shows detailed debug output

**Step 3: Commit debug support**

```bash
git add scripts/lib/blank-replacement.ts
git commit -m "feat(blanking): add debug logging for troubleshooting"
```

---

## Task 8: Create Integration Tests

**Files:**
- Create: `scripts/lib/blank-replacement.integration.test.ts`

**Step 1: Write integration test**

```typescript
import { describe, test, expect } from '@jest/globals';
import { extractAndReplaceVerb, validateVerbPlacement } from './blank-replacement.js';

describe('Blank Replacement Integration', () => {
  test('handles typical subjunctive sentence', () => {
    const sentence = 'Quando você fizer o trabalho, me avise por favor.';
    const { template, metadata } = extractAndReplaceVerb(sentence, 'fizer', {
      triggerWord: 'quando'
    });

    expect(template).toBe('Quando você ____ o trabalho, me avise por favor.');
    expect(metadata.clausePosition).toBe('dependent');
    expect(metadata.wordCount).toBeGreaterThanOrEqual(7);

    expect(() => {
      validateVerbPlacement(template, metadata, {
        minWordCount: 7,
        requireDependentClause: true
      });
    }).not.toThrow();
  });

  test('handles edge case with punctuation', () => {
    const sentence = 'Fizer, farei!';
    const { template, metadata } = extractAndReplaceVerb(sentence, 'fizer');

    expect(template).toBe('____, farei!');
    expect(metadata.verbPosition).toBe(1);
  });

  test('retry scenario - verb not found', () => {
    expect(() => {
      extractAndReplaceVerb(
        'Eu vou fazer isso.',  // Wrong form
        'fizer'
      );
    }).toThrow('missing target verb form');
  });
});
```

**Step 2: Run integration tests**

Run: `cd scripts && npm test -- blank-replacement.integration.test.ts`
Expected: All tests PASS

**Step 3: Commit integration tests**

```bash
git add scripts/lib/blank-replacement.integration.test.ts
git commit -m "test(blanking): add integration tests for end-to-end flows"
```

---

## Task 9: Documentation and Final Testing

**Files:**
- Modify: `scripts/CLAUDE.md`

**Step 1: Document the new approach**

Add to `scripts/CLAUDE.md`:

```markdown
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
import { extractAndReplaceVerb, validateVerbPlacement } from './lib/blank-replacement.js';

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
```

**Step 2: Run full test suite**

Run: `cd scripts && npm test`
Expected: All tests PASS

**Step 3: Generate test sentences end-to-end**

Run: `cd scripts && node generate-sentences.ts --test-mode --count 10`
Expected: 10 sentences generated successfully

**Step 4: Verify no blank errors**

Check that all generated sentences:
- Have exactly one `____`
- Have blank in correct position
- Meet minimum word count

**Step 5: Commit documentation**

```bash
git add scripts/CLAUDE.md
git commit -m "docs(blanking): document deterministic blank replacement system"
```

---

## Success Criteria

- [ ] Zero hallucinated blanks (no `____fizer____`)
- [ ] Zero missing blanks in generated sentences
- [ ] Zero blank placement errors (always grammatically valid)
- [ ] Retry rate < 20% (most sentences pass validation on first try)
- [ ] All tests passing
- [ ] Debug logging available for troubleshooting
- [ ] Documentation complete
- [ ] All changes committed with descriptive messages

## Next Steps After Completion

1. Monitor retry statistics to identify problematic verb forms
2. Use validation failures to improve prompt templates
3. Combine with Corpus-Guided Prompting (design #4) for sophisticated generation
4. Track before/after metrics comparing LLM vs deterministic blank placement
