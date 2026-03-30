#!/usr/bin/env node
// scripts/roadmapping/check-prd-hash.ts
// Verify that a PRD has not changed since features were parsed from it

import { readFeatures, readPRD, PROJECT_ROOT } from "./utils.ts";
import { parseFeatureId } from "./types.ts";

function main(): void {
  const args = process.argv.slice(2);

  if (args.length === 0 || args.includes("--help")) {
    console.log(`
Usage: node check-prd-hash.ts <prd-path>

Verifies that a PRD has not changed since features were parsed from it.

Arguments:
  <prd-path>  Path to PRD file (e.g., docs/prd/auth.md)

Exit codes:
  0  PRD hash matches (safe to proceed)
  1  PRD hash differs (re-parse required)
  2  No features found for this PRD
`);
    process.exit(args.includes("--help") ? 0 : 1);
  }

  const prdPath = args[0];

  try {
    // Read and hash the PRD
    const prd = readPRD(prdPath);
    console.log(`PRD: ${prd.name}`);
    console.log(`Current hash: ${prd.hash}`);

    // Find features from this PRD
    const { features } = readFeatures();
    const prdFeatures = features.filter((f) => {
      const components = parseFeatureId(f.id);
      return components?.prdName === prd.name;
    });

    if (prdFeatures.length === 0) {
      console.log(`\nNo features found for PRD: ${prd.name}`);
      process.exit(2);
    }

    // Check if any feature has a different hash
    const storedHash = prdFeatures[0].source_prd_hash?.slice(0, 6);
    if (!storedHash) {
      console.log(`\nWarning: Features exist but have no stored hash (legacy format)`);
      console.log(`Consider re-parsing with: node scripts/roadmapping/parse-prd.ts ${prdPath}`);
      process.exit(0);
    }

    console.log(`Stored hash: ${storedHash}`);
    console.log(`Features: ${prdFeatures.length}`);

    if (prd.hash === storedHash) {
      console.log(`\n✓ PRD hash matches - safe to proceed`);
      process.exit(0);
    } else {
      console.log(`\n✗ PRD hash differs - re-parse required`);
      console.log(`\nThe PRD has changed since features were parsed.`);
      console.log(`To update features, run:`);
      console.log(`  node scripts/roadmapping/parse-prd.ts ${prdPath}`);
      process.exit(1);
    }
  } catch (error) {
    console.error(`Error: ${error instanceof Error ? error.message : error}`);
    process.exit(1);
  }
}

main();
