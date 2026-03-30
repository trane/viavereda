import { describe, test } from 'node:test';
import assert from 'node:assert';
import { readFile } from 'node:fs/promises';
import { join } from 'node:path';
import { fileURLToPath } from 'node:url';
import { dirname } from 'node:path';

const __filename = fileURLToPath(import.meta.url);
const __dirname = dirname(__filename);

/**
 * Tests for assemble-app-data.ts
 *
 * These tests verify that the Option B format is correctly assembled
 * from the source data files.
 */

describe('App Data Assembly - Structure', () => {
  test('app-data.json exists and is valid JSON', async () => {
    const appDataPath = join(__dirname, '../../Data/app-data.json');
    const content = await readFile(appDataPath, 'utf-8');
    const appData = JSON.parse(content);

    assert.ok(appData, 'App data should be parseable');
  });

  test('has correct version', async () => {
    const appDataPath = join(__dirname, '../../Data/app-data.json');
    const content = await readFile(appDataPath, 'utf-8');
    const appData = JSON.parse(content);

    assert.strictEqual(appData.version, '2.0', 'Version should be 2.0');
  });

  test('has all required top-level properties', async () => {
    const appDataPath = join(__dirname, '../../Data/app-data.json');
    const content = await readFile(appDataPath, 'utf-8');
    const appData = JSON.parse(content);

    assert.ok(appData.version, 'Should have version');
    assert.ok(appData.metadata, 'Should have metadata');
    assert.ok(Array.isArray(appData.lemmas), 'Should have lemmas array');
    assert.ok(Array.isArray(appData.forms), 'Should have forms array');
    assert.ok(Array.isArray(appData.sentences), 'Should have sentences array');
    assert.ok(appData.index, 'Should have index');
  });

  test('metadata contains all required fields', async () => {
    const appDataPath = join(__dirname, '../../Data/app-data.json');
    const content = await readFile(appDataPath, 'utf-8');
    const appData = JSON.parse(content);

    const { metadata } = appData;
    assert.ok(metadata.generated, 'Should have generated timestamp');
    assert.ok(typeof metadata.verbCount === 'number', 'Should have verbCount');
    assert.ok(typeof metadata.formCount === 'number', 'Should have formCount');
    assert.ok(
      typeof metadata.sentenceCount === 'number',
      'Should have sentenceCount'
    );
  });

  test('index contains all required sub-indexes', async () => {
    const appDataPath = join(__dirname, '../../Data/app-data.json');
    const content = await readFile(appDataPath, 'utf-8');
    const appData = JSON.parse(content);

    const { index } = appData;
    assert.ok(index.formsByLemma, 'Should have formsByLemma index');
    assert.ok(index.formsByCefr, 'Should have formsByCefr index');
    assert.ok(index.sentencesByForm, 'Should have sentencesByForm index');
  });
});

describe('App Data Assembly - Lemmas', () => {
  test('lemmas are sorted by frequency rank', async () => {
    const appDataPath = join(__dirname, '../../Data/app-data.json');
    const content = await readFile(appDataPath, 'utf-8');
    const appData = JSON.parse(content);

    const { lemmas } = appData;
    for (let i = 1; i < lemmas.length; i++) {
      assert.ok(
        lemmas[i].frequencyRank >= lemmas[i - 1].frequencyRank,
        'Lemmas should be sorted by frequency rank'
      );
    }
  });

  test('lemmas have all required fields', async () => {
    const appDataPath = join(__dirname, '../../Data/app-data.json');
    const content = await readFile(appDataPath, 'utf-8');
    const appData = JSON.parse(content);

    const { lemmas } = appData;
    assert.ok(lemmas.length > 0, 'Should have at least one lemma');

    const lemma = lemmas[0];
    assert.ok(lemma.id, 'Lemma should have id');
    assert.ok(
      typeof lemma.frequencyRank === 'number',
      'Lemma should have frequencyRank'
    );
    assert.ok(lemma.transitivity, 'Lemma should have transitivity');
  });

  test('most frequent verb is "ser"', async () => {
    const appDataPath = join(__dirname, '../../Data/app-data.json');
    const content = await readFile(appDataPath, 'utf-8');
    const appData = JSON.parse(content);

    const { lemmas } = appData;
    const firstLemma = lemmas[0];
    assert.strictEqual(firstLemma.id, 'ser', 'First lemma should be "ser"');
    assert.strictEqual(
      firstLemma.frequencyRank,
      1,
      'First lemma should have rank 1'
    );
  });
});

