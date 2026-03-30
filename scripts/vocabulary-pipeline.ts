#!/usr/bin/env node
/**
 * vocabulary-pipeline.ts
 *
 * Main orchestrator for the vocabulary data pipeline.
 *
 * Pipeline stages:
 * 1. Parse input CSV files
 * 2. Dictionary lookup (with normalization)
 * 3. LLM enrichment (curation or generation)
 * 4. Validation
 * 5. Output to vocabulary.json
 *
 * Usage:
 *   cd scripts && node vocabulary-pipeline.ts                  # Default (Anthropic)
 *   cd scripts && node vocabulary-pipeline.ts --dry-run        # Test without LLM calls
 *   cd scripts && node vocabulary-pipeline.ts --local          # Use local LLM
 *   cd scripts && node vocabulary-pipeline.ts --max=50         # Process only first 50 words
 *   cd scripts && node vocabulary-pipeline.ts --resume=quadra  # Resume from word "quadra"
 */

import { readFileSync, writeFileSync, appendFileSync, existsSync, mkdirSync } from "node:fs";
import { join, dirname } from "node:path";
import { lookup, loadDictionary, type LookupResult } from "./lib/dictionary-lookup.ts";
import {
  curateVocabularyEntry,
  generateVocabularyEntry,
  createLLMClient,
  type EnrichedVocabEntry,
} from "./lib/llm-enrichment.ts";
import {
  type VocabularyInputRow,
  type PipelineWord,
  type PipelineStats,
  type PipelineConfig,
  type VocabularyEntry,
  validateEntry,
  getBaseWordForLookup,
  isMultiWordPhrase,
} from "./lib/vocabulary-types.ts";
import type { LLMClient } from "./lib/llm-client.ts";

// =============================================================================
// Constants
// =============================================================================

const DEFAULT_INPUT_PATHS = ["../Data/source/vocabulary.csv"];
const DEFAULT_OUTPUT_PATH = "../data/vocabulary.jsonl";
const DEFAULT_BATCH_SIZE = 5;
const DEFAULT_DELAY_MS = 1000;

// =============================================================================
// CSV Parsing
// =============================================================================

/**
 * Parse a CSV file into VocabularyInputRow objects.
 * Handles flexible column ordering and optional fields.
 */
function parseCSV(filePath: string): VocabularyInputRow[] {
  const content = readFileSync(filePath, "utf-8");
  const lines = content.split("\n").filter((line) => line.trim());

  if (lines.length === 0) {
    return [];
  }

  // Parse header to get column indices
  const header = parseCSVLine(lines[0]);
  const columnMap = new Map<string, number>();
  header.forEach((col, idx) => {
    columnMap.set(col.toLowerCase().trim(), idx);
  });

  // Required column
  const wordIdx = columnMap.get("word");
  if (wordIdx === undefined) {
    throw new Error(`CSV file ${filePath} missing required 'word' column`);
  }

  // Optional columns
  const translationIdx = columnMap.get("translation");
  const contextIdx = columnMap.get("context");
  const exampleIdx = columnMap.get("example") ?? columnMap.get("examples");
  const cefrIdx = columnMap.get("cefr");
  const posIdx = columnMap.get("pos");

  // Parse data rows
  const rows: VocabularyInputRow[] = [];
  for (let i = 1; i < lines.length; i++) {
    const values = parseCSVLine(lines[i]);
    const word = values[wordIdx]?.trim();

    if (!word) continue; // Skip empty rows

    const row: VocabularyInputRow = { word };

    if (translationIdx !== undefined && values[translationIdx]?.trim()) {
      row.translation = values[translationIdx].trim();
    }
    if (contextIdx !== undefined && values[contextIdx]?.trim()) {
      row.context = values[contextIdx].trim();
    }
    if (exampleIdx !== undefined && values[exampleIdx]?.trim()) {
      row.example = values[exampleIdx].trim();
    }
    if (cefrIdx !== undefined && values[cefrIdx]?.trim()) {
      const cefr = values[cefrIdx].trim().toUpperCase();
      if (["A1", "A2", "B1", "B2", "C1", "C2"].includes(cefr)) {
        row.cefr = cefr as VocabularyInputRow["cefr"];
      }
    }
    if (posIdx !== undefined && values[posIdx]?.trim()) {
      row.pos = values[posIdx].trim().toLowerCase() as VocabularyInputRow["pos"];
    }

    rows.push(row);
  }

  return rows;
}

