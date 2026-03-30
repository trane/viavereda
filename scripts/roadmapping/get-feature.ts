#!/usr/bin/env node
// scripts/roadmapping/get-feature.ts
// Get a feature by ID (hot fields by default, full with --full flag)

import { readFeatures, extractHotFields } from "./utils.ts";
import type { Feature, FeatureHot } from "./types.ts";

function main(): void {
  const args = process.argv.slice(2);
  const showFull = args.includes("--full");
  const featureId = args.find((a) => !a.startsWith("--"));

  if (!featureId || args.includes("--help")) {
    console.log(`
Usage: node get-feature.ts <feature-id> [--full]

Get a feature by ID. Returns hot fields by default for token efficiency.

Arguments:
  <feature-id>  The feature ID to look up

Options:
  --full        Include cold fields (source_prd, timestamps, validation, etc.)

Examples:
  node get-feature.ts auth-a7b3c2-oauth-001-login-flow
  node get-feature.ts auth-a7b3c2-oauth-001-login-flow --full
`);
    process.exit(args.includes("--help") ? 0 : 1);
  }

  try {
    const { features } = readFeatures();
    const feature = features.find((f) => f.id === featureId);

    if (!feature) {
      console.error(`Feature not found: ${featureId}`);

      // Suggest similar features
      const similar = features.filter((f) => f.id.includes(featureId.split("-")[0])).slice(0, 5);

      if (similar.length > 0) {
        console.error(`\nDid you mean:`);
        for (const f of similar) {
          console.error(`  ${f.id}`);
        }
      }

      process.exit(1);
    }

    const output = showFull ? feature : extractHotFields(feature as Feature);
    console.log(JSON.stringify(output, null, 2));
  } catch (error) {
    console.error(`Error: ${error instanceof Error ? error.message : error}`);
    process.exit(1);
  }
}

main();
