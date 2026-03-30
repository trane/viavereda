# Test Sentence Generation Prompts Implementation Plan

> **For Claude:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan task-by-task.

**Goal:** Create comprehensive tests for sentence generation prompt functions and align buildLocalPrompt with buildClaudePrompt for equal comparison.

**Architecture:** Build unit tests that mimic how run-pipeline.ts invokes sentence generation with various verb forms and CEFR levels. Validate generated outputs match expected quality criteria. Make both prompts identical to establish baseline for future optimization.

**Tech Stack:** Node.js native test runner, TypeScript, existing validation utilities

---

## Task 1: Align buildLocalPrompt with buildClaudePrompt

**Files:**
- Modify: `scripts/generate-sentences.ts:219-260`

**Step 1: Replace buildLocalPrompt implementation with buildClaudePrompt logic**

Replace the entire buildLocalPrompt function to match buildClaudePrompt exactly (temporarily making them identical for baseline testing):

```typescript
function buildLocalPrompt(
  representativeForms: FormWithLemma[],
  formsForPrompt: Array<{ lemma: string; tense: string; person: PersonCode; form: string; cefrLevel: CefrLevel }>
): { prompt: string; systemPrompt: string } {
  const prompt = `Generate exactly ONE natural Brazilian Portuguese sentence for EACH of the ${representativeForms.length} verb forms below:
imil
${formsForPrompt.map(f => `- Lemma: ${f.lemma}, Tense: ${f.tense}, Person: ${f.person}, Form: ${f.form}, CEFR Level: ${f.cefrLevel}`).join('\n')}

CRITICAL: Generate exactly ONE sentence per form above. Return EXACTLY ${representativeForms.length} sentence objects.

Requirements for each sentence:
- Use the EXACT form provided naturally in the sentence
- Match vocabulary difficulty to the CEFR level
- Keep sentences 7-15 words long
- Include context that makes the tense/usage clear
- DO NOT include explicit subject pronouns like "Eu", "Ele", "Nós"
- Use EXACTLY ONE "____" (4 underscores) as placeholder WHERE THE VERB FORM GOES
- Each sentence must contain exactly one blank

CEFR Level Guidance:
${getCefrGuidance(formsForPrompt[0].cefrLevel)}

Examples of CORRECT sentences:
✓ "____ muito feliz hoje porque ganhei um presente especial." (for "sou" - presente)
✓ "Ontem ____ ao mercado para comprar frutas e verduras frescas." (for "fui" - preterito-perfeito)
✓ "____ professor de português há muitos anos nesta escola." (for "sou" - presente)

Examples of INCORRECT sentences:
✗ "Eu ____ feliz." (has explicit subject)
✗ "____ ____ duas vezes." (multiple blanks)
✗ "Ele ____ professor." (has explicit subject)
✗ "____ feliz." (too short - less than 7 words)
✗ "____ no parque ontem. ____ muito divertido." (two sentences for one form - NEVER do this)

OUTPUT FORMAT:
Return a JSON array with EXACTLY ${representativeForms.length} objects. Each object must have these keys: "lemma", "tense", "person", "form", "sentence", "cefrLevel".
Start your response with [ and end with ]. Do not include any explanations before or after the JSON.

Example output format:
[{"lemma":"ser","tense":"presente","person":"1s","form":"sou","sentence":"____ muito feliz hoje.","cefrLevel":"A1"},{"lemma":"ir","tense":"preterito-perfeito","person":"1s","form":"fui","sentence":"Ontem ____ ao mercado.","cefrLevel":"A1"}]`;

  const systemPrompt = "You are an expert in Brazilian Portuguese. Generate natural, pedagogically appropriate sentences with blanks. Output ONLY valid JSON - no explanations, no markdown, no extra text.";

  return { prompt, systemPrompt };
}
```

**Step 2: Verify the change compiles**

Run: `cd scripts && npm run typecheck`
Expected: No compilation errors

**Step 3: Commit the alignment**

```bash
git add scripts/generate-sentences.ts
git commit -m "refactor: align buildLocalPrompt with buildClaudePrompt for baseline testing"
```

---

## Task 2: Create Test File with Mock Data Fixtures

**Files:**
- Create: `scripts/tests/generate-sentences.test.ts`

**Step 1: Write test file header and imports**

