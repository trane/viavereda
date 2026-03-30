/**
 * llm-enrichment.ts
 *
 * Production module for LLM-based vocabulary enrichment.
 *
 * ## Design Decisions
 *
 * ### Why Few-Shot Examples (with Field Constraints)?
 *
 * We tested three prompt strategies in scripts/llm-enrichment-spike.ts:
 *
 * 1. **Structured Schema** - Explicit JSON schema with detailed rules
 *    - Pro: Clear about required fields
 *    - Con: LLM sometimes missed nuances in meaning prioritization
 *
 * 2. **Few-Shot Examples** - Concrete input/output examples
 *    - Pro: Most consistent output format, correct meaning prioritization
 *    - Pro: LLM extrapolates patterns well from examples
 *    - Con: None significant
 *
 * 3. **Native Speaker Role** - Prompts entirely in Portuguese
 *    - Pro: Natural-sounding examples
 *    - Con: Mixed Portuguese/English in field values (e.g., "substantivo" instead of "noun")
 *    - Con: Inconsistent CEFR assignment
 *
 * **Winner: Few-Shot + Field Constraints Hybrid**
 *
 * We use few-shot examples for format/prioritization learning, but add explicit
 * field constraints to ensure consistent enum values (pos in English, gender as
 * "masculine"/"feminine", valid CEFR levels). This hybrid gets the best of both:
 * - Format consistency from examples
 * - Correct meaning ordering from demonstrated prioritization
 * - Enum compliance from explicit constraints
 *
 * ### CEFR Level Assignment Rationale
 *
 * CEFR levels are assigned based on meaning frequency/usefulness:
 * - **A1**: Everyday/essential meanings (bank=financial institution, bench=sitting)
 * - **A2**: Common but slightly specialized (school of fish, court for sports)
 * - **B1**: Specialized domains (technical terms, regional expressions)
 * - **B2+**: Rare, literary, or highly technical meanings
 *
 * ### Meaning Ordering
 *
 * Meanings are ordered by frequency/usefulness, most common first:
 * 1. Most frequently encountered meaning in daily Brazilian Portuguese
 * 2. Second most common meaning
 * ...up to 5 total meanings max
 *
 * This ordering is pedagogically important: learners should encounter the most
 * useful meaning first.
 *
 * ### Brazilian Portuguese Focus
 *
 * The prompts explicitly prioritize Brazilian Portuguese (BR-PT) over European
 * Portuguese (PT-PT). This is important because:
 * - Our target learners are learning Brazilian Portuguese
 * - Usage frequency differs significantly between variants
 * - Examples should reflect Brazilian speech patterns
 */

import { LLMClient, type LLMConfig } from "./llm-client.ts";
import type { LookupResult } from "./dictionary-lookup.ts";
import type { CefrLevel } from "./dataset-types.ts";

// =============================================================================
// Types
// =============================================================================

/**
 * Part of speech values (English enum for consistency)
 */
export type PartOfSpeech =
  | "noun"
  | "verb"
  | "adjective"
  | "adverb"
  | "preposition"
  | "conjunction"
  | "interjection"
  | "phrase"
  | "pronoun"
  | "article"
  | "numeral";

/**
 * Gender values (English for consistency)
 */
export type Gender = "masculine" | "feminine";

/**
 * A single meaning within a vocabulary entry
 */
export interface EnrichedMeaning {
  /** English translation of this meaning */
  translation: string;
  /** Optional domain/register context (e.g., "sports", "informal", "finance") */
  context?: string;
  /** Natural Brazilian Portuguese example sentences (1-3 per meaning) */
  examples: string[];
  /** CEFR level for this specific meaning */
  cefr: CefrLevel;
}

/**
 * Complete enriched vocabulary entry
 */
export interface EnrichedVocabEntry {
  /** Word with article for nouns (e.g., "o banco", "a quadra") */
  word: string;
  /** Part of speech (English enum) */
  pos: PartOfSpeech;
  /** Gender for nouns only */
  gender?: Gender;
  /** Up to 5 meanings, ordered by frequency (most common first) */
  meanings: EnrichedMeaning[];
}

/**
 * Validation result for an enriched entry
 */
export interface ValidationResult {
  valid: boolean;
  errors: string[];
  warnings: string[];
  normalizedEntry?: EnrichedVocabEntry;
}

