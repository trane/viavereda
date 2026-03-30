// scripts/compute-cefr.ts
import { readdir, readFile, writeFile } from 'node:fs/promises';
import { join } from 'node:path';
import { datasetPaths, ensureDatasetDirectories } from './lib/dataset-paths.ts';
import type { CefrLevel, ExpandedConjugation, FormsData, Form, Lemma, Tense, PersonCode } from './lib/dataset-types.ts';

const CEFR_LEVELS: CefrLevel[] = ['A1', 'A2', 'B1', 'B2', 'C1', 'C2'];

/** Get CEFR level N steps away */
export function getCefrStep(level: CefrLevel, steps: number): CefrLevel {
  const currentIndex = CEFR_LEVELS.indexOf(level);
  const newIndex = Math.max(0, Math.min(CEFR_LEVELS.length - 1, currentIndex + steps));
  return CEFR_LEVELS[newIndex];
}

/** Get frequency modifier based on rank */
function getFrequencyModifier(rank: number): number {
  // Adjusted for 150-verb dataset
  if (rank <= 50) return -1;    // Top 50: reduce by 1 level
  if (rank <= 100) return 0;    // Middle 50: no change
  return 1;                      // Bottom 50: increase by 1 level
}

/** Compute CEFR level for a form */
export function computeCefrLevel(
  baseLevel: CefrLevel,
  frequencyRank: number,
  sentenceVocabLevels: CefrLevel[]
): CefrLevel {
  // Apply frequency modifier
  const modifier = getFrequencyModifier(frequencyRank);
  const adjustedLevel = getCefrStep(baseLevel, modifier);

  // Apply sentence vocabulary ceiling
  if (sentenceVocabLevels.length === 0) {
    return adjustedLevel;
  }

  const maxSentenceLevel = sentenceVocabLevels.reduce((max, level) => {
    return CEFR_LEVELS.indexOf(level) > CEFR_LEVELS.indexOf(max) ? level : max;
  });

  const adjustedIndex = CEFR_LEVELS.indexOf(adjustedLevel);
  const maxIndex = CEFR_LEVELS.indexOf(maxSentenceLevel);

  return adjustedIndex > maxIndex ? adjustedLevel : maxSentenceLevel;
}

/** Load all tenses */
async function loadTenses(): Promise<Map<string, Tense>> {
  const tenseFiles = await readdir(datasetPaths.source.tenses);
  const tenses = new Map<string, Tense>();

  for (const file of tenseFiles) {
    if (!file.endsWith('.json')) continue;
    const content = await readFile(join(datasetPaths.source.tenses, file), 'utf-8');
    const tense: Tense = JSON.parse(content);
    tenses.set(tense.id, tense);
  }

  return tenses;
}

/** Load lemma */
async function loadLemma(lemmaId: string): Promise<Lemma> {
  const content = await readFile(join(datasetPaths.source.lemmas, `${lemmaId}.json`), 'utf-8');
  return JSON.parse(content);
}

/** Generate forms for a verb */
async function generateForms(
  expanded: ExpandedConjugation,
  lemma: Lemma,
  tenses: Map<string, Tense>
): Promise<FormsData> {
  const forms: Form[] = [];

  // Process simple tenses
  for (const [tenseId, personForms] of Object.entries(expanded.simple)) {
    const tense = tenses.get(tenseId);
    if (!tense) continue;

    for (const person of ['1s', '3s', '1p', '3p'] as PersonCode[]) {
      const form = personForms[person];
      if (form === null) continue; // Skip defective forms

      const cefrLevel = computeCefrLevel(tense.baseCefrLevel, lemma.frequencyRank, []);

      forms.push({
        tense: tenseId,
        person,
        form,
        cefrLevel
      });
    }
  }

  // Process compound tenses
  for (const [tenseId, personForms] of Object.entries(expanded.compound)) {
    // Check if compound tense has explicit definition, otherwise compute from base
    let compoundLevel: CefrLevel;
    const compoundTense = tenses.get(tenseId);

    if (compoundTense) {
      // Use explicit compound tense base level
      compoundLevel = compoundTense.baseCefrLevel;
    } else {
      // Fall back to dynamic computation: base + 1 level
      const baseTenseId = tenseId.replace('-composto', '');
      const baseTense = tenses.get(baseTenseId);
      const baseLevel = baseTense?.baseCefrLevel || 'A2';
      compoundLevel = getCefrStep(baseLevel, 1);
    }

    for (const person of ['1s', '3s', '1p', '3p'] as PersonCode[]) {
      const form = personForms[person];
      if (form === null) continue;

      const cefrLevel = computeCefrLevel(compoundLevel, lemma.frequencyRank, []);

      forms.push({
        tense: tenseId,
        person,
        form,
        cefrLevel
      });
    }
  }

  return {
    lemma: expanded.lemma,
    forms
  };
}

/** Main computation function */
export async function computeCefr() {
  console.log('Computing CEFR levels...');

  await ensureDatasetDirectories();

  const tenses = await loadTenses();
  const expandedFiles = await readdir(datasetPaths.derived.conjugationsExpanded);

  for (const file of expandedFiles) {
    if (!file.endsWith('.json')) continue;

    const content = await readFile(join(datasetPaths.derived.conjugationsExpanded, file), 'utf-8');
    const expanded: ExpandedConjugation = JSON.parse(content);

    const lemma = await loadLemma(expanded.lemma);
    const formsData = await generateForms(expanded, lemma, tenses);

    const outputPath = join(datasetPaths.derived.forms, file);
    await writeFile(outputPath, JSON.stringify(formsData, null, 2));
  }

  console.log(`Computed CEFR levels for ${expandedFiles.length} verbs`);
}

/** Run if called directly */
if (import.meta.url === `file://${process.argv[1]}`) {
  computeCefr().catch(console.error);
}