```typescript
import { describe, test } from 'node:test';
import assert from 'node:assert';
import type { CefrLevel, PersonCode } from '../lib/dataset-types.ts';

/**
 * Tests for sentence generation prompt functions
 * 
 * These tests validate that:
 * 1. Prompts are constructed correctly for different scenarios
 * 2. Generated sentences would pass validation rules
 * 3. Both buildLocalPrompt and buildClaudePrompt produce equivalent prompts
 */

// Mock FormWithLemma type for testing
interface FormWithLemma {
  lemma: string;
  tense: string;
  person: PersonCode;
  form: string;
  cefrLevel: CefrLevel;
}

// Mock GeneratedSentence type for validation
interface GeneratedSentence {
  lemma: string;
  tense: string;
  person: PersonCode;
  form: string;
  sentence: string;
  cefrLevel: CefrLevel;
}
```

**Step 2: Run test to verify it compiles**

Run: `cd scripts && node --test tests/generate-sentences.test.ts`
Expected: Output shows "no tests found" (file compiles but has no tests yet)

**Step 3: Commit test file skeleton**

```bash
git add scripts/tests/generate-sentences.test.ts
git commit -m "test: add generate-sentences test file skeleton"
```

---

## Task 3: Add Test Fixtures for Common Scenarios

**Files:**
- Modify: `scripts/tests/generate-sentences.test.ts`

**Step 1: Add fixture data after type definitions**

```typescript
// Test Fixtures - Common scenarios from run-pipeline.ts usage

const A1_PRESENTE_FORMS: FormWithLemma[] = [
  { lemma: 'ser', tense: 'presente', person: '1s', form: 'sou', cefrLevel: 'A1' },
  { lemma: 'estar', tense: 'presente', person: '1s', form: 'estou', cefrLevel: 'A1' },
  { lemma: 'ter', tense: 'presente', person: '1s', form: 'tenho', cefrLevel: 'A1' },
];

const A1_PRETERITO_PERFEITO_FORMS: FormWithLemma[] = [
  { lemma: 'ser', tense: 'preterito-perfeito', person: '1s', form: 'fui', cefrLevel: 'A1' },
  { lemma: 'ir', tense: 'preterito-perfeito', person: '1s', form: 'fui', cefrLevel: 'A1' },
  { lemma: 'fazer', tense: 'preterito-perfeito', person: '1s', form: 'fiz', cefrLevel: 'A1' },
];

const B1_SUBJUNTIVO_FORMS: FormWithLemma[] = [
  { lemma: 'ser', tense: 'presente-subjuntivo', person: '1s', form: 'seja', cefrLevel: 'B1' },
  { lemma: 'ter', tense: 'presente-subjuntivo', person: '1s', form: 'tenha', cefrLevel: 'B1' },
  { lemma: 'fazer', tense: 'presente-subjuntivo', person: '1s', form: 'faça', cefrLevel: 'B1' },
];

const MIXED_CEFR_FORMS: FormWithLemma[] = [
  { lemma: 'ser', tense: 'presente', person: '1s', form: 'sou', cefrLevel: 'A1' },
  { lemma: 'precisar', tense: 'condicional', person: '1s', form: 'precisaria', cefrLevel: 'B2' },
  { lemma: 'requerer', tense: 'futuro-subjuntivo', person: '1s', form: 'requerer', cefrLevel: 'C1' },
];

const THIRD_PERSON_PLURAL_FORMS: FormWithLemma[] = [
  { lemma: 'ser', tense: 'presente', person: '3p', form: 'são', cefrLevel: 'A1' },
  { lemma: 'estar', tense: 'presente', person: '3p', form: 'estão', cefrLevel: 'A1' },
  { lemma: 'fazer', tense: 'presente', person: '3p', form: 'fazem', cefrLevel: 'A1' },
];
```

**Step 2: Run test to verify fixtures compile**

Run: `cd scripts && npm run typecheck`
Expected: No compilation errors

**Step 3: Commit test fixtures**

```bash
git add scripts/tests/generate-sentences.test.ts
git commit -m "test: add test fixtures for sentence generation scenarios"
```

---

## Task 4: Add Sentence Validation Helper Functions

**Files:**
- Modify: `scripts/tests/generate-sentences.test.ts`

**Step 1: Add validation helper functions**

