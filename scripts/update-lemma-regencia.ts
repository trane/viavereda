import { existsSync } from "node:fs";
import { resolve, dirname } from "node:path";
import { fileURLToPath } from "node:url";
import { updateLemmaFiles } from "./lib/regencia-updater.ts";

/**
 * CLI script to update lemma files with regência data
 */
function main(): void {
  console.log("Loading regência production data...");

  // Resolve paths from script location
  const __dirname = dirname(fileURLToPath(import.meta.url));
  const productionPath = resolve(__dirname, "../Data/source/regencia-production.json");
  const lemmasDir = resolve(__dirname, "../Data/source/lemmas");

  // Validate paths exist before proceeding
  if (!existsSync(productionPath)) {
    console.error(`✗ Production file not found: ${productionPath}`);
    process.exit(1);
  }

  if (!existsSync(lemmasDir)) {
    console.error(`✗ Lemmas directory not found: ${lemmasDir}`);
    process.exit(1);
  }

  // Wrap library call in try-catch for error handling
  try {
    const result = updateLemmaFiles(productionPath, lemmasDir);

    console.log("");
    console.log("✓ Update complete");
    console.log(`  Updated: ${result.updated} lemma files`);

    if (result.notFound > 0) {
      console.log(`  Not found: ${result.notFound} verbs`);
      console.log("");
      console.log("  Verbs not found in lemmas directory:");
      result.notFoundVerbs.forEach((v) => console.log(`    - ${v}`));
    }

    console.log("");
    console.log("Commit changes:");
    console.log("  git add Data/source/lemmas/");
    console.log('  git commit -m "feat(regencia): populate lemma files with regência arrays"');
  } catch (error) {
    console.error("✗ Error updating lemma files:");
    console.error(`  ${error instanceof Error ? error.message : String(error)}`);
    process.exit(1);
  }
}

// CLI entry point
if (import.meta.url === `file://${process.argv[1]}`) {
  main();
}