/**
 * Parse a single CSV line, handling quoted values.
 */
function parseCSVLine(line: string): string[] {
  const values: string[] = [];
  let current = "";
  let inQuotes = false;

  for (let i = 0; i < line.length; i++) {
    const char = line[i];

    if (char === '"') {
      if (inQuotes && line[i + 1] === '"') {
        // Escaped quote
        current += '"';
        i++;
      } else {
        inQuotes = !inQuotes;
      }
    } else if (char === "," && !inQuotes) {
      values.push(current);
      current = "";
    } else {
      current += char;
    }
  }
  values.push(current);

  return values;
}

// =============================================================================
// Incremental Processing Helpers
// =============================================================================

/**
 * Normalize a word for comparison (lowercase, strip common articles).
 * This allows matching "o banco" with "banco" or "Banco".
 */
function normalizeWordForComparison(word: string): string {
  let normalized = word.toLowerCase().trim();
  // Strip Portuguese articles
  for (const article of ["o ", "a ", "os ", "as ", "um ", "uma "]) {
    if (normalized.startsWith(article)) {
      normalized = normalized.slice(article.length);
      break;
    }
  }
  return normalized;
}

/**
 * Load existing vocabulary entries from JSONL output file.
 * Each line is a separate JSON object.
 * Returns empty array if file doesn't exist.
 */
function loadExistingEntries(outputPath: string): VocabularyEntry[] {
  const fullPath = join(process.cwd(), outputPath);
  if (!existsSync(fullPath)) {
    return [];
  }

  try {
    const content = readFileSync(fullPath, "utf-8");
    const lines = content.split("\n").filter((line) => line.trim());
    const entries: VocabularyEntry[] = [];

    for (let i = 0; i < lines.length; i++) {
      try {
        const entry = JSON.parse(lines[i]) as VocabularyEntry;
        entries.push(entry);
      } catch (error) {
        console.warn(`Warning: Failed to parse line ${i + 1} in ${outputPath}, skipping`);
      }
    }

    return entries;
  } catch (error) {
    console.warn(`Warning: Failed to read ${outputPath}, starting fresh`);
    return [];
  }
}

/**
 * Append a single vocabulary entry to the JSONL output file.
 * Creates the file and parent directories if they don't exist.
 */
function appendEntryToJsonl(entry: VocabularyEntry, outputPath: string): void {
  const fullPath = join(process.cwd(), outputPath);

  // Ensure output directory exists
  const outputDir = dirname(fullPath);
  if (!existsSync(outputDir)) {
    mkdirSync(outputDir, { recursive: true });
  }

  // Append entry as a single line (no trailing newline needed, appendFileSync adds it)
  const line = JSON.stringify(entry) + "\n";
  appendFileSync(fullPath, line, "utf-8");
}

/**
 * Build a Set of normalized words from existing entries.
 */
function buildExistingWordSet(entries: VocabularyEntry[]): Set<string> {
  const set = new Set<string>();
  for (const entry of entries) {
    set.add(normalizeWordForComparison(entry.word));
  }
  return set;
}

// =============================================================================
// Pipeline Stages
// =============================================================================

/**
 * Stage 1: Dictionary Lookup
 * Look up each word in the macOS dictionary with normalization.
 */
async function dictionaryLookupStage(words: PipelineWord[]): Promise<void> {
  console.log("\n=== Stage 1: Dictionary Lookup ===\n");

  // Ensure dictionary is loaded
  const loaded = await loadDictionary();
  if (!loaded) {
    throw new Error("Failed to load dictionary");
  }

  for (const word of words) {
    word.status = "dictionary_lookup";

    // Get base word for lookup (without article)
    const baseWord = getBaseWordForLookup(word.input.word);
    const result = await lookup(baseWord);

    word.dictionaryFound = result.found;
    if (result.normalizedForm) {
      word.normalizedForm = result.normalizedForm;
    }

    // Store lookup result for enrichment stage (attach to word object)
    (word as any).lookupResult = result;
  }

  const hits = words.filter((w) => w.dictionaryFound).length;
  const misses = words.filter((w) => !w.dictionaryFound).length;

  console.log(`Dictionary lookup complete:`);
  console.log(`  - Found: ${hits} (${((hits / words.length) * 100).toFixed(1)}%)`);
  console.log(`  - Not found: ${misses} (${((misses / words.length) * 100).toFixed(1)}%)`);
}