```typescript
// Validation Helpers - Match rules from buildClaudePrompt

function validateSentenceStructure(sentence: GeneratedSentence): string[] {
  const errors: string[] = [];

  // Check for exactly one blank
  const blankCount = (sentence.sentence.match(/____/g) || []).length;
  if (blankCount === 0) {
    errors.push(`Missing blank in: "${sentence.sentence}"`);
  } else if (blankCount > 1) {
    errors.push(`Multiple blanks (${blankCount}) in: "${sentence.sentence}"`);
  }

  // Check for explicit subject pronouns (case insensitive, word boundaries)
  const prohibitedPronouns = ['Eu', 'Você', 'Ele', 'Ela', 'Nós', 'Vocês', 'Eles', 'Elas'];
  const words = sentence.sentence.split(/\s+/);
  for (const pronoun of prohibitedPronouns) {
    if (words.some(word => word.toLowerCase() === pronoun.toLowerCase())) {
      errors.push(`Contains explicit subject pronoun "${pronoun}": "${sentence.sentence}"`);
    }
  }

  // Check sentence length (7-15 words)
  const wordCount = words.filter(w => w.trim().length > 0).length;
  if (wordCount < 7) {
    errors.push(`Too short (${wordCount} words, need 7-15): "${sentence.sentence}"`);
  } else if (wordCount > 15) {
    errors.push(`Too long (${wordCount} words, need 7-15): "${sentence.sentence}"`);
  }

  // Check that sentence contains more than just the blank
  const textWithoutBlank = sentence.sentence.replace(/____/g, '').trim();
  if (textWithoutBlank.length < 5) {
    errors.push(`Insufficient context around blank: "${sentence.sentence}"`);
  }

  return errors;
}

function validateSentenceQuality(sentence: GeneratedSentence): string[] {
  const errors: string[] = [];

  // Check for common quality issues
  const text = sentence.sentence.toLowerCase();

  // Should not have multiple sentences (period followed by capital letter)
  if (/\.\s+[A-Z]/.test(sentence.sentence)) {
    errors.push(`Contains multiple sentences: "${sentence.sentence}"`);
  }

  // Should not end with multiple punctuation marks
  if (/[.!?]{2,}$/.test(sentence.sentence.trim())) {
    errors.push(`Ends with multiple punctuation: "${sentence.sentence}"`);
  }

  // Should have some punctuation at the end
  if (!/[.!?]$/.test(sentence.sentence.trim())) {
    errors.push(`Missing ending punctuation: "${sentence.sentence}"`);
  }

  return errors;
}

function validateBatchConsistency(
  input: FormWithLemma[],
  output: GeneratedSentence[]
): string[] {
  const errors: string[] = [];

  // Check count matches
  if (input.length !== output.length) {
    errors.push(`Count mismatch: expected ${input.length} sentences, got ${output.length}`);
  }

  // Check each output has matching input
  for (const generated of output) {
    const matchingInput = input.find(
      f => f.lemma === generated.lemma && f.tense === generated.tense
    );
    if (!matchingInput) {
      errors.push(`Generated sentence for unexpected form: ${generated.lemma}/${generated.tense}`);
    }
  }

  // Check all inputs have outputs
  for (const form of input) {
    const matchingOutput = output.find(
      g => g.lemma === form.lemma && g.tense === form.tense
    );
    if (!matchingOutput) {
      errors.push(`Missing sentence for: ${form.lemma}/${form.tense}`);
    }
  }

  return errors;
}
```

**Step 2: Run test to verify helpers compile**

Run: `cd scripts && npm run typecheck`
Expected: No compilation errors

**Step 3: Commit validation helpers**

```bash
git add scripts/tests/generate-sentences.test.ts
git commit -m "test: add sentence validation helper functions"
```

---

## Task 5: Import Prompt Functions and Add Prompt Structure Tests

**Files:**
- Modify: `scripts/tests/generate-sentences.test.ts`
- Modify: `scripts/generate-sentences.ts:170,219` (export functions)

**Step 1: Export buildClaudePrompt and buildLocalPrompt in generate-sentences.ts**

In generate-sentences.ts, change both function declarations to export:

```typescript
export function buildClaudePrompt(
  representativeForms: FormWithLemma[],
  formsForPrompt: Array<{ lemma: string; tense: string; person: PersonCode; form: string; cefrLevel: CefrLevel }>
): { prompt: string; systemPrompt: string } {
```

And:

```typescript
export function buildLocalPrompt(
  representativeForms: FormWithLemma[],
  formsForPrompt: Array<{ lemma: string; tense: string; person: PersonCode; form: string; cefrLevel: CefrLevel }>
): { prompt: string; systemPrompt: string } {
```

**Step 2: Import prompt functions in test file**

Add to imports in generate-sentences.test.ts:

```typescript
import { buildClaudePrompt, buildLocalPrompt } from '../generate-sentences.ts';
```

**Step 3: Write prompt structure tests**

Add after validation helpers:

