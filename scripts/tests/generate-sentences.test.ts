import { describe, test } from 'node:test';
import assert from 'node:assert';
import type { CefrLevel, PersonCode } from '../lib/dataset-types.ts';
import { buildClaudePrompt, buildLocalPrompt, getCefrGuidance } from '../generate-sentences.ts';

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
    person: '1s' as PersonCode,
    form: 'sou',
    sentence: 'Sou muito feliz hoje porque ganhei um presente.',
    cefrLevel: 'A1' as CefrLevel,
  },
  multipleblanks: {
    lemma: 'ser',
    tense: 'presente',
    person: '1s' as PersonCode,
    form: 'sou',
    sentence: '____ feliz e ____ professora de português na escola.',
    cefrLevel: 'A1' as CefrLevel,
  },
  explicitSubject: {
    lemma: 'ser',
    tense: 'presente',
    person: '1s' as PersonCode,
    form: 'sou',
    sentence: 'Eu ____ muito feliz hoje porque ganhei um presente.',
    cefrLevel: 'A1' as CefrLevel,
  },
  tooShort: {
    lemma: 'ser',
    tense: 'presente',
    person: '1s' as PersonCode,
    form: 'sou',
    sentence: '____ muito feliz.',
    cefrLevel: 'A1' as CefrLevel,
  },
  tooLong: {
    lemma: 'ser',
    tense: 'presente',
    person: '1s' as PersonCode,
    form: 'sou',
    sentence: '____ muito feliz hoje porque ganhei um presente especial do meu melhor amigo que conheci na escola há muitos anos.',
    cefrLevel: 'A1' as CefrLevel,
  },
  multipleSentences: {
    lemma: 'ser',
    tense: 'presente',
    person: '1s' as PersonCode,
    form: 'sou',
    sentence: '____ professora de português. Trabalho na escola há cinco anos.',
    cefrLevel: 'A1' as CefrLevel,
  },
};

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
        person: '1s' as PersonCode,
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
    const incompleteOutput = GOOD_GENERATED_SENTENCES.slice(0, 2); // Missing 'ter'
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

  test('scenario: getCefrGuidance provides appropriate content', () => {
    const a1Guidance = getCefrGuidance('A1');
    const b2Guidance = getCefrGuidance('B2');
    const c2Guidance = getCefrGuidance('C2');

    // Check A1 is simple
    assert.ok(a1Guidance.includes('simple'), 'A1 guidance should mention simplicity');
    assert.ok(a1Guidance.includes('common vocabulary'), 'A1 should use common vocabulary');

    // Check B2 is more complex
    assert.ok(b2Guidance.includes('Abstract'), 'B2 should allow abstract concepts');
    assert.ok(b2Guidance.includes('Advanced vocabulary'), 'B2 should use advanced vocabulary');

    // Check C2 is mastery
    assert.ok(c2Guidance.includes('Mastery'), 'C2 should indicate mastery level');
    assert.ok(c2Guidance.includes('Native-like'), 'C2 should expect native-like proficiency');
  });
});