/**
 * Process a single word through LLM enrichment with retry logic.
 * Returns true if successful, false if failed (error stored in word.errors).
 */
async function processWordWithRetry(
  word: PipelineWord,
  llm: LLMClient,
  stats: PipelineStats,
  maxRetries: number = 3,
  retryDelayMs: number = 2000,
): Promise<boolean> {
  const lookupResult = (word as any).lookupResult as LookupResult;
  const isGeneration = !word.dictionaryFound || !lookupResult;
  const operationType = isGeneration ? "generation" : "curation";

  for (let attempt = 1; attempt <= maxRetries; attempt++) {
    try {
      console.log(`  [${word.input.word}] Attempt ${attempt}/${maxRetries} (${operationType})...`);

      if (isGeneration) {
        // Generate from scratch with hints from CSV input
        const result = await generateVocabularyEntry(word.input.word, llm, {
          translation: word.input.translation,
          context: word.input.context,
          example: word.input.example,
        });
        console.log(`  [${word.input.word}] SUCCESS - got ${result.meanings.length} meaning(s)`);
        word.enrichedEntry = result;
        stats.llmGenerationCalls++;
      } else {
        // Curate from dictionary data
        const result = await curateVocabularyEntry(word.input.word, lookupResult, llm);
        console.log(`  [${word.input.word}] SUCCESS - got ${result.meanings.length} meaning(s)`);
        word.enrichedEntry = result;
        stats.llmCurationCalls++;
      }

      word.status = "enrichment";
      return true;
    } catch (error) {
      const message = error instanceof Error ? error.message : String(error);
      const isConnectionError =
        message.includes("Connection failed") || message.includes("fetch failed");

      console.log(`  [${word.input.word}] FAILED attempt ${attempt}: ${message.split("\n")[0]}`);

      if (isConnectionError && attempt < maxRetries) {
        console.log(`  [${word.input.word}] Waiting ${retryDelayMs}ms before retry...`);
        await new Promise((resolve) => setTimeout(resolve, retryDelayMs));
        continue;
      }

      // Final failure
      word.errors.push(`Enrichment failed: ${message}`);
      word.status = "failed";
      return false;
    }
  }

  return false;
}

/**
 * Validate and save a single word entry.
 * Returns true if validation passed and entry was saved.
 */
function validateAndSaveWord(
  word: PipelineWord,
  config: PipelineConfig,
  stats: PipelineStats,
): boolean {
  if (!word.enrichedEntry) {
    word.errors.push("No enriched entry after enrichment stage");
    word.status = "failed";
    stats.validationErrors++;
    return false;
  }

  const validation = validateEntry(word.enrichedEntry);

  if (!validation.valid) {
    word.errors.push(...validation.errors);
    word.status = "failed";
    stats.validationErrors++;
    return false;
  }

  // Validation passed - save immediately to JSONL
  word.warnings.push(...validation.warnings);
  word.status = "validated";
  stats.warnings += validation.warnings.length;

  if (!config.dryRun) {
    appendEntryToJsonl(word.enrichedEntry, config.outputPath);
    console.log(`  [${word.input.word}] SAVED to ${config.outputPath}`);
  }

  return true;
}

/**
 * Stage 2: LLM Enrichment (with incremental save)
 * For words with dictionary data: curate (select top meanings, generate examples)
 * For words without dictionary data: generate from scratch
 *
 * Each word is validated and saved to JSONL immediately after successful generation.
 *
 * NOTE: For local LLM providers, words are processed sequentially (batch size 1)
 * because most local LLM servers can only handle one request at a time.
 */