```typescript
describe('Prompt Structure Tests', () => {
  test('buildClaudePrompt includes all required elements', () => {
    const { prompt, systemPrompt } = buildClaudePrompt(
      A1_PRESENTE_FORMS,
      A1_PRESENTE_FORMS.map(f => ({
        lemma: f.lemma,
        tense: f.tense,
        person: f.person,
        form: f.form,
        cefrLevel: f.cefrLevel,
      }))
    );

    // Check critical instructions are present
    assert.ok(prompt.includes('Generate exactly ONE'), 'Missing ONE sentence instruction');
    assert.ok(prompt.includes('EXACTLY 3 sentence objects'), 'Missing exact count');
    assert.ok(prompt.includes('DO NOT include explicit subject pronouns'), 'Missing pronoun prohibition');
    assert.ok(prompt.includes('EXACTLY ONE "____"'), 'Missing blank instruction');
    assert.ok(prompt.includes('7-15 words'), 'Missing word count requirement');
    assert.ok(prompt.includes('CEFR Level Guidance'), 'Missing CEFR guidance');
    assert.ok(prompt.includes('Examples of CORRECT'), 'Missing positive examples');
    assert.ok(prompt.includes('Examples of INCORRECT'), 'Missing negative examples');

    // Check all forms are listed
    for (const form of A1_PRESENTE_FORMS) {
      assert.ok(prompt.includes(form.form), `Missing form: ${form.form}`);
      assert.ok(prompt.includes(form.lemma), `Missing lemma: ${form.lemma}`);
    }

    // Check system prompt is appropriate
    assert.ok(systemPrompt.includes('expert'), 'System prompt should establish expertise');
    assert.ok(systemPrompt.includes('JSON'), 'System prompt should specify JSON output');
  });

  test('buildLocalPrompt matches buildClaudePrompt (baseline)', () => {
    const claudeResult = buildClaudePrompt(
      A1_PRESENTE_FORMS,
      A1_PRESENTE_FORMS.map(f => ({
        lemma: f.lemma,
        tense: f.tense,
        person: f.person,
        form: f.form,
        cefrLevel: f.cefrLevel,
      }))
    );

    const localResult = buildLocalPrompt(
      A1_PRESENTE_FORMS,
      A1_PRESENTE_FORMS.map(f => ({
        lemma: f.lemma,
        tense: f.tense,
        person: f.person,
        form: f.form,
        cefrLevel: f.cefrLevel,
      }))
    );

    // For baseline, they should be identical
    assert.strictEqual(
      localResult.prompt,
      claudeResult.prompt,
      'Local and Claude prompts should match for baseline comparison'
    );
    assert.strictEqual(
      localResult.systemPrompt,
      claudeResult.systemPrompt,
      'Local and Claude system prompts should match for baseline comparison'
    );
  });

  test('prompt adapts to different CEFR levels', () => {
    const a1Prompt = buildClaudePrompt(
      A1_PRESENTE_FORMS,
      A1_PRESENTE_FORMS.map(f => ({
        lemma: f.lemma,
        tense: f.tense,
        person: f.person,
        form: f.form,
        cefrLevel: f.cefrLevel,
      }))
    );

    const b1Prompt = buildClaudePrompt(
      B1_SUBJUNTIVO_FORMS,
      B1_SUBJUNTIVO_FORMS.map(f => ({
        lemma: f.lemma,
        tense: f.tense,
        person: f.person,
        form: f.form,
        cefrLevel: f.cefrLevel,
      }))
    );

    // A1 guidance should be simpler
    assert.ok(a1Prompt.prompt.includes('A1:'), 'A1 prompt should include A1 guidance');
    assert.ok(a1Prompt.prompt.includes('simple'), 'A1 guidance should mention simplicity');

    // B1 guidance should mention subjunctive capability
    assert.ok(b1Prompt.prompt.includes('B1:'), 'B1 prompt should include B1 guidance');
    assert.ok(b1Prompt.prompt.includes('subjunctive'), 'B1 guidance should mention subjunctive');
  });
});
```

**Step 4: Run tests to verify they pass**

Run: `cd scripts && node --test tests/generate-sentences.test.ts`
Expected: All 3 tests pass

**Step 5: Commit prompt structure tests**

```bash
git add scripts/generate-sentences.ts scripts/tests/generate-sentences.test.ts
git commit -m "test: add prompt structure validation tests"
```

---

## Task 6: Add Mock Generated Sentence Validation Tests

**Files:**
- Modify: `scripts/tests/generate-sentences.test.ts`

