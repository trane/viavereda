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

/** Tenses used to form continuous tenses */
const CONTINUOUS_BASE_TENSES = [
  'presente',
  'preterito-imperfeito',
  'futuro-do-presente',
  'presente-do-subjuntivo',
  'preterito-imperfeito-do-subjuntivo',
  'futuro-do-subjuntivo'
];

/** Mapping from base tense to continuous tense name */
const CONTINUOUS_TENSE_NAMES: Record<string, string> = {
  'presente': 'presente-continuo',
  'preterito-imperfeito': 'passado-continuo',
  'futuro-do-presente': 'futuro-continuo',
  'presente-do-subjuntivo': 'presente-continuo-do-subjuntivo',
  'preterito-imperfeito-do-subjuntivo': 'passado-continuo-do-subjuntivo',
  'futuro-do-subjuntivo': 'futuro-continuo-do-subjuntivo'
};

/** Irregular gerunds that don't follow standard patterns */
const IRREGULAR_GERUNDS: Record<string, string> = {
  'pôr': 'pondo',
  'vir': 'vindo',
  'ter': 'tendo',
  'ser': 'sendo',
  'ir': 'indo'
};

/** Load ter conjugations (auxiliary verb) */
async function loadTerConjugations(): Promise<Conjugation> {
  const terPath = join(datasetPaths.source.conjugations, 'ter.json');
  const content = await readFile(terPath, 'utf-8');
  return JSON.parse(content);
}

/** Load estar conjugations (auxiliary for continuous) */
async function loadEstarConjugations(): Promise<Conjugation> {
  const estarPath = join(datasetPaths.source.conjugations, 'estar.json');
  const content = await readFile(estarPath, 'utf-8');
  return JSON.parse(content);
}

/** Derive gerund from lemma */
function getGerund(lemma: string): string {
  // Check for irregular gerunds first
  if (IRREGULAR_GERUNDS[lemma]) {
    return IRREGULAR_GERUNDS[lemma];
  }

  // Handle -ar verbs: stem + -ando
  if (lemma.endsWith('ar')) {
    return lemma.slice(0, -2) + 'ando';
  }

  // Handle -er verbs: stem + -endo
  if (lemma.endsWith('er')) {
    return lemma.slice(0, -2) + 'endo';
  }

  // Handle -ir verbs: stem + -indo
  if (lemma.endsWith('ir')) {
    return lemma.slice(0, -2) + 'indo';
  }

  // Handle -or verbs (like pôr derivatives): stem + -ondo
  if (lemma.endsWith('or')) {
    return lemma.slice(0, -2) + 'ondo';
  }

  // Fallback: return lemma + 'ndo' (shouldn't happen with valid verbs)
  return lemma + 'ndo';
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

/** Generate continuous forms for a tense */
function generateContinuousForms(estarForms: PersonForms, gerund: string): PersonForms {
  const continuous: any = {};

  for (const person of ['1s', '3s', '1p', '3p'] as PersonCode[]) {
    const auxiliaryForm = estarForms[person];
    if (auxiliaryForm === null) {
      continuous[person] = null;
    } else {
      continuous[person] = `${auxiliaryForm} ${gerund}`;
    }
  }

  return continuous;
}

/** Generate compounds for a single verb */
async function generateVerbCompounds(
  conjugation: Conjugation,
  ter: Conjugation,
  estar: Conjugation
): Promise<ExpandedConjugation> {
  const compound: any = {};
  const participle = getParticiple(conjugation);
  const gerund = getGerund(conjugation.lemma);

  // Existing compound tenses (ter + participle)
  for (const simpleTense of SIMPLE_TENSES_FOR_COMPOUNDS) {
    const compoundTenseName = COMPOUND_TENSE_NAMES[simpleTense];
    const terForms = ter.tenses[simpleTense];

    if (terForms) {
      compound[compoundTenseName] = generateCompoundForms(terForms, participle);
    }
  }

  // Continuous tenses (estar + gerund)
  for (const baseTense of CONTINUOUS_BASE_TENSES) {
    const continuousTenseName = CONTINUOUS_TENSE_NAMES[baseTense];
    const estarForms = estar.tenses[baseTense];

    if (estarForms) {
      compound[continuousTenseName] = generateContinuousForms(estarForms, gerund);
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
  console.log('Generating compound and continuous tenses...');

  await ensureDatasetDirectories();

  const ter = await loadTerConjugations();
  const estar = await loadEstarConjugations();
  const conjugationFiles = await readdir(datasetPaths.source.conjugations);

  for (const file of conjugationFiles) {
    if (!file.endsWith('.json')) continue;

    const content = await readFile(join(datasetPaths.source.conjugations, file), 'utf-8');
    const conjugation: Conjugation = JSON.parse(content);

    const expanded = await generateVerbCompounds(conjugation, ter, estar);

    const outputPath = join(datasetPaths.derived.conjugationsExpanded, file);
    await writeFile(outputPath, JSON.stringify(expanded, null, 2));
  }

  console.log(`Generated compound/continuous tenses for ${conjugationFiles.length} verbs`);
}

/** Run if called directly */
if (import.meta.url === `file://${process.argv[1]}`) {
  generateCompounds().catch(console.error);
}
