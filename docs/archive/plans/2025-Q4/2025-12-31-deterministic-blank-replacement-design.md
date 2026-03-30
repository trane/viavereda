# Deterministic Blank Replacement System

**Date:** 2025-12-31  
**Status:** Approved Design  
**Dependencies:** None (improves existing generation)  
**Estimated Time:** 4-5 hours

## Problem Statement

LLMs are unreliable at placing `____` blanks in grammatically correct positions:

1. **Hallucinated answers** - LLM puts conjugated verb inside the blank: `____fizer____`
2. **Wrong clause placement** - Blank appears in main clause instead of dependent clause
3. **Duplicate verbs** - Sentence contains both blank AND the verb spelled out
4. **Missing blanks** - LLM generates complete sentence without any blank
5. **Inconsistent validation** - Hard to verify blank placement programmatically

**Example failures:**
```
Prompt: "Generate sentence with 'fizer' and place ____ where verb goes"

❌ "Quando você ____fizer____ isso, avise."  (hallucinated inside blank)
❌ "Você ____ quando fizer isso."           (verb in wrong clause)
❌ "Quando ____ fizer isso, avise."         (duplicate verb)
❌ "Quando você fizer isso, avise."         (no blank at all)
```

## Goals

**Eliminate LLM blank placement errors** by:
1. **Never asking LLM to place blanks** - LLM generates complete sentences only
2. **Deterministic replacement** - TypeScript finds verb form and replaces with `____`
3. **Clear validation** - Explicit error if verb not found in expected context
4. **Universal pattern** - Same approach for all generation paths
5. **Retry-friendly** - Failed validations trigger regeneration with same constraints

## Solution Architecture

### Two-Step Generation Process

```
┌────────────────────────┐
│ Step 1: LLM Generation │
│                        │
│ Prompt: "Generate      │
│ sentence using verb    │
│ form 'fizer'"          │
│                        │
│ Output: "Quando você   │
│ fizer isso, me avise." │
└───────────┬────────────┘
            │
            ▼
┌────────────────────────┐
│ Step 2: TypeScript     │
│ Blank Replacement      │
│                        │
│ 1. Find "fizer"        │
│ 2. Replace with "____" │
│ 3. Validate position   │
│                        │
│ Output: "Quando você   │
│ ____ isso, me avise."  │
└────────────────────────┘
```

### Key Insight

**What we ask LLM to do:**
- ✅ Generate grammatically correct Portuguese sentences (LLMs are good at this)
- ✅ Use specific verb form in specific context (LLMs can follow this)

**What we DON'T ask LLM to do:**
- ❌ Place special character sequences (`____`) (LLMs hallucinate on this)
- ❌ Understand meta-instructions about blanks (confuses generation)

## Implementation Details

### Core Blank Replacement Function

```typescript
interface BlankMetadata {
  verbPosition: number;        // 1-indexed position
  wordCount: number;            // Total words in sentence
  triggerWord: string | null;   // Detected trigger (quando, se, etc.)
  clausePosition: 'dependent' | 'main' | 'unknown';
}

interface BlankReplacementResult {
  template: string;
  metadata: BlankMetadata;
}

/**
 * Extract verb form and replace with blank
 * Core function used by ALL sentence generation paths
 */
function extractAndReplaceVerb(
  sentence: string,
  targetForm: string,
  context?: {
    triggerWord?: string;
    tenseConfig?: TenseConfig;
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
  
  // Step 4: Extract metadata for validation
  const metadata: BlankMetadata = {
    verbPosition: verbIndex + 1,  // 1-indexed
    wordCount: words.length,
    triggerWord: context?.triggerWord || detectTriggerWord(sentence, context?.tenseConfig),
    clausePosition: analyzeClausePlacement(
      sentence,
      verbIndex,
      context?.triggerWord,
      context?.tenseConfig
    )
  };
  
  return { template, metadata };
}

/**
 * Detect trigger word in sentence
 */
function detectTriggerWord(
  sentence: string,
  tenseConfig?: TenseConfig
): string | null {
  const lowerSentence = sentence.toLowerCase();
  
  // Get trigger list from tense config or use defaults
  const triggers = tenseConfig?.triggers?.map(t => t.phrase) || [
    'quando', 'se', 'caso', 'assim que', 'logo que',
    'embora', 'mesmo que', 'ainda que',
    'para que', 'a fim de que',
    'antes que', 'até que', 'sem que',
    'tomara que', 'talvez', 'oxalá', 'quem dera'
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
  triggerWord: string | null,
  tenseConfig?: TenseConfig
): 'dependent' | 'main' | 'unknown' {
  
  if (!triggerWord) {
    // No trigger = can't determine clause structure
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

### Validation Function

```typescript
/**
 * Validate verb placement meets requirements
 * Throws ValidationError on failure (triggers retry)
 */
