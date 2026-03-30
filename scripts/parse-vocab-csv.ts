// scripts/parse-vocab-csv.ts
//
// Vocabulary CSV parser for the Via Vereda pipeline.
// Reads data/source/vocab.csv, validates headers, filters verbs, and groups by (baseWord, gender).

import { readFileSync, existsSync } from "node:fs";
import { resolve, dirname } from "node:path";
import { fileURLToPath } from "node:url";
import { parseCSV, type CSVRow } from "./lib/csv-parser.ts";
import {
  type VocabEntry,
  type VocabCard,
  type Gender,
  type PartOfSpeech,
  REQUIRED_VOCAB_HEADERS,
  GENDER_MAP,
  VALID_POS,
  VALID_CEFR,
} from "./lib/vocab-types.ts";
import type { CefrLevel } from "./lib/dataset-types.ts";

const __dirname = dirname(fileURLToPath(import.meta.url));
const VOCAB_CSV_PATH = resolve(__dirname, "../data/source/vocab.csv");

export interface ParseResult {
  entries: VocabEntry[];
  cards: VocabCard[];
  errors: string[];
  warnings: string[];
  stats: {
    totalRows: number;
    validRows: number;
    skippedVerbs: number;
    skippedInvalid: number;
    uniqueCards: number;
  };
}

/**
 * Validates that all required headers are present in the CSV.
 */
export function validateHeaders(headers: string[]): { valid: boolean; missing: string[] } {
  const normalizedHeaders = headers.map((h) => h.toLowerCase().trim());
  const missing = REQUIRED_VOCAB_HEADERS.filter((h) => !normalizedHeaders.includes(h));
  return { valid: missing.length === 0, missing };
}

/**
 * Parses a single CSV row into a VocabEntry, or returns null if invalid.
 */
export function parseVocabRow(
  row: CSVRow,
  rowIndex: number,
): { entry: VocabEntry | null; error: string | null; warning: string | null } {
  const portuguese = row["portuguese"]?.trim() || "";
  const genderRaw = row["gender"]?.trim().toLowerCase() || "";
  const english = row["english"]?.trim() || "";
  const cefrRaw = row["cefr"]?.trim().toUpperCase() || "";
  const posRaw = row["pos"]?.trim().toLowerCase() || "";

  // Skip rows with empty gender (verbs)
  if (!genderRaw) {
    return {
      entry: null,
      error: null,
      warning: `Row ${rowIndex}: Skipped (empty gender - likely a verb)`,
    };
  }

  // Validate portuguese
  if (!portuguese) {
    return { entry: null, error: `Row ${rowIndex}: Missing portuguese word`, warning: null };
  }

  // Validate gender
  const gender = GENDER_MAP[genderRaw];
  if (!gender) {
    return {
      entry: null,
      error: `Row ${rowIndex}: Invalid gender "${genderRaw}" for "${portuguese}"`,
      warning: null,
    };
  }

  // Validate english
  if (!english) {
    return {
      entry: null,
      error: `Row ${rowIndex}: Missing english translation for "${portuguese}"`,
      warning: null,
    };
  }

  // Validate CEFR
  if (!VALID_CEFR.includes(cefrRaw as CefrLevel)) {
    return {
      entry: null,
      error: `Row ${rowIndex}: Invalid CEFR level "${cefrRaw}" for "${portuguese}"`,
      warning: null,
    };
  }
  const cefr = cefrRaw as CefrLevel;

  // Validate POS
  if (!VALID_POS.includes(posRaw as PartOfSpeech)) {
    return {
      entry: null,
      error: `Row ${rowIndex}: Invalid POS "${posRaw}" for "${portuguese}"`,
      warning: null,
    };
  }
  const pos = posRaw as PartOfSpeech;

  return {
    entry: { portuguese, gender, english, cefr, pos },
    error: null,
    warning: null,
  };
}

/**
 * Groups VocabEntry items by (portuguese, gender) into VocabCard items.
 * Collects all unique English meanings for each card.
 */
