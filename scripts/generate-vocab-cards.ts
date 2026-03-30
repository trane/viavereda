// scripts/generate-vocab-cards.ts
//
// Generate CEFR-tiered vocabulary cards from parsed CSV data.
// For each unique CEFR level in a word's meanings, generates a card with all meanings at/below that level.

import { writeFile, mkdir } from "node:fs/promises";
import { resolve, dirname } from "node:path";
import { fileURLToPath } from "node:url";
import { parseVocabCSV } from "./parse-vocab-csv.ts";
import type { VocabEntry, Gender } from "./lib/vocab-types.ts";
import type { CefrLevel } from "./lib/dataset-types.ts";
import { VALID_CEFR } from "./lib/vocab-types.ts";

const __dirname = dirname(fileURLToPath(import.meta.url));
const DEFAULT_VOCAB_CSV = resolve(__dirname, "../data/source/vocab.csv");
const OUTPUT_PATH = resolve(__dirname, "../data/vocab-data.json");

// ============================================================================
// Types
// ============================================================================

/**
 * A meaning with its CEFR level - matches Swift VocabMeaning.
 */
export interface VocabMeaning {
  english: string;
  cefrLevel: CefrLevel;
}

/**
 * A tiered vocabulary card - matches Swift VocabCard.
 * Each card represents a word at a specific CEFR level with all meanings at or below that level.
 */
export interface TieredVocabCard {
  id: string;
  baseWord: string;
  gender: "masculine" | "feminine";
  cefrLevel: CefrLevel;
  meanings: VocabMeaning[];
}

/**
 * Output format for vocab-data.json
 */
export interface VocabDataOutput {
  version: string;
  metadata: {
    generated: string;
    cardCount: number;
    uniqueWords: number;
  };
  cards: TieredVocabCard[];
}

/**
 * Result from generating tiered cards
 */
export interface GenerationResult {
  cards: TieredVocabCard[];
  errors: string[];
  warnings: string[];
  stats: {
    inputEntries: number;
    uniqueWordGenderPairs: number;
    tieredCardsGenerated: number;
    duplicatesSkipped: number;
  };
}

// ============================================================================
// CEFR Level Utilities
// ============================================================================

/** CEFR level ordering for comparison */
const CEFR_ORDER: Record<CefrLevel, number> = {
  A1: 0,
  A2: 1,
  B1: 2,
  B2: 3,
  C1: 4,
  C2: 5,
};

/**
 * Returns true if `level` is at or below `maxLevel` in CEFR ordering.
 */
export function isAtOrBelowLevel(level: CefrLevel, maxLevel: CefrLevel): boolean {
  return CEFR_ORDER[level] <= CEFR_ORDER[maxLevel];
}

/**
 * Gets all CEFR levels at or below the given level.
 */
export function getLevelsAtOrBelow(maxLevel: CefrLevel): CefrLevel[] {
  return VALID_CEFR.filter((level) => isAtOrBelowLevel(level, maxLevel));
}

// ============================================================================
// Validation
// ============================================================================

/**
 * Validates a single tiered card.
 */
export function validateCard(card: TieredVocabCard): string[] {
  const errors: string[] = [];

  // Non-empty baseWord
  if (!card.baseWord || card.baseWord.trim() === "") {
    errors.push(`Card ${card.id}: empty baseWord`);
  }

  // Non-empty meanings
  if (!card.meanings || card.meanings.length === 0) {
    errors.push(`Card ${card.id}: no meanings`);
  }

  // All meanings have non-empty english
  for (const meaning of card.meanings) {
    if (!meaning.english || meaning.english.trim() === "") {
      errors.push(`Card ${card.id}: empty english in meaning`);
    }
  }

  // Valid gender
  if (card.gender !== "masculine" && card.gender !== "feminine") {
    errors.push(`Card ${card.id}: invalid gender "${card.gender}"`);
  }

  // Valid CEFR level
  if (!VALID_CEFR.includes(card.cefrLevel)) {
    errors.push(`Card ${card.id}: invalid CEFR level "${card.cefrLevel}"`);
  }

  // All meanings should be at or below the card's CEFR level
  for (const meaning of card.meanings) {
    if (!isAtOrBelowLevel(meaning.cefrLevel, card.cefrLevel)) {
      errors.push(
        `Card ${card.id}: meaning "${meaning.english}" has CEFR ${meaning.cefrLevel} which is above card level ${card.cefrLevel}`,
      );
    }
  }

  return errors;
}

