import { readdir } from "node:fs/promises";
import { join } from "node:path";
import { existsSync } from "node:fs";
import { datasetPaths } from "./dataset-paths.ts";
import { fetchConjugationFromWebsite } from "./conjugacao-scraper.ts";
import { writeFile } from "node:fs/promises";
import type { Conjugation } from "./dataset-types.ts";

/**
 * Check for missing conjugation files and fetch them automatically
 * Returns the number of conjugations fetched
 */
export async function fetchMissingConjugations(): Promise<number> {
  console.log("🔍 Checking for missing conjugation files...");

  // Get all lemma files
  const lemmaFiles = await readdir(datasetPaths.source.lemmas);
  const lemmaIds = lemmaFiles.filter((f) => f.endsWith(".json")).map((f) => f.replace(".json", ""));

  // Check which ones are missing conjugation files
  const missing: string[] = [];
  for (const lemmaId of lemmaIds) {
    const conjugationPath = join(datasetPaths.source.conjugations, `${lemmaId}.json`);
    if (!existsSync(conjugationPath)) {
      missing.push(lemmaId);
    }
  }

  if (missing.length === 0) {
    console.log("✓ All conjugation files present\n");
    return 0;
  }

  console.log(`📥 Fetching ${missing.length} missing conjugation files...\n`);

  let created = 0;
  let failed = 0;

  for (const lemmaId of missing) {
    console.log(`  Fetching "${lemmaId}"...`);

    try {
      const result = await fetchConjugationFromWebsite(lemmaId);

      if (!result || !result.conjugations) {
        console.log(`    ✗ Failed to fetch\n`);
        failed++;
        continue;
      }

      const { tenses, participle } = result.conjugations;

      const conjugation: Conjugation = {
        lemma: lemmaId,
        tenses,
        participle,
      };

      const outputPath = join(datasetPaths.source.conjugations, `${lemmaId}.json`);
      await writeFile(outputPath, JSON.stringify(conjugation, null, 2) + "\n", "utf-8");

      console.log(`    ✓ Created\n`);
      created++;

      // Rate limit: wait 1 second between requests
      if (created < missing.length) {
        await new Promise((resolve) => setTimeout(resolve, 1000));
      }
    } catch (error) {
      console.error(`    ✗ Error: ${error instanceof Error ? error.message : String(error)}\n`);
      failed++;
    }
  }

  console.log(`📊 Fetched ${created} conjugations (${failed} failed)\n`);
  return created;
}
