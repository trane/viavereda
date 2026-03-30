// scripts/tests/lib/dataset-paths.test.ts
import { describe, it } from 'node:test';
import assert from 'node:assert';
import { datasetPaths, ensureDatasetDirectories } from '../../lib/dataset-paths.ts';
import { existsSync } from 'node:fs';

describe('Dataset Paths', () => {
  it('should provide correct source paths', () => {
    assert.ok(datasetPaths.source.html.endsWith('Data/source/html'));
    assert.ok(datasetPaths.source.tenses.endsWith('Data/source/tenses'));
    assert.ok(datasetPaths.source.lemmas.endsWith('Data/source/lemmas'));
    assert.ok(datasetPaths.source.conjugations.endsWith('Data/source/conjugations'));
    assert.ok(datasetPaths.source.sentences.endsWith('Data/source/sentences'));
  });

  it('should provide correct derived paths', () => {
    assert.ok(datasetPaths.derived.conjugationsExpanded.endsWith('Data/derived/conjugations-expanded'));
    assert.ok(datasetPaths.derived.forms.endsWith('Data/derived/forms'));
  });

  it('should create all directories', async () => {
    await ensureDatasetDirectories();
    assert.ok(existsSync(datasetPaths.source.html));
    assert.ok(existsSync(datasetPaths.source.tenses));
    assert.ok(existsSync(datasetPaths.derived.forms));
  });
});
