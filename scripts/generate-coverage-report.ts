// scripts/generate-coverage-report.ts
import { readdir, readFile, writeFile } from 'node:fs/promises';
import { join } from 'node:path';
import { datasetPaths } from './lib/dataset-paths.ts';
import { fileURLToPath } from 'node:url';
import { dirname } from 'node:path';

const __filename = fileURLToPath(import.meta.url);
const __dirname = dirname(__filename);

// ============================================================================
// Type Definitions
// ============================================================================

interface LemmaSource {
  id: string;
  frequencyRank: number;
  transitivity: string;
}

interface FormData {
  tense: string;
  person: string;
  form: string;
  cefrLevel: string;
}

interface FormsSource {
  lemma: string;
  forms: FormData[];
}

interface Form {
  id: string;
  lemma: string;
  tense: string;
  person: string;
  form: string;
  cefrLevel: string;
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

interface SentenceSource {
  id: string;
  template: string;
  blanks: Blank[];
  vocabLevel: string;
  metadata?: {
    tags?: string[];
  };
}

interface CoverageStats {
  totalForms: number;
  totalSentences: number;
  formsWithoutSentences: number;
  sentencesByCefr: Record<string, number>;
  verbSentenceCounts: Record<string, number>;
  formsWithSentences: number;
}

// ============================================================================
// Data Loading
// ============================================================================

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

  return lemmas.sort((a, b) => a.frequencyRank - b.frequencyRank);
}

async function loadForms(lemmaId: string): Promise<FormsSource> {
  const content = await readFile(
    join(datasetPaths.derived.forms, `${lemmaId}.json`),
    'utf-8'
  );
  return JSON.parse(content);
}

async function loadAllForms(): Promise<Form[]> {
  const lemmas = await loadLemmas();
  const forms: Form[] = [];

  for (const lemma of lemmas) {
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

  return forms;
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
// Helper Functions
// ============================================================================

function createFormId(lemma: string, tense: string, person: string): string {
  return `${lemma}-${tense}-${person}`;
}

function buildSentencesByFormIndex(
  forms: Form[],
  sentences: SentenceSource[]
): Record<string, string[]> {
  const sentencesByForm: Record<string, string[]> = {};

  for (const sentence of sentences) {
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
            if (!sentencesByForm[form.id].includes(sentence.id)) {
              sentencesByForm[form.id].push(sentence.id);
            }
          }
        }
      }
    }
  }

  return sentencesByForm;
}

function findFormsWithoutSentences(
  forms: Form[],
  sentencesByForm: Record<string, string[]>
): Form[] {
  return forms.filter(form => !sentencesByForm[form.id] || sentencesByForm[form.id].length === 0);
}

function countSentencesByCefr(sentences: SentenceSource[]): Record<string, number> {
  const counts: Record<string, number> = {};

  for (const sentence of sentences) {
    const level = sentence.vocabLevel;
    counts[level] = (counts[level] || 0) + 1;
  }

  return counts;
}

function countSentencesPerVerb(
  sentences: SentenceSource[]
): Record<string, number> {
  const counts: Record<string, Set<string>> = {};

  for (const sentence of sentences) {
    for (const blank of sentence.blanks) {
      if (blank.type === 'form') {
        for (const validation of blank.valid) {
          const lemma = validation.lemma;
          if (!counts[lemma]) {
            counts[lemma] = new Set();
          }
          counts[lemma].add(sentence.id);
        }
      }
    }
  }

  // Convert Sets to counts
  const result: Record<string, number> = {};
  for (const [lemma, sentenceSet] of Object.entries(counts)) {
    result[lemma] = sentenceSet.size;
  }

  return result;
}

// ============================================================================
// Report Generation
// ============================================================================