**Step 1: Add mock generated sentences test fixtures**

Add after existing fixtures:

```typescript
// Mock generated sentences - examples of good and bad outputs

const GOOD_GENERATED_SENTENCES: GeneratedSentence[] = [
  {
    lemma: 'ser',
    tense: 'presente',
    person: '1s',
    form: 'sou',
    sentence: '____ muito feliz hoje porque ganhei um presente especial.',
    cefrLevel: 'A1',
  },
  {
    lemma: 'estar',
    tense: 'presente',
    person: '1s',
    form: 'estou',
    sentence: '____ estudando português há dois anos na escola de idiomas.',
    cefrLevel: 'A1',
  },
  {
    lemma: 'ter',
    tense: 'presente',
    person: '1s',
    form: 'tenho',
    sentence: '____ três irmãos e moramos todos na mesma cidade brasileira.',
    cefrLevel: 'A1',
  },
];

const BAD_GENERATED_SENTENCES = {
  missingBlank: {
    lemma: 'ser',
    tense: 'presente',
    person: '1s',
    form: 'sou',
    sentence: 'Sou muito feliz hoje porque ganhei um presente.',
    cefrLevel: 'A1' as CefrLevel,
  },
  multipleblanks: {
    lemma: 'ser',
    tense: 'presente',
    person: '1s',
    form: 'sou',
    sentence: '____ feliz e ____ professora de português na escola.',
    cefrLevel: 'A1' as CefrLevel,
  },
  explicitSubject: {
    lemma: 'ser',
    tense: 'presente',
    person: '1s',
    form: 'sou',
    sentence: 'Eu ____ muito feliz hoje porque ganhei um presente.',
    cefrLevel: 'A1' as CefrLevel,
  },
  tooShort: {
    lemma: 'ser',
    tense: 'presente',
    person: '1s',
    form: 'sou',
    sentence: '____ muito feliz.',
    cefrLevel: 'A1' as CefrLevel,
  },
  tooLong: {
    lemma: 'ser',
    tense: 'presente',
    person: '1s',
    form: 'sou',
    sentence: '____ muito feliz hoje porque ganhei um presente especial do meu melhor amigo que conheci na escola há muitos anos.',
    cefrLevel: 'A1' as CefrLevel,
  },
  multipleSentences: {
    lemma: 'ser',
    tense: 'presente',
    person: '1s',
    form: 'sou',
    sentence: '____ professora de português. Trabalho na escola há cinco anos.',
    cefrLevel: 'A1' as CefrLevel,
  },
};
```

**Step 2: Write generated sentence validation tests**

```typescript
describe('Generated Sentence Validation', () => {
  test('validates good sentences pass all checks', () => {
    for (const sentence of GOOD_GENERATED_SENTENCES) {
      const structureErrors = validateSentenceStructure(sentence);
      const qualityErrors = validateSentenceQuality(sentence);

      assert.strictEqual(
        structureErrors.length,
        0,
        `Good sentence should have no structure errors: ${sentence.sentence}\nErrors: ${structureErrors.join(', ')}`
      );
      assert.strictEqual(
        qualityErrors.length,
        0,
        `Good sentence should have no quality errors: ${sentence.sentence}\nErrors: ${qualityErrors.join(', ')}`
      );
    }
  });

  test('detects missing blank', () => {
    const errors = validateSentenceStructure(BAD_GENERATED_SENTENCES.missingBlank);
    assert.ok(errors.length > 0, 'Should detect missing blank');
    assert.ok(
      errors.some(e => e.includes('Missing blank')),
      'Error should mention missing blank'
    );
  });

  test('detects multiple blanks', () => {
    const errors = validateSentenceStructure(BAD_GENERATED_SENTENCES.multipleblanks);
    assert.ok(errors.length > 0, 'Should detect multiple blanks');
    assert.ok(
      errors.some(e => e.includes('Multiple blanks')),
      'Error should mention multiple blanks'
    );
  });

  test('detects explicit subject pronouns', () => {
    const errors = validateSentenceStructure(BAD_GENERATED_SENTENCES.explicitSubject);
    assert.ok(errors.length > 0, 'Should detect explicit subject');
    assert.ok(
      errors.some(e => e.includes('explicit subject pronoun')),
      'Error should mention explicit subject pronoun'
    );
  });

  test('detects too short sentences', () => {
    const errors = validateSentenceStructure(BAD_GENERATED_SENTENCES.tooShort);
    assert.ok(errors.length > 0, 'Should detect too short');
    assert.ok(
      errors.some(e => e.includes('Too short')),
      'Error should mention too short'
    );
  });

  test('detects too long sentences', () => {
    const errors = validateSentenceStructure(BAD_GENERATED_SENTENCES.tooLong);
    assert.ok(errors.length > 0, 'Should detect too long');
    assert.ok(
      errors.some(e => e.includes('Too long')),
      'Error should mention too long'
    );
  });

  test('detects multiple sentences', () => {
    const errors = validateSentenceQuality(BAD_GENERATED_SENTENCES.multipleSentences);
    assert.ok(errors.length > 0, 'Should detect multiple sentences');
    assert.ok(
      errors.some(e => e.includes('multiple sentences')),
      'Error should mention multiple sentences'
    );
  });
});
```

