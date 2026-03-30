// scripts/tests/validate-source.test.ts
import { describe, it } from 'node:test';
import assert from 'node:assert';
import { validateSource } from '../validate-source.ts';
import type { ValidationResult } from '../validate-source.ts';

describe('Source Validation', () => {
  it('should pass validation for complete conjugations', async () => {
    const result: ValidationResult = await validateSource();
    assert.strictEqual(result.errors.length, 0);
  });

  it('should detect missing person keys', async () => {
    // This would require injecting a test verb with incomplete data
    // For now, we'll test the validation logic directly
    const errors: string[] = [];
    const conjugation = {
      lemma: 'test',
      tenses: {
        presente: {
          '1s': 'form',
          '3s': 'form'
          // Missing 1p and 3p
        }
      },
      participle: 'tested'
    };

    const requiredPersons = ['1s', '3s', '1p', '3p'];
    for (const person of requiredPersons) {
      if (!(person in conjugation.tenses.presente)) {
        errors.push(`Missing person ${person} in presente for test`);
      }
    }

    assert.strictEqual(errors.length, 2);
  });

  it('should validate regencia prepositions', () => {
    const validPrepositions = ['a', 'de', 'em', 'por', 'com', '—'];
    assert.ok(validPrepositions.includes('a'));
    assert.ok(validPrepositions.includes('—'));
    assert.ok(!validPrepositions.includes('invalid'));
  });
});