// =============================================================================
// Constants
// =============================================================================

/** Valid part of speech values */
const VALID_POS: Set<string> = new Set([
  "noun",
  "verb",
  "adjective",
  "adverb",
  "preposition",
  "conjunction",
  "interjection",
  "phrase",
  "pronoun",
  "article",
  "numeral",
]);

/** Valid CEFR levels */
const VALID_CEFR: Set<string> = new Set(["A1", "A2", "B1", "B2", "C1", "C2"]);

/** Valid gender values */
const VALID_GENDER: Set<string> = new Set(["masculine", "feminine"]);

/**
 * Mapping from Portuguese POS terms to English
 * Used in post-processing to normalize field values
 */
const POS_NORMALIZATION: Record<string, PartOfSpeech> = {
  // Portuguese terms
  substantivo: "noun",
  verbo: "verb",
  adjetivo: "adjective",
  advérbio: "adverb",
  adverbio: "adverb",
  preposição: "preposition",
  preposicao: "preposition",
  conjunção: "conjunction",
  conjuncao: "conjunction",
  interjeição: "interjection",
  interjeicao: "interjection",
  frase: "phrase",
  expressão: "phrase",
  expressao: "phrase",
  pronome: "pronoun",
  artigo: "article",
  numeral: "numeral",
  // Common abbreviations
  n: "noun",
  v: "verb",
  adj: "adjective",
  adv: "adverb",
  prep: "preposition",
  conj: "conjunction",
  interj: "interjection",
  pron: "pronoun",
  // Already English (pass through)
  noun: "noun",
  verb: "verb",
  adjective: "adjective",
  adverb: "adverb",
  preposition: "preposition",
  conjunction: "conjunction",
  interjection: "interjection",
  phrase: "phrase",
  pronoun: "pronoun",
  article: "article",
};

/**
 * Mapping from Portuguese gender terms to English
 */
const GENDER_NORMALIZATION: Record<string, Gender> = {
  // Portuguese terms
  masculino: "masculine",
  feminino: "feminine",
  masc: "masculine",
  fem: "feminine",
  m: "masculine",
  f: "feminine",
  // Already English
  masculine: "masculine",
  feminine: "feminine",
};

// =============================================================================
// Prompt Building
// =============================================================================

/**
 * Format dictionary entries for inclusion in prompts
 */
function formatDictionaryEntries(result: LookupResult): string {
  if (!result.found || result.entries.length === 0) {
    return "(No dictionary entries found)";
  }

  const lines: string[] = [];
  for (const entry of result.entries) {
    lines.push(`Entry: ${entry.word}`);
    if (entry.pronunciation) {
      lines.push(`  Pronunciation: ${entry.pronunciation}`);
    }
    for (let i = 0; i < entry.meanings.length; i++) {
      const meaning = entry.meanings[i];
      lines.push(`  Meaning ${i + 1}:`);
      if (meaning.partOfSpeech) {
        lines.push(`    Part of Speech: ${meaning.partOfSpeech}`);
      }
      if (meaning.context) {
        lines.push(`    Context: ${meaning.context}`);
      }
      if (meaning.translations.length > 0) {
        lines.push(`    Translations: ${meaning.translations.join(", ")}`);
      }
      if (meaning.examples.length > 0) {
        for (const ex of meaning.examples) {
          lines.push(`    Example: ${ex.portuguese}${ex.english ? ` -> ${ex.english}` : ""}`);
        }
      }
    }
    lines.push("");
  }
  return lines.join("\n");
}

/**
 * Build the curation prompt (for words WITH dictionary data)
 *
 * Uses few-shot examples to demonstrate:
 * - Correct output format
 * - Meaning prioritization by frequency
 * - Natural Brazilian Portuguese examples
 *
 * Plus explicit field constraints to ensure enum consistency.
 */