**Step 3: Run tests to verify they pass**

Run: `cd scripts && node --test tests/generate-sentences.test.ts`
Expected: All tests pass (structure tests + validation tests)

**Step 4: Commit validation tests**

```bash
git add scripts/tests/generate-sentences.test.ts
git commit -m "test: add generated sentence validation tests"
```

---

## Task 7: Add Batch Consistency Tests

**Files:**
- Modify: `scripts/tests/generate-sentences.test.ts`

**Step 1: Write batch consistency tests**

```typescript
describe('Batch Consistency Validation', () => {
  test('validates matching input/output counts', () => {
    const errors = validateBatchConsistency(A1_PRESENTE_FORMS, GOOD_GENERATED_SENTENCES);
    assert.strictEqual(
      errors.length,
      0,
      `Batch should be consistent: ${errors.join(', ')}`
    );
  });

  test('detects count mismatch - too few outputs', () => {
    const tooFewOutputs = GOOD_GENERATED_SENTENCES.slice(0, 2);
    const errors = validateBatchConsistency(A1_PRESENTE_FORMS, tooFewOutputs);

    assert.ok(errors.length > 0, 'Should detect count mismatch');
    assert.ok(
      errors.some(e => e.includes('Count mismatch')),
      'Error should mention count mismatch'
    );
    assert.ok(
      errors.some(e => e.includes('expected 3')),
      'Error should mention expected count'
    );
  });

  test('detects count mismatch - too many outputs', () => {
    const tooManyOutputs = [
      ...GOOD_GENERATED_SENTENCES,
      {
        lemma: 'fazer',
        tense: 'presente',
        person: '1s',
        form: 'faço',
        sentence: '____ meu trabalho todos os dias com muito cuidado e dedicação.',
        cefrLevel: 'A1' as CefrLevel,
      },
    ];
    const errors = validateBatchConsistency(A1_PRESENTE_FORMS, tooManyOutputs);

    assert.ok(errors.length > 0, 'Should detect count mismatch');
    assert.ok(
      errors.some(e => e.includes('Count mismatch') || e.includes('unexpected form')),
      'Error should mention mismatch or unexpected form'
    );
  });

  test('detects missing output for input form', () => {
    const incompletOutput = GOOD_GENERATED_SENTENCES.slice(0, 2); // Missing 'ter'
    const errors = validateBatchConsistency(A1_PRESENTE_FORMS, incompleteOutput);

    assert.ok(errors.length > 0, 'Should detect missing form');
    assert.ok(
      errors.some(e => e.includes('Missing sentence for: ter')),
      'Error should mention missing ter form'
    );
  });

  test('detects output for unexpected form', () => {
    const unexpectedOutput: GeneratedSentence[] = [
      ...GOOD_GENERATED_SENTENCES.slice(0, 2),
      {
        lemma: 'fazer', // Not in A1_PRESENTE_FORMS
        tense: 'presente',
        person: '1s',
        form: 'faço',
        sentence: '____ meu trabalho todos os dias com muito cuidado.',
        cefrLevel: 'A1' as CefrLevel,
      },
    ];

    const errors = validateBatchConsistency(A1_PRESENTE_FORMS, unexpectedOutput);

    assert.ok(errors.length > 0, 'Should detect unexpected form');
    assert.ok(
      errors.some(e => e.includes('unexpected form') || e.includes('fazer')),
      'Error should mention unexpected fazer form'
    );
  });
});
```

**Step 2: Fix the typo in the test**

The test above has a typo: `incompleteOutput` should be `incompletOutput`. Fix it:

```typescript
  test('detects missing output for input form', () => {
    const incompleteOutput = GOOD_GENERATED_SENTENCES.slice(0, 2); // Missing 'ter'
    const errors = validateBatchConsistency(A1_PRESENTE_FORMS, incompleteOutput);
```

