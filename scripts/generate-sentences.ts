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
import { readdir, readFile, writeFile } from "node:fs/promises";
import { join } from "node:path";
import { parseArgs } from "node:util";
import { datasetPaths } from "./lib/dataset-paths.ts";
import type { Form, FormsData, Sentence, CefrLevel, PersonCode } from "./lib/dataset-types.ts";
import { LLMClient } from "./lib/llm-client.ts";
import type { LLMProvider, LLMConfig } from "./lib/llm-client.ts";
import {
  extractAndReplaceVerb,
  validateVerbPlacement,
  ValidationError,
} from "./lib/blank-replacement.ts";

// ============================================================================
// VALIDATION FUNCTIONS (from validate-sentences.ts)
// ============================================================================

const SUBJECT_PRONOUNS = [
  "Eu ",
  "Tu ",
  "Você ",
  "Ele ",
  "Ela ",
  "Nós ",
  "Vocês ",
  "Eles ",
  "Elas ",
];

const COMMON_ENGLISH_WORDS = [
  "the",
  "and",
  "is",
  "are",
  "was",
  "were",
  "have",
  "has",
  "had",
  "will",
  "would",
  "can",
  "could",
  "should",
  "today",
  "tomorrow",
  "yesterday",
  "very",
  "much",
  "many",
  "some",
  "any",
  "all",
];

interface SentenceValidationIssue {
  field: string;
  severity: "error" | "warning";
  message: string;
}

/**
 * Validate a complete sentence (with verb form spelled out)
 * Returns issues found (both errors and warnings)
 */
function validateCompleteSentence(
  sentence: string,
  verbForm: string,
  cefrLevel: CefrLevel,
): SentenceValidationIssue[] {
  const issues: SentenceValidationIssue[] = [];

  // Check for proper Portuguese punctuation
  if (!/[.!?]$/.test(sentence.trim())) {
    issues.push({
      field: "sentence",
      severity: "warning",
      message: "Sentence should end with proper punctuation (. ! ?)",
    });
  }

  // Count words
  const words = sentence.trim().split(/\s+/);
  const wordCount = words.filter((w) => w.length > 0).length;

  // Check sentence length (ideal: 7-15 words)
  if (wordCount < 7) {
    issues.push({
      field: "sentence",
      severity: "warning",
      message: `Sentence is too short (${wordCount} words). Ideal: 7-15 words`,
    });
  } else if (wordCount > 15) {
    issues.push({
      field: "sentence",
      severity: "warning",
      message: `Sentence is too long (${wordCount} words). Ideal: 7-15 words`,
    });
  }

  // Check for English words
  const lowerSentence = sentence.toLowerCase();
  const foundEnglishWords = COMMON_ENGLISH_WORDS.filter((word) =>
    lowerSentence.includes(` ${word} `),
  );

  if (foundEnglishWords.length > 0) {
    issues.push({
      field: "sentence",
      severity: "error",
      message: `Contains English words: ${foundEnglishWords.join(", ")}`,
    });
  }

  // Check for explicit subject pronouns (should not be present in our sentences)
  for (const pronoun of SUBJECT_PRONOUNS) {
    if (sentence.includes(pronoun)) {
      // Simple heuristic: if pronoun appears before verb form
      const verbIndex = sentence.indexOf(verbForm);
      const pronounIndex = sentence.indexOf(pronoun);
      if (pronounIndex !== -1 && verbIndex !== -1 && pronounIndex < verbIndex) {
        issues.push({
          field: "sentence",
          severity: "error",
          message: `Contains explicit subject pronoun "${pronoun.trim()}" - sentences must work with all grammatical persons`,
        });
        break;
      }
    }
  }

  // Check CEFR level vocabulary consistency (heuristic)
  if (cefrLevel === "A1" || cefrLevel === "A2") {
    const complexWords = ["consequentemente", "entretanto", "ademais", "outrossim", "destarte"];
    for (const complexWord of complexWords) {
      if (lowerSentence.includes(complexWord)) {
        issues.push({
          field: "sentence",
          severity: "warning",
          message: `Word "${complexWord}" may be too advanced for CEFR level ${cefrLevel}`,
        });
      }
    }
  }

  return issues;
}

// Parse CLI arguments
const { values } = parseArgs({
  options: {
    test: { type: "boolean" },
    limit: { type: "string" },
    local: { type: "boolean" },
    provider: { type: "string" },
    "local-url": { type: "string" },
  },
});

// Determine provider (priority: CLI flag > env var > default)
let provider: LLMProvider = "anthropic";
if (values.local) {
  provider = "local";
} else if (values.provider) {
  provider = values.provider as LLMProvider;
} else if (process.env.LLM_PROVIDER) {
  provider = process.env.LLM_PROVIDER as LLMProvider;
}

