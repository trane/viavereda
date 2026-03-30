#!/usr/bin/env node
// scripts/roadmapping/parse-prd.ts
// Parse a PRD into features and write to features.json
//
// This script provides the infrastructure for PRD parsing.
// The actual feature extraction happens through agent conversation.
// Use --interactive for guided feature entry, or --features-file to import JSON.

import { readFileSync, existsSync } from "node:fs";
import {
  readFeatures,
  writeFeatures,
  readPRD,
  computeFullHash,
  validateTokenBudgets,
  logProgress,
  getTimestamp,
  toKebabCase,
  PROJECT_ROOT,
} from "./utils.ts";
import { generateFeatureId, type Feature, type FeatureStatus } from "./types.ts";
import { join } from "node:path";
import * as readline from "node:readline";

interface ExtractedFeature {
  title: string;
  category: string;
  acceptance_criteria: string[];
  depends_on?: string[];
  context?: {
    files?: { path: string; description: string }[];
    notes?: string;
  };
  validation?: {
    commands?: { cmd: string; expect: string }[];
    manual_checks?: string[];
  };
  source_excerpt?: string;
}

async function main(): Promise<void> {
  const args = process.argv.slice(2);
  const prdPath = args.find((a) => !a.startsWith("--"));
  const interactive = args.includes("--interactive");
  const featuresFile = args.find((a) => a.startsWith("--features-file="))?.split("=")[1];
  const dryRun = args.includes("--dry-run");

  if (!prdPath || args.includes("--help")) {
    console.log(`
Usage: node parse-prd.ts <prd-path> [options]

Parse a PRD into features and write to features.json.

Arguments:
  <prd-path>  Path to PRD file (e.g., docs/prd/auth.md)

Options:
  --interactive              Guided feature entry via prompts
  --features-file=<path>     Import features from JSON file
  --dry-run                  Validate and preview without writing

Workflow:
  1. Agent reads PRD and asks clarifying questions
  2. Agent extracts features with acceptance criteria
  3. Agent creates features JSON file
  4. Run: node parse-prd.ts docs/prd/example.md --features-file=extracted-features.json

Features JSON format:
  [
    {
      "title": "OAuth Login Flow",
      "category": "oauth",
      "acceptance_criteria": ["Criteria 1", "Criteria 2"],
      "depends_on": ["other-feature-id"],
      "context": {
        "files": [{"path": "src/auth.ts", "description": "Modify login()"}],
        "notes": "Uses PKCE flow"
      }
    }
  ]

Examples:
  node parse-prd.ts docs/prd/auth.md --features-file=auth-features.json
  node parse-prd.ts docs/prd/auth.md --interactive
  node parse-prd.ts docs/prd/auth.md --features-file=auth-features.json --dry-run
`);
    process.exit(args.includes("--help") ? 0 : 1);
  }

  try {
    // Read and hash the PRD
    const prd = readPRD(prdPath);
    const fullHash = computeFullHash(readFileSync(join(PROJECT_ROOT, prdPath), "utf-8"));

    console.log(`PRD: ${prd.name}`);
    console.log(`Hash: ${prd.hash} (${fullHash.slice(0, 16)}...)`);
    console.log("");

    let extractedFeatures: ExtractedFeature[];

    if (featuresFile) {
      // Load features from JSON file
      const featuresPath = featuresFile.startsWith("/")
        ? featuresFile
        : join(process.cwd(), featuresFile);

      if (!existsSync(featuresPath)) {
        console.error(`Features file not found: ${featuresPath}`);
        process.exit(1);
      }

      const content = readFileSync(featuresPath, "utf-8");
      extractedFeatures = JSON.parse(content);
      console.log(`Loaded ${extractedFeatures.length} features from ${featuresFile}`);
    } else if (interactive) {
      extractedFeatures = await interactiveEntry(prd.name);
    } else {
      console.log("No features provided. Use --features-file or --interactive.");
      console.log("");
      console.log("Typical workflow:");
      console.log("  1. Agent reads the PRD");
      console.log("  2. Agent asks clarifying questions");
      console.log("  3. Agent creates a features JSON file");
      console.log("  4. Run this script with --features-file");
      process.exit(1);
    }

    // Validate and convert to full features
    const timestamp = getTimestamp();
    const data = readFeatures();

    // Find highest sequence per category for this PRD
    const categorySequences = new Map<string, number>();
    for (const f of data.features) {
      if (f.source_prd === prdPath) {
        const seq = parseInt(f.id.split("-")[3], 10);
        const cat = f.category;
        categorySequences.set(cat, Math.max(categorySequences.get(cat) || 0, seq));
      }
    }

    const newFeatures: Feature[] = [];
    const warnings: string[] = [];

    for (const extracted of extractedFeatures) {
      // Get next sequence for this category
      const currentSeq = categorySequences.get(extracted.category) || 0;
      const nextSeq = currentSeq + 1;
      categorySequences.set(extracted.category, nextSeq);

      // Generate ID
      const slug = toKebabCase(extracted.title);
      const id = generateFeatureId(prd.name, prd.hash, extracted.category, nextSeq, slug);

      // Build full feature
      const feature: Feature = {
        id,
        title: extracted.title,
        status: "draft" as FeatureStatus,
        acceptance_criteria: extracted.acceptance_criteria,
        depends_on: extracted.depends_on || [],
        context: {
          files: extracted.context?.files || [],
          notes: extracted.context?.notes || "",
        },
        source_prd: prdPath,
        source_prd_hash: fullHash,
        source_excerpt: extracted.source_excerpt,
        category: extracted.category,
        validation: extracted.validation
          ? {
              commands: (extracted.validation.commands || []) as {
                cmd: string;
                expect: "exit 0" | `exit ${number}`;
              }[],
              manual_checks: extracted.validation.manual_checks || [],
            }
          : undefined,
        timestamps: {
          created_at: timestamp,
          updated_at: timestamp,
        },
      };

      // Validate token budgets
      const validation = validateTokenBudgets(feature);
      if (!validation.valid) {
        warnings.push(`${id}:`);
        for (const w of validation.warnings) {
          warnings.push(`  - ${w}`);
        }
      }

      newFeatures.push(feature);
    }

    // Print summary
    console.log("");
    console.log("Features to add:");
    for (const f of newFeatures) {
      console.log(`  ${f.id}`);
      console.log(`    Title: ${f.title}`);
      console.log(`    Category: ${f.category}`);
      console.log(`    Criteria: ${f.acceptance_criteria.length}`);
      console.log(`    Files: ${f.context.files.length}`);
    }

    if (warnings.length > 0) {
      console.log("");
      console.log("Token budget warnings:");
      for (const w of warnings) {
        console.log(`  ${w}`);
      }
    }

    if (dryRun) {
      console.log("");
      console.log("Dry run - no changes written");
      console.log("");
      console.log("Full feature JSON:");
      console.log(JSON.stringify(newFeatures, null, 2));
      return;
    }

    // Write features
    data.features.push(...newFeatures);
    writeFeatures(data);

    // Log progress
    logProgress({
      type: "roadmap",
      action: "parse_prd",
      prd: prdPath,
      features_generated: newFeatures.length,
    });

    console.log("");
    console.log(`✓ Added ${newFeatures.length} features to features.json`);
    console.log(`✓ Logged to agent-progress.jsonl`);
  } catch (error) {
    console.error(`Error: ${error instanceof Error ? error.message : error}`);
    process.exit(1);
  }
}

async function interactiveEntry(prdName: string): Promise<ExtractedFeature[]> {
  const rl = readline.createInterface({
    input: process.stdin,
    output: process.stdout,
  });

  const question = (prompt: string): Promise<string> =>
    new Promise((resolve) => rl.question(prompt, resolve));

  const features: ExtractedFeature[] = [];

  console.log("Interactive feature entry");
  console.log('Enter features one at a time. Type "done" when finished.');
  console.log("");

  while (true) {
    const title = await question('Feature title (or "done"): ');
    if (title.toLowerCase() === "done") break;

    const category = await question("Category: ");

    console.log("Enter acceptance criteria (one per line, empty line to finish):");
    const criteria: string[] = [];
    while (true) {
      const criterion = await question("  - ");
      if (!criterion) break;
      criteria.push(criterion);
    }

    const notes = await question("Context notes (optional): ");

    features.push({
      title,
      category,
      acceptance_criteria: criteria,
      context: notes ? { notes } : undefined,
    });

    console.log(`Added: ${title}`);
    console.log("");
  }

  rl.close();
  return features;
}

main();
