#!/usr/bin/env node
// scripts/run-pipeline.ts
/**
 * Via Vereda Verb Dataset Pipeline
 *
 * Complete end-to-end pipeline for generating Portuguese verb data:
 *
 * BOOTSTRAP (automatic, runs if data missing):
 *   - Fetch verb list CSV (cached)
 *   - Cache HTML pages from conjugacao.com.br (incremental)
 *
 * DATASET PROCESSING:
 *   1. Validate source data - Check conjugations, lemmas, tenses
 *   2. Generate compound tenses - Create compound tenses from simple forms
 *   3. Compute CEFR levels - Calculate difficulty levels for all verb forms
 *   4. Generate sentences - Create practice sentences with auto-validation & retry
 *   5. Integrate sentences - Load sentence files into intermediate verbs
 *   6. Validate sentences - Final quality check
 *
 * APP DATA GENERATION:
 *   7. Build app-data.json - Generate final production data file
 *
 * Usage:
 *   cd scripts && node run-pipeline.ts                     # Default mode (Anthropic)
 *   cd scripts && node run-pipeline.ts --force-refresh     # Re-fetch all cached data
 *   cd scripts && node run-pipeline.ts --local             # Use local LLM (LM Studio)
 *
 * Flags:
 *   --force-refresh    Re-download CSV and HTML cache (bootstrap only)
 *   --local            Use local LLM instead of Anthropic Claude
 *
 * Requirements:
 *   ANTHROPIC_API_KEY environment variable (for Anthropic mode)
 *   LM Studio running on localhost:1234 (for --local mode)
 */
import { spawn } from "node:child_process";
import { existsSync, readdirSync, statSync, readFileSync, writeFileSync, mkdirSync } from "node:fs";
import { join, basename } from "node:path";
import { validateSource } from "./validate-source.ts";
import { generateCompounds } from "./generate-compounds.ts";
import { computeCefr } from "./compute-cefr.ts";
import { integrateSentences } from "./integrate-sentences.ts";
import { assembleAppData, sampleAppData } from "./assemble-app-data.ts";
import { downloadFile } from "./lib/file-utils.ts";
import { getCachedHTML, fetchRegenciaPages } from "./lib/html-cache.ts";
import { fetchMissingConjugations } from "./lib/conjugation-bootstrap.ts";

const CSV_URL =
  "https://raw.githubusercontent.com/Troyciv/PT_ConjugationTrainer_Anki/master/pt_1000verbs.csv";
const CSV_PATH = "../data/sources/pt_1000verbs.csv";

/**
 * Run a script as a subprocess
 */
async function runScript(
  scriptPath: string,
  scriptName: string,
  extraArgs: string[] = [],
): Promise<boolean> {
  return new Promise((resolve) => {
    const child = spawn("node", [scriptPath, ...extraArgs], {
      cwd: process.cwd(),
      stdio: "inherit",
      env: process.env,
    });

    child.on("close", (code) => {
      resolve(code === 0);
    });

    child.on("error", (error) => {
      console.error(`Error running ${scriptName}:`, error.message);
      resolve(false);
    });
  });
}

/**
 * Bootstrap: Ensure required data files are cached
 */
async function bootstrap(forceRefresh: boolean): Promise<void> {
  console.log("=== Bootstrap: Checking cached data ===\n");

  // Check CSV
  const csvExists = existsSync(CSV_PATH);
  if (!csvExists || forceRefresh) {
    const reason = forceRefresh ? "(forced refresh)" : "(not found)";
    console.log(`📥 Downloading verb list CSV ${reason}...`);
    await downloadFile(CSV_URL, CSV_PATH);
    console.log("✓ CSV downloaded\n");
  } else {
    console.log("✓ Verb list CSV cached\n");
  }

  // Fetch regência pages (reference data)
  await fetchRegenciaPages();

  // HTML cache is populated on-demand by other steps
  // Just verify the cache directory exists
  const cacheDir = join(process.cwd(), "../data/cache");
  if (!existsSync(cacheDir)) {
    console.log("📦 Creating HTML cache directory...\n");
  } else {
    console.log("✓ HTML cache ready\n");
  }

  // Check for missing conjugation files and fetch them
  await fetchMissingConjugations();
}

/**
 * Generate data-summary.md from data/*.json files
 */
