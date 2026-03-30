// scripts/generate-compounds.ts
import { readdir, readFile, writeFile } from 'node:fs/promises';
import { join } from 'node:path';
import { datasetPaths, ensureDatasetDirectories } from './lib/dataset-paths.ts';
import type { Conjugation, ExpandedConjugation, PersonForms, PersonCode } from './lib/dataset-types.ts';

/** Tenses used to form compound tenses */
const SIMPLE_TENSES_FOR_COMPOUNDS = [
  'presente',
  'preterito-imperfeito',
  'futuro-do-presente'
];

/** Mapping from simple tense to compound tense name */
const COMPOUND_TENSE_NAMES: Record<string, string> = {
  'presente': 'preterito-perfeito-composto',
  'preterito-imperfeito': 'mais-que-perfeito-composto',
  'futuro-do-presente': 'futuro-composto'
};

/** Load ter conjugations (auxiliary verb) */
async function loadTerConjugations(): Promise<Conjugation> {
  const terPath = join(datasetPaths.source.conjugations, 'ter.json');
  const content = await readFile(terPath, 'utf-8');
  return JSON.parse(content);
}

/** Get participle string (handle double participles) */
function getParticiple(conjugation: Conjugation): string {
  if (typeof conjugation.participle === 'string') {
    return conjugation.participle;
  }
  // For double participles, prefer irregular in compounds
  return conjugation.participle.irregular;
}

/** Generate compound forms for a tense */
function generateCompoundForms(terForms: PersonForms, participle: string): PersonForms {
  const compound: any = {};

  for (const person of ['1s', '3s', '1p', '3p'] as PersonCode[]) {
    const auxiliaryForm = terForms[person];
    if (auxiliaryForm === null) {
      compound[person] = null;
    } else {
      compound[person] = `${auxiliaryForm} ${participle}`;
    }
  }

  return compound;
}

/** Generate compounds for a single verb */
async function generateVerbCompounds(conjugation: Conjugation, ter: Conjugation): Promise<ExpandedConjugation> {
  const compound: any = {};
  const participle = getParticiple(conjugation);

  for (const simpleTense of SIMPLE_TENSES_FOR_COMPOUNDS) {
    const compoundTenseName = COMPOUND_TENSE_NAMES[simpleTense];
    const terForms = ter.tenses[simpleTense];

    if (terForms) {
      compound[compoundTenseName] = generateCompoundForms(terForms, participle);
    }
  }

  return {
    lemma: conjugation.lemma,
    simple: conjugation.tenses,
    compound,
    participle: conjugation.participle
  };
}

/** Main generation function */
export async function generateCompounds() {
  console.log('Generating compound tenses...');

  await ensureDatasetDirectories();

  const ter = await loadTerConjugations();
  const conjugationFiles = await readdir(datasetPaths.source.conjugations);

  for (const file of conjugationFiles) {
    if (!file.endsWith('.json')) continue;

    const content = await readFile(join(datasetPaths.source.conjugations, file), 'utf-8');
    const conjugation: Conjugation = JSON.parse(content);

    const expanded = await generateVerbCompounds(conjugation, ter);

    const outputPath = join(datasetPaths.derived.conjugationsExpanded, file);
    await writeFile(outputPath, JSON.stringify(expanded, null, 2));
  }

  console.log(`Generated compound tenses for ${conjugationFiles.length} verbs`);
}

/** Run if called directly */
if (import.meta.url === `file://${process.argv[1]}`) {
  generateCompounds().catch(console.error);
}