async function enrichmentStage(
  words: PipelineWord[],
  llm: LLMClient | null,
  config: PipelineConfig,
  stats: PipelineStats,
): Promise<void> {
  console.log("\n=== Stage 2: LLM Enrichment (with incremental save) ===\n");

  if (config.dryRun) {
    console.log("DRY RUN: Skipping LLM calls, using placeholder data\n");

    for (const word of words) {
      word.status = "enrichment";
      word.enrichedEntry = createDryRunEntry(word);
      validateAndSaveWord(word, config, stats);
    }
    return;
  }

  if (!llm) {
    throw new Error("LLM client required for enrichment (use --dry-run to skip)");
  }

  // For local LLM, force batch size of 1 (sequential processing)
  // Local LLM servers typically can only handle one request at a time
  const effectiveBatchSize = config.provider === "local" ? 1 : config.batchSize;

  if (config.provider === "local" && config.batchSize > 1) {
    console.log(`Note: Using batch size 1 for local LLM (server handles one request at a time)\n`);
  }

  console.log(`Processing ${words.length} words (batch size: ${effectiveBatchSize}):\n`);

  // Process in batches with delay
  const batches: PipelineWord[][] = [];
  for (let i = 0; i < words.length; i += effectiveBatchSize) {
    batches.push(words.slice(i, i + effectiveBatchSize));
  }

  let processed = 0;
  let successCount = 0;
  let failCount = 0;
  let savedCount = 0;

  for (const batch of batches) {
    // Process batch - for local LLM this is sequential (batch size 1)
    // For Anthropic API, we can process in parallel
    const results = await Promise.all(batch.map((word) => processWordWithRetry(word, llm, stats)));

    // Validate and save each successful word immediately
    for (let i = 0; i < batch.length; i++) {
      if (results[i]) {
        successCount++;
        // Validate and save immediately
        if (validateAndSaveWord(batch[i], config, stats)) {
          savedCount++;
        }
      } else {
        failCount++;
      }
    }

    processed += batch.length;
    console.log(
      `\nProgress: ${processed}/${words.length} (success: ${successCount}, saved: ${savedCount}, failed: ${failCount})\n`,
    );

    // Delay between batches (unless last batch)
    if (processed < words.length && config.delayBetweenBatches > 0) {
      await new Promise((resolve) => setTimeout(resolve, config.delayBetweenBatches));
    }
  }

  console.log(`LLM enrichment complete:`);
  console.log(`  - Curation calls: ${stats.llmCurationCalls}`);
  console.log(`  - Generation calls: ${stats.llmGenerationCalls}`);
  console.log(`  - Success: ${successCount}`);
  console.log(`  - Saved: ${savedCount}`);
  console.log(`  - Failed: ${failCount}`);
}

/**
 * Create a placeholder entry for dry-run mode.
 */
function createDryRunEntry(word: PipelineWord): EnrichedVocabEntry {
  const input = word.input;
  const pos = input.pos || "noun";

  return {
    word: input.word,
    pos,
    gender: pos === "noun" ? "masculine" : undefined,
    meanings: [
      {
        translation: input.translation || `[DRY RUN] translation for "${input.word}"`,
        context: input.context,
        examples: input.example
          ? [input.example]
          : [`[DRY RUN] Example sentence for "${input.word}".`],
        cefr: input.cefr || "A2",
      },
    ],
  };
}

// =============================================================================
// Main Pipeline
// =============================================================================

