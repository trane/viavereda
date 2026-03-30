// scripts/assemble-app-data.ts
import { readdir, readFile, writeFile } from "node:fs/promises";
import { join } from "node:path";
import { datasetPaths } from "./lib/dataset-paths.ts";
import { fileURLToPath } from "node:url";
import { dirname } from "node:path";
import { loadAndTransformPresets } from "./lib/transform-presets.ts";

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
  tenses: TenseOutput[];
  lemmas: Lemma[];
  forms: Form[];
  sentences: Sentence[];
  index: Index;
}

interface TenseOutput {
  id: string;
  name: string;
  baseCefrLevel: string;
  validPersons: string[];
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
  sceneSetting?: string;
  translationNatural?: string;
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
  sceneSetting?: string;
  translationNatural?: string;
  metadata?: {
    tags?: string[];
  };
}

interface TenseSource {
  id: string;
  name: string;
  baseCefrLevel: string;
  validPersons: string[];
}

async function loadTenses(): Promise<TenseSource[]> {
  const files = await readdir(datasetPaths.source.tenses);
  const tenses: TenseSource[] = [];

  for (const file of files) {
    if (!file.endsWith(".json")) continue;

    const content = await readFile(join(datasetPaths.source.tenses, file), "utf-8");
    tenses.push(JSON.parse(content));
  }

  return tenses;
}

async function loadLemmas(): Promise<LemmaSource[]> {
  const files = await readdir(datasetPaths.source.lemmas);
  const lemmas: LemmaSource[] = [];

  for (const file of files) {
    if (!file.endsWith(".json")) continue;

    const content = await readFile(join(datasetPaths.source.lemmas, file), "utf-8");
    lemmas.push(JSON.parse(content));
  }

  // Sort by frequency rank
  return lemmas.sort((a, b) => a.frequencyRank - b.frequencyRank);
}

async function loadForms(lemmaId: string): Promise<FormsSource> {
  const content = await readFile(join(datasetPaths.derived.forms, `${lemmaId}.json`), "utf-8");
  return JSON.parse(content);
}

async function loadAllSentences(): Promise<SentenceSource[]> {
  const files = await readdir(datasetPaths.source.sentences);
  const sentences: SentenceSource[] = [];

  for (const file of files) {
    if (!file.endsWith(".json")) continue;

    const content = await readFile(join(datasetPaths.source.sentences, file), "utf-8");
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

function buildIndexes(forms: Form[], sentences: Sentence[]): Index {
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
      if (blank.type === "form") {
        for (const validation of blank.valid) {
          const lemma = validation.lemma;
          const tense = validation.tense;

          // Find all persons for this lemma+tense combination in forms
          const matchingForms = forms.filter((f) => f.lemma === lemma && f.tense === tense);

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
    sentencesByForm,
  };
}

// ============================================================================
// Main Assembly Function
// ============================================================================

export async function assembleAppData(): Promise<void> {
  console.log("🔨 Assembling app data (Option B format)...\n");

  // Load all lemmas
  console.log("📖 Loading lemmas...");
  const lemmaData = await loadLemmas();
  console.log(`   Found ${lemmaData.length} lemmas`);

  // Transform lemmas to output format
  const lemmas: Lemma[] = lemmaData.map((l) => ({
    id: l.id,
    frequencyRank: l.frequencyRank,
    transitivity: l.transitivity,
  }));

  // Load presets
  console.log("\n📋 Loading presets...");
  const presets = await loadAndTransformPresets();
  console.log(`   Found ${presets.length} presets`);

  // Load tenses
  console.log("\n⏱️ Loading tenses...");
  const tenseData = await loadTenses();
  const tenses: TenseOutput[] = tenseData.map((t) => ({
    id: t.id,
    name: t.name,
    baseCefrLevel: t.baseCefrLevel,
    validPersons: t.validPersons,
  }));
  console.log(`   Found ${tenses.length} tenses`);

  // Load all forms
  console.log("\n📋 Loading forms...");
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
        cefrLevel: formData.cefrLevel,
      });
    }
  }
  console.log(`   Found ${forms.length} forms`);

  // Load all sentences
  console.log("\n📝 Loading sentences...");
  const sentenceData = await loadAllSentences();
  const sentences: Sentence[] = sentenceData.map((s) => ({
    id: s.id,
    template: s.template,
    blanks: s.blanks,
    vocabLevel: s.vocabLevel,
    ...(s.metadata?.tags && { tags: s.metadata.tags }),
    ...(s.sceneSetting && { sceneSetting: s.sceneSetting }),
    ...(s.translationNatural && { translationNatural: s.translationNatural }),
  }));
  console.log(`   Found ${sentences.length} sentences`);

  // Build indexes
  console.log("\n🔗 Building indexes...");
  const index = buildIndexes(forms, sentences);
  console.log(`   formsByLemma: ${Object.keys(index.formsByLemma).length} lemmas`);
  console.log(`   formsByCefr: ${Object.keys(index.formsByCefr).length} CEFR levels`);
  console.log(
    `   sentencesByForm: ${Object.keys(index.sentencesByForm).length} forms with sentences`,
  );

  // Create final output
  const appData: AppDataV2 = {
    version: "2.0",
    metadata: {
      generated: new Date().toISOString(),
      verbCount: lemmas.length,
      formCount: forms.length,
      sentenceCount: sentences.length,
      presetCount: presets.length,
    },
    presets,
    tenses,
    lemmas,
    forms,
    sentences,
    index,
  };

  // Write to file
  const paths = [
    join(__dirname, "../Data/app-data.json"),
    join(__dirname, "../Packages/ViaVeredaCore/Sources/app-data.json"),
  ];

  for (const outputPath of paths) {
    await writeFile(outputPath, JSON.stringify(appData, null, 2));
    console.log(`\n💾 Output: ${outputPath}`);
  }
}

