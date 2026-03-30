#!/usr/bin/env node
/**
 * test-vocabulary-coverage.ts
 *
 * Tests dictionary coverage against vocabulary.csv with normalization.
 * Reports found/not-found words and what normalizations were used.
 */

import * as fs from "node:fs";
import * as path from "node:path";
import { lookup, lookupMany, getStats } from "./lib/dictionary-lookup.ts";

const VOCABULARY_PATH = path.join(import.meta.dirname, "../Data/source/vocabulary.csv");

interface CoverageResult {
  word: string;
  found: boolean;
  normalizedForm?: string;
  meaningCount: number;
  candidatesTried: string[];
}

async function main() {
  console.log("=".repeat(70));
  console.log("Vocabulary Coverage Test");
  console.log("=".repeat(70));
  console.log();

  // Read vocabulary.csv
  const csvContent = fs.readFileSync(VOCABULARY_PATH, "utf-8");
  const lines = csvContent.trim().split("\n");
  const header = lines[0];
  const dataLines = lines.slice(1).filter((line) => line.trim());

  // Extract words (first column)
  const words: string[] = [];
  for (const line of dataLines) {
    const firstComma = line.indexOf(",");
    const word = firstComma > 0 ? line.slice(0, firstComma).trim() : line.trim();
    if (word) {
      words.push(word);
    }
  }

  console.log(`Loaded ${words.length} words from vocabulary.csv`);
  console.log();

  // Look up all words
  console.log("Looking up words (this will load the dictionary on first lookup)...");
  console.log();

  const results: CoverageResult[] = [];
  const found: CoverageResult[] = [];
  const notFound: CoverageResult[] = [];
  const normalizedMatches: CoverageResult[] = [];

  for (const word of words) {
    const lookupResult = await lookup(word);

    const result: CoverageResult = {
      word,
      found: lookupResult.found,
      normalizedForm: lookupResult.normalizedForm,
      meaningCount: lookupResult.entries.reduce((sum, e) => sum + e.meanings.length, 0),
      candidatesTried: lookupResult.candidatesTried,
    };

    results.push(result);

    if (lookupResult.found) {
      found.push(result);
      if (lookupResult.normalizedForm) {
        normalizedMatches.push(result);
      }
    } else {
      notFound.push(result);
    }
  }

  // Print stats
  const stats = getStats();
  console.log("Dictionary Stats:");
  console.log(`  Total entries: ${stats?.totalEntries || "unknown"}`);
  console.log();

  console.log("Coverage Summary:");
  console.log(`  Total words: ${words.length}`);
  console.log(`  Found: ${found.length} (${((found.length / words.length) * 100).toFixed(1)}%)`);
  console.log(
    `  Not found: ${notFound.length} (${((notFound.length / words.length) * 100).toFixed(1)}%)`,
  );
  console.log(
    `  Found via normalization: ${normalizedMatches.length} (${((normalizedMatches.length / words.length) * 100).toFixed(1)}%)`,
  );
  console.log();

  // Show normalization successes
  if (normalizedMatches.length > 0) {
    console.log("=".repeat(70));
    console.log("Words Found via Normalization:");
    console.log("=".repeat(70));
    for (const r of normalizedMatches.slice(0, 30)) {
      console.log(`  ${r.word} → ${r.normalizedForm} (${r.meaningCount} meanings)`);
    }
    if (normalizedMatches.length > 30) {
      console.log(`  ... and ${normalizedMatches.length - 30} more`);
    }
    console.log();
  }

  // Show not found words
  if (notFound.length > 0) {
    console.log("=".repeat(70));
    console.log("Words NOT Found:");
    console.log("=".repeat(70));
    for (const r of notFound) {
      console.log(`  ${r.word}`);
      console.log(`    Tried: ${r.candidatesTried.join(", ")}`);
    }
    console.log();
  }

  // Categorize not-found words
  if (notFound.length > 0) {
    console.log("=".repeat(70));
    console.log("Analysis of Not Found Words:");
    console.log("=".repeat(70));

    const phrases = notFound.filter((r) => r.word.includes(" "));
    const compounds = notFound.filter((r) => r.word.includes("-") && !r.word.includes(" "));
    const capitalized = notFound.filter(
      (r) => r.word[0] === r.word[0].toUpperCase() && !r.word.includes(" "),
    );
    const single = notFound.filter(
      (r) =>
        !r.word.includes(" ") && !r.word.includes("-") && r.word[0] === r.word[0].toLowerCase(),
    );

    console.log(`  Multi-word phrases: ${phrases.length}`);
    for (const r of phrases.slice(0, 10)) {
      console.log(`    - ${r.word}`);
    }
    if (phrases.length > 10) console.log(`    ... and ${phrases.length - 10} more`);

    console.log(`  Hyphenated compounds: ${compounds.length}`);
    for (const r of compounds.slice(0, 10)) {
      console.log(`    - ${r.word}`);
    }
    if (compounds.length > 10) console.log(`    ... and ${compounds.length - 10} more`);

    console.log(`  Capitalized (proper nouns/special terms): ${capitalized.length}`);
    for (const r of capitalized.slice(0, 10)) {
      console.log(`    - ${r.word}`);
    }
    if (capitalized.length > 10) console.log(`    ... and ${capitalized.length - 10} more`);

    console.log(`  Single lowercase words: ${single.length}`);
    for (const r of single) {
      console.log(`    - ${r.word}`);
    }
  }

  console.log();
  console.log("=".repeat(70));
  console.log("Done!");
  console.log("=".repeat(70));
}

main().catch(console.error);