function generateMarkdownReport(
  forms: Form[],
  sentences: SentenceSource[],
  sentencesByForm: Record<string, string[]>,
  stats: CoverageStats
): string {
  const formsWithoutSentences = findFormsWithoutSentences(forms, sentencesByForm);
  const verbSentenceCounts = countSentencesPerVerb(sentences);
  const verbsNeedingSentences = Object.entries(verbSentenceCounts)
    .filter(([_, count]) => count < 10)
    .sort((a, b) => a[1] - b[1]); // Sort by count ascending

  // CEFR levels in order
  const cefrLevels = ['A1', 'A2', 'B1', 'B2', 'C1', 'C2'];
  const sentencesByCefrFormatted = cefrLevels
    .map(level => `- ${level}: ${stats.sentencesByCefr[level] || 0} sentences`)
    .join('\n');

  // Forms by CEFR
  const formsByCefr: Record<string, number> = {};
  for (const form of forms) {
    formsByCefr[form.cefrLevel] = (formsByCefr[form.cefrLevel] || 0) + 1;
  }
  const formsByCefrFormatted = cefrLevels
    .map(level => `- ${level}: ${formsByCefr[level] || 0} forms`)
    .join('\n');

  // Coverage percentage
  const coveragePercent = ((stats.formsWithSentences / stats.totalForms) * 100).toFixed(1);

  let report = `# Dataset Coverage Report

Generated: ${new Date().toISOString()}

## Executive Summary

- **Total forms:** ${stats.totalForms.toLocaleString()}
- **Total sentences:** ${stats.totalSentences.toLocaleString()}
- **Forms with sentences:** ${stats.formsWithSentences.toLocaleString()} (${coveragePercent}%)
- **Forms without sentences:** ${stats.formsWithoutSentences.toLocaleString()} (${(100 - parseFloat(coveragePercent)).toFixed(1)}%)

## Forms by CEFR Level

${formsByCefrFormatted}

## Sentences by CEFR Level

${sentencesByCefrFormatted}

## Verbs Needing More Sentences

Target: 10+ sentences per verb

`;

  if (verbsNeedingSentences.length > 0) {
    report += `Found ${verbsNeedingSentences.length} verbs with fewer than 10 sentences:\n\n`;
    for (const [lemma, count] of verbsNeedingSentences.slice(0, 30)) {
      const needed = 10 - count;
      report += `- **${lemma}**: ${count} sentence${count === 1 ? '' : 's'} (need ${needed} more)\n`;
    }
    if (verbsNeedingSentences.length > 30) {
      report += `\n... and ${verbsNeedingSentences.length - 30} more verbs\n`;
    }
  } else {
    report += 'All verbs have 10+ sentences. Great coverage!\n';
  }

  report += `
## Forms Without Sentences

`;

  if (formsWithoutSentences.length > 0) {
    report += `Found ${formsWithoutSentences.length} forms without any sentences. Showing top 20:\n\n`;

    // Group by lemma for better readability
    const formsByLemma = new Map<string, Form[]>();
    for (const form of formsWithoutSentences) {
      if (!formsByLemma.has(form.lemma)) {
        formsByLemma.set(form.lemma, []);
      }
      formsByLemma.get(form.lemma)!.push(form);
    }

    const sortedLemmas = Array.from(formsByLemma.entries())
      .sort((a, b) => b[1].length - a[1].length); // Sort by number of missing forms

    let count = 0;
    for (const [lemma, forms] of sortedLemmas) {
      if (count >= 20) break;

      report += `\n### ${lemma} (${forms.length} forms missing)\n\n`;
      for (const form of forms.slice(0, 5)) {
        report += `- ${form.tense} ${form.person} (${form.cefrLevel})\n`;
        count++;
        if (count >= 20) break;
      }
      if (forms.length > 5) {
        report += `  ... and ${forms.length - 5} more forms\n`;
      }
    }

    // Summary by CEFR level
    const missingByCefr: Record<string, number> = {};
    for (const form of formsWithoutSentences) {
      missingByCefr[form.cefrLevel] = (missingByCefr[form.cefrLevel] || 0) + 1;
    }
    report += `\n### Missing Forms by CEFR Level\n\n`;
    for (const level of cefrLevels) {
      if (missingByCefr[level]) {
        report += `- ${level}: ${missingByCefr[level]} forms without sentences\n`;
      }
    }
  } else {
    report += 'All forms have at least one sentence. Perfect coverage!\n';
  }

  report += `
## Actionable Items

`;

  const actionItems: string[] = [];

  if (stats.formsWithoutSentences > 0) {
    actionItems.push(`1. **Create sentences for ${stats.formsWithoutSentences.toLocaleString()} forms without coverage**`);
    actionItems.push(`   - Focus on high-frequency verbs first`);
    actionItems.push(`   - Prioritize A1-A2 levels for beginner learners`);
  }

  if (verbsNeedingSentences.length > 0) {
    actionItems.push(`2. **Add more sentences for ${verbsNeedingSentences.length} verbs below target**`);
    actionItems.push(`   - Target: 10+ sentences per verb for variety`);
    const top5 = verbsNeedingSentences.slice(0, 5).map(([l, _c]) => l).join(', ');
    actionItems.push(`   - Priority verbs: ${top5}`);
  }

  const lowCefrCoverage = cefrLevels.filter(level =>
    (stats.sentencesByCefr[level] || 0) < 100
  );
  if (lowCefrCoverage.length > 0) {
    actionItems.push(`3. **Increase sentence coverage for CEFR levels: ${lowCefrCoverage.join(', ')}`);
    actionItems.push(`   - Aim for balanced distribution across all levels`);
  }

  if (actionItems.length === 0) {
    report += 'No major gaps identified. Dataset coverage is excellent!\n';
  } else {
    report += actionItems.join('\n') + '\n';
  }

  return report;
}

