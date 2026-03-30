// scripts/tests/tense-mappings.test.ts
import { describe, it } from 'node:test';
import assert from 'node:assert';
import { displayNameToId, idToDisplayName, TENSE_MAPPINGS } from '../lib/tense-mappings.ts';

describe('tense-mappings', () => {
  it('maps display names to IDs', () => {
    assert.strictEqual(displayNameToId('Presente'), 'presente');
    assert.strictEqual(displayNameToId('Pretérito Perfeito'), 'preterito-perfeito');
    assert.strictEqual(displayNameToId('Presente Contínuo'), 'presente-continuo');
  });

  it('maps IDs to display names', () => {
    assert.strictEqual(idToDisplayName('presente'), 'Presente');
    assert.strictEqual(idToDisplayName('preterito-perfeito'), 'Pretérito Perfeito');
  });

  it('returns undefined for unknown mappings', () => {
    assert.strictEqual(displayNameToId('Unknown Tense'), undefined);
    assert.strictEqual(idToDisplayName('unknown-tense'), undefined);
  });

  it('includes all required tenses from cefr_presets.json', () => {
    const requiredTenses = [
      'Presente', 'Pretérito Perfeito', 'Pretérito Imperfeito',
      'Presente Contínuo', 'Passado Contínuo', 'Imperativo Afirmativo',
      'Imperativo Negativo', 'Futuro do Presente', 'Futuro do Pretérito',
      'Presente do Subjuntivo', 'Pretérito Imperfeito do Subjuntivo',
      'Futuro do Subjuntivo', 'Infinitivo Pessoal',
      'Pretérito Perfeito Composto', 'Pretérito Mais-que-perfeito Composto',
      'Presente Contínuo do Subjuntivo', 'Passado Contínuo do Subjuntivo',
      'Futuro Contínuo', 'Futuro Contínuo do Subjuntivo',
      'Pretérito Perfeito do Subjuntivo', 'Futuro do Presente Composto',
      'Futuro do Pretérito Composto', 'Pretérito Mais-que-perfeito do Subjuntivo',
      'Futuro Composto do Subjuntivo', 'Infinitivo Pessoal Composto'
    ];

    for (const tense of requiredTenses) {
      assert.ok(displayNameToId(tense) !== undefined, `Missing mapping for: ${tense}`);
    }
  });
});
