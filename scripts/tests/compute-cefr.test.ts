// scripts/tests/compute-cefr.test.ts
import { describe, it } from 'node:test';
import assert from 'node:assert';
import { computeCefrLevel, getCefrStep } from '../compute-cefr.ts';
import type { CefrLevel } from '../lib/dataset-types.ts';

describe('CEFR Computation', () => {
  it('should compute level for high-frequency verb', () => {
    // ser (rank 1), presente (A1), top 100 modifier (-1)
    const level = computeCefrLevel('A1', 1, []);
    assert.strictEqual(level, 'A1'); // Can't go below A1
  });

  it('should compute level for medium-frequency verb', () => {
    // rank 250, presente (A1), no modifier
    const level = computeCefrLevel('A1', 250, []);
    assert.strictEqual(level, 'A1');
  });

  it('should compute level for low-frequency verb', () => {
    // rank 800, presente (A1), +1 step modifier
    const level = computeCefrLevel('A1', 800, []);
    assert.strictEqual(level, 'A2');
  });

  it('should apply sentence vocabulary ceiling', () => {
    // rank 10, presente (A1), but used in B2 sentence
    const level = computeCefrLevel('A1', 10, ['B2']);
    assert.strictEqual(level, 'B2');
  });

  it('should get correct CEFR step up', () => {
    assert.strictEqual(getCefrStep('A1', 1), 'A2');
    assert.strictEqual(getCefrStep('A2', 1), 'B1');
    assert.strictEqual(getCefrStep('C2', 1), 'C2'); // Can't go above C2
  });

  it('should get correct CEFR step down', () => {
    assert.strictEqual(getCefrStep('A2', -1), 'A1');
    assert.strictEqual(getCefrStep('A1', -1), 'A1'); // Can't go below A1
  });
});
