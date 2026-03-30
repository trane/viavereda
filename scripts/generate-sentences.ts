#!/usr/bin/env node
/**
 * Generate Sentences - Task 2.1 from Integration Plan
 *
 * This script generates sentence templates for verb forms using LLM.
 *
 * Architecture:
 * - Input: Data/derived/forms/ (CEFR-tagged forms)
 * - Output: Data/source/sentences/ (editable templates)
 *
 * Features:
 * - Groups forms by CEFR level for appropriate vocabulary
 * - Skips forms that already have sentences (from migration)
 * - Generates in batches with rate limiting
 * - Creates unique IDs for each sentence
 * - Stores metadata for traceability
 *
 * Usage:
 *   node generate-sentences.ts              # Generate for all forms needing sentences
 *   node generate-sentences.ts --test       # Test mode: generates for first 5 forms
 *   node generate-sentences.ts --test --limit 10  # Test with custom limit
 *
 * Requirements:
 *   ANTHROPIC_API_KEY environment variable must be set
 */
import { readdir, readFile, writeFile } from 'node:fs/promises';
import { join } from 'node:path';
import { parseArgs } from 'node:util';
import { datasetPaths } from './lib/dataset-paths.ts';
import type { Form, FormsData, Sentence, CefrLevel, PersonCode } from './lib/dataset-types.ts';
import { LLMClient } from './lib/llm-client.ts';
import type { LLMProvider, LLMConfig } from './lib/llm-client.ts';

// Parse CLI arguments
const { values } = parseArgs({
  options: {
    test: { type: 'boolean' },
    limit: { type: 'string' },
    local: { type: 'boolean' },
    provider: { type: 'string' },
    'local-url': { type: 'string' },
  },
});

// Determine provider (priority: CLI flag > env var > default)
let provider: LLMProvider = 'anthropic';
if (values.local) {
  provider = 'local';
} else if (values.provider) {
  provider = values.provider as LLMProvider;
} else if (process.env.LLM_PROVIDER) {
  provider = process.env.LLM_PROVIDER as LLMProvider;
}

// Build config
const llmConfig: LLMConfig = {
  provider,
  anthropicApiKey: process.env.ANTHROPIC_API_KEY,
  localUrl: values['local-url'] || 
            process.env.LOCAL_LLM_URL || 
            'http://localhost:1234',
  localModel: process.env.LOCAL_LLM_MODEL || 'Qwen3-32B',
};

interface FormWithLemma extends Form {
  lemma: string;
}

function chunk<T>(array: T[], size: number): T[][] {
  const chunks: T[][] = [];
  for (let i = 0; i < array.length; i += size) {
    chunks.push(array.slice(i, i + size));
  }
  return chunks;
}

async function loadAllForms(): Promise<FormWithLemma[]> {
  const formsDir = datasetPaths.derived.forms;
  const files = await readdir(formsDir);

  const allForms: FormWithLemma[] = [];

  for (const file of files) {
    if (!file.endsWith('.json')) continue;

    const filePath = join(formsDir, file);
    const content = await readFile(filePath, 'utf-8');
    const data: FormsData = JSON.parse(content);

    for (const form of data.forms) {
      allForms.push({
        ...form,
        lemma: data.lemma
      });
    }
  }

  return allForms;
}

function groupByCefr(forms: FormWithLemma[]): Record<CefrLevel, FormWithLemma[]> {
  const grouped: Record<CefrLevel, FormWithLemma[]> = {
    'A1': [],
    'A2': [],
    'B1': [],
    'B2': [],
    'C1': [],
    'C2': []
  };

  for (const form of forms) {
    grouped[form.cefrLevel].push(form);
  }

  return grouped;
}

async function findFormsWithoutSentences(forms: FormWithLemma[]): Promise<FormWithLemma[]> {
  const sentencesDir = datasetPaths.source.sentences;
  const sentenceFiles = await readdir(sentencesDir);

  // Build a set of lemma-tense combinations that already have sentences
  const existingSentences = new Set<string>();
  for (const file of sentenceFiles) {
    if (!file.endsWith('.json')) continue;

    const filePath = join(sentencesDir, file);
    const content = await readFile(filePath, 'utf-8');
    const sentence: Sentence = JSON.parse(content);

    // Extract lemma and tense from metadata
    if (sentence.metadata?.lemma && sentence.metadata?.originalTense) {
      const key = `${sentence.metadata.lemma}:${sentence.metadata.originalTense}`;
      existingSentences.add(key);
    }
  }

  // Filter forms that don't have sentences yet
  return forms.filter(form => {
    const key = `${form.lemma}:${form.tense}`;
    return !existingSentences.has(key);
  });
}