function generateDataSummary(): void {
  console.log("Generating data summary...");

  const dataDir = join(process.cwd(), "../data");
  const outputDir = join(process.cwd(), "../docs/reference");
  const outputPath = join(outputDir, "data-summary.md");

  // Ensure output directory exists
  if (!existsSync(outputDir)) {
    mkdirSync(outputDir, { recursive: true });
  }

  // Find all JSON files in data/
  const jsonFiles: Array<{ name: string; size: number; records: number }> = [];

  try {
    const files = readdirSync(dataDir);
    for (const file of files) {
      if (!file.endsWith(".json")) continue;

      const filePath = join(dataDir, file);
      const stats = statSync(filePath);

      // Only process files, not directories
      if (!stats.isFile()) continue;

      // Read and parse to get record count
      let recordCount = 0;
      try {
        const content = JSON.parse(readFileSync(filePath, "utf-8"));
        if (Array.isArray(content)) {
          recordCount = content.length;
        } else if (typeof content === "object" && content !== null) {
          recordCount = Object.keys(content).length;
        }
      } catch {
        // If parsing fails, set count to 0
        recordCount = 0;
      }

      jsonFiles.push({
        name: file,
        size: stats.size,
        records: recordCount,
      });
    }
  } catch (error) {
    console.warn("Warning: Could not read data directory:", error);
    return;
  }

  // Sort by filename for consistent output
  jsonFiles.sort((a, b) => a.name.localeCompare(b.name));

  // Format size for human readability
  function formatSize(bytes: number): string {
    if (bytes < 1024) return `${bytes} B`;
    if (bytes < 1024 * 1024) return `${(bytes / 1024).toFixed(1)} KB`;
    return `${(bytes / (1024 * 1024)).toFixed(1)} MB`;
  }

  // Generate markdown content
  const timestamp = new Date().toISOString();
  const tableRows = jsonFiles
    .map((f) => `| ${f.name} | ${formatSize(f.size)} | ${f.records.toLocaleString()} |`)
    .join("\n");

  const markdown = `# Data Summary

Auto-generated on: ${timestamp}

## Files

| File | Size | Records |
|------|------|---------|
${tableRows}

## Notes

This file is auto-generated by \`scripts/run-pipeline.ts\`.
Do not edit manually.
`;

  writeFileSync(outputPath, markdown, "utf-8");
  console.log(`✓ Data summary written to docs/reference/data-summary.md\n`);
}

/**
 * Main pipeline orchestration
 */
async function runPipeline() {
  // Parse flags
  const forceRefresh = process.argv.includes("--force-refresh");
  const useLocalLLM = process.argv.includes("--local");

  console.log("╔════════════════════════════════════════════════════╗");
  console.log("║   Via Vereda Verb Dataset Pipeline                   ║");
  console.log("╚════════════════════════════════════════════════════╝\n");

  if (forceRefresh) {
    console.log("🔄 Force refresh enabled (re-downloading cached data)");
  }
  if (useLocalLLM) {
    console.log("🏠 Using LOCAL LLM (LM Studio)");
  } else {
    console.log("☁️  Using Anthropic Claude API");
  }
  console.log();

  // BOOTSTRAP
  await bootstrap(forceRefresh);

  // DATASET PROCESSING
  console.log("=== Dataset Processing ===\n");

  // Step 1: Validate source data
  console.log("Step 1: Validating source data...");
  const validation = await validateSource();

  if (validation.errors.length > 0) {
    console.error("\n❌ Validation failed! Fix errors before continuing.");
    validation.errors.forEach((err) => console.error(`  • ${err}`));
    process.exit(1);
  }

  if (validation.warnings.length > 0) {
    console.warn("\n⚠️  Validation warnings:");
    validation.warnings.forEach((warn) => console.warn(`  • ${warn}`));
  }

  console.log("✓ Validation passed\n");

  // Step 2: Generate compound tenses
  console.log("Step 2: Generating compound tenses...");
  await generateCompounds();
  console.log("✓ Compound tenses generated\n");

  // Step 3: Compute CEFR levels
  console.log("Step 3: Computing CEFR levels...");
  await computeCefr();
  console.log("✓ CEFR levels computed\n");

  // Step 4: Generate sentences
  console.log("Step 4: Generating sentences...");
  const sentenceGenArgs = useLocalLLM ? ["--local"] : [];
  const sentenceGenSuccess = await runScript(
    "./generate-sentences.ts",
    "generate-sentences",
    sentenceGenArgs,
  );

  if (!sentenceGenSuccess) {
    console.error("\n❌ Sentence generation failed!");
    process.exit(1);
  }
  console.log("✓ Sentences generated\n");

  // Step 5: Integrate sentences into intermediate verbs file
  console.log("Step 5: Integrating sentences...");
  await integrateSentences();
  console.log("✓ Sentences integrated\n");

  // Step 6: Validate sentences
  console.log("Step 6: Validating sentences...");
  const sentenceValidSuccess = await runScript("./validate-sentences.ts", "validate-sentences");

  // Warn for validation issues, don't fail pipeline
  if (!sentenceValidSuccess) {
    console.warn("\n⚠️  Sentence validation found issues (see output above)");
    console.warn("Pipeline continuing despite validation issues.\n");
  } else {
    console.log("✓ Sentences validated\n");
  }

  // APP DATA GENERATION
  console.log("\n=== App Data Generation ===\n");
  console.log("Step 7: Building app-data.json...");
  await assembleAppData();
  console.log("✓ App data generated\n");

  // Generate sampled data for test builds
  console.log("Step 8: Building app-data-sampled.json...");
  await sampleAppData();
  console.log("✓ Sampled app data generated\n");

  // Generate data summary for docs
  console.log("Step 9: Generating data summary...");
  generateDataSummary();

  // COMPLETE
  console.log("╔════════════════════════════════════════════════════╗");
  console.log("║   ✅ Pipeline Complete!                            ║");
  console.log("╚════════════════════════════════════════════════════╝");
  console.log("\n📁 Output: Data/app-data.json");
}

runPipeline().catch(console.error);
