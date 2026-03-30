#!/usr/bin/env node
/**
 * convert-vocab-jsonl.ts
 *
 * Converts Data/vocabulary.jsonl to Data/vocabulary.json format
 * expected by the iOS app (VocabCardLoader.swift).
 *
 * Transformations:
 * 1. Parse each line of JSONL
 * 2. Extract article and baseWord from `word` (e.g., "o povô" → article="o", baseWord="povô")
 * 3. Infer gender from article (o/os/um = masculine, a/as/uma = feminine)
 * 4. Map `translation` → `english`, `cefr` → `cefrLevel`
 * 5. Generate unique `id` from baseWord (e.g., "povô-001")
 * 6. Use the first meaning's CEFR as the card's overall cefrLevel
 * 7. Wrap in VocabDataV1 structure with version, metadata, cards
 *
 * Usage:
 *   cd scripts && node convert-vocab-jsonl.ts
 */

import { readFileSync, writeFileSync, existsSync } from "node:fs";
import { join } from "node:path";

// =============================================================================
// Types (matching VocabCardLoader.swift)
// =============================================================================

interface VocabMeaningDTO {
  english: string;
  cefrLevel: string;
  context?: string;
  examples?: string[];
}

interface VocabCardDTO {
  id: string;
  baseWord: string;
  gender: string;
  cefrLevel: string;
  meanings: VocabMeaningDTO[];
}

interface Metadata {
  generated: string;
  cardCount: number;
  uniqueWords: number;
}

interface VocabDataV1 {
  version: string;
  metadata: Metadata;
  cards: VocabCardDTO[];
}

// =============================================================================
// Input Types (from JSONL)
// =============================================================================

interface JSONLMeaning {
  translation: string;
  examples: string[];
  cefr: string;
  context?: string;
}

interface JSONLEntry {
  word: string;
  pos: string;
  meanings: JSONLMeaning[];
  gender?: string;
}

// =============================================================================
// Constants
// =============================================================================

const DEFAULT_INPUT_PATH = "../Data/vocabulary.jsonl";
const DEFAULT_OUTPUT_PATH = "../Data/vocabulary.json";
const VERSION = "1.0";

// Portuguese articles
const MASCULINE_ARTICLES = ["o", "os", "um"];
const FEMININE_ARTICLES = ["a", "as", "uma"];
const ALL_ARTICLES = [...MASCULINE_ARTICLES, ...FEMININE_ARTICLES];

// =============================================================================
// Utility Functions
// =============================================================================

/**
 * Extract article and base word from a word string.
 * Examples:
 *   "o povô" → { article: "o", baseWord: "povô" }
 *   "a quadra" → { article: "a", baseWord: "quadra" }
 *   "banco" → { article: undefined, baseWord: "banco" }
 */
function extractArticleAndBase(word: string): { article?: string; baseWord: string } {
  const trimmed = word.trim();
  const parts = trimmed.split(/\s+/);

  if (parts.length >= 2) {
    const potentialArticle = parts[0].toLowerCase();
    if (ALL_ARTICLES.includes(potentialArticle)) {
      return {
        article: potentialArticle,
        baseWord: parts.slice(1).join(" "),
      };
    }
  }

  return { baseWord: trimmed };
}

/**
 * Infer gender from article.
 * Returns "masculine", "feminine", or "unknown".
 */
function inferGenderFromArticle(article?: string): string {
  if (!article) return "unknown";

  const lower = article.toLowerCase();
  if (MASCULINE_ARTICLES.includes(lower)) return "masculine";
  if (FEMININE_ARTICLES.includes(lower)) return "feminine";

  return "unknown";
}

/**
 * Normalize a string for use in an ID.
 * Converts to lowercase, removes accents, replaces spaces with hyphens.
 */
function normalizeForId(str: string): string {
  return str
    .toLowerCase()
    .normalize("NFD")
    .replace(/[\u0300-\u036f]/g, "") // Remove diacritics
    .replace(/[^a-z0-9]/g, "-") // Replace non-alphanumeric with hyphens
    .replace(/-+/g, "-") // Collapse multiple hyphens
    .replace(/^-|-$/g, ""); // Remove leading/trailing hyphens
}

/**
 * Generate a unique ID for a card.
 * Format: baseWord-NNN (e.g., "povo-001")
 */
function generateId(baseWord: string, existingIds: Set<string>): string {
  const base = normalizeForId(baseWord);

  // Find next available suffix
  for (let i = 1; i < 1000; i++) {
    const suffix = i.toString().padStart(3, "0");
    const id = `${base}-${suffix}`;
    if (!existingIds.has(id)) {
      existingIds.add(id);
      return id;
    }
  }

  throw new Error(`Could not generate unique ID for "${baseWord}"`);
}