// ============================================================================
// Main Function
// ============================================================================

export async function generateCoverageReport(): Promise<void> {
  console.log('📊 Generating dataset coverage report...\n');

  // Load data
  console.log('📖 Loading forms...');
  const forms = await loadAllForms();
  console.log(`   Found ${forms.length.toLocaleString()} forms`);

  console.log('\n📝 Loading sentences...');
  const sentences = await loadAllSentences();
  console.log(`   Found ${sentences.length.toLocaleString()} sentences`);

  // Build index
  console.log('\n🔗 Building sentence-form index...');
  const sentencesByForm = buildSentencesByFormIndex(forms, sentences);
  const formsWithSentences = Object.keys(sentencesByForm).length;
  console.log(`   ${formsWithSentences.toLocaleString()} forms have sentences`);

  // Calculate statistics
  console.log('\n📈 Calculating statistics...');
  const stats: CoverageStats = {
    totalForms: forms.length,
    totalSentences: sentences.length,
    formsWithoutSentences: forms.length - formsWithSentences,
    formsWithSentences: formsWithSentences,
    sentencesByCefr: countSentencesByCefr(sentences),
    verbSentenceCounts: countSentencesPerVerb(sentences)
  };

  // Generate report
  console.log('\n✍️  Generating report...');
  const report = generateMarkdownReport(forms, sentences, sentencesByForm, stats);

  // Write to file
  const outputPath = join(__dirname, '../docs/coverage-report.md');
  await writeFile(outputPath, report);

  console.log('\n✅ Coverage report complete!');
  console.log(`\n📊 Key Statistics:`);
  console.log(`   Forms: ${stats.totalForms.toLocaleString()}`);
  console.log(`   Sentences: ${stats.totalSentences.toLocaleString()}`);
  console.log(`   Coverage: ${((stats.formsWithSentences / stats.totalForms) * 100).toFixed(1)}%`);
  console.log(`   Forms without sentences: ${stats.formsWithoutSentences.toLocaleString()}`);
  console.log(`\n💾 Output: ${outputPath}`);
}

// Run if executed directly
if (import.meta.url === `file://${process.argv[1]}`) {
  generateCoverageReport().catch(error => {
    console.error('Error generating coverage report:', error);
    process.exit(1);
  });
}