// Build config
const llmConfig: LLMConfig = {
  provider,
  anthropicApiKey: process.env.ANTHROPIC_API_KEY,
  localUrl: values["local-url"] || process.env.LOCAL_LLM_URL || "http://localhost:1234",
  localModel: process.env.LOCAL_LLM_MODEL || "Qwen3-32B",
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
    if (!file.endsWith(".json")) continue;

    const filePath = join(formsDir, file);
    const content = await readFile(filePath, "utf-8");
    const data: FormsData = JSON.parse(content);

    for (const form of data.forms) {
      allForms.push({
        ...form,
        lemma: data.lemma,
      });
    }
  }

  return allForms;
}

function groupByCefr(forms: FormWithLemma[]): Record<CefrLevel, FormWithLemma[]> {
  const grouped: Record<CefrLevel, FormWithLemma[]> = {
    A1: [],
    A2: [],
    B1: [],
    B2: [],
    C1: [],
    C2: [],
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
    if (!file.endsWith(".json")) continue;

    const filePath = join(sentencesDir, file);
    const content = await readFile(filePath, "utf-8");
    const sentence: Sentence = JSON.parse(content);

    // Extract lemma and tense from metadata
    if (sentence.metadata?.lemma && sentence.metadata?.originalTense) {
      const key = `${sentence.metadata.lemma}:${sentence.metadata.originalTense}`;
      existingSentences.add(key);
    }
  }

  // Filter forms that don't have sentences yet
  return forms.filter((form) => {
    const key = `${form.lemma}:${form.tense}`;
    return !existingSentences.has(key);
  });
}

/**
 * Load and validate existing sentences, return forms that need regeneration
 */
async function findFormsWithInvalidSentences(forms: FormWithLemma[]): Promise<FormWithLemma[]> {
  const sentencesDir = datasetPaths.source.sentences;
  const sentenceFiles = await readdir(sentencesDir);

  // Build a map of lemma-tense to form for lookup
  const formsByLemmaTense = new Map<string, FormWithLemma>();
  for (const form of forms) {
    const key = `${form.lemma}:${form.tense}`;
    if (!formsByLemmaTense.has(key)) {
      formsByLemmaTense.set(key, form);
    }
  }

  const formsNeedingRegeneration: FormWithLemma[] = [];

  // Check each existing sentence file
  for (const file of sentenceFiles) {
    if (!file.endsWith(".json")) continue;

    const filePath = join(sentencesDir, file);
    const content = await readFile(filePath, "utf-8");
    const sentenceData: Sentence = JSON.parse(content);

    // Skip if no metadata
    if (!sentenceData.metadata?.lemma || !sentenceData.metadata?.originalTense) {
      continue;
    }

    const key = `${sentenceData.metadata.lemma}:${sentenceData.metadata.originalTense}`;
    const form = formsByLemmaTense.get(key);

    // Skip if we don't have a matching form
    if (!form) {
      continue;
    }

    // Reconstruct the complete sentence by replacing blank with verb form
    const template = sentenceData.template;
    const verbForm = sentenceData.metadata.form;

    if (!verbForm) {
      // Missing verb form in metadata - needs regeneration
      formsNeedingRegeneration.push(form);
      continue;
    }

    const completeSentence = template.replace("____", verbForm);

    // Validate the complete sentence
    const issues = validateCompleteSentence(
      completeSentence,
      verbForm,
      sentenceData.vocabLevel as CefrLevel,
    );

    // If there are any issues (errors or warnings), mark for regeneration
    if (issues.length > 0) {
      formsNeedingRegeneration.push(form);
    }
  }

  return formsNeedingRegeneration;
}

