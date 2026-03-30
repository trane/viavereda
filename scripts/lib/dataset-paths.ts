// scripts/lib/dataset-paths.ts
import { join } from 'node:path';
import { mkdir } from 'node:fs/promises';
import { fileURLToPath } from 'node:url';
import { dirname } from 'node:path';

const __filename = fileURLToPath(import.meta.url);
const __dirname = dirname(__filename);

/** Root data directory */
const DATA_ROOT = join(__dirname, '../../Data');

/** Dataset directory paths */
export const datasetPaths = {
  source: {
    html: join(DATA_ROOT, 'source/html'),
    tenses: join(DATA_ROOT, 'source/tenses'),
    lemmas: join(DATA_ROOT, 'source/lemmas'),
    conjugations: join(DATA_ROOT, 'source/conjugations'),
    sentences: join(DATA_ROOT, 'source/sentences')
  },
  derived: {
    conjugationsExpanded: join(DATA_ROOT, 'derived/conjugations-expanded'),
    forms: join(DATA_ROOT, 'derived/forms')
  }
};

/** Create all dataset directories */
export async function ensureDatasetDirectories(): Promise<void> {
  const paths = [
    ...Object.values(datasetPaths.source),
    ...Object.values(datasetPaths.derived)
  ];

  for (const path of paths) {
    await mkdir(path, { recursive: true });
  }
}