// ============================================================================
// Sampling Function
// ============================================================================

/**
 * Known irregular verbs in Portuguese (subset for sampling purposes)
 */
const IRREGULAR_VERBS = new Set([
  "ser",
  "estar",
  "ter",
  "haver",
  "ir",
  "vir",
  "ver",
  "dar",
  "fazer",
  "dizer",
  "poder",
  "querer",
  "saber",
  "pôr",
  "trazer",
  "caber",
  "ler",
  "crer",
  "rir",
  "ouvir",
  "pedir",
  "dormir",
  "sentir",
  "mentir",
  "cobrir",
  "subir",
  "fugir",
  "acudir",
  "sacudir",
  "medir",
  "perder",
  "valer",
]);

interface ConjugationGroup {
  ar: string[];
  er: string[];
  ir: string[];
  irregular: string[];
}

function groupLemmasByConjugation(lemmas: Lemma[]): ConjugationGroup {
  const groups: ConjugationGroup = { ar: [], er: [], ir: [], irregular: [] };

  for (const lemma of lemmas) {
    const id = lemma.id;

    // Check for irregulars first
    if (IRREGULAR_VERBS.has(id)) {
      groups.irregular.push(id);
      continue;
    }

    // Group by ending
    if (id.endsWith("ar")) {
      groups.ar.push(id);
    } else if (id.endsWith("er") || id.endsWith("ôr")) {
      groups.er.push(id);
    } else if (id.endsWith("ir")) {
      groups.ir.push(id);
    } else {
      // Fallback to irregular for any edge cases
      groups.irregular.push(id);
    }
  }

  return groups;
}

function sampleFromArray<T>(arr: T[], count: number): T[] {
  if (arr.length <= count) return arr;

  // Deterministic sampling: take evenly spaced items
  const result: T[] = [];
  const step = arr.length / count;
  for (let i = 0; i < count; i++) {
    result.push(arr[Math.floor(i * step)]);
  }
  return result;
}

export async function sampleAppData(verbsPerGroup: number = 10): Promise<void> {
  console.log(`\n🎲 Sampling app data (${verbsPerGroup} verbs per conjugation group)...\n`);

  // Read the full app-data.json
  const fullDataPath = join(__dirname, "../Data/app-data.json");
  const fullDataContent = await readFile(fullDataPath, "utf-8");
  const fullData: AppDataV2 = JSON.parse(fullDataContent);

  // Group lemmas by conjugation pattern
  const groups = groupLemmasByConjugation(fullData.lemmas);
  console.log(`📊 Conjugation groups:`);
  console.log(`   -ar verbs: ${groups.ar.length}`);
  console.log(`   -er verbs: ${groups.er.length}`);
  console.log(`   -ir verbs: ${groups.ir.length}`);
  console.log(`   irregular: ${groups.irregular.length}`);

  // Sample from each group
  const sampledLemmaIds = new Set<string>([
    ...sampleFromArray(groups.ar, verbsPerGroup),
    ...sampleFromArray(groups.er, verbsPerGroup),
    ...sampleFromArray(groups.ir, verbsPerGroup),
    ...sampleFromArray(groups.irregular, verbsPerGroup),
  ]);

  console.log(`\n🎯 Sampled ${sampledLemmaIds.size} verbs total`);

  // Filter lemmas
  const sampledLemmas = fullData.lemmas.filter((l) => sampledLemmaIds.has(l.id));

  // Filter forms to only include sampled lemmas
  const sampledForms = fullData.forms.filter((f) => sampledLemmaIds.has(f.lemma));

  // Filter sentences to only include those with blanks for sampled lemmas
  const sampledSentences = fullData.sentences.filter((s) =>
    s.blanks.some((blank) => blank.valid.some((v) => sampledLemmaIds.has(v.lemma))),
  );

  // Rebuild indexes for sampled data
  const sampledIndex = buildIndexes(sampledForms, sampledSentences);

  // Create sampled output
  const sampledData: AppDataV2 = {
    version: "2.0-sampled",
    metadata: {
      generated: new Date().toISOString(),
      verbCount: sampledLemmas.length,
      formCount: sampledForms.length,
      sentenceCount: sampledSentences.length,
      presetCount: fullData.presets.length,
    },
    presets: fullData.presets,
    tenses: fullData.tenses,
    lemmas: sampledLemmas,
    forms: sampledForms,
    sentences: sampledSentences,
    index: sampledIndex,
  };

  // Write sampled data
  const sampledPaths = [
    join(__dirname, "../Data/app-data-sampled.json"),
    // Removed: ViaVeredaApp/app-data-sampled.json (no longer needed)
  ];

  for (const outputPath of sampledPaths) {
    await writeFile(outputPath, JSON.stringify(sampledData, null, 2));
    console.log(`💾 Sampled output: ${outputPath}`);
  }

  console.log(`\n📉 Size reduction:`);
  console.log(`   Lemmas: ${fullData.lemmas.length} → ${sampledLemmas.length}`);
  console.log(`   Forms: ${fullData.forms.length} → ${sampledForms.length}`);
  console.log(`   Sentences: ${fullData.sentences.length} → ${sampledSentences.length}`);
}

// Run if executed directly
if (import.meta.url === `file://${process.argv[1]}`) {
  assembleAppData()
    .then(() => sampleAppData())
    .catch((error) => {
      console.error("Error assembling app data:", error);
      process.exit(1);
    });
}