export function getCefrGuidance(level: CefrLevel): string {
  const guidance: Record<CefrLevel, string> = {
    A1: "A1: Use simple daily contexts (eating, sleeping, basic emotions). Use common vocabulary only. Avoid complex grammar.",
    A2: "A2: Familiar contexts (work, family, shopping). Simple conditionals OK. Varied vocabulary.",
    B1: "B1: Complex contexts OK (opinions, experiences). Can use subjunctive. Sophisticated vocabulary.",
    B2: "B2: Abstract concepts, detailed arguments, nuanced opinions. Complex grammar structures expected. Advanced vocabulary.",
    C1: "C1: Sophisticated expression, subtle meanings, implicit ideas. Flexible language use. Wide range of idiomatic expressions.",
    C2: "C2: Mastery level. Complex texts, precise distinctions, stylistic nuance. Native-like proficiency expected.",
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
  sceneSetting: string;
  translationNatural: string;
}

/**
 * Build prompt optimized for Claude models with rich context and examples
 */
export function buildClaudePrompt(
  representativeForms: FormWithLemma[],
  formsForPrompt: Array<{
    lemma: string;
    tense: string;
    person: PersonCode;
    form: string;
    cefrLevel: CefrLevel;
  }>,
): { prompt: string; systemPrompt: string } {
  const prompt = `Generate exactly ONE natural Brazilian Portuguese sentence for EACH of the ${representativeForms.length} verb forms below:

${formsForPrompt.map((f) => `- Lemma: ${f.lemma}, Tense: ${f.tense}, Person: ${f.person}, Form: ${f.form}, CEFR Level: ${f.cefrLevel}`).join("\n")}

CRITICAL: Generate exactly ONE sentence per form above. Return EXACTLY ${representativeForms.length} sentence objects.

Requirements for each sentence:
- Use the EXACT form provided naturally in the sentence
- Match vocabulary difficulty to the CEFR level
- Keep sentences 7-15 words long
- Include context that makes the tense/usage clear
- DO NOT include explicit subject pronouns like "Eu", "Ele", "Nós"
- Write the verb form SPELLED OUT in the sentence (do not use blanks or placeholders)

CEFR Level Guidance:
${getCefrGuidance(formsForPrompt[0].cefrLevel)}

Examples of CORRECT sentences:
✓ "Sou muito feliz hoje porque ganhei um presente especial." (for "sou" - presente)
✓ "Ontem fui ao mercado para comprar frutas e verduras frescas." (for "fui" - preterito-perfeito)
✓ "Sou professor de português há muitos anos nesta escola." (for "sou" - presente)

Examples of INCORRECT sentences:
✗ "Eu sou feliz." (has explicit subject)
✗ "Ele é professor." (has explicit subject)
✗ "Sou feliz." (too short - less than 7 words)
✗ "Fui no parque ontem. Foi muito divertido." (two sentences for one form - NEVER do this)

LEARNER PERSONA (create sentences that feel personally relevant to this learner):
An American father learning Portuguese, married to a baiana (wife from Bahia). He has two young boys (3 years old and 6 months old), works in tech, and is deeply into Brazilian culture.

INTERESTS & LIFE (use these creatively in sentences):
- Family: playing with kids, making meals, bedtime routines, daycare/school, weekend adventures
- The 3-year-old: obsessed with vehicles (carros, caminhões, aviões, trens), builds with Legos, plays rough with baby brother, would rather play than eat
- The baby (6 months): learning to crawl (engatinhar), babbling first sounds, grabbing everything, banging toys
- Wife from Bahia: cooking acarajé, missing Salvador, family visits to the Northeast, Bahian expressions
- Friends from Santa Catarina: visits to Floripa, German/Italian culture of the South, different accent
- Music: axé, bossa nova, MPB, samba, forró, pagode - listening, going to shows, playing guitar
- Sports: basketball (playing and watching NBA)
- Reading: sci-fi books, reading to the kids at bedtime
- Work: coding from home, video calls, tech industry life

ENRICHMENT FIELDS (required for each sentence):
- sceneSetting: A SPECIFIC Portuguese phrase for where/when this happens. BE CREATIVE AND VARIED:
  * Family: "Na hora do jantar", "Montando Lego com meu filho", "Lendo para as crianças antes de dormir", "Buscando na creche"
  * Bahia connection: "Visitando a família em Salvador", "Comendo acarajé", "Na praia de Itapuã", "Ouvindo axé da Bahia"
  * Santa Catarina: "Visitando amigos em Florianópolis", "No mercado público de Floripa", "Tomando cerveja artesanal"
  * Music & culture: "No show de pagode", "Tocando violão no quintal", "Ouvindo MPB no carro"
  * Sports & hobbies: "Assistindo ao jogo de basquete", "Jogando bola no parque", "Lendo ficção científica"
  * Daily life: "Durante a reunião de trabalho", "Na padaria do bairro", "Tomando café da manhã"
- translationNatural: A natural English translation that sounds fluent

OUTPUT FORMAT:
Return a JSON array with EXACTLY ${representativeForms.length} objects. Each object must have these keys: "lemma", "tense", "person", "form", "sentence", "cefrLevel", "sceneSetting", "translationNatural".
Start your response with [ and end with ]. Do not include any explanations before or after the JSON.

Example output format:
[{"lemma":"ser","tense":"presente","person":"1s","form":"sou","sentence":"Sou muito feliz hoje porque recebi boas notícias.","cefrLevel":"A1","sceneSetting":"Em casa","translationNatural":"I'm very happy today because I received good news."}]`;

  const systemPrompt =
    "You are an expert in Brazilian Portuguese. Generate natural, pedagogically appropriate complete sentences with the verb form spelled out. Include sceneSetting (Portuguese) and translationNatural (English) for each sentence. Output ONLY valid JSON - no explanations, no markdown, no extra text.";

  return { prompt, systemPrompt };
}

/**
 * Build prompt optimized for local models with clearer structure and fewer examples
 * NOTE: Currently identical to buildClaudePrompt for baseline testing
 */
export function buildLocalPrompt(
  representativeForms: FormWithLemma[],
  formsForPrompt: Array<{
    lemma: string;
    tense: string;
    person: PersonCode;
    form: string;
    cefrLevel: CefrLevel;
  }>,
): { prompt: string; systemPrompt: string } {
  const prompt = `Generate exactly ONE natural Brazilian Portuguese sentence for EACH of the ${representativeForms.length} verb forms below:

${formsForPrompt.map((f) => `- Lemma: ${f.lemma}, Tense: ${f.tense}, Person: ${f.person}, Form: ${f.form}, CEFR Level: ${f.cefrLevel}`).join("\n")}

CRITICAL: Generate exactly ONE sentence per form above. Return EXACTLY ${representativeForms.length} sentence objects.

Requirements for each sentence:
- Use the EXACT form provided naturally in the sentence
- Match vocabulary difficulty to the CEFR level
- Keep sentences 7-15 words long
- Include context that makes the tense/usage clear
- DO NOT include explicit subject pronouns like "Eu", "Ele", "Nós"
- Write the verb form SPELLED OUT in the sentence (do not use blanks or placeholders)

CEFR Level Guidance:
${getCefrGuidance(formsForPrompt[0].cefrLevel)}

Examples of CORRECT sentences:
✓ "Sou muito feliz hoje porque ganhei um presente especial." (for "sou" - presente)
✓ "Ontem fui ao mercado para comprar frutas e verduras frescas." (for "fui" - preterito-perfeito)
✓ "Sou professor de português há muitos anos nesta escola." (for "sou" - presente)

Examples of INCORRECT sentences:
✗ "Eu sou feliz." (has explicit subject)
✗ "Ele é professor." (has explicit subject)
✗ "Sou feliz." (too short - less than 7 words)
✗ "Fui no parque ontem. Foi muito divertido." (two sentences for one form - NEVER do this)

LEARNER PERSONA (create sentences that feel personally relevant to this learner):
An American father learning Portuguese, married to a baiana (wife from Bahia). He has two young boys (3 years old and 6 months old), works in tech, and is deeply into Brazilian culture.

INTERESTS & LIFE (use these creatively in sentences):
- Family: playing with kids, making meals, bedtime routines, daycare/school, weekend adventures
- The 3-year-old: obsessed with vehicles (carros, caminhões, aviões, trens), builds with Legos, plays rough with baby brother, would rather play than eat
- The baby (6 months): learning to crawl (engatinhar), babbling first sounds, grabbing everything, banging toys
- Wife from Bahia: cooking acarajé, missing Salvador, family visits to the Northeast, Bahian expressions
- Friends from Santa Catarina: visits to Floripa, German/Italian culture of the South, different accent
- Music: axé, bossa nova, MPB, samba, forró, pagode - listening, going to shows, playing guitar
- Sports: basketball (playing and watching NBA)
- Reading: sci-fi books, reading to the kids at bedtime
- Work: coding from home, video calls, tech industry life

ENRICHMENT FIELDS (required for each sentence):
- sceneSetting: A SPECIFIC Portuguese phrase for where/when this happens. BE CREATIVE AND VARIED:
  * Family: "Na hora do jantar", "Montando Lego com meu filho", "Lendo para as crianças antes de dormir", "Buscando na creche"
  * Bahia connection: "Visitando a família em Salvador", "Comendo acarajé", "Na praia de Itapuã", "Ouvindo axé da Bahia"
  * Santa Catarina: "Visitando amigos em Florianópolis", "No mercado público de Floripa", "Tomando cerveja artesanal"
  * Music & culture: "No show de pagode", "Tocando violão no quintal", "Ouvindo MPB no carro"
  * Sports & hobbies: "Assistindo ao jogo de basquete", "Jogando bola no parque", "Lendo ficção científica"
  * Daily life: "Durante a reunião de trabalho", "Na padaria do bairro", "Tomando café da manhã"
- translationNatural: A natural English translation that sounds fluent

OUTPUT FORMAT:
Return a JSON array with EXACTLY ${representativeForms.length} objects. Each object must have these keys: "lemma", "tense", "person", "form", "sentence", "cefrLevel", "sceneSetting", "translationNatural".
Start your response with [ and end with ]. Do not include any explanations before or after the JSON.

Example output format:
[{"lemma":"ser","tense":"presente","person":"1s","form":"sou","sentence":"Sou muito feliz hoje porque recebi boas notícias.","cefrLevel":"A1","sceneSetting":"Em casa","translationNatural":"I'm very happy today because I received good news."}]`;

  const systemPrompt =
    "You are an expert in Brazilian Portuguese. Generate natural, pedagogically appropriate complete sentences with the verb form spelled out. Include sceneSetting (Portuguese) and translationNatural (English) for each sentence. Output ONLY valid JSON - no explanations, no markdown, no extra text.";

  return { prompt, systemPrompt };
}

/**
 * Build retry prompt with validation feedback for regenerating failed sentences
 * Includes local LLM guardrails
 */
export function buildRetryPrompt(
  failedSentences: Array<GeneratedSentence & { issues: SentenceValidationIssue[] }>,
  isLocal: boolean,
): { prompt: string; systemPrompt: string } {
  const localGuardrails = isLocal
    ? `

CRITICAL FOR LOCAL LLM:
- DO NOT output thinking tags like <thinking> or </thinking>
- DO NOT include any explanatory text before or after the JSON
- DO NOT wrap output in markdown code blocks
- Start directly with [ and end with ]`
    : "";

  const prompt = `The following ${failedSentences.length} sentence(s) had validation errors/warnings and need to be regenerated:

${failedSentences
  .map(
    (s, idx) => `
${idx + 1}. Lemma: ${s.lemma}, Tense: ${s.tense}, Person: ${s.person}, Form: ${s.form}, CEFR Level: ${s.cefrLevel}
   PREVIOUS SENTENCE (HAD ISSUES): "${s.sentence}"
   VALIDATION ISSUES:
${s.issues.map((issue) => `   ${issue.severity === "error" ? "❌ ERROR" : "⚠️  WARNING"}: ${issue.message}`).join("\n")}`,
  )
  .join("\n")}

CRITICAL INSTRUCTIONS - YOU MUST FIX THESE ISSUES:

1. For ERROR-level issues (❌), you MUST fix the sentence:
   - If error says "missing punctuation" → ADD proper punctuation (. ! ?)
   - If error says "contains English words" → REPLACE with Portuguese words
   - If error says "has explicit subject" → REMOVE the subject pronoun (Eu, Ele, etc.)
   - If error says "too advanced" → SIMPLIFY vocabulary/structure

2. For WARNING-level issues (⚠️), strongly recommended to fix:
   - If warning says "too short" → ADD more context/words (aim for 7-15 words)
   - If warning says "too long" → MAKE more concise (aim for 7-15 words)
   - If warning says "missing punctuation" → ADD proper ending (. ! ?)

3. The output MUST be DIFFERENT from the input when there are errors
   - Check: Did you actually change something to fix the issue?
   - If your output matches the input exactly, you FAILED

Requirements for ALL sentences:
- Use the EXACT verb form provided naturally in the sentence
- Match vocabulary difficulty to the CEFR level
- Keep sentences 7-15 words long
- Include context that makes the tense/usage clear
- DO NOT include explicit subject pronouns like "Eu", "Ele", "Nós"
- End with proper punctuation (. ! ?)
- Write the verb form SPELLED OUT in the sentence (do not use blanks or placeholders)

LEARNER PERSONA (create sentences that feel personally relevant):
An American father learning Portuguese, married to a baiana. Has two young boys (3 years old and 6 months old), works in tech, deeply into Brazilian culture.

ENRICHMENT FIELDS (required for each sentence):
- sceneSetting: A SPECIFIC Portuguese phrase for where/when this happens
- translationNatural: A natural English translation that sounds fluent

OUTPUT FORMAT:
Return a JSON array with EXACTLY ${failedSentences.length} objects. Each object must have these keys: "lemma", "tense", "person", "form", "sentence", "cefrLevel", "sceneSetting", "translationNatural".
Start your response with [ and end with ]. Do not include any explanations before or after the JSON.${localGuardrails}`;

  const systemPrompt = isLocal
    ? "You are an expert in Brazilian Portuguese. Generate natural, pedagogically appropriate complete sentences with the verb form spelled out. Include sceneSetting (Portuguese) and translationNatural (English) for each sentence. Output ONLY valid JSON - no thinking tags, no explanations, no markdown, no extra text. Start directly with [ and end with ]."
    : "You are an expert in Brazilian Portuguese. Generate natural, pedagogically appropriate complete sentences with the verb form spelled out. Include sceneSetting (Portuguese) and translationNatural (English) for each sentence. Output ONLY valid JSON - no explanations, no markdown, no extra text.";

  return { prompt, systemPrompt };
}

async function generateSentenceBatch(
  forms: FormWithLemma[],
  llmClient: LLMClient,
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
  const formsForPrompt = representativeForms.map((f) => ({
    lemma: f.lemma,
    tense: f.tense,
    person: f.person,
    form: f.form,
    cefrLevel: f.cefrLevel,
  }));

  // Use different prompts based on provider
  const { prompt, systemPrompt } =
    llmConfig.provider === "local"
      ? buildLocalPrompt(representativeForms, formsForPrompt)
      : buildClaudePrompt(representativeForms, formsForPrompt);

  let generated = await llmClient.generateJSON<GeneratedSentence[]>(prompt, systemPrompt);

  // The LLM might not return cefrLevel, so we need to add it back from the original forms
  generated = generated.map((g) => {
    const originalForm = representativeForms.find(
      (f) => f.lemma === g.lemma && f.tense === g.tense,
    );
    return {
      ...g,
      cefrLevel: originalForm?.cefrLevel || g.cefrLevel || "A1",
    };
  });

  // VALIDATION & RETRY LOOP
  const maxRetries = 3;
  let retryCount = 0;
  let sentencesWithIssues = validateGeneratedSentences(generated);

  while (sentencesWithIssues.length > 0 && retryCount < maxRetries) {
    const previousIssueCount = sentencesWithIssues.reduce((sum, s) => sum + s.issues.length, 0);
    const errorCount = sentencesWithIssues.reduce(
      (sum, s) => sum + s.issues.filter((i) => i.severity === "error").length,
      0,
    );
    const warningCount = sentencesWithIssues.reduce(
      (sum, s) => sum + s.issues.filter((i) => i.severity === "warning").length,
      0,
    );

    console.log(
      `    ⚠️  Retry ${retryCount + 1}/${maxRetries}: ${sentencesWithIssues.length} sentences with issues (${errorCount} errors, ${warningCount} warnings)`,
    );

    // Regenerate only the failed sentences
    const { prompt: retryPrompt, systemPrompt: retrySystemPrompt } = buildRetryPrompt(
      sentencesWithIssues,
      llmConfig.provider === "local",
    );

    try {
      const regenerated = await llmClient.generateJSON<GeneratedSentence[]>(
        retryPrompt,
        retrySystemPrompt,
      );

      // Replace the failed sentences with regenerated ones
      for (const regen of regenerated) {
        const idx = generated.findIndex((g) => g.lemma === regen.lemma && g.tense === regen.tense);
        if (idx !== -1) {
          // Ensure cefrLevel is preserved
          const originalCefr = generated[idx].cefrLevel;
          generated[idx] = {
            ...regen,
            cefrLevel: regen.cefrLevel || originalCefr,
          };
        }
      }

      // Re-validate
      const newSentencesWithIssues = validateGeneratedSentences(generated);
      const newIssueCount = newSentencesWithIssues.reduce((sum, s) => sum + s.issues.length, 0);

      // Check if we're improving
      if (newIssueCount >= previousIssueCount) {
        console.log(
          `    ℹ️  No improvement (${newIssueCount} issues vs ${previousIssueCount}), stopping retries`,
        );
        break;
      }

      sentencesWithIssues = newSentencesWithIssues;
      retryCount++;

      // Rate limiting between retries
      if (sentencesWithIssues.length > 0 && retryCount < maxRetries) {
        await new Promise((resolve) => setTimeout(resolve, 1000));
      }
    } catch (error) {
      console.log(`    ❌ Retry failed: ${error instanceof Error ? error.message : String(error)}`);
      break;
    }
  }

  if (sentencesWithIssues.length > 0) {
    const errorCount = sentencesWithIssues.reduce(
      (sum, s) => sum + s.issues.filter((i) => i.severity === "error").length,
      0,
    );
    const warningCount = sentencesWithIssues.reduce(
      (sum, s) => sum + s.issues.filter((i) => i.severity === "warning").length,
      0,
    );
    console.log(
      `    ⚠️  ${sentencesWithIssues.length} sentences still have issues after ${retryCount} retries (${errorCount} errors, ${warningCount} warnings)`,
    );
  }

  return generated;
}

/**
 * Validate generated sentences and return those with issues
 */
function validateGeneratedSentences(
  sentences: GeneratedSentence[],
): Array<GeneratedSentence & { issues: SentenceValidationIssue[] }> {
  const sentencesWithIssues: Array<GeneratedSentence & { issues: SentenceValidationIssue[] }> = [];

  for (const sentence of sentences) {
    const issues = validateCompleteSentence(sentence.sentence, sentence.form, sentence.cefrLevel);

    if (issues.length > 0) {
      sentencesWithIssues.push({ ...sentence, issues });
    }
  }

  return sentencesWithIssues;
}

function sanitizeForFilename(text: string): string {
  return text
    .toLowerCase()
    .normalize("NFD")
    .replace(/[\u0300-\u036f]/g, "") // Remove diacritics
    .replace(/[^a-z0-9]+/g, "-")
    .replace(/^-+|-+$/g, "");
}

function extractContextFromSentence(sentence: string): string {
  // Extract a meaningful word from the sentence
  const words = sentence.trim().split(/\s+/);
  const meaningfulWords = words.filter(
    (w) =>
      w.length > 2 && !/^(de|da|do|das|dos|em|na|no|nas|nos|com|por|para|ao|à|às|aos)$/i.test(w),
  );

  if (meaningfulWords.length > 0) {
    return sanitizeForFilename(meaningfulWords[0]);
  }

  // Fallback to first word
  if (words.length > 0) {
    return sanitizeForFilename(words[0]);
  }

  return "sentence";
}

async function createAndSaveSentence(generated: GeneratedSentence): Promise<void> {
  const { lemma, tense, sentence, cefrLevel, form, sceneSetting, translationNatural } = generated;

  // Step 1: Validate the sentence contains the verb form (case-insensitive)
  const lowerSentence = sentence.toLowerCase();
  const lowerForm = form.toLowerCase();
  if (!lowerSentence.includes(lowerForm)) {
    throw new ValidationError(
      `Invalid sentence for ${lemma}/${tense}: verb form "${form}" not found in "${sentence}"`,
    );
  }

  // Step 2: Replace verb with blank using deterministic replacement
  const { template, metadata } = extractAndReplaceVerb(sentence, form);

  // Step 3: Validate verb placement
  validateVerbPlacement(template, metadata, {
    minWordCount: 7,
  });

  // Extract context word for ID
  const contextWord = extractContextFromSentence(sentence);

  // Generate unique ID: lemma-tense-context-001
  const baseId = `${lemma}-${tense}-${contextWord}`;
  const sentencesDir = datasetPaths.source.sentences;

  // Find next available number
  let counter = 1;
  let id = `${baseId}-${String(counter).padStart(3, "0")}`;
  let filePath = join(sentencesDir, `${id}.json`);

  // Check if file exists (extremely rare, but just in case)
  try {
    await readFile(filePath);
    // File exists, increment counter
    counter++;
    id = `${baseId}-${String(counter).padStart(3, "0")}`;
    filePath = join(sentencesDir, `${id}.json`);
  } catch {
    // File doesn't exist, we can use this ID
  }

  // Step 4: Build sentence object with properly populated blanks array
  const sentenceObj: Sentence = {
    id,
    template,
    blanks: [
      {
        position: metadata.verbPosition,
        type: "form",
        valid: [
          {
            lemma,
            tense,
          },
        ],
      },
    ],
    vocabLevel: cefrLevel,
    // Include enrichment fields from LLM generation
    sceneSetting,
    translationNatural,
    metadata: {
      generatedFrom: "llm-generation",
      originalTense: tense,
      lemma,
      form,
      // Include blank metadata for debugging/analysis
      verbPosition: metadata.verbPosition,
      wordCount: metadata.wordCount,
      triggerWord: metadata.triggerWord,
      clausePosition: metadata.clausePosition,
    },
  };

  // Save to file
  await writeFile(filePath, JSON.stringify(sentenceObj, null, 2), "utf-8");
}

async function generateWithRetry<T>(fn: () => Promise<T>, maxRetries: number = 3): Promise<T> {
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
  const providerEmoji = provider === "local" ? "🏠" : "☁️";
  const modelInfo =
    provider === "local" && llmConfig.localModel ? ` (${llmConfig.localModel})` : "";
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
  const formsWithoutSentences = await findFormsWithoutSentences(allForms);
  console.log(`Found ${formsWithoutSentences.length} forms without sentences\n`);

  // Validate existing sentences and find ones that need regeneration
  console.log("Validating existing sentences...");
  const formsWithInvalidSentences = await findFormsWithInvalidSentences(allForms);
  console.log(`Found ${formsWithInvalidSentences.length} forms with invalid sentences\n`);

  // Combine both lists (forms without sentences + forms with invalid sentences)
  const allFormsNeedingGeneration = [...formsWithoutSentences, ...formsWithInvalidSentences];

  // Remove duplicates by lemma:tense
  const uniqueFormsMap = new Map<string, FormWithLemma>();
  for (const form of allFormsNeedingGeneration) {
    const key = `${form.lemma}:${form.tense}`;
    if (!uniqueFormsMap.has(key)) {
      uniqueFormsMap.set(key, form);
    }
  }
  const allFormsNeedingSentences = Array.from(uniqueFormsMap.values());

  console.log(`Total forms needing generation: ${allFormsNeedingSentences.length}\n`);

  // Group forms needing sentences by CEFR level
  const formsNeedingSentencesByLevel = groupByCefr(allFormsNeedingSentences);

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
        const generated = await generateWithRetry(() => generateSentenceBatch(batch, llmClient));

        console.log(`    Generated ${generated.length} sentences`);

        // Save each sentence with retry on ValidationError
        let savedCount = 0;
        let validationFailures = 0;

        for (const sentence of generated) {
          try {
            await createAndSaveSentence(sentence);
            savedCount++;
          } catch (error) {
            if (error instanceof ValidationError) {
              validationFailures++;
              console.log(
                `    ⚠️  Validation failed for ${sentence.lemma}/${sentence.tense}: ${error.message}`,
              );
              // Skip this sentence - it will need to be regenerated
              continue;
            }
            // Re-throw non-validation errors
            throw error;
          }
        }

        totalGenerated += savedCount;

        if (validationFailures > 0) {
          console.log(
            `    ✓ Saved ${savedCount} sentences (${validationFailures} validation failures skipped)`,
          );
        } else {
          console.log(`    ✓ Saved ${savedCount} sentences`);
        }

        // Rate limiting: wait 1 second between batches
        if (i < batches.length - 1) {
          await new Promise((resolve) => setTimeout(resolve, 1000));
        }
      } catch (error) {
        console.log(
          `    ❌ Failed to generate batch: ${error instanceof Error ? error.message : String(error)}`,
        );
      }
    }
  }

  console.log(`\n✅ Generation complete: ${totalGenerated} new sentences created\n`);
}