**Step 3: Run tests to verify they pass**

Run: `cd scripts && node --test tests/generate-sentences.test.ts`
Expected: All tests pass

**Step 4: Commit batch consistency tests**

```bash
git add scripts/tests/generate-sentences.test.ts
git commit -m "test: add batch consistency validation tests"
```

---

## Task 8: Add Integration-Style Tests Mimicking run-pipeline Usage

**Files:**
- Modify: `scripts/tests/generate-sentences.test.ts`

**Step 1: Write integration-style scenario tests**

```typescript
describe('Integration Scenarios (Mimicking run-pipeline.ts)', () => {
  test('scenario: A1 presente tense batch generation', () => {
    // Simulate what run-pipeline.ts does for A1 presente forms
    const forms = A1_PRESENTE_FORMS;
    const formsForPrompt = forms.map(f => ({
      lemma: f.lemma,
      tense: f.tense,
      person: f.person,
      form: f.form,
      cefrLevel: f.cefrLevel,
    }));

    // Build prompt (simulating LLM call preparation)
    const { prompt, systemPrompt } = buildClaudePrompt(forms, formsForPrompt);

    // Verify prompt structure
    assert.ok(prompt.includes('3'), 'Should specify count');
    assert.ok(prompt.includes('A1'), 'Should include CEFR level');
    assert.ok(prompt.includes('presente'), 'Should include tense');
    
    // Simulate validation of generated output
    const mockGenerated = GOOD_GENERATED_SENTENCES;
    const structureErrors = mockGenerated.flatMap(validateSentenceStructure);
    const qualityErrors = mockGenerated.flatMap(validateSentenceQuality);
    const consistencyErrors = validateBatchConsistency(forms, mockGenerated);

    assert.strictEqual(structureErrors.length, 0, 'Generated sentences should pass structure validation');
    assert.strictEqual(qualityErrors.length, 0, 'Generated sentences should pass quality validation');
    assert.strictEqual(consistencyErrors.length, 0, 'Batch should be consistent');
  });

  test('scenario: B1 subjuntivo forms with higher complexity', () => {
    const forms = B1_SUBJUNTIVO_FORMS;
    const formsForPrompt = forms.map(f => ({
      lemma: f.lemma,
      tense: f.tense,
      person: f.person,
      form: f.form,
      cefrLevel: f.cefrLevel,
    }));

    const { prompt, systemPrompt } = buildClaudePrompt(forms, formsForPrompt);

    // B1 prompt should have appropriate guidance
    assert.ok(prompt.includes('B1'), 'Should include B1 level');
    assert.ok(prompt.includes('subjuntivo') || prompt.includes('subjunctive'), 'Should mention subjunctive');
    assert.ok(prompt.includes('Complex contexts OK'), 'Should allow complex contexts for B1');
  });

  test('scenario: mixed CEFR levels in batch', () => {
    const forms = MIXED_CEFR_FORMS;
    const formsForPrompt = forms.map(f => ({
      lemma: f.lemma,
      tense: f.tense,
      person: f.person,
      form: f.form,
      cefrLevel: f.cefrLevel,
    }));

    const { prompt, systemPrompt } = buildClaudePrompt(forms, formsForPrompt);

    // Should include all CEFR levels
    assert.ok(prompt.includes('A1'), 'Should include A1');
    // Note: CEFR guidance uses first form's level, so might not include all
    // But forms should all be listed
    assert.ok(prompt.includes('sou'), 'Should include A1 form');
    assert.ok(prompt.includes('precisaria'), 'Should include B2 form');
    assert.ok(prompt.includes('requerer'), 'Should include C1 form');
  });

  test('scenario: third person plural forms', () => {
    const forms = THIRD_PERSON_PLURAL_FORMS;
    const formsForPrompt = forms.map(f => ({
      lemma: f.lemma,
      tense: f.tense,
      person: f.person,
      form: f.form,
      cefrLevel: f.cefrLevel,
    }));

    const { prompt, systemPrompt } = buildClaudePrompt(forms, formsForPrompt);

    // Should list all 3p forms
    assert.ok(prompt.includes('são'), 'Should include são');
    assert.ok(prompt.includes('estão'), 'Should include estão');
    assert.ok(prompt.includes('fazem'), 'Should include fazem');
    assert.ok(prompt.includes('3p'), 'Should include person code');

    // Prohibition on subject pronouns still applies
    assert.ok(prompt.includes('DO NOT include explicit subject pronouns'), 'Should prohibit pronouns');
  });

  test('scenario: preterito-perfeito with homographs (ser/ir)', () => {
    const forms = A1_PRETERITO_PERFEITO_FORMS;
    const formsForPrompt = forms.map(f => ({
      lemma: f.lemma,
      tense: f.tense,
      person: f.person,
      form: f.form,
      cefrLevel: f.cefrLevel,
    }));

    const { prompt, systemPrompt } = buildClaudePrompt(forms, formsForPrompt);

    // Both ser and ir should be listed
    assert.ok(prompt.includes('Lemma: ser'), 'Should include ser');
    assert.ok(prompt.includes('Lemma: ir'), 'Should include ir');
    
    // Both have form 'fui'
    const fuiMatches = prompt.match(/fui/g);
    assert.ok(fuiMatches && fuiMatches.length >= 2, 'Should include "fui" for both ser and ir');
  });
});
```