export function buildCurationPrompt(
  word: string,
  dictionaryData: LookupResult,
): { prompt: string; systemPrompt: string } {
  const dictEntries = formatDictionaryEntries(dictionaryData);

  // Few-shot example shows exact expected format and prioritization logic
  const prompt = `Curate the vocabulary entry for "${word}" based on this dictionary data.

DICTIONARY DATA:
${dictEntries}

EXAMPLE INPUT (for "banco"):
Dictionary shows: bank (financial), bench, school of fish, sand bank, workbench...

EXAMPLE OUTPUT:
{
  "word": "o banco",
  "pos": "noun",
  "gender": "masculine",
  "meanings": [
    {
      "translation": "bank",
      "context": "finance",
      "examples": ["Preciso ir ao banco depositar o cheque.", "O banco abre às nove da manhã."],
      "cefr": "A1"
    },
    {
      "translation": "bench",
      "examples": ["Sentamos no banco da praça para descansar."],
      "cefr": "A2"
    },
    {
      "translation": "school (of fish)",
      "context": "fishing",
      "examples": ["O pescador encontrou um grande banco de sardinhas."],
      "cefr": "B1"
    }
  ]
}

FIELD VALUE CONSTRAINTS (must follow exactly):
- "pos" must be one of: noun, verb, adjective, adverb, preposition, conjunction, interjection, phrase, pronoun, article, numeral
- "gender" must be one of: masculine, feminine (only include for nouns)
- "cefr" must be one of: A1, A2, B1, B2, C1, C2

RULES:
- Select TOP 5 most common meanings in Brazilian Portuguese (not European)
- Order meanings by frequency (most common first)
- ONE meaning entry per unique translation (with 1-3 examples in the "examples" array)
- A1/A2 for everyday meanings, B1+ for specialized
- Include article (o/a) in word field for nouns
- Examples must be natural Brazilian Portuguese

Now curate "${word}". Return ONLY valid JSON.`;

  const systemPrompt = `You are a Brazilian Portuguese vocabulary curator. Select the most common/useful meanings and create natural example sentences. Always use English for field values (pos, gender). Output only valid JSON.`;

  return { prompt, systemPrompt };
}

/**
 * Hints that can be provided from the CSV input to guide vocabulary generation
 */
export interface GenerationHints {
  /** Known translation for the word (e.g., "center / big man") */
  translation?: string;
  /** Domain or context (e.g., "basketball") */
  context?: string;
  /** Example sentence showing usage */
  example?: string;
}

/**
 * Build the generation prompt (for words NOT in dictionary)
 *
 * Uses the "authoritative" prompt strategy when hints are provided:
 * - States the meaning as FACT, not as a hint
 * - Asks for examples of THAT meaning, not new meanings
 * - Explicitly says "Do NOT invent other meanings"
 *
 * Falls back to few-shot examples when no hints are provided.
 */
export function buildGenerationPrompt(
  word: string,
  hints?: GenerationHints,
): { prompt: string; systemPrompt: string } {
  // If we have authoritative hints (translation or context), use the authoritative strategy
  if (hints?.translation || hints?.context) {
    return buildAuthoritativePrompt(word, hints);
  }

  // Otherwise, use the standard few-shot generation prompt
  return buildStandardGenerationPrompt(word);
}

/**
 * Build the authoritative prompt (when hints are provided)
 *
 * This strategy states the meaning as fact, which prevents the LLM from
 * inventing alternative meanings. Key insight from spike-context-prompt.ts.
 */
function buildAuthoritativePrompt(
  word: string,
  hints: GenerationHints,
): { prompt: string; systemPrompt: string } {
  // Build context description
  let meaningDescription: string;
  if (hints.translation && hints.context) {
    meaningDescription = `This word means "${hints.translation}" in the context of ${hints.context}.`;
  } else if (hints.translation) {
    meaningDescription = `This word means "${hints.translation}".`;
  } else if (hints.context) {
    meaningDescription = `This word is used in the context of ${hints.context}.`;
  } else {
    meaningDescription = `Generate meanings based on common Brazilian Portuguese usage.`;
  }

  const exampleHint = hints.example ? `\nProvided example: "${hints.example}"` : "";

  const prompt = `Generate a vocabulary entry for the Brazilian Portuguese word "${word}".

GIVEN MEANING:
${meaningDescription}${exampleHint}

YOUR TASK:
Generate a vocabulary entry with natural example sentences that demonstrate THIS SPECIFIC MEANING.
Do NOT invent other meanings. Use the provided translation and context.

OUTPUT FORMAT:
{
  "word": "o/a ${word.toLowerCase()}",
  "pos": "noun",
  "gender": "masculine" or "feminine",
  "meanings": [
    {
      "translation": "${hints.translation || "[the given translation]"}",
      "context": "${hints.context || "[the given context if any]"}",
      "examples": ["[Natural Brazilian Portuguese sentence 1]", "[Natural Brazilian Portuguese sentence 2]"],
      "cefr": "B1"
    }
  ]
}

FIELD VALUE CONSTRAINTS:
- "pos" must be one of: noun, verb, adjective, adverb, preposition, conjunction, interjection, phrase, pronoun, article, numeral
- "gender" must be one of: masculine, feminine (only include for nouns)
- "cefr" must be one of: A1, A2, B1, B2, C1, C2

RULES:
- Use ONLY the translation provided: "${hints.translation || ""}"
- Use ONLY the context provided: "${hints.context || ""}"
- Generate 1-3 natural example sentences as an array in "examples"
- ONE meaning entry per unique translation (with multiple examples in the array)
- Examples must be natural Brazilian Portuguese
- B1 level for specialized/domain terms like sports vocabulary

Return ONLY valid JSON.`;

  const systemPrompt = `You are a Brazilian Portuguese vocabulary assistant. Your job is to generate example sentences for given word meanings. DO NOT invent or change the meaning - use exactly what is provided. Always use English for field values (pos, gender). Output only valid JSON.`;

  return { prompt, systemPrompt };
}