// ============================================================================
// Card ID Generation
// ============================================================================

/**
 * Generates a card ID in the format: vocab-{baseWord}-{gender}-{cefrLevel}
 * Gender is abbreviated to "m" or "f".
 */
export function generateCardId(baseWord: string, gender: Gender, cefrLevel: CefrLevel): string {
  const genderAbbrev = gender === "masculine" ? "m" : "f";
  return `vocab-${baseWord.toLowerCase()}-${genderAbbrev}-${cefrLevel}`;
}

// ============================================================================
// Tiered Card Generation
// ============================================================================

/**
 * Groups VocabEntry items by (portuguese, gender) pair.
 * Returns a map of "word-gender" -> entries[].
 */
function groupEntriesByWordGender(entries: VocabEntry[]): Map<string, VocabEntry[]> {
  const groups = new Map<string, VocabEntry[]>();

  for (const entry of entries) {
    const genderAbbrev = entry.gender === "masculine" ? "m" : "f";
    const key = `${entry.portuguese.toLowerCase()}-${genderAbbrev}`;

    const existing = groups.get(key);
    if (existing) {
      existing.push(entry);
    } else {
      groups.set(key, [entry]);
    }
  }

  return groups;
}

/**
 * Gets unique CEFR levels from a list of entries.
 */
function getUniqueCefrLevels(entries: VocabEntry[]): CefrLevel[] {
  const levels = new Set<CefrLevel>();
  for (const entry of entries) {
    levels.add(entry.cefr);
  }
  // Sort by CEFR order
  return Array.from(levels).sort((a, b) => CEFR_ORDER[a] - CEFR_ORDER[b]);
}

/**
 * Generates tiered vocab cards from parsed entries.
 *
 * For each unique (word, gender) pair:
 * - Find all unique CEFR levels in the meanings
 * - For each unique CEFR level, create a card with all meanings at or below that level
 *
 * Example:
 *   "livro" with meanings: "book" (A1), "tome" (A2)
 *   Generates:
 *     - vocab-livro-m-A1: meanings = ["book" (A1)]
 *     - vocab-livro-m-A2: meanings = ["book" (A1), "tome" (A2)]
 */
export function generateTieredCards(entries: VocabEntry[]): GenerationResult {
  const cards: TieredVocabCard[] = [];
  const errors: string[] = [];
  const warnings: string[] = [];
  const seenIds = new Set<string>();
  let duplicatesSkipped = 0;

  // Group entries by (word, gender)
  const groups = groupEntriesByWordGender(entries);

  for (const [_key, groupEntries] of groups) {
    // Get metadata from first entry (word, gender)
    const firstEntry = groupEntries[0];
    const baseWord = firstEntry.portuguese;
    const gender = firstEntry.gender;

    // Get unique CEFR levels in this group
    const uniqueLevels = getUniqueCefrLevels(groupEntries);

    // For each unique level, generate a tiered card
    for (const cardLevel of uniqueLevels) {
      // Collect all meanings at or below this level
      const meaningsAtOrBelow: VocabMeaning[] = [];
      const seenMeanings = new Set<string>();

      for (const entry of groupEntries) {
        if (isAtOrBelowLevel(entry.cefr, cardLevel)) {
          // Avoid duplicate meanings (same english text)
          const meaningKey = `${entry.english.toLowerCase()}-${entry.cefr}`;
          if (!seenMeanings.has(meaningKey)) {
            seenMeanings.add(meaningKey);
            meaningsAtOrBelow.push({
              english: entry.english,
              cefrLevel: entry.cefr,
            });
          }
        }
      }

      // Skip if no meanings (shouldn't happen, but safety check)
      if (meaningsAtOrBelow.length === 0) {
        warnings.push(`No meanings for ${baseWord} (${gender}) at level ${cardLevel}`);
        continue;
      }

      // Sort meanings by CEFR level, then alphabetically
      meaningsAtOrBelow.sort((a, b) => {
        const levelDiff = CEFR_ORDER[a.cefrLevel] - CEFR_ORDER[b.cefrLevel];
        if (levelDiff !== 0) return levelDiff;
        return a.english.localeCompare(b.english);
      });

      // Generate card ID
      const cardId = generateCardId(baseWord, gender, cardLevel);

      // Check for duplicate IDs
      if (seenIds.has(cardId)) {
        duplicatesSkipped++;
        warnings.push(`Duplicate card ID skipped: ${cardId}`);
        continue;
      }
      seenIds.add(cardId);

      // Create card
      const card: TieredVocabCard = {
        id: cardId,
        baseWord,
        gender,
        cefrLevel: cardLevel,
        meanings: meaningsAtOrBelow,
      };

      // Validate card
      const validationErrors = validateCard(card);
      if (validationErrors.length > 0) {
        errors.push(...validationErrors);
        continue;
      }

      cards.push(card);
    }
  }

  // Sort cards by baseWord, then gender, then CEFR level for deterministic output
  cards.sort((a, b) => {
    const wordCmp = a.baseWord.localeCompare(b.baseWord);
    if (wordCmp !== 0) return wordCmp;
    const genderCmp = a.gender.localeCompare(b.gender);
    if (genderCmp !== 0) return genderCmp;
    return CEFR_ORDER[a.cefrLevel] - CEFR_ORDER[b.cefrLevel];
  });

  return {
    cards,
    errors,
    warnings,
    stats: {
      inputEntries: entries.length,
      uniqueWordGenderPairs: groups.size,
      tieredCardsGenerated: cards.length,
      duplicatesSkipped,
    },
  };
}