async function runPipeline(config: PipelineConfig): Promise<PipelineStats> {
  const startTime = Date.now();

  const stats: PipelineStats = {
    totalWords: 0,
    dictionaryHits: 0,
    dictionaryMisses: 0,
    llmCurationCalls: 0,
    llmGenerationCalls: 0,
    validationErrors: 0,
    warnings: 0,
    processingTimeMs: 0,
  };

  console.log("=== Vocabulary Pipeline ===\n");
  console.log(`Configuration:`);
  console.log(`  - Input files: ${config.inputPaths.join(", ")}`);
  console.log(`  - Output: ${config.outputPath}`);
  console.log(`  - Provider: ${config.provider}`);
  console.log(`  - Dry run: ${config.dryRun}`);
  console.log(`  - Incremental: ${!config.force}`);
  if (config.maxWords) console.log(`  - Max words: ${config.maxWords}`);
  if (config.resumeFrom) console.log(`  - Resume from: ${config.resumeFrom}`);

  // Load existing entries for incremental processing
  let existingEntries: VocabularyEntry[] = [];
  let existingWordSet: Set<string> = new Set();

  if (config.force) {
    // Clear the output file when --force is used
    const fullPath = join(process.cwd(), config.outputPath);
    if (existsSync(fullPath)) {
      writeFileSync(fullPath, "", "utf-8");
      console.log(`\nCleared existing file: ${config.outputPath}`);
    }
  } else {
    existingEntries = loadExistingEntries(config.outputPath);
    if (existingEntries.length > 0) {
      existingWordSet = buildExistingWordSet(existingEntries);
      console.log(`\nLoaded ${existingEntries.length} existing entries from ${config.outputPath}`);
    }
  }

  // Load input data
  console.log("\nLoading input files...");
  let allRows: VocabularyInputRow[] = [];

  for (const inputPath of config.inputPaths) {
    const fullPath = join(process.cwd(), inputPath);
    if (!existsSync(fullPath)) {
      console.warn(`  Warning: Input file not found: ${fullPath}`);
      continue;
    }

    const rows = parseCSV(fullPath);
    console.log(`  - ${inputPath}: ${rows.length} words`);
    allRows.push(...rows);
  }

  // Deduplicate by word
  const seen = new Set<string>();
  allRows = allRows.filter((row) => {
    const key = row.word.toLowerCase();
    if (seen.has(key)) return false;
    seen.add(key);
    return true;
  });

  console.log(`Total unique words: ${allRows.length}`);

  // Filter out already-processed words (incremental mode)
  if (existingWordSet.size > 0) {
    const beforeFilter = allRows.length;
    allRows = allRows.filter((row) => {
      const normalized = normalizeWordForComparison(row.word);
      return !existingWordSet.has(normalized);
    });
    const skipped = beforeFilter - allRows.length;
    if (skipped > 0) {
      console.log(`Skipping ${skipped} already-processed words (use --force to regenerate)`);
    }
  }

  // Apply resume filter
  if (config.resumeFrom) {
    const resumeIdx = allRows.findIndex(
      (r) => r.word.toLowerCase() === config.resumeFrom!.toLowerCase(),
    );
    if (resumeIdx >= 0) {
      allRows = allRows.slice(resumeIdx);
      console.log(`Resuming from "${config.resumeFrom}" (${allRows.length} words remaining)`);
    } else {
      console.warn(`Resume word "${config.resumeFrom}" not found, processing all`);
    }
  }

  // Apply max words limit
  if (config.maxWords && allRows.length > config.maxWords) {
    allRows = allRows.slice(0, config.maxWords);
    console.log(`Limited to first ${config.maxWords} words`);
  }

  stats.totalWords = allRows.length;

  // Initialize pipeline words
  const words: PipelineWord[] = allRows.map((input) => ({
    input,
    dictionaryFound: false,
    errors: [],
    warnings: [],
    status: "pending" as const,
  }));

  // Run pipeline stages
  await dictionaryLookupStage(words);
  stats.dictionaryHits = words.filter((w) => w.dictionaryFound).length;
  stats.dictionaryMisses = words.filter((w) => !w.dictionaryFound).length;

  // Initialize LLM client (unless dry run)
  let llm: LLMClient | null = null;
  if (!config.dryRun) {
    try {
      llm = createLLMClient(config.provider);
    } catch (error) {
      const message = error instanceof Error ? error.message : String(error);
      console.error(`\nFailed to initialize LLM client: ${message}`);
      console.error("Use --dry-run to test without LLM calls");
      process.exit(1);
    }
  }

  // Enrichment stage now handles validation and incremental saving
  await enrichmentStage(words, llm, config, stats);

  // Report summary of failures (already counted during enrichment)
  const failedWords = words.filter((w) => w.status === "failed");
  if (failedWords.length > 0) {
    console.log("\n=== Failed Words ===\n");
    for (const word of failedWords.slice(0, 10)) {
      console.log(`  - "${word.input.word}": ${word.errors.join("; ")}`);
    }
    if (failedWords.length > 10) {
      console.log(`  ... and ${failedWords.length - 10} more`);
    }
  }

  // Report final file stats
  const fullOutputPath = join(process.cwd(), config.outputPath);
  if (existsSync(fullOutputPath)) {
    const finalEntries = loadExistingEntries(config.outputPath);
    const fileSize = readFileSync(fullOutputPath).length;
    console.log("\n=== Output Summary ===\n");
    console.log(`  - Output file: ${config.outputPath}`);
    console.log(`  - Total entries: ${finalEntries.length}`);
    console.log(`  - File size: ${(fileSize / 1024).toFixed(1)} KB`);
  }

  stats.processingTimeMs = Date.now() - startTime;

  // Final summary
  console.log("\n=== Pipeline Complete ===\n");
  console.log(`Summary:`);
  console.log(`  - Total words: ${stats.totalWords}`);
  console.log(
    `  - Dictionary hits: ${stats.dictionaryHits} (${((stats.dictionaryHits / stats.totalWords) * 100).toFixed(1)}%)`,
  );
  console.log(`  - Dictionary misses: ${stats.dictionaryMisses}`);
  console.log(`  - LLM curation calls: ${stats.llmCurationCalls}`);
  console.log(`  - LLM generation calls: ${stats.llmGenerationCalls}`);
  console.log(`  - Validation errors: ${stats.validationErrors}`);
  console.log(`  - Warnings: ${stats.warnings}`);
  console.log(`  - Processing time: ${(stats.processingTimeMs / 1000).toFixed(1)}s`);

  return stats;
}

