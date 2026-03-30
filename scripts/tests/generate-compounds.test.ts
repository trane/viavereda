// scripts/tests/generate-compounds.test.ts
import { describe, it, before } from 'node:test';
import assert from 'node:assert';
import { generateCompounds } from '../generate-compounds.ts';
import { readFile } from 'node:fs/promises';
import { join } from 'node:path';
import { datasetPaths } from '../lib/dataset-paths.ts';
import type { ExpandedConjugation } from '../lib/dataset-types.ts';

describe('Generate Compound Tenses', () => {
  before(async () => {
    await generateCompounds();
  });

  it('should create expanded conjugation file', async () => {
    const serPath = join(datasetPaths.derived.conjugationsExpanded, 'ser.json');
    const content = await readFile(serPath, 'utf-8');
    const expanded: ExpandedConjugation = JSON.parse(content);
    assert.strictEqual(expanded.lemma, 'ser');
  });

  it('should include simple tenses from source', async () => {
    const serPath = join(datasetPaths.derived.conjugationsExpanded, 'ser.json');
    const content = await readFile(serPath, 'utf-8');
    const expanded: ExpandedConjugation = JSON.parse(content);
    assert.strictEqual(expanded.simple.presente['1s'], 'sou');
  });

  it('should generate preterito-perfeito-composto', async () => {
    const serPath = join(datasetPaths.derived.conjugationsExpanded, 'ser.json');
    const content = await readFile(serPath, 'utf-8');
    const expanded: ExpandedConjugation = JSON.parse(content);
    assert.strictEqual(expanded.compound['preterito-perfeito-composto']['1s'], 'tenho sido');
    assert.strictEqual(expanded.compound['preterito-perfeito-composto']['3s'], 'tem sido');
  });

  it('should generate mais-que-perfeito-composto', async () => {
    const serPath = join(datasetPaths.derived.conjugationsExpanded, 'ser.json');
    const content = await readFile(serPath, 'utf-8');
    const expanded: ExpandedConjugation = JSON.parse(content);
    assert.strictEqual(expanded.compound['mais-que-perfeito-composto']['1s'], 'tinha sido');
  });

  it('should generate futuro-composto', async () => {
    const serPath = join(datasetPaths.derived.conjugationsExpanded, 'ser.json');
    const content = await readFile(serPath, 'utf-8');
    const expanded: ExpandedConjugation = JSON.parse(content);
    assert.strictEqual(expanded.compound['futuro-composto']['1s'], 'terei sido');
  });
});
