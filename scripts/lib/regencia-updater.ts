// scripts/lib/regencia-updater.ts
import { readFileSync, writeFileSync, existsSync } from "node:fs";
import path from "node:path";

interface ProductionData {
  version: string;
  lastUpdated?: string;
  note?: string;
  verbs: Record<
    string,
    {
      prepositions: string[];
      note?: string;
    }
  >;
}

interface LemmaFile {
  id: string;
  frequencyRank?: number;
  transitivity?: string;
  regencia?: string[];
  [key: string]: unknown;
}

interface UpdateResult {
  updated: number;
  notFound: number;
  notFoundVerbs: string[];
}

/**
 * Update all lemma files with regência data from production
 */
export function updateLemmaFiles(
  productionPath: string = "Data/source/regencia-production.json",
  lemmasDir: string = "Data/source/lemmas",
): UpdateResult {
  const production: ProductionData = JSON.parse(readFileSync(productionPath, "utf-8"));

  let updated = 0;
  const notFoundVerbs: string[] = [];

  for (const [lemma, data] of Object.entries(production.verbs)) {
    const lemmaPath = path.join(lemmasDir, `${lemma}.json`);

    if (!existsSync(lemmaPath)) {
      console.warn(`⚠ Lemma file not found: ${lemma}.json`);
      notFoundVerbs.push(lemma);
      continue;
    }

    const lemmaFile: LemmaFile = JSON.parse(readFileSync(lemmaPath, "utf-8"));

    // Add or update regencia field
    lemmaFile.regencia = data.prepositions;

    writeFileSync(lemmaPath, JSON.stringify(lemmaFile, null, 2), "utf-8");
    updated++;
  }

  return {
    updated,
    notFound: notFoundVerbs.length,
    notFoundVerbs,
  };
}
