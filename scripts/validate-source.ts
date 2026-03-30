// scripts/validate-source.ts
import { readdir, readFile } from "node:fs/promises";
import { join } from "node:path";
import { datasetPaths } from "./lib/dataset-paths.ts";
import type { Lemma, Conjugation, PersonCode } from "./lib/dataset-types.ts";

export type ValidationResult = {
  errors: string[];
  warnings: string[];
};

const REQUIRED_PERSONS: PersonCode[] = ["1s", "3s", "1p", "3p"];
const VALID_PREPOSITIONS = ["a", "de", "em", "por", "com", "sobre", "para", "—"];

/** Validate all source data */
export async function validateSource(): Promise<ValidationResult> {
  const errors: string[] = [];
  const warnings: string[] = [];

  console.log("Validating source data...");

  // Validate lemmas
  await validateLemmas(errors, warnings);

  // Validate conjugations
  await validateConjugations(errors, warnings);

  // Cross-reference lemmas and conjugations
  await validateCrossReferences(errors, warnings);

  console.log(`Validation complete: ${errors.length} errors, ${warnings.length} warnings`);

  return { errors, warnings };
}

/** Validate lemma schema has all required fields */
function validateLemmaSchema(lemma: any, lemmaId: string, errors: string[]): void {
  const required = ["id", "frequencyRank", "transitivity", "regencia"];

  for (const field of required) {
    if (!(field in lemma)) {
      errors.push(`Lemma ${lemmaId}: missing required field "${field}"`);
    }
  }

  // Type checks
  if ("frequencyRank" in lemma && typeof lemma.frequencyRank !== "number") {
    errors.push(`Lemma ${lemmaId}: frequencyRank must be a number`);
  }

  if ("transitivity" in lemma && typeof lemma.transitivity !== "string") {
    errors.push(`Lemma ${lemmaId}: transitivity must be a string`);
  }

  if ("regencia" in lemma && !Array.isArray(lemma.regencia)) {
    errors.push(`Lemma ${lemmaId}: regencia must be an array`);
  }
}

/** Validate lemma files */
async function validateLemmas(errors: string[], warnings: string[]) {
  const lemmaFiles = await readdir(datasetPaths.source.lemmas);

  for (const file of lemmaFiles) {
    if (!file.endsWith(".json")) continue;

    const content = await readFile(join(datasetPaths.source.lemmas, file), "utf-8");
    const lemma: Lemma = JSON.parse(content);

    // Validate schema first
    validateLemmaSchema(lemma, lemma.id, errors);

    // Check regencia
    for (const prep of lemma.regencia) {
      if (!VALID_PREPOSITIONS.includes(prep)) {
        errors.push(`Invalid preposition "${prep}" in ${lemma.id}`);
      }
    }

    // Check frequency rank
    if (lemma.frequencyRank < 1) {
      errors.push(`Invalid frequency rank ${lemma.frequencyRank} for ${lemma.id}`);
    }
  }
}

/** Validate conjugation files */
async function validateConjugations(errors: string[], warnings: string[]) {
  const conjugationFiles = await readdir(datasetPaths.source.conjugations);

  for (const file of conjugationFiles) {
    if (!file.endsWith(".json")) continue;

    const content = await readFile(join(datasetPaths.source.conjugations, file), "utf-8");
    const conjugation: Conjugation = JSON.parse(content);

    // Check each tense has all person keys
    for (const [tenseId, forms] of Object.entries(conjugation.tenses)) {
      for (const person of REQUIRED_PERSONS) {
        if (!(person in forms)) {
          errors.push(`Missing person ${person} in ${tenseId} for ${conjugation.lemma}`);
        }
      }
    }

    // Check participle exists
    if (!conjugation.participle) {
      errors.push(`Missing participle for ${conjugation.lemma}`);
    }
  }
}

/** Validate cross-references between lemmas and conjugations */
async function validateCrossReferences(errors: string[], warnings: string[]) {
  const lemmaFiles = await readdir(datasetPaths.source.lemmas);
  const conjugationFiles = await readdir(datasetPaths.source.conjugations);

  const lemmaIds = new Set(lemmaFiles.map((f) => f.replace(".json", "")));
  const conjugationIds = new Set(conjugationFiles.map((f) => f.replace(".json", "")));

  // Check every lemma has a conjugation
  for (const lemmaId of lemmaIds) {
    if (!conjugationIds.has(lemmaId)) {
      errors.push(`Lemma ${lemmaId} has no conjugation file`);
    }
  }

  // Check every conjugation has a lemma
  for (const conjugationId of conjugationIds) {
    if (!lemmaIds.has(conjugationId)) {
      warnings.push(`Conjugation ${conjugationId} has no lemma file`);
    }
  }
}

/** Run if called directly */
if (import.meta.url === `file://${process.argv[1]}`) {
  validateSource()
    .then((result) => {
      if (result.errors.length > 0) {
        console.error("Validation failed!");
        process.exit(1);
      }
    })
    .catch(console.error);
}