export function getCefrGuidance(level: CefrLevel): string {
  const guidance: Record<CefrLevel, string> = {
    'A1': 'A1: Use simple daily contexts (eating, sleeping, basic emotions). Use common vocabulary only. Avoid complex grammar.',
    'A2': 'A2: Familiar contexts (work, family, shopping). Simple conditionals OK. Varied vocabulary.',
    'B1': 'B1: Complex contexts OK (opinions, experiences). Can use subjunctive. Sophisticated vocabulary.',
    'B2': 'B2: Abstract concepts, detailed arguments, nuanced opinions. Complex grammar structures expected. Advanced vocabulary.',
    'C1': 'C1: Sophisticated expression, subtle meanings, implicit ideas. Flexible language use. Wide range of idiomatic expressions.',
    'C2': 'C2: Mastery level. Complex texts, precise distinctions, stylistic nuance. Native-like proficiency expected.'
  };

  return guidance[level];
}

interface GeneratedSentence {
  lemma: string;
  tense: string;
  person: PersonCode;
  form: string;
  sentence: string;
  cefrLevel: CefrLevel;
}

/**
 * Build prompt optimized for Claude models with rich context and examples
 */
export function buildClaudePrompt(
  representativeForms: FormWithLemma[],
  formsForPrompt: Array<{ lemma: string; tense: string; person: PersonCode; form: string; cefrLevel: CefrLevel }>
): { prompt: string; systemPrompt: string } {
  const prompt = `Generate exactly ONE natural Brazilian Portuguese sentence for EACH of the ${representativeForms.length} verb forms below:

${formsForPrompt.map(f => `- Lemma: ${f.lemma}, Tense: ${f.tense}, Person: ${f.person}, Form: ${f.form}, CEFR Level: ${f.cefrLevel}`).join('\n')}

CRITICAL: Generate exactly ONE sentence per form above. Return EXACTLY ${representativeForms.length} sentence objects.

Requirements for each sentence:
- Use the EXACT form provided naturally in the sentence
- Match vocabulary difficulty to the CEFR level
- Keep sentences 7-15 words long
- Include context that makes the tense/usage clear
- DO NOT include explicit subject pronouns like "Eu", "Ele", "Nós"
- Use EXACTLY ONE "____" (4 underscores) as placeholder WHERE THE VERB FORM GOES
- Each sentence must contain exactly one blank

CEFR Level Guidance:
${getCefrGuidance(formsForPrompt[0].cefrLevel)}

Examples of CORRECT sentences:
✓ "____ muito feliz hoje porque ganhei um presente especial." (for "sou" - presente)
✓ "Ontem ____ ao mercado para comprar frutas e verduras frescas." (for "fui" - preterito-perfeito)
✓ "____ professor de português há muitos anos nesta escola." (for "sou" - presente)

Examples of INCORRECT sentences:
✗ "Eu ____ feliz." (has explicit subject)
✗ "____ ____ duas vezes." (multiple blanks)
✗ "Ele ____ professor." (has explicit subject)
✗ "____ feliz." (too short - less than 7 words)
✗ "____ no parque ontem. ____ muito divertido." (two sentences for one form - NEVER do this)

OUTPUT FORMAT:
Return a JSON array with EXACTLY ${representativeForms.length} objects. Each object must have these keys: "lemma", "tense", "person", "form", "sentence", "cefrLevel".
Start your response with [ and end with ]. Do not include any explanations before or after the JSON.

Example output format:
[{"lemma":"ser","tense":"presente","person":"1s","form":"sou","sentence":"____ muito feliz hoje.","cefrLevel":"A1"},{"lemma":"ir","tense":"preterito-perfeito","person":"1s","form":"fui","sentence":"Ontem ____ ao mercado.","cefrLevel":"A1"}]`;

  const systemPrompt = "You are an expert in Brazilian Portuguese. Generate natural, pedagogically appropriate sentences with blanks. Output ONLY valid JSON - no explanations, no markdown, no extra text.";

  return { prompt, systemPrompt };
}

/**
 * Build prompt optimized for local models with clearer structure and fewer examples
 * NOTE: Currently identical to buildClaudePrompt for baseline testing
 */
