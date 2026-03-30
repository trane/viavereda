/**
 * vocabulary-types.ts
 *
 * TypeScript interfaces for the vocabulary pipeline.
 * These types complement the existing llm-enrichment.ts types
 * and define input/pipeline-specific structures.
 */

import type { CefrLevel } from "./dataset-types.ts";
import type {
  EnrichedVocabEntry,
  EnrichedMeaning,
  PartOfSpeech,
  Gender,
} from "./llm-enrichment.ts";

// Re-export types from llm-enrichment for convenience
export type { EnrichedVocabEntry, EnrichedMeaning, PartOfSpeech, Gender };
export type { CefrLevel };

// =============================================================================
// Input Format (CSV)
// =============================================================================

/**
 * Raw input from CSV file.
 * Only `word` is required; all other fields are optional hints.
 */
export interface VocabularyInputRow {
  word: string;
  translation?: string;
  context?: string;
  example?: string;
  cefr?: CefrLevel;
  pos?: PartOfSpeech;
}

// =============================================================================
// Pipeline State
// =============================================================================

/**
 * Tracks the state of a word as it moves through the pipeline.
 */
export interface PipelineWord {
  input: VocabularyInputRow;
  dictionaryFound: boolean;
  normalizedForm?: string;
  enrichedEntry?: EnrichedVocabEntry;
  errors: string[];
  warnings: string[];
  status: "pending" | "dictionary_lookup" | "enrichment" | "validated" | "failed";
}

/**
 * Pipeline statistics for reporting.
 */
export interface PipelineStats {
  totalWords: number;
  dictionaryHits: number;
  dictionaryMisses: number;
  llmCurationCalls: number;
  llmGenerationCalls: number;
  validationErrors: number;
  warnings: number;
  processingTimeMs: number;
}

/**
 * Pipeline configuration options.
 */
export interface PipelineConfig {
  inputPaths: string[];
  outputPath: string;
  dryRun: boolean;
  resumeFrom?: string; // Word to resume from (for incremental processing)
  maxWords?: number; // Limit processing (for testing)
  provider: "anthropic" | "local";
  batchSize: number;
  delayBetweenBatches: number;
  force?: boolean; // Force regeneration of all entries (ignore existing output)
}

// =============================================================================
// Output Format (vocabulary.json)
// =============================================================================

/**
 * A complete vocabulary entry in the final output format.
 * This matches the iOS app's expected format.
 * Same as EnrichedVocabEntry - aliased for clarity.
 */
export type VocabularyEntry = EnrichedVocabEntry;

/**
 * A single meaning in the final output format.
 * Same as EnrichedMeaning - aliased for clarity.
 */
export type VocabularyMeaning = EnrichedMeaning;

// =============================================================================
// Validation
// =============================================================================

/**
 * Validation result for a single entry.
 */
export interface EntryValidationResult {
  valid: boolean;
  errors: string[];
  warnings: string[];
}

/**
 * Validates that a VocabularyEntry has all required fields.
 */
export function validateEntry(entry: VocabularyEntry): EntryValidationResult {
  const errors: string[] = [];
  const warnings: string[] = [];

  // Required fields
  if (!entry.word || entry.word.trim() === "") {
    errors.push("Missing required field: word");
  }

  if (!entry.pos) {
    errors.push("Missing required field: pos");
  }

  if (!entry.meanings || entry.meanings.length === 0) {
    errors.push("Entry must have at least one meaning");
  }

  // Validate each meaning
  if (entry.meanings) {
    for (let i = 0; i < entry.meanings.length; i++) {
      const meaning = entry.meanings[i];

      if (!meaning.translation || meaning.translation.trim() === "") {
        errors.push(`Meaning ${i + 1}: missing translation`);
      }

      if (!meaning.examples || !Array.isArray(meaning.examples) || meaning.examples.length === 0) {
        errors.push(`Meaning ${i + 1}: missing examples array`);
      } else if (meaning.examples.every((ex) => !ex || ex.trim() === "")) {
        errors.push(`Meaning ${i + 1}: no valid examples`);
      }

      if (!meaning.cefr) {
        errors.push(`Meaning ${i + 1}: missing CEFR level`);
      } else if (!["A1", "A2", "B1", "B2", "C1", "C2"].includes(meaning.cefr)) {
        errors.push(`Meaning ${i + 1}: invalid CEFR level: ${meaning.cefr}`);
      }
    }

    // Warning: more than 5 meanings
    if (entry.meanings.length > 5) {
      warnings.push(`Entry has ${entry.meanings.length} meanings (max recommended: 5)`);
    }
  }

  // Gender validation for nouns
  if (entry.pos === "noun" && !entry.gender) {
    // Check if word has article
    const wordLower = entry.word.toLowerCase();
    if (wordLower.startsWith("o ") || wordLower.startsWith("a ")) {
      // Article present, should have gender
      warnings.push("Noun has article but no gender field");
    }
  }

  return {
    valid: errors.length === 0,
    errors,
    warnings,
  };
}

// =============================================================================
// Utility Functions
// =============================================================================

/**
 * Extracts the article from a word if present.
 * Returns [article, baseWord] or [undefined, word] if no article.
 */
export function extractArticle(word: string): [string | undefined, string] {
  const lower = word.toLowerCase().trim();

  if (lower.startsWith("o ")) {
    return ["o", word.slice(2).trim()];
  }
  if (lower.startsWith("a ")) {
    return ["a", word.slice(2).trim()];
  }
  if (lower.startsWith("os ")) {
    return ["os", word.slice(3).trim()];
  }
  if (lower.startsWith("as ")) {
    return ["as", word.slice(3).trim()];
  }
  if (lower.startsWith("um ")) {
    return ["um", word.slice(3).trim()];
  }
  if (lower.startsWith("uma ")) {
    return ["uma", word.slice(4).trim()];
  }

  return [undefined, word.trim()];
}

/**
 * Infers gender from article.
 */
export function inferGenderFromArticle(article: string | undefined): Gender | undefined {
  if (!article) return undefined;

  const lower = article.toLowerCase();
  if (lower === "o" || lower === "os" || lower === "um") {
    return "masculine";
  }
  if (lower === "a" || lower === "as" || lower === "uma") {
    return "feminine";
  }

  return undefined;
}

/**
 * Checks if a word is likely a multi-word phrase.
 */
export function isMultiWordPhrase(word: string): boolean {
  const [, baseWord] = extractArticle(word);
  return baseWord.includes(" ");
}

/**
 * Get the base word for dictionary lookup (without article).
 */
export function getBaseWordForLookup(word: string): string {
  const [, baseWord] = extractArticle(word);
  return baseWord;
}