// Check if running in test mode
const isTestMode = process.argv.includes("--test");
const testLimit = process.argv.includes("--limit")
  ? parseInt(process.argv[process.argv.indexOf("--limit") + 1], 10)
  : 5;

// Only run if this file is executed directly (not imported)
if (import.meta.url === `file://${process.argv[1]}`) {
  if (isTestMode) {
    console.log(`\n🧪 TEST MODE: Generating sentences for first ${testLimit} forms only\n`);

    // Override the main function to test on limited forms
    (async () => {
      const llmClient = new LLMClient(llmConfig);

      // Log which provider is being used
      const providerEmoji = provider === "local" ? "🏠" : "☁️";
      const modelInfo =
        provider === "local" && llmConfig.localModel ? ` (${llmConfig.localModel})` : "";
      console.log(`${providerEmoji} Using ${provider} provider${modelInfo}\n`);

      console.log("Loading forms...");
      const allForms = await loadAllForms();
      console.log(`Loaded ${allForms.length} forms\n`);

      const formsWithoutSentences = await findFormsWithoutSentences(allForms);
      console.log(`Found ${formsWithoutSentences.length} forms without sentences\n`);

      const formsWithInvalidSentences = await findFormsWithInvalidSentences(allForms);
      console.log(`Found ${formsWithInvalidSentences.length} forms with invalid sentences\n`);

      // Combine both lists
      const allFormsNeedingGeneration = [...formsWithoutSentences, ...formsWithInvalidSentences];

      // Remove duplicates
      const uniqueFormsMap = new Map<string, FormWithLemma>();
      for (const form of allFormsNeedingGeneration) {
        const key = `${form.lemma}:${form.tense}`;
        if (!uniqueFormsMap.has(key)) {
          uniqueFormsMap.set(key, form);
        }
      }
      const allFormsNeedingSentences = Array.from(uniqueFormsMap.values());

      console.log(`Total forms needing generation: ${allFormsNeedingSentences.length}\n`);

      // Take just the first few for testing
      const testForms = allFormsNeedingSentences.slice(0, testLimit);
      console.log(`Testing with ${testForms.length} forms...\n`);

      const generated = await generateWithRetry(() => generateSentenceBatch(testForms, llmClient));

      console.log(`\nGenerated ${generated.length} sentences:\n`);

      let savedCount = 0;
      let validationFailures = 0;

      for (const sentence of generated) {
        console.log(`  ${sentence.lemma} (${sentence.tense}, ${sentence.cefrLevel}):`);
        console.log(`    Form: ${sentence.form}`);
        console.log(`    Sentence: ${sentence.sentence}`);

        try {
          // Save the sentence with validation
          await createAndSaveSentence(sentence);
          savedCount++;
          console.log(`    ✓ Saved successfully\n`);
        } catch (error) {
          if (error instanceof ValidationError) {
            validationFailures++;
            console.log(`    ⚠️  Validation failed: ${error.message}\n`);
          } else {
            console.log(
              `    ❌ Error: ${error instanceof Error ? error.message : String(error)}\n`,
            );
          }
        }
      }

      if (validationFailures > 0) {
        console.log(
          `✅ Test complete: ${savedCount}/${generated.length} sentences saved (${validationFailures} validation failures)\n`,
        );
      } else {
        console.log(`✅ Test complete: ${savedCount} sentences generated and saved\n`);
      }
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
