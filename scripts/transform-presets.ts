// scripts/transform-presets.ts
import { readFile } from 'node:fs/promises';
import { join } from 'node:path';
import { fileURLToPath } from 'node:url';
import { dirname } from 'node:path';
import { displayNameToId } from './lib/tense-mappings.ts';

const __filename = fileURLToPath(import.meta.url);
const __dirname = dirname(__filename);

export interface SourcePreset {
  preset: string;
  tenses: string[];
  verbs?: string[];
}

export interface OutputPreset {
  id: string;
  name: string;
  tenses: string[];
  verbs: string[] | null;
  persons: string[] | null;
}

function nameToId(name: string): string {
  return name
    .toLowerCase()
    .replace(/\s+-\s+/g, '-')
    .replace(/\s+/g, '-');
}

export function transformPresets(source: SourcePreset[]): OutputPreset[] {
  return source.map(preset => {
    const tenses = preset.tenses.map(displayName => {
      const id = displayNameToId(displayName);
      if (!id) {
        throw new Error(`Unknown tense: ${displayName}`);
      }
      return id;
    });

    return {
      id: nameToId(preset.preset),
      name: preset.preset,
      tenses,
      verbs: preset.verbs ?? null,
      persons: null
    };
  });
}

export async function loadAndTransformPresets(): Promise<OutputPreset[]> {
  const sourcePath = join(__dirname, '../Data/sources/cefr_presets.json');
  const content = await readFile(sourcePath, 'utf-8');
  const source: SourcePreset[] = JSON.parse(content);
  return transformPresets(source);
}

// Run if executed directly
if (import.meta.url === `file://${process.argv[1]}`) {
  loadAndTransformPresets()
    .then(presets => {
      console.log('Transformed presets:');
      console.log(JSON.stringify(presets, null, 2));
    })
    .catch(console.error);
}