export function buildLocalPrompt(
  representativeForms: FormWithLemma[],
  formsForPrompt: Array<{ lemma: string; tense: string; person: PersonCode; form: string; cefrLevel: CefrLevel }>
): { prompt: string; systemPrompt: string } {
  const prompt = `Generate exactly ONE natural Brazilian Portuguese sentence for EACH of the ${representativeForms.length} verb forms below:

${formsForPrompt.map(f => `- Lemma: ${f.lemma}, Tense: ${f.tense}, Person: ${f.person}, Form: ${f.form}, CEFR Level: ${f.cefrLevel}`).join('\n')}

CRITICAL: Generate exactly ONE sentence per form above. Return EXACTLY ${representativeForms.length} sentence objects.

Requirements for each sentence:
- Use the EXACT form provided naturally in the sentence
- Match vocabulary difficulty to the CEFR level
- Keep sentences 7-15 words long
- Include context that makes the tense/usage clear
- DO NOT include explicit subject pronouns like "Eu", "Ele", "Nós"
- Use EXACTLY ONE "____" (4 underscores) as placeholder WHERE THE VERB FORM GOES
- Each sentence must contain exactly one blank

CEFR Level Guidance:
${getCefrGuidance(formsForPrompt[0].cefrLevel)}

Examples of CORRECT sentences:
✓ "____ muito feliz hoje porque ganhei um presente especial." (for "sou" - presente)
✓ "Ontem ____ ao mercado para comprar frutas e verduras frescas." (for "fui" - preterito-perfeito)
✓ "____ professor de português há muitos anos nesta escola." (for "sou" - presente)

Examples of INCORRECT sentences:
✗ "Eu ____ feliz." (has explicit subject)
✗ "____ ____ duas vezes." (multiple blanks)
✗ "Ele ____ professor." (has explicit subject)
✗ "____ feliz." (too short - less than 7 words)
✗ "____ no parque ontem. ____ muito divertido." (two sentences for one form - NEVER do this)

OUTPUT FORMAT:
Return a JSON array with EXACTLY ${representativeForms.length} objects. Each object must have these keys: "lemma", "tense", "person", "form", "sentence", "cefrLevel".
Start your response with [ and end with ]. Do not include any explanations before or after the JSON.

Example output format:
[{"lemma":"ser","tense":"presente","person":"1s","form":"sou","sentence":"____ muito feliz hoje.","cefrLevel":"A1"},{"lemma":"ir","tense":"preterito-perfeito","person":"1s","form":"fui","sentence":"Ontem ____ ao mercado.","cefrLevel":"A1"}]`;

  const systemPrompt = "You are an expert in Brazilian Portuguese. Generate natural, pedagogically appropriate sentences with blanks. Output ONLY valid JSON - no explanations, no markdown, no extra text.";

  return { prompt, systemPrompt };
}

async function generateSentenceBatch(
  forms: FormWithLemma[],
  llmClient: LLMClient
): Promise<GeneratedSentence[]> {
  // Group forms by lemma and tense, pick one representative form per tense
  const groupedByLemmaTense = new Map<string, FormWithLemma>();

  for (const form of forms) {
    const key = `${form.lemma}:${form.tense}`;
    if (!groupedByLemmaTense.has(key)) {
      groupedByLemmaTense.set(key, form);
    }
  }

  const representativeForms = Array.from(groupedByLemmaTense.values());

  // Build prompt
  const formsForPrompt = representativeForms.map(f => ({
    lemma: f.lemma,
    tense: f.tense,
    person: f.person,
    form: f.form,
    cefrLevel: f.cefrLevel
  }));

  // Use different prompts based on provider
  const { prompt, systemPrompt } = llmConfig.provider === 'local' 
    ? buildLocalPrompt(representativeForms, formsForPrompt)
    : buildClaudePrompt(representativeForms, formsForPrompt);

  const generated = await llmClient.generateJSON<GeneratedSentence[]>(prompt, systemPrompt);

  // The LLM might not return cefrLevel, so we need to add it back from the original forms
  const enriched = generated.map(g => {
    const originalForm = representativeForms.find(f => f.lemma === g.lemma && f.tense === g.tense);
    return {
      ...g,
      cefrLevel: originalForm?.cefrLevel || g.cefrLevel || 'A1'
    };
  });

  return enriched;
}

