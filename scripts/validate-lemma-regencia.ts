import { readFileSync, existsSync } from "fs";
import path from "path";

interface ProductionData {
  version: string;
  verbs: Record<string, { prepositions: string[] }>;
}

interface LemmaFile {
  id: string;
  regencia?: string[];
}

interface ValidationResult {
  valid: boolean;
  errors: string[];
  totalChecked: number;
}

/**
 * Validate lemma files match production regência data
 */
function validateLemmaRegencia(): ValidationResult {
  // Resolve paths from project root
  const projectRoot = path.resolve(import.meta.dirname, "..");
  const productionPath = path.resolve(projectRoot, "data/source/regencia-production.json");
  const lemmasDir = path.resolve(projectRoot, "data/source/lemmas");

  // Validate paths exist
  if (!existsSync(productionPath)) {
    throw new Error(`Production file not found: ${productionPath}`);
  }
  if (!existsSync(lemmasDir)) {
    throw new Error(`Lemmas directory not found: ${lemmasDir}`);
  }

  // Read production data
  let production: ProductionData;
  try {
    production = JSON.parse(readFileSync(productionPath, "utf-8"));
  } catch (error) {
    throw new Error(`Failed to parse production file: ${error}`);
  }

  const errors: string[] = [];
  let totalChecked = 0;

  for (const [lemma, prodData] of Object.entries(production.verbs)) {
    const lemmaPath = path.join(lemmasDir, `${lemma}.json`);

    // Skip if lemma file doesn't exist (expected for some verbs)
    if (!existsSync(lemmaPath)) continue;

    totalChecked++;

    // Read and parse lemma file
    let lemmaFile: LemmaFile;
    try {
      lemmaFile = JSON.parse(readFileSync(lemmaPath, "utf-8"));
    } catch (error) {
      errors.push(`${lemma}: Failed to parse lemma file - ${error}`);
      continue;
    }

    // Check regencia field exists
    if (!lemmaFile.regencia) {
      errors.push(`${lemma}: Missing regencia field`);
      continue;
    }

    // Check arrays match
    const prodPreps = prodData.prepositions.sort();
    const lemmaPreps = lemmaFile.regencia.sort();

    if (JSON.stringify(prodPreps) !== JSON.stringify(lemmaPreps)) {
      errors.push(
        `${lemma}: Regencia mismatch\n` +
          `  Production: ${prodPreps.join(", ")}\n` +
          `  Lemma file: ${lemmaPreps.join(", ")}`,
      );
    }
  }

  return {
    valid: errors.length === 0,
    errors,
    totalChecked,
  };
}

/**
 * Main CLI function
 */
function main(): void {
  console.log("Validating lemma regência data...");
  console.log("");

  try {
    const result = validateLemmaRegencia();

    if (!result.valid) {
      console.error("❌ Validation errors found:");
      console.error("");
      result.errors.forEach((e) => console.error(e));
      console.error("");
      console.error(
        `Checked ${result.totalChecked} lemma files, found ${result.errors.length} errors`,
      );
      process.exit(1);
    }

    console.log("✓ All lemma files match production regência data");
    console.log(`  Validated ${result.totalChecked} lemma files`);
  } catch (error) {
    console.error("❌ Validation failed:");
    console.error(error instanceof Error ? error.message : String(error));
    process.exit(1);
  }
}

// CLI entry point
if (import.meta.url === `file://${process.argv[1]}`) {
  main();
}