describe('App Data Assembly - Forms', () => {
  test('forms have all required fields', async () => {
    const appDataPath = join(__dirname, '../../Data/app-data.json');
    const content = await readFile(appDataPath, 'utf-8');
    const appData = JSON.parse(content);

    const { forms } = appData;
    assert.ok(forms.length > 0, 'Should have at least one form');

    const form = forms[0];
    assert.ok(form.id, 'Form should have id');
    assert.ok(form.lemma, 'Form should have lemma');
    assert.ok(form.tense, 'Form should have tense');
    assert.ok(form.person, 'Form should have person');
    assert.ok(form.form, 'Form should have form text');
    assert.ok(form.cefrLevel, 'Form should have cefrLevel');
  });

  test('form IDs follow convention: lemma-tense-person', async () => {
    const appDataPath = join(__dirname, '../../Data/app-data.json');
    const content = await readFile(appDataPath, 'utf-8');
    const appData = JSON.parse(content);

    const { forms } = appData;
    const form = forms[0];

    const expectedId = `${form.lemma}-${form.tense}-${form.person}`;
    assert.strictEqual(
      form.id,
      expectedId,
      'Form ID should follow lemma-tense-person convention'
    );
  });

  test('all forms have valid CEFR levels', async () => {
    const appDataPath = join(__dirname, '../../Data/app-data.json');
    const content = await readFile(appDataPath, 'utf-8');
    const appData = JSON.parse(content);

    const validLevels = ['A1', 'A2', 'B1', 'B2', 'C1', 'C2'];
    const { forms } = appData;

    for (const form of forms) {
      assert.ok(
        validLevels.includes(form.cefrLevel),
        `Form ${form.id} should have valid CEFR level, got ${form.cefrLevel}`
      );
    }
  });

  test('form count matches metadata', async () => {
    const appDataPath = join(__dirname, '../../Data/app-data.json');
    const content = await readFile(appDataPath, 'utf-8');
    const appData = JSON.parse(content);

    assert.strictEqual(
      appData.forms.length,
      appData.metadata.formCount,
      'Form count should match metadata'
    );
  });
});

describe('App Data Assembly - Sentences', () => {
  test('sentences have all required fields', async () => {
    const appDataPath = join(__dirname, '../../Data/app-data.json');
    const content = await readFile(appDataPath, 'utf-8');
    const appData = JSON.parse(content);

    const { sentences } = appData;
    assert.ok(sentences.length > 0, 'Should have at least one sentence');

    const sentence = sentences[0];
    assert.ok(sentence.id, 'Sentence should have id');
    assert.ok(sentence.template, 'Sentence should have template');
    assert.ok(Array.isArray(sentence.blanks), 'Sentence should have blanks array');
    assert.ok(sentence.vocabLevel, 'Sentence should have vocabLevel');
  });

  test('sentence templates contain blank placeholder', async () => {
    const appDataPath = join(__dirname, '../../Data/app-data.json');
    const content = await readFile(appDataPath, 'utf-8');
    const appData = JSON.parse(content);

    const { sentences } = appData;

    for (const sentence of sentences) {
      assert.ok(
        sentence.template.includes('____'),
        `Sentence ${sentence.id} should contain blank placeholder`
      );
    }
  });

  test('sentence blanks have valid structure', async () => {
    const appDataPath = join(__dirname, '../../Data/app-data.json');
    const content = await readFile(appDataPath, 'utf-8');
    const appData = JSON.parse(content);

    const { sentences } = appData;
    const sentence = sentences[0];

    assert.ok(sentence.blanks.length > 0, 'Should have at least one blank');

    const blank = sentence.blanks[0];
    assert.ok(typeof blank.position === 'number', 'Blank should have position');
    assert.ok(blank.type, 'Blank should have type');
    assert.ok(Array.isArray(blank.valid), 'Blank should have valid array');
    assert.ok(blank.valid.length > 0, 'Valid array should not be empty');

    const validation = blank.valid[0];
    assert.ok(validation.lemma, 'Validation should have lemma');
    assert.ok(validation.tense, 'Validation should have tense');
  });

  test('sentence count matches metadata', async () => {
    const appDataPath = join(__dirname, '../../Data/app-data.json');
    const content = await readFile(appDataPath, 'utf-8');
    const appData = JSON.parse(content);

    assert.strictEqual(
      appData.sentences.length,
      appData.metadata.sentenceCount,
      'Sentence count should match metadata'
    );
  });
});

