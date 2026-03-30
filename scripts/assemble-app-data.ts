// scripts/assemble-app-data.ts
import { readdir, readFile, writeFile } from 'node:fs/promises';
import { join } from 'node:path';
import { datasetPaths } from './lib/dataset-paths.ts';
import { fileURLToPath } from 'node:url';
import { dirname } from 'node:path';
import { loadAndTransformPresets } from './transform-presets.ts';

const __filename = fileURLToPath(import.meta.url);
const __dirname = dirname(__filename);

/**
 * Option B: Optimized New Format
 *
 * This format separates concerns for efficient querying and filtering.
 * Lemmas, forms, and sentences are stored in separate arrays with indexes
 * for fast lookups.
 */

// ============================================================================
// Type Definitions
// ============================================================================

interface AppDataV2 {
  version: string;
  metadata: Metadata;
  presets: Preset[];
  lemmas: Lemma[];
  forms: Form[];
  sentences: Sentence[];
  index: Index;
}

interface Metadata {
  generated: string;
  verbCount: number;
  formCount: number;
  sentenceCount: number;
  presetCount: number;
}

interface Lemma {
  id: string;
  frequencyRank: number;
  transitivity: string;
}

interface Form {
  id: string;
  lemma: string;
  tense: string;
  person: string;
  form: string;
  cefrLevel: string;
}

interface Sentence {
  id: string;
  template: string;
  blanks: Blank[];
  vocabLevel: string;
  tags?: string[];
}

interface Blank {
  position: number;
  type: string;
  valid: BlankValidation[];
}

interface BlankValidation {
  lemma: string;
  tense: string;
}

interface Index {
  formsByLemma: Record<string, string[]>;
  formsByCefr: Record<string, string[]>;
  sentencesByForm: Record<string, string[]>;
}

interface Preset {
  id: string;
  name: string;
  tenses: string[];
  verbs: string[] | null;
  persons: string[] | null;
}

// ============================================================================
// Data Loading
// ============================================================================

interface LemmaSource {
  id: string;
  frequencyRank: number;
  transitivity: string;
}

interface FormsSource {
  lemma: string;
  forms: {
    tense: string;
    person: string;
    form: string;
    cefrLevel: string;
  }[];
}

interface SentenceSource {
  id: string;
  template: string;
  blanks: Blank[];
  vocabLevel: string;
  metadata?: {
    tags?: string[];
  };
}

async function loadLemmas(): Promise<LemmaSource[]> {
  const files = await readdir(datasetPaths.source.lemmas);
  const lemmas: LemmaSource[] = [];

  for (const file of files) {
    if (!file.endsWith('.json')) continue;

    const content = await readFile(
      join(datasetPaths.source.lemmas, file),
      'utf-8'
    );
    lemmas.push(JSON.parse(content));
  }

  // Sort by frequency rank
  return lemmas.sort((a, b) => a.frequencyRank - b.frequencyRank);
}

async function loadForms(lemmaId: string): Promise<FormsSource> {
  const content = await readFile(
    join(datasetPaths.derived.forms, `${lemmaId}.json`),
    'utf-8'
  );
  return JSON.parse(content);
}

async function loadAllSentences(): Promise<SentenceSource[]> {
  const files = await readdir(datasetPaths.source.sentences);
  const sentences: SentenceSource[] = [];

  for (const file of files) {
    if (!file.endsWith('.json')) continue;

    const content = await readFile(
      join(datasetPaths.source.sentences, file),
      'utf-8'
    );
    sentences.push(JSON.parse(content));
  }

  return sentences;
}

// ============================================================================
// Assembly Logic
// ============================================================================

function createFormId(lemma: string, tense: string, person: string): string {
  return `${lemma}-${tense}-${person}`;
}