// ============================================================================
// Main Export Function
// ============================================================================

/**
 * Parses vocabulary CSV and generates tiered cards to vocab-data.json.
 */
export async function generateVocabCards(
  csvPath: string = DEFAULT_VOCAB_CSV,
  outputPath: string = OUTPUT_PATH,
): Promise<GenerationResult> {
  // Parse CSV
  const parseResult = parseVocabCSV(csvPath);

  // Check for parse errors
  if (parseResult.errors.length > 0) {
    return {
      cards: [],
      errors: parseResult.errors,
      warnings: parseResult.warnings,
      stats: {
        inputEntries: 0,
        uniqueWordGenderPairs: 0,
        tieredCardsGenerated: 0,
        duplicatesSkipped: 0,
      },
    };
  }

  // Generate tiered cards
  const genResult = generateTieredCards(parseResult.entries);

  // If no errors, write to output file
  if (genResult.errors.length === 0 && genResult.cards.length > 0) {
    const output: VocabDataOutput = {
      version: "1.0",
      metadata: {
        generated: new Date().toISOString(),
        cardCount: genResult.cards.length,
        uniqueWords: genResult.stats.uniqueWordGenderPairs,
      },
      cards: genResult.cards,
    };

    // Ensure output directory exists
    await mkdir(dirname(outputPath), { recursive: true });

    // Write output
    await writeFile(outputPath, JSON.stringify(output, null, 2));
  }

  return genResult;
}

// ============================================================================
// CLI Execution
// ============================================================================

if (import.meta.url === `file://${process.argv[1]}`) {
  console.log("Generating CEFR-tiered vocabulary cards...\n");

  const csvPath = process.argv[2] || DEFAULT_VOCAB_CSV;
  console.log(`Input: ${csvPath}`);
  console.log(`Output: ${OUTPUT_PATH}\n`);

  const result = await generateVocabCards(csvPath);

  if (result.errors.length > 0) {
    console.error("Errors:");
    for (const error of result.errors) {
      console.error(`  - ${error}`);
    }
    console.log();
    process.exit(1);
  }

  if (result.warnings.length > 0) {
    console.log("Warnings:");
    for (const warning of result.warnings.slice(0, 10)) {
      console.log(`  - ${warning}`);
    }
    if (result.warnings.length > 10) {
      console.log(`  ... and ${result.warnings.length - 10} more`);
    }
    console.log();
  }

  console.log("Stats:");
  console.log(`  Input entries: ${result.stats.inputEntries}`);
  console.log(`  Unique (word, gender) pairs: ${result.stats.uniqueWordGenderPairs}`);
  console.log(`  Tiered cards generated: ${result.stats.tieredCardsGenerated}`);
  console.log(`  Duplicates skipped: ${result.stats.duplicatesSkipped}`);

  if (result.cards.length > 0) {
    console.log("\nSample cards:");
    for (const card of result.cards.slice(0, 5)) {
      const meanings = card.meanings.map((m) => `${m.english} (${m.cefrLevel})`).join("; ");
      console.log(`  ${card.id}: ${card.baseWord} (${card.gender}) - [${meanings}]`);
    }
  }

  console.log(`\nOutput written to: ${OUTPUT_PATH}`);
  process.exit(0);
}