**Step 2: Run tests to verify they pass**

Run: `cd scripts && node --test tests/generate-sentences.test.ts`
Expected: All tests pass

**Step 3: Commit integration scenario tests**

```bash
git add scripts/tests/generate-sentences.test.ts
git commit -m "test: add integration scenario tests mimicking run-pipeline usage"
```

---

## Task 9: Add Test Documentation and Run Full Suite

**Files:**
- Modify: `scripts/tests/generate-sentences.test.ts` (add header comment)

**Step 1: Update file header with usage documentation**

Replace the header comment with:

```typescript
/**
 * Tests for sentence generation prompt functions
 * 
 * These tests validate that:
 * 1. Prompts are constructed correctly for different scenarios
 * 2. Generated sentences would pass validation rules
 * 3. Both buildLocalPrompt and buildClaudePrompt produce equivalent prompts (baseline)
 * 4. Integration scenarios match how run-pipeline.ts uses sentence generation
 * 
 * Test Categories:
 * - Prompt Structure: Validates prompt construction and required elements
 * - Generated Sentence Validation: Tests sentence quality rules (blanks, pronouns, length)
 * - Batch Consistency: Ensures input/output matching
 * - Integration Scenarios: Mimics real run-pipeline.ts usage patterns
 * 
 * Usage:
 *   cd scripts && node --test tests/generate-sentences.test.ts
 *   cd scripts && npm test  # Runs all tests including this file
 * 
 * Future Improvements:
 * - Once baseline is established, buildLocalPrompt can be optimized for local models
 * - Tests will catch regressions when prompts diverge
 * - Add actual LLM integration tests (expensive, optional)
 */
```

**Step 2: Run full test suite**

Run: `cd scripts && node --test tests/generate-sentences.test.ts`
Expected: All tests pass (~15-20 tests total)

**Step 3: Check if tests integrate with npm test**

Run: `cd scripts && npm test 2>&1 | grep -E "(generate-sentences|passed|failed)"`
Expected: Shows generate-sentences tests running and passing

**Step 4: Commit documentation**

```bash
git add scripts/tests/generate-sentences.test.ts
git commit -m "docs: add comprehensive test documentation for sentence generation"
```

---

## Task 10: Create README for Future Prompt Iteration

**Files:**
- Create: `scripts/tests/README-sentence-generation-testing.md`

**Step 1: Write README content**

```markdown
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
```

**Step 2: Commit README**

```bash
git add scripts/tests/README-sentence-generation-testing.md
git commit -m "docs: add sentence generation testing guide"
```

---

## Summary

**Completed:**
- ✅ Aligned buildLocalPrompt with buildClaudePrompt (baseline)
- ✅ Created comprehensive test suite with 15+ tests
- ✅ Added validation helpers for structure, quality, and consistency
- ✅ Tested integration scenarios matching run-pipeline.ts usage
- ✅ Documented testing approach and iteration workflow

**Next Steps:**
1. Run actual generation tests with both providers
2. Review generated sentence quality manually
3. If issues found, iterate on shared prompt
4. Once baseline validated, optimize buildLocalPrompt for local models

**Test File:** `scripts/tests/generate-sentences.test.ts`
**Documentation:** `scripts/tests/README-sentence-generation-testing.md`

---

## Plan Complete

Plan saved to `docs/plans/2024-12-30-test-sentence-generation-prompts.md`.

**Two execution options:**

**1. Subagent-Driven (this session)** - I dispatch fresh subagent per task, review between tasks, fast iteration

**2. Parallel Session (separate)** - Open new session with executing-plans, batch execution with checkpoints

**Which approach would you like?**