function validateVerbPlacement(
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

class ValidationError extends Error {
  constructor(message: string) {
    super(message);
    this.name = 'ValidationError';
  }
}
```

### Integration with Generation

```typescript
/**
 * Updated generation flow with deterministic blanking
 */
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
          triggerWord: corpusConfig?.selectedTrigger,
          tenseConfig: corpusConfig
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
      lastError = error;
      
      if (error instanceof ValidationError && attempt < maxRetries) {
        console.log(`Attempt ${attempt} failed validation, retrying...`);
        console.log(`  Reason: ${error.message}`);
        continue;
      }
      
      // Non-validation error or out of retries
      throw error;
    }
  }
  
  throw new Error(
    `Failed to generate valid sentence after ${maxRetries} attempts\n` +
    `Last error: ${lastError?.message}`
  );
}
```

### Updated Prompt Builder

```typescript
/**
 * Build prompt that asks for complete sentence (no blanks)
 */
export function buildLocalPrompt(
  representativeForms: FormWithLemma[],
  formsForPrompt: FormData[],
  corpusConfig?: TenseConfig,
  currentStats?: UsageStats
): { prompt: string; systemPrompt: string } {
  
  const targetForm = formsForPrompt[0].form;  // e.g., "fizer"
  const lemma = formsForPrompt[0].lemma;      // e.g., "fazer"
  
  // Build corpus-specific guidance (if provided)
  let corpusGuidance = '';
  if (corpusConfig) {
    corpusGuidance = buildCorpusGuidance(formsForPrompt[0], corpusConfig, currentStats);
  }
  
  const prompt = `Generate exactly ONE natural Brazilian Portuguese sentence using the verb form [${targetForm}] from the lemma "${lemma}".

${corpusGuidance}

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

## Migration Strategy

### Phase 1: Update Core Generation (2 hours)

**Files to modify:**
- `scripts/lib/prompt-builder.ts` - Update `buildLocalPrompt()`
- `scripts/lib/blank-replacement.ts` - **NEW** - Core functions
- `scripts/generate-sentences.ts` - Use new flow

**Changes:**
1. Remove all references to `____` from prompts
2. Add blank replacement after LLM generation
3. Add validation before saving sentence

### Phase 2: Update Validation Script (1 hour)

**Files to modify:**
- `scripts/validate-and-fix.ts` - Use same blank replacement logic

**Changes:**
1. When regenerating broken sentences, use new flow
2. Ensure consistent validation across all paths

### Phase 3: Testing (1-2 hours)

**Test cases:**
1. Simple tenses (Presente, Pretérito Perfeito)
2. Subjunctive with triggers (Futuro do Subjuntivo)
3. Edge cases (punctuation, multiple word forms)
4. Failure modes (verb not in sentence)

### Phase 4: Documentation (30 minutes)

**Update:**
- `scripts/CLAUDE.md` - Document new approach
- Inline code comments
- Error messages

## Validation Test Cases

```typescript
describe('extractAndReplaceVerb', () => {
  
  test('simple sentence', () => {
    const result = extractAndReplaceVerb(
      'Eu fizer o trabalho amanhã.',
      'fizer'
    );
    
    expect(result.template).toBe('Eu ____ o trabalho amanhã.');
    expect(result.metadata.verbPosition).toBe(2);
    expect(result.metadata.wordCount).toBe(5);
  });
  
  test('verb with punctuation', () => {
    const result = extractAndReplaceVerb(
      'Quando você fizer, avise!',
      'fizer'
    );
    
    expect(result.template).toBe('Quando você ____, avise!');
    expect(result.metadata.verbPosition).toBe(3);
  });
  
  test('dependent clause detection', () => {
    const result = extractAndReplaceVerb(
      'Avise quando você fizer isso.',
      'fizer',
      { triggerWord: 'quando' }
    );
    
    expect(result.metadata.clausePosition).toBe('dependent');
  });
  
  test('verb not found throws error', () => {
    expect(() => {
      extractAndReplaceVerb(
        'Eu vou fazer o trabalho.',
        'fizer'
      );
    }).toThrow('missing target verb form');
  });
  
  test('case insensitive matching', () => {
    const result = extractAndReplaceVerb(
      'Fizer o trabalho amanhã.',
      'fizer'
    );
    
    expect(result.template).toBe('____ o trabalho amanhã.');
  });
});

describe('validateVerbPlacement', () => {
  
  test('accepts valid sentence', () => {
    expect(() => {
      validateVerbPlacement(
        'Quando você ____ isso, me avise.',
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
    }).toThrow('too short');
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
    }).toThrow('not in dependent clause');
  });
});
```

## Error Handling

### Common Errors and Solutions

**Error: "Generated sentence missing target verb form"**
- **Cause:** LLM didn't use the specified verb form
- **Solution:** Retry generation (up to 3 attempts)
- **Prevention:** Make prompt clearer about required form

**Error: "Sentence too short"**
- **Cause:** LLM generated minimal sentence
- **Solution:** Retry with emphasis on complexity
- **Prevention:** Add examples to prompt

**Error: "Verb not in dependent clause"**
- **Cause:** LLM put verb in wrong part of sentence
- **Solution:** Retry with more specific clause instructions
- **Prevention:** Include structural examples in prompt

### Logging for Debugging

```typescript
function extractAndReplaceVerb(
  sentence: string,
  targetForm: string,
  context?: BlankContext
): BlankReplacementResult {
  
  // Enable debug logging via environment variable
  const debug = process.env.DEBUG_BLANK_REPLACEMENT === 'true';
  
  if (debug) {
    console.log('\n--- Blank Replacement Debug ---');
    console.log(`Input: ${sentence}`);
    console.log(`Target: ${targetForm}`);
    console.log(`Context:`, context);
  }
  
  const words = sentence.split(/\s+/);
  const verbIndex = findVerbIndex(words, targetForm);
  
  if (debug) {
    console.log(`Found at index: ${verbIndex}`);
    console.log(`Words:`, words);
  }
  
  // ... rest of implementation
  
  if (debug) {
    console.log(`Output: ${template}`);
    console.log(`Metadata:`, metadata);
    console.log('--- End Debug ---\n');
  }
  
  return { template, metadata };
}
```

## Success Metrics

**Reliability:**
- 0 hallucinated blanks
- 0 blank placement errors
- 0 missing blanks in generated sentences

**Retry Rate:**
- < 20% of generations require retry
- < 5% fail after 3 attempts

**Validation Accuracy:**
- 100% of invalid placements caught
- 100% of valid placements accepted

## Benefits

1. **Eliminates LLM errors** - No more hallucinated or misplaced blanks
2. **Clear failure mode** - Explicit error when verb missing (not malformed sentence)
3. **Universal pattern** - Same approach for all generation paths
4. **Retry-friendly** - Failed validations trigger regeneration with same constraints
5. **Backward compatible** - Works without corpus config (optional parameters)
6. **Incremental adoption** - Can update one script at a time

## Notes

**Why this works:**
- LLMs are excellent at generating grammatically correct sentences
- LLMs are poor at meta-tasks like "place this special sequence here"
- String replacement is trivial for TypeScript but hard for LLMs
- Validation failures can trigger retries without manual intervention

**Future improvements:**
- Add smart retry strategies (vary prompt slightly on each attempt)
- Track retry statistics to identify problematic verb forms
- Use failed attempts to improve prompt templates