function buildIndexes(
  forms: Form[],
  sentences: Sentence[]
): Index {
  const formsByLemma: Record<string, string[]> = {};
  const formsByCefr: Record<string, string[]> = {};
  const sentencesByForm: Record<string, string[]> = {};

  // Build formsByLemma and formsByCefr indexes
  for (const form of forms) {
    // Index by lemma
    if (!formsByLemma[form.lemma]) {
      formsByLemma[form.lemma] = [];
    }
    formsByLemma[form.lemma].push(form.id);

    // Index by CEFR level
    if (!formsByCefr[form.cefrLevel]) {
      formsByCefr[form.cefrLevel] = [];
    }
    formsByCefr[form.cefrLevel].push(form.id);
  }

  // Build sentencesByForm index
  for (const sentence of sentences) {
    // Extract all valid form combinations from blanks
    for (const blank of sentence.blanks) {
      if (blank.type === 'form') {
        for (const validation of blank.valid) {
          const lemma = validation.lemma;
          const tense = validation.tense;

          // Find all persons for this lemma+tense combination in forms
          const matchingForms = forms.filter(
            f => f.lemma === lemma && f.tense === tense
          );

          for (const form of matchingForms) {
            if (!sentencesByForm[form.id]) {
              sentencesByForm[form.id] = [];
            }
            sentencesByForm[form.id].push(sentence.id);
          }
        }
      }
    }
  }

  return {
    formsByLemma,
    formsByCefr,
    sentencesByForm
  };
}

// ============================================================================
// Main Assembly Function
// ============================================================================

export async function assembleAppData(): Promise<void> {
  console.log('🔨 Assembling app data (Option B format)...\n');

  // Load all lemmas
  console.log('📖 Loading lemmas...');
  const lemmaData = await loadLemmas();
  console.log(`   Found ${lemmaData.length} lemmas`);

  // Transform lemmas to output format
  const lemmas: Lemma[] = lemmaData.map(l => ({
    id: l.id,
    frequencyRank: l.frequencyRank,
    transitivity: l.transitivity
  }));

  // Load presets
  console.log('\n📋 Loading presets...');
  const presets = await loadAndTransformPresets();
  console.log(`   Found ${presets.length} presets`);

  // Load all forms
  console.log('\n📋 Loading forms...');
  const forms: Form[] = [];
  for (const lemma of lemmaData) {
    const formsData = await loadForms(lemma.id);

    for (const formData of formsData.forms) {
      forms.push({
        id: createFormId(lemma.id, formData.tense, formData.person),
        lemma: lemma.id,
        tense: formData.tense,
        person: formData.person,
        form: formData.form,
        cefrLevel: formData.cefrLevel
      });
    }
  }
  console.log(`   Found ${forms.length} forms`);

  // Load all sentences
  console.log('\n📝 Loading sentences...');
  const sentenceData = await loadAllSentences();
  const sentences: Sentence[] = sentenceData.map(s => ({
    id: s.id,
    template: s.template,
    blanks: s.blanks,
    vocabLevel: s.vocabLevel,
    ...(s.metadata?.tags && { tags: s.metadata.tags })
  }));
  console.log(`   Found ${sentences.length} sentences`);

  // Build indexes
  console.log('\n🔗 Building indexes...');
  const index = buildIndexes(forms, sentences);
  console.log(`   formsByLemma: ${Object.keys(index.formsByLemma).length} lemmas`);
  console.log(`   formsByCefr: ${Object.keys(index.formsByCefr).length} CEFR levels`);
  console.log(`   sentencesByForm: ${Object.keys(index.sentencesByForm).length} forms with sentences`);

  // Create final output
  const appData: AppDataV2 = {
    version: '2.0',
    metadata: {
      generated: new Date().toISOString(),
      verbCount: lemmas.length,
      formCount: forms.length,
      sentenceCount: sentences.length,
      presetCount: presets.length
    },
    presets,
    lemmas,
    forms,
    sentences,
    index
  };

  // Write to file
  const paths = [
    join(__dirname, '../Data/app-data.json'),
    join(__dirname, '../ViaVereda/app-data.json'),
    join(__dirname, '../ViaVeredaApp/app-data.json')
  ];

  for (const outputPath of paths) {
    await writeFile(outputPath, JSON.stringify(appData, null, 2));
    console.log(`\n💾 Output: ${outputPath}`);
  }
}

// Run if executed directly
if (import.meta.url === `file://${process.argv[1]}`) {
  assembleAppData().catch(error => {
    console.error('Error assembling app data:', error);
    process.exit(1);
  });
}