/**
 * Build the standard generation prompt (when no hints are provided)
 *
 * Uses few-shot examples with different word types to show:
 * - Compound nouns (pula-pula)
 * - Multi-word phrases (futebol de areia)
 * - Correct gender/article handling
 */
function buildStandardGenerationPrompt(word: string): { prompt: string; systemPrompt: string } {
  const prompt = `Generate a vocabulary entry for "${word}".

EXAMPLE OUTPUT (for "pula-pula"):
{
  "word": "o pula-pula",
  "pos": "noun",
  "gender": "masculine",
  "meanings": [
    {
      "translation": "trampoline",
      "context": "playground",
      "examples": ["As crianças adoram brincar no pula-pula da festa.", "O pula-pula é muito popular nas festas de aniversário."],
      "cefr": "A2"
    }
  ]
}

EXAMPLE OUTPUT (for "futebol de areia"):
{
  "word": "o futebol de areia",
  "pos": "noun",
  "gender": "masculine",
  "meanings": [
    {
      "translation": "beach soccer",
      "context": "sports",
      "examples": ["O Brasil é campeão mundial de futebol de areia."],
      "cefr": "A2"
    }
  ]
}

FIELD VALUE CONSTRAINTS (must follow exactly):
- "pos" must be one of: noun, verb, adjective, adverb, preposition, conjunction, interjection, phrase, pronoun, article, numeral
- "gender" must be one of: masculine, feminine (only include for nouns)
- "cefr" must be one of: A1, A2, B1, B2, C1, C2

RULES:
- Generate 1-5 meanings, ordered by frequency (most common first)
- ONE meaning entry per unique translation (with 1-3 examples in the "examples" array)
- Focus on BRAZILIAN Portuguese usage (not European)
- A1/A2 for everyday meanings, B1+ for specialized
- Include article (o/a) in word field for nouns
- Examples must be natural Brazilian Portuguese

Now generate for "${word}". Return ONLY valid JSON.`;

  const systemPrompt = `You are a Brazilian Portuguese vocabulary expert. Generate accurate entries with natural examples. Always use English for field values (pos, gender). Output only valid JSON.`;

  return { prompt, systemPrompt };
}

// =============================================================================
// Post-Processing and Validation
// =============================================================================

/**
 * Normalize a part of speech value to English enum
 */
export function normalizePos(pos: string): PartOfSpeech | null {
  const normalized = pos.toLowerCase().trim();
  return POS_NORMALIZATION[normalized] || null;
}

/**
 * Normalize a gender value to English enum
 */
export function normalizeGender(gender: string): Gender | null {
  const normalized = gender.toLowerCase().trim();
  return GENDER_NORMALIZATION[normalized] || null;
}

/**
 * Normalize a CEFR level
 */
export function normalizeCefr(cefr: string): CefrLevel | null {
  const normalized = cefr.toUpperCase().trim();
  return VALID_CEFR.has(normalized) ? (normalized as CefrLevel) : null;
}