export function groupEntriesToCards(entries: VocabEntry[]): VocabCard[] {
  const cardMap = new Map<string, VocabCard>();

  for (const entry of entries) {
    const genderAbbrev = entry.gender === "masculine" ? "m" : "f";
    const id = `${entry.portuguese.toLowerCase()}-${genderAbbrev}`;

    const existing = cardMap.get(id);
    if (existing) {
      // Add meaning if not already present
      if (!existing.meanings.includes(entry.english)) {
        existing.meanings.push(entry.english);
      }
    } else {
      cardMap.set(id, {
        id,
        portuguese: entry.portuguese,
        gender: entry.gender,
        meanings: [entry.english],
        cefr: entry.cefr,
        pos: entry.pos,
      });
    }
  }

  return Array.from(cardMap.values());
}

/**
 * Parses the vocabulary CSV file and returns structured data.
 */
export function parseVocabCSV(csvPath: string = VOCAB_CSV_PATH): ParseResult {
  const errors: string[] = [];
  const warnings: string[] = [];
  const entries: VocabEntry[] = [];
  let skippedVerbs = 0;
  let skippedInvalid = 0;

  // Check if file exists
  if (!existsSync(csvPath)) {
    return {
      entries: [],
      cards: [],
      errors: [`CSV file not found: ${csvPath}`],
      warnings: [],
      stats: { totalRows: 0, validRows: 0, skippedVerbs: 0, skippedInvalid: 0, uniqueCards: 0 },
    };
  }

  // Read and parse CSV
  const content = readFileSync(csvPath, "utf-8");
  const rows = parseCSV(content);

  if (rows.length === 0) {
    return {
      entries: [],
      cards: [],
      errors: ["CSV file is empty or has no data rows"],
      warnings: [],
      stats: { totalRows: 0, validRows: 0, skippedVerbs: 0, skippedInvalid: 0, uniqueCards: 0 },
    };
  }

  // Validate headers (using first row's keys)
  const headers = Object.keys(rows[0]);
  const headerValidation = validateHeaders(headers);
  if (!headerValidation.valid) {
    return {
      entries: [],
      cards: [],
      errors: [`Missing required headers: ${headerValidation.missing.join(", ")}`],
      warnings: [],
      stats: {
        totalRows: rows.length,
        validRows: 0,
        skippedVerbs: 0,
        skippedInvalid: 0,
        uniqueCards: 0,
      },
    };
  }

  // Parse each row
  for (let i = 0; i < rows.length; i++) {
    const rowIndex = i + 2; // +2 for 1-based index and header row
    const result = parseVocabRow(rows[i], rowIndex);

    if (result.error) {
      errors.push(result.error);
      skippedInvalid++;
    } else if (result.warning) {
      warnings.push(result.warning);
      skippedVerbs++;
    } else if (result.entry) {
      entries.push(result.entry);
    }
  }

  // Group entries into cards
  const cards = groupEntriesToCards(entries);

  return {
    entries,
    cards,
    errors,
    warnings,
    stats: {
      totalRows: rows.length,
      validRows: entries.length,
      skippedVerbs,
      skippedInvalid,
      uniqueCards: cards.length,
    },
  };
}

// CLI execution
if (import.meta.url === `file://${process.argv[1]}`) {
  console.log("Parsing vocabulary CSV...");
  console.log(`Path: ${VOCAB_CSV_PATH}\n`);

  const result = parseVocabCSV();

  if (result.errors.length > 0) {
    console.error("Errors:");
    for (const error of result.errors) {
      console.error(`  - ${error}`);
    }
    console.log();
  }

  if (result.warnings.length > 0 && result.warnings.length <= 10) {
    console.log("Warnings (sample):");
    for (const warning of result.warnings.slice(0, 10)) {
      console.log(`  - ${warning}`);
    }
    if (result.warnings.length > 10) {
      console.log(`  ... and ${result.warnings.length - 10} more`);
    }
    console.log();
  }

  console.log("Stats:");
  console.log(`  Total rows: ${result.stats.totalRows}`);
  console.log(`  Valid rows: ${result.stats.validRows}`);
  console.log(`  Skipped (verbs): ${result.stats.skippedVerbs}`);
  console.log(`  Skipped (invalid): ${result.stats.skippedInvalid}`);
  console.log(`  Unique cards: ${result.stats.uniqueCards}`);

  if (result.cards.length > 0) {
    console.log("\nSample cards:");
    for (const card of result.cards.slice(0, 5)) {
      console.log(
        `  ${card.id}: ${card.portuguese} (${card.gender}) - ${card.meanings.join("; ")} [${card.cefr}]`,
      );
    }
  }

  process.exit(result.errors.length > 0 ? 1 : 0);
}