function sanitizeForFilename(text: string): string {
  return text
    .toLowerCase()
    .normalize('NFD')
    .replace(/[\u0300-\u036f]/g, '') // Remove diacritics
    .replace(/[^a-z0-9]+/g, '-')
    .replace(/^-+|-+$/g, '');
}

function extractContextFromSentence(sentence: string): string {
  // Extract a meaningful word from the sentence (not the blank)
  const words = sentence.replace(/____/g, '').trim().split(/\s+/);
  const meaningfulWords = words.filter(w => w.length > 2 && !/^(de|da|do|das|dos|em|na|no|nas|nos|com|por|para|ao|à|às|aos)$/i.test(w));

  if (meaningfulWords.length > 0) {
    return sanitizeForFilename(meaningfulWords[0]);
  }

  // Fallback to first word
  if (words.length > 0) {
    return sanitizeForFilename(words[0]);
  }

  return 'sentence';
}

async function createAndSaveSentence(
  generated: GeneratedSentence
): Promise<void> {
  const { lemma, tense, sentence, cefrLevel, form } = generated;

  // Validate the sentence has exactly one blank
  const blankCount = (sentence.match(/____/g) || []).length;

  if (blankCount === 0) {
    throw new Error(`Invalid sentence for ${lemma}/${tense}: no blank found in "${sentence}"`);
  }

  if (blankCount > 1) {
    throw new Error(`Invalid sentence for ${lemma}/${tense}: multiple blanks found (${blankCount}) in "${sentence}"`);
  }

  // Extract context word for ID
  const contextWord = extractContextFromSentence(sentence);

  // Generate unique ID: lemma-tense-context-001
  const baseId = `${lemma}-${tense}-${contextWord}`;
  const sentencesDir = datasetPaths.source.sentences;

  // Find next available number
  let counter = 1;
  let id = `${baseId}-${String(counter).padStart(3, '0')}`;
  let filePath = join(sentencesDir, `${id}.json`);

  // Check if file exists (extremely rare, but just in case)
  try {
    await readFile(filePath);
    // File exists, increment counter
    counter++;
    id = `${baseId}-${String(counter).padStart(3, '0')}`;
    filePath = join(sentencesDir, `${id}.json`);
  } catch {
    // File doesn't exist, we can use this ID
  }

  // Create sentence object
  const sentenceObj: Sentence = {
    id,
    template: sentence,
    blanks: [
      {
        position: 1,
        type: 'form',
        valid: [
          {
            lemma,
            tense
          }
        ]
      }
    ],
    vocabLevel: cefrLevel,
    metadata: {
      generatedFrom: 'llm-generation',
      originalTense: tense,
      lemma,
      form
    }
  };

  // Save to file
  await writeFile(filePath, JSON.stringify(sentenceObj, null, 2), 'utf-8');
}

async function generateWithRetry<T>(
  fn: () => Promise<T>,
  maxRetries: number = 3
): Promise<T> {
  for (let attempt = 0; attempt <= maxRetries; attempt++) {
    try {
      return await fn();
    } catch (error) {
      if (attempt === maxRetries) {
        const message = error instanceof Error ? error.message : String(error);
        throw new Error(`Failed after ${maxRetries} retries: ${message}`);
      }
      const delay = Math.pow(2, attempt) * 1000; // 1s, 2s, 4s
      const errorMsg = error instanceof Error ? error.message : String(error);
      console.log(`  ⚠️  Retry ${attempt + 1}/${maxRetries} after ${delay}ms (${errorMsg})`);
      await new Promise((resolve) => setTimeout(resolve, delay));
    }
  }
  throw new Error("Unreachable");
}