/**
 * Validate and normalize an enriched vocabulary entry
 *
 * Performs:
 * - Field presence validation
 * - Enum value normalization (pos, gender, cefr)
 * - Meaning count validation (1-5)
 * - Example presence validation
 */
export function validateAndNormalize(entry: unknown): ValidationResult {
  const errors: string[] = [];
  const warnings: string[] = [];

  // Type guard
  if (!entry || typeof entry !== "object") {
    return { valid: false, errors: ["Entry must be an object"], warnings };
  }

  const raw = entry as Record<string, unknown>;

  // Required fields
  if (typeof raw.word !== "string" || raw.word.trim().length === 0) {
    errors.push("Missing or invalid 'word' field");
  }

  if (typeof raw.pos !== "string") {
    errors.push("Missing or invalid 'pos' field");
  }

  if (!Array.isArray(raw.meanings) || raw.meanings.length === 0) {
    errors.push("Missing or empty 'meanings' array");
  }

  // Early exit if critical fields missing
  if (errors.length > 0) {
    return { valid: false, errors, warnings };
  }

  // Normalize pos
  const normalizedPos = normalizePos(raw.pos as string);
  if (!normalizedPos) {
    errors.push(
      `Invalid pos value: "${raw.pos}". Must be one of: ${Array.from(VALID_POS).join(", ")}`,
    );
  }

  // Normalize gender (if present)
  let normalizedGender: Gender | undefined;
  if (raw.gender !== undefined && raw.gender !== null) {
    if (typeof raw.gender === "string") {
      normalizedGender = normalizeGender(raw.gender) || undefined;
      if (!normalizedGender) {
        warnings.push(`Invalid gender value: "${raw.gender}". Removing field.`);
      }
    }
  }

  // For nouns, warn if gender is missing
  if (normalizedPos === "noun" && !normalizedGender) {
    warnings.push("Noun entry missing gender field");
  }

  // Validate meanings
  const meanings = raw.meanings as unknown[];
  if (meanings.length > 5) {
    warnings.push(`Entry has ${meanings.length} meanings, truncating to 5`);
  }

  const normalizedMeanings: EnrichedMeaning[] = [];
  for (let i = 0; i < Math.min(meanings.length, 5); i++) {
    const meaning = meanings[i];
    if (!meaning || typeof meaning !== "object") {
      errors.push(`Meaning ${i + 1} is not an object`);
      continue;
    }

    const m = meaning as Record<string, unknown>;

    // Validate translation
    if (typeof m.translation !== "string" || m.translation.trim().length === 0) {
      errors.push(`Meaning ${i + 1} missing translation`);
      continue;
    }

    // Validate examples array
    if (!Array.isArray(m.examples) || m.examples.length === 0) {
      errors.push(`Meaning ${i + 1} missing examples array`);
      continue;
    }
    const validExamples = m.examples.filter(
      (ex: unknown) => typeof ex === "string" && ex.trim().length > 0,
    );
    if (validExamples.length === 0) {
      errors.push(`Meaning ${i + 1} has no valid examples`);
      continue;
    }

    // Normalize CEFR
    let normalizedCefr: CefrLevel = "A2"; // default
    if (typeof m.cefr === "string") {
      const cefr = normalizeCefr(m.cefr);
      if (cefr) {
        normalizedCefr = cefr;
      } else {
        warnings.push(`Meaning ${i + 1} has invalid CEFR "${m.cefr}", defaulting to A2`);
      }
    } else {
      warnings.push(`Meaning ${i + 1} missing CEFR, defaulting to A2`);
    }

    // Build normalized meaning
    const normalizedMeaning: EnrichedMeaning = {
      translation: m.translation.trim(),
      examples: validExamples.map((ex: string) => ex.trim()),
      cefr: normalizedCefr,
    };

    // Optional context
    if (typeof m.context === "string" && m.context.trim().length > 0) {
      normalizedMeaning.context = m.context.trim();
    }

    normalizedMeanings.push(normalizedMeaning);
  }

  if (normalizedMeanings.length === 0) {
    errors.push("No valid meanings after validation");
  }

  // Build normalized entry
  if (errors.length > 0) {
    return { valid: false, errors, warnings };
  }

  const normalizedEntry: EnrichedVocabEntry = {
    word: (raw.word as string).trim(),
    pos: normalizedPos!,
    meanings: normalizedMeanings,
  };

  if (normalizedGender) {
    normalizedEntry.gender = normalizedGender;
  }

  return { valid: true, errors: [], warnings, normalizedEntry };
}