describe('App Data Assembly - Indexes', () => {
  test('formsByLemma index is complete', async () => {
    const appDataPath = join(__dirname, '../../Data/app-data.json');
    const content = await readFile(appDataPath, 'utf-8');
    const appData = JSON.parse(content);

    const { lemmas, forms, index } = appData;

    // Every lemma should be in the index
    for (const lemma of lemmas) {
      assert.ok(
        index.formsByLemma[lemma.id],
        `Index should contain forms for lemma ${lemma.id}`
      );
      assert.ok(
        index.formsByLemma[lemma.id].length > 0,
        `Lemma ${lemma.id} should have at least one form`
      );
    }

    // Every form ID in the index should exist in forms array
    for (const [lemmaId, formIds] of Object.entries(index.formsByLemma)) {
      for (const formId of formIds as string[]) {
        const form = forms.find((f: any) => f.id === formId);
        assert.ok(
          form,
          `Form ${formId} in index should exist in forms array`
        );
        assert.strictEqual(
          form?.lemma,
          lemmaId,
          `Form ${formId} should belong to lemma ${lemmaId}`
        );
      }
    }
  });

  test('formsByCefr index is complete', async () => {
    const appDataPath = join(__dirname, '../../Data/app-data.json');
    const content = await readFile(appDataPath, 'utf-8');
    const appData = JSON.parse(content);

    const { forms, index } = appData;

    // Every form should be in the index under its CEFR level
    for (const form of forms) {
      assert.ok(
        index.formsByCefr[form.cefrLevel],
        `Index should contain CEFR level ${form.cefrLevel}`
      );
      assert.ok(
        index.formsByCefr[form.cefrLevel].includes(form.id),
        `CEFR index should contain form ${form.id}`
      );
    }
  });

  test('sentencesByForm index maps to valid sentences', async () => {
    const appDataPath = join(__dirname, '../../Data/app-data.json');
    const content = await readFile(appDataPath, 'utf-8');
    const appData = JSON.parse(content);

    const { sentences, index } = appData;

    // Every sentence ID in the index should exist in sentences array
    for (const [formId, sentenceIds] of Object.entries(
      index.sentencesByForm
    )) {
      for (const sentenceId of sentenceIds as string[]) {
        const sentence = sentences.find((s: any) => s.id === sentenceId);
        assert.ok(
          sentence,
          `Sentence ${sentenceId} in index should exist in sentences array`
        );
      }
    }
  });

  test('sentencesByForm index correctly links forms to sentences', async () => {
    const appDataPath = join(__dirname, '../../Data/app-data.json');
    const content = await readFile(appDataPath, 'utf-8');
    const appData = JSON.parse(content);

    const { forms, sentences, index } = appData;

    // Pick a form and verify its sentences actually reference it
    const formWithSentences = Object.entries(index.sentencesByForm)[0];
    if (!formWithSentences) return; // Skip if no sentences

    const [formId, sentenceIds] = formWithSentences;
    const form = forms.find((f: any) => f.id === formId);
    assert.ok(form, `Form ${formId} should exist`);

    // Each sentence should reference the form's lemma and tense
    for (const sentenceId of sentenceIds as string[]) {
      const sentence = sentences.find((s: any) => s.id === sentenceId);
      assert.ok(sentence, `Sentence ${sentenceId} should exist`);

      // Check if any blank's valid array contains this form's lemma and tense
      const hasMatchingBlank = sentence!.blanks.some((blank: any) =>
        blank.valid.some(
          (v: any) => v.lemma === form!.lemma && v.tense === form!.tense
        )
      );

      assert.ok(
        hasMatchingBlank,
        `Sentence ${sentenceId} should reference form ${formId}`
      );
    }
  });
});

describe('App Data Assembly - Data Consistency', () => {
  test('verb count matches lemmas array length', async () => {
    const appDataPath = join(__dirname, '../../Data/app-data.json');
    const content = await readFile(appDataPath, 'utf-8');
    const appData = JSON.parse(content);

    assert.strictEqual(
      appData.metadata.verbCount,
      appData.lemmas.length,
      'Verb count should match lemmas array length'
    );
  });

  test('all form lemmas exist in lemmas array', async () => {
    const appDataPath = join(__dirname, '../../Data/app-data.json');
    const content = await readFile(appDataPath, 'utf-8');
    const appData = JSON.parse(content);

    const { lemmas, forms } = appData;
    const lemmaIds = new Set(lemmas.map((l: any) => l.id));

    for (const form of forms) {
      assert.ok(
        lemmaIds.has(form.lemma),
        `Form ${form.id} references non-existent lemma ${form.lemma}`
      );
    }
  });

  test('no duplicate lemma IDs', async () => {
    const appDataPath = join(__dirname, '../../Data/app-data.json');
    const content = await readFile(appDataPath, 'utf-8');
    const appData = JSON.parse(content);

    const { lemmas } = appData;
    const ids = lemmas.map((l: any) => l.id);
    const uniqueIds = new Set(ids);

    assert.strictEqual(
      ids.length,
      uniqueIds.size,
      'Should have no duplicate lemma IDs'
    );
  });

  test('no duplicate form IDs', async () => {
    const appDataPath = join(__dirname, '../../Data/app-data.json');
    const content = await readFile(appDataPath, 'utf-8');
    const appData = JSON.parse(content);

    const { forms } = appData;
    const ids = forms.map((f: any) => f.id);
    const uniqueIds = new Set(ids);

    assert.strictEqual(
      ids.length,
      uniqueIds.size,
      'Should have no duplicate form IDs'
    );
  });

  test('no duplicate sentence IDs', async () => {
    const appDataPath = join(__dirname, '../../Data/app-data.json');
    const content = await readFile(appDataPath, 'utf-8');
    const appData = JSON.parse(content);

    const { sentences } = appData;
    const ids = sentences.map((s: any) => s.id);
    const uniqueIds = new Set(ids);

    assert.strictEqual(
      ids.length,
      uniqueIds.size,
      'Should have no duplicate sentence IDs'
    );
  });
});
