#!/usr/bin/env node
/**
 * Integrate Sentences - Missing Pipeline Step
 *
 * This script loads individual sentence files from Data/source/sentences/
 * and integrates them into intermediate-verbs-complete.json
 *
 * Architecture:
 * - Input: Data/source/sentences/ (sentence files) + Data/intermediate/intermediate-verbs-complete.json
 * - Output: Updates intermediate-verbs-complete.json with sentenceTemplates
 *
 * Usage:
 *   node integrate-sentences.ts
 */
import { readdir, readFile, writeFile } from 'node:fs/promises';
import { join } from 'node:path';
import { datasetPaths } from './lib/dataset-paths.ts';
import { readJSON, writeJSON } from './lib/file-utils.ts';
import type { IntermediateVerb } from './lib/types.ts';

interface SentenceSource {
  id: string;
  template: string;
  blanks: {
    position: number;
    type: string;
    valid: {
      lemma: string;
      tense: string;
    }[];
  }[];
  vocabLevel: string;
  metadata?: {
    originalTense?: string;
    lemma?: string;
    form?: string;
  };
}

/**
 * Maps new tense format (kebab-case) to intermediate format (camelCase)
 */
function mapTenseName(newTense: string): string {
  const tenseMap: Record<string, string> = {
    'presente': 'presente',
    'preterito-perfeito': 'preteritoPerfeito',
    'preterito-imperfeito': 'preteritoImperfeito',
    'futuro-do-presente': 'futuroDoPresente',
    'futuro-do-preterito': 'futuroDoPreterito',
    'presente-do-subjuntivo': 'presenteDoSubjuntivo',
    'preterito-imperfeito-do-subjuntivo': 'preteritoImperfeitoDoSubjuntivo',
    'futuro-do-subjuntivo': 'futuroDoSubjuntivo',
    'imperativo': 'imperativo',
    'gerundio': 'gerundioParticipio',
    'participio': 'gerundioParticipio',
    'preterito-perfeito-composto': 'preteritoPerfeito Composto',
    'mais-que-perfeito-composto': 'maisQuePerfeito Composto',
    'futuro-composto': 'futuroComposto'
  };

  return tenseMap[newTense] || newTense;
}

/**
 * Load all sentence files for a specific lemma
 */
async function loadSentencesForLemma(lemmaId: string): Promise<SentenceSource[]> {
  const sentencesDir = datasetPaths.source.sentences;
  const allFiles = await readdir(sentencesDir);
  const sentences: SentenceSource[] = [];

  // Find all sentences that belong to this lemma
  for (const file of allFiles) {
    if (!file.endsWith('.json')) continue;
    if (!file.startsWith(lemmaId + '-')) continue;

    const content = await readFile(
      join(sentencesDir, file),
      'utf-8'
    );
    sentences.push(JSON.parse(content));
  }

  return sentences;
}

/**
 * Assembles sentence templates from sentence data
 * Groups by tense and picks first sentence for each tense
 */
function assembleSentenceTemplates(sentences: SentenceSource[]): Record<string, string> {
  const templates: Record<string, string> = {};

  // Group by original tense
  const sentencesByTense: Record<string, SentenceSource[]> = {};

  for (const sentence of sentences) {
    const originalTense = sentence.metadata?.originalTense;
    if (!originalTense) continue;

    if (!sentencesByTense[originalTense]) {
      sentencesByTense[originalTense] = [];
    }
    sentencesByTense[originalTense].push(sentence);
  }

  // Map to intermediate format tense names and pick first sentence for each tense
  for (const [newTense, tenseGroup] of Object.entries(sentencesByTense)) {
    const mappedTense = mapTenseName(newTense);
    if (tenseGroup.length > 0) {
      templates[mappedTense] = tenseGroup[0].template;
    }
  }

  return templates;
}

/**
 * Main integration function
 */
export async function integrateSentences(): Promise<void> {
  console.log('🔗 Integrating sentences into intermediate verbs file...\n');

  // Load intermediate verbs
  console.log('📖 Loading intermediate verbs...');
  const intermediateFilePath = '../Data/intermediate/intermediate-verbs-complete.json';
  const data = readJSON<{ verbs: IntermediateVerb[] }>(intermediateFilePath);
  console.log(`   Found ${data.verbs.length} verbs`);

  // Integrate sentences for each verb
  console.log('\n🔄 Loading and attaching sentences...');
  let verbsWithSentences = 0;
  let totalSentences = 0;

  for (const verb of data.verbs) {
    // Load sentences for this verb
    const sentences = await loadSentencesForLemma(verb.infinitive);

    if (sentences.length > 0) {
      // Assemble sentence templates
      const sentenceTemplates = assembleSentenceTemplates(sentences);

      // Attach to verb
      verb.sentenceTemplates = sentenceTemplates;

      verbsWithSentences++;
      totalSentences += Object.keys(sentenceTemplates).length;
    }

    if ((data.verbs.indexOf(verb) + 1) % 10 === 0) {
      process.stdout.write(`\r   Processed ${data.verbs.indexOf(verb) + 1}/${data.verbs.length} verbs`);
    }
  }
  console.log(`\r   Processed ${data.verbs.length}/${data.verbs.length} verbs`);

  // Write updated intermediate file
  console.log('\n💾 Writing updated intermediate file...');
  writeJSON(intermediateFilePath, data);

  console.log('\n✅ Sentence integration complete!');
  console.log(`\n📊 Statistics:`);
  console.log(`   Total verbs: ${data.verbs.length}`);
  console.log(`   Verbs with sentences: ${verbsWithSentences}`);
  console.log(`   Total sentences attached: ${totalSentences}`);
  console.log(`   Average sentences per verb: ${(totalSentences / verbsWithSentences).toFixed(1)}`);
}

// Run if executed directly
if (import.meta.url === `file://${process.argv[1]}`) {
  integrateSentences().catch(error => {
    console.error('❌ Error integrating sentences:', error instanceof Error ? error.message : String(error));
    process.exit(1);
  });
}