async function generateSentences() {
  console.log("💬 Generating sentence templates from forms dataset...\n");

  const llmClient = new LLMClient(llmConfig);

  // Log which provider is being used
  const providerEmoji = provider === 'local' ? '🏠' : '☁️';
  const modelInfo = provider === 'local' && llmConfig.localModel 
    ? ` (${llmConfig.localModel})` 
    : '';
  console.log(`${providerEmoji} Using ${provider} provider${modelInfo}\n`);

  // Load all forms
  console.log("Loading forms from Data/derived/forms/...");
  const allForms = await loadAllForms();
  console.log(`Loaded ${allForms.length} forms\n`);

  // Group by CEFR level
  const formsByLevel = groupByCefr(allForms);

  // Show distribution
  console.log("Forms by CEFR level:");
  for (const [level, forms] of Object.entries(formsByLevel)) {
    console.log(`  ${level}: ${forms.length} forms`);
  }
  console.log();

  // Find forms without sentences
  console.log("Checking for existing sentences...");
  const allFormsWithoutSentences = await findFormsWithoutSentences(allForms);
  console.log(`Found ${allFormsWithoutSentences.length} forms needing sentences\n`);

  // Group forms needing sentences by CEFR level
  const formsNeedingSentencesByLevel = groupByCefr(allFormsWithoutSentences);

  // Show distribution of forms needing sentences
  console.log("Forms needing sentences by CEFR level:");
  for (const [level, forms] of Object.entries(formsNeedingSentencesByLevel)) {
    if (forms.length > 0) {
      console.log(`  ${level}: ${forms.length} forms`);
    }
  }
  console.log();

  // Generate sentences for each level
  let totalGenerated = 0;
  const batchSize = 50;

  for (const [level, levelForms] of Object.entries(formsNeedingSentencesByLevel)) {
    if (levelForms.length === 0) continue;

    console.log(`\nGenerating sentences for ${level} level (${levelForms.length} forms)...`);

    // Process in batches
    const batches = chunk(levelForms, batchSize);

    for (let i = 0; i < batches.length; i++) {
      const batch = batches[i];
      console.log(`  Batch ${i + 1}/${batches.length} (${batch.length} forms)...`);

      try {
        const generated = await generateWithRetry(() =>
          generateSentenceBatch(batch, llmClient)
        );

        console.log(`    Generated ${generated.length} sentences`);

        // Save each sentence
        for (const sentence of generated) {
          await createAndSaveSentence(sentence);
        }

        totalGenerated += generated.length;
        console.log(`    ✓ Saved ${generated.length} sentences`);

        // Rate limiting: wait 1 second between batches
        if (i < batches.length - 1) {
          await new Promise(resolve => setTimeout(resolve, 1000));
        }
      } catch (error) {
        console.log(`    ❌ Failed to generate batch: ${error instanceof Error ? error.message : String(error)}`);
      }
    }
  }

  console.log(`\n✅ Generation complete: ${totalGenerated} new sentences created\n`);
}

// Check if running in test mode
const isTestMode = process.argv.includes('--test');
const testLimit = process.argv.includes('--limit')
  ? parseInt(process.argv[process.argv.indexOf('--limit') + 1], 10)
  : 5;

// Only run if this file is executed directly (not imported)
if (import.meta.url === `file://${process.argv[1]}`) {
  if (isTestMode) {
    console.log(`\n🧪 TEST MODE: Generating sentences for first ${testLimit} forms only\n`);

    // Override the main function to test on limited forms
    (async () => {
      const llmClient = new LLMClient(llmConfig);

      // Log which provider is being used
      const providerEmoji = provider === 'local' ? '🏠' : '☁️';
      const modelInfo = provider === 'local' && llmConfig.localModel 
        ? ` (${llmConfig.localModel})` 
        : '';
      console.log(`${providerEmoji} Using ${provider} provider${modelInfo}\n`);

      console.log("Loading forms...");
      const allForms = await loadAllForms();
      console.log(`Loaded ${allForms.length} forms\n`);

      const formsWithoutSentences = await findFormsWithoutSentences(allForms);
      console.log(`Found ${formsWithoutSentences.length} forms without sentences\n`);

      // Take just the first few for testing
      const testForms = formsWithoutSentences.slice(0, testLimit);
      console.log(`Testing with ${testForms.length} forms...\n`);

      const generated = await generateWithRetry(() =>
        generateSentenceBatch(testForms, llmClient)
      );

      console.log(`\nGenerated ${generated.length} sentences:\n`);

      for (const sentence of generated) {
        console.log(`  ${sentence.lemma} (${sentence.tense}, ${sentence.cefrLevel}):`);
        console.log(`    Form: ${sentence.form}`);
        console.log(`    Sentence: ${sentence.sentence}\n`);

        // Save the sentence
        await createAndSaveSentence(sentence);
      }

      console.log(`✅ Test complete: ${generated.length} sentences generated and saved\n`);
    })().catch((error) => {
      console.error("❌ Error:", error.message);
      process.exit(1);
    });
  } else {
    generateSentences().catch((error) => {
      console.error("❌ Error:", error.message);
      process.exit(1);
    });
  }
}