// =============================================================================
// Conversion Logic
// =============================================================================

/**
 * Convert a JSONL entry to VocabCardDTO.
 */
function convertEntry(entry: JSONLEntry, existingIds: Set<string>): VocabCardDTO {
  const { article, baseWord } = extractArticleAndBase(entry.word);

  // Determine gender: use provided gender, or infer from article
  let gender = entry.gender || inferGenderFromArticle(article);

  // Map meanings (preserving context and examples)
  const meanings: VocabMeaningDTO[] = entry.meanings.map((m) => {
    const meaning: VocabMeaningDTO = {
      english: m.translation,
      cefrLevel: m.cefr,
    };
    if (m.context) {
      meaning.context = m.context;
    }
    if (m.examples && m.examples.length > 0) {
      meaning.examples = m.examples;
    }
    return meaning;
  });

  // Use first meaning's CEFR as overall card level
  const cefrLevel = meanings.length > 0 ? meanings[0].cefrLevel : "A1";

  // Generate unique ID
  const id = generateId(baseWord, existingIds);

  return {
    id,
    baseWord,
    gender,
    cefrLevel,
    meanings,
  };
}

/**
 * Parse JSONL file and convert to VocabDataV1 format.
 */
function convertJsonlToJson(inputPath: string, outputPath: string): void {
  // Read input file
  const fullInputPath = join(process.cwd(), inputPath);
  if (!existsSync(fullInputPath)) {
    throw new Error(`Input file not found: ${fullInputPath}`);
  }

  const content = readFileSync(fullInputPath, "utf-8");
  const lines = content.split("\n").filter((line) => line.trim());

  console.log(`Read ${lines.length} entries from ${inputPath}`);

  // Parse each line
  const existingIds = new Set<string>();
  const cards: VocabCardDTO[] = [];
  let parseErrors = 0;

  for (let i = 0; i < lines.length; i++) {
    try {
      const entry = JSON.parse(lines[i]) as JSONLEntry;
      const card = convertEntry(entry, existingIds);
      cards.push(card);
    } catch (error) {
      console.warn(`Warning: Failed to parse line ${i + 1}: ${error}`);
      parseErrors++;
    }
  }

  // Build output structure
  const output: VocabDataV1 = {
    version: VERSION,
    metadata: {
      generated: new Date().toISOString(),
      cardCount: cards.length,
      uniqueWords: cards.length,
    },
    cards,
  };

  // Write output file
  const fullOutputPath = join(process.cwd(), outputPath);
  writeFileSync(fullOutputPath, JSON.stringify(output, null, 2), "utf-8");

  // Summary
  console.log("\n=== Conversion Complete ===\n");
  console.log(`Input:  ${inputPath}`);
  console.log(`Output: ${outputPath}`);
  console.log(`Cards:  ${cards.length}`);
  if (parseErrors > 0) {
    console.log(`Errors: ${parseErrors}`);
  }

  // Show sample card
  if (cards.length > 0) {
    console.log("\nSample card:");
    console.log(JSON.stringify(cards[0], null, 2));
  }
}

// =============================================================================
// CLI
// =============================================================================

function parseArgs(): { inputPath: string; outputPath: string } {
  const args = process.argv.slice(2);

  let inputPath = DEFAULT_INPUT_PATH;
  let outputPath = DEFAULT_OUTPUT_PATH;

  for (const arg of args) {
    if (arg.startsWith("--input=")) {
      inputPath = arg.slice(8);
    } else if (arg.startsWith("--output=")) {
      outputPath = arg.slice(9);
    } else if (arg === "--help" || arg === "-h") {
      printHelp();
      process.exit(0);
    }
  }

  return { inputPath, outputPath };
}

function printHelp(): void {
  console.log(`
Convert vocabulary JSONL to JSON format for iOS app.

Usage:
  node convert-vocab-jsonl.ts [options]

Options:
  --input=PATH   Input JSONL file (default: ${DEFAULT_INPUT_PATH})
  --output=PATH  Output JSON file (default: ${DEFAULT_OUTPUT_PATH})
  --help, -h     Show this help message

Examples:
  # Convert with defaults
  node convert-vocab-jsonl.ts

  # Custom input/output paths
  node convert-vocab-jsonl.ts --input=../Data/custom.jsonl --output=../Data/custom.json
`);
}

// =============================================================================
// Entry Point
// =============================================================================

const { inputPath, outputPath } = parseArgs();

try {
  convertJsonlToJson(inputPath, outputPath);
} catch (error) {
  console.error("Conversion error:", error);
  process.exit(1);
}