// =============================================================================
// CLI
// =============================================================================

function parseArgs(): PipelineConfig {
  const args = process.argv.slice(2);

  const config: PipelineConfig = {
    inputPaths: DEFAULT_INPUT_PATHS,
    outputPath: DEFAULT_OUTPUT_PATH,
    dryRun: false,
    provider: "anthropic",
    batchSize: DEFAULT_BATCH_SIZE,
    delayBetweenBatches: DEFAULT_DELAY_MS,
  };

  for (const arg of args) {
    if (arg === "--dry-run") {
      config.dryRun = true;
    } else if (arg === "--force") {
      config.force = true;
    } else if (arg === "--local") {
      config.provider = "local";
    } else if (arg.startsWith("--max=")) {
      config.maxWords = parseInt(arg.slice(6), 10);
    } else if (arg.startsWith("--resume=")) {
      config.resumeFrom = arg.slice(9);
    } else if (arg.startsWith("--batch=")) {
      config.batchSize = parseInt(arg.slice(8), 10);
    } else if (arg.startsWith("--delay=")) {
      config.delayBetweenBatches = parseInt(arg.slice(8), 10);
    } else if (arg.startsWith("--input=")) {
      config.inputPaths = [arg.slice(8)];
    } else if (arg.startsWith("--output=")) {
      config.outputPath = arg.slice(9);
    } else if (arg === "--help" || arg === "-h") {
      printHelp();
      process.exit(0);
    }
  }

  return config;
}

function printHelp(): void {
  console.log(`
Vocabulary Pipeline - Enrich vocabulary data with dictionary and LLM

Usage:
  node vocabulary-pipeline.ts [options]

Options:
  --dry-run           Test without making LLM calls (uses placeholder data)
  --local             Use local LLM (LM Studio) instead of Anthropic
  --force             Regenerate all entries (clears existing output)
  --max=N             Process only first N words (from remaining unprocessed)
  --resume=WORD       Resume processing from specified word
  --batch=N           Process N words per batch (default: ${DEFAULT_BATCH_SIZE})
  --delay=MS          Delay between batches in ms (default: ${DEFAULT_DELAY_MS})
  --input=PATH        Input CSV file (default: ${DEFAULT_INPUT_PATHS[0]})
  --output=PATH       Output JSONL file (default: ${DEFAULT_OUTPUT_PATH})
  --help, -h          Show this help message

Incremental Save Mode:
  Each word is saved to the JSONL file immediately after successful generation.
  This means if the pipeline is interrupted, all completed words are preserved.
  The pipeline automatically skips words that already exist in the output file.
  Use --force to clear the output file and regenerate everything.

Output Format (JSONL):
  Each line is a separate JSON object representing one vocabulary entry.
  This format allows easy appending and line-by-line processing.

Examples:
  # Test the pipeline without LLM calls
  node vocabulary-pipeline.ts --dry-run

  # Process first 10 NEW words with local LLM (skips already-processed)
  node vocabulary-pipeline.ts --local --max=10

  # Force regenerate all entries (clears existing file)
  node vocabulary-pipeline.ts --local --force

  # Add more words after updating CSV
  node vocabulary-pipeline.ts --local
`);
}

// =============================================================================
// Entry Point
// =============================================================================

const config = parseArgs();

runPipeline(config)
  .then((stats) => {
    if (stats.validationErrors > 0) {
      process.exit(1);
    }
  })
  .catch((error) => {
    console.error("Pipeline error:", error);
    process.exit(1);
  });