/**
 * Parse LLM response and extract JSON
 * Handles common LLM artifacts like markdown code blocks, <think> tags, etc.
 */
export function parseResponse(content: string): unknown {
  let cleaned = content;

  // Strategy 1: Extract from markdown code block
  const markdownMatch = content.match(/```(?:json)?\s*\n?([\s\S]*?)\n?```/);
  if (markdownMatch) {
    cleaned = markdownMatch[1];
  }

  // Strategy 2: Remove common LLM artifacts
  cleaned = cleaned
    .replace(/<think>[\s\S]*?<\/think>/gi, "") // Remove <think> blocks
    .replace(/^[^{\[]*/, "") // Remove everything before first { or [
    .replace(/[^}\]]*$/, "") // Remove everything after last } or ]
    .trim();

  return JSON.parse(cleaned);
}

// =============================================================================
// Main Functions
// =============================================================================

/**
 * Curate a vocabulary entry for a word WITH dictionary data
 *
 * Use this when you have dictionary lookup results. The LLM will:
 * - Select the top 5 most useful meanings
 * - Order by frequency (most common first)
 * - Create or select appropriate example sentences
 * - Assign CEFR levels based on meaning frequency
 *
 * @param word - The Portuguese word to curate
 * @param dictionaryData - Dictionary lookup results
 * @param llm - LLM client instance
 * @returns Validated and normalized vocabulary entry
 */
export async function curateVocabularyEntry(
  word: string,
  dictionaryData: LookupResult,
  llm: LLMClient,
): Promise<EnrichedVocabEntry> {
  const { prompt, systemPrompt } = buildCurationPrompt(word, dictionaryData);

  const response = await llm.sendMessage(prompt, systemPrompt);
  const parsed = parseResponse(response.content);
  const validation = validateAndNormalize(parsed);

  if (!validation.valid) {
    throw new Error(`Validation failed for "${word}": ${validation.errors.join(", ")}`);
  }

  if (validation.warnings.length > 0) {
    console.warn(`Warnings for "${word}": ${validation.warnings.join(", ")}`);
  }

  return validation.normalizedEntry!;
}

/**
 * Generate a vocabulary entry for a word NOT in the dictionary
 *
 * Use this when dictionary lookup returns no results. The LLM will:
 * - Generate meanings from its knowledge (or use provided hints)
 * - Create natural Brazilian Portuguese examples
 * - Assign appropriate CEFR levels
 *
 * When hints are provided (translation/context), uses the "authoritative"
 * prompt strategy that states the meaning as fact, preventing the LLM from
 * inventing alternative meanings.
 *
 * @param word - The Portuguese word to generate entry for
 * @param llm - LLM client instance
 * @param hints - Optional hints about the word's meaning/domain/example
 * @returns Validated and normalized vocabulary entry
 */
export async function generateVocabularyEntry(
  word: string,
  llm: LLMClient,
  hints?: GenerationHints,
): Promise<EnrichedVocabEntry> {
  const { prompt, systemPrompt } = buildGenerationPrompt(word, hints);

  const response = await llm.sendMessage(prompt, systemPrompt);
  const parsed = parseResponse(response.content);
  const validation = validateAndNormalize(parsed);

  if (!validation.valid) {
    throw new Error(`Validation failed for "${word}": ${validation.errors.join(", ")}`);
  }

  if (validation.warnings.length > 0) {
    console.warn(`Warnings for "${word}": ${validation.warnings.join(", ")}`);
  }

  return validation.normalizedEntry!;
}

// =============================================================================
// Factory
// =============================================================================

/**
 * Create an LLM client with default configuration
 *
 * @param provider - "anthropic" or "local"
 * @returns Configured LLM client
 */
export function createLLMClient(provider: "anthropic" | "local" = "anthropic"): LLMClient {
  const config: LLMConfig =
    provider === "anthropic"
      ? {
          provider: "anthropic",
          anthropicApiKey: process.env.ANTHROPIC_API_KEY,
        }
      : {
          provider: "local",
          localUrl: process.env.LOCAL_LLM_URL || "http://localhost:1234",
        };

  return new LLMClient(config);
}
