#!/usr/bin/env node
// scripts/roadmapping/migrate-features.ts
// Migrate existing features.json to the new roadmapping schema
//
// This adds nullable fields: source_prd, source_prd_hash, acceptance_criteria,
// validation, context, timestamps

import { readFileSync, writeFileSync, existsSync, copyFileSync } from "node:fs";
import { join } from "node:path";
import { PROJECT_ROOT, getTimestamp } from "./utils.ts";

const FEATURES_PATH = join(PROJECT_ROOT, "docs/features.json");
const BACKUP_PATH = join(PROJECT_ROOT, "docs/features.json.backup");

interface LegacyFeature {
  id: string;
  name: string;
  description: string;
  phase?: string;
  requires_human_review?: boolean;
  deliverable?: string | null;
  verification?: string;
  source_line?: number;
  steps?: string[];
  depends_on?: string[];
  status: string;
  completed_at?: string;
  note?: string;
  notes?: string;
}

interface LegacyFeaturesFile {
  version: string;
  source?: string;
  created_at?: string;
  schema?: {
    status_values?: string[];
    verification_types?: string[];
    progressive_disclosure?: Record<string, any>;
  };
  features: LegacyFeature[];
}

function main(): void {
  const args = process.argv.slice(2);
  const dryRun = args.includes("--dry-run");
  const force = args.includes("--force");

  if (args.includes("--help")) {
    console.log(`
Usage: node migrate-features.ts [options]

Migrate existing features.json to the new roadmapping schema.

Options:
  --dry-run   Preview changes without writing
  --force     Skip confirmation prompt

Migration adds these fields to each feature:
  - source_prd (nullable)
  - source_prd_hash (nullable)
  - acceptance_criteria (from steps if available)
  - validation (from verification if available)
  - context (empty by default)
  - timestamps (created_at, updated_at)

The original file is backed up to features.json.backup
`);
    process.exit(0);
  }

  if (!existsSync(FEATURES_PATH)) {
    console.error("features.json not found");
    process.exit(1);
  }

  // Read existing file
  const content = readFileSync(FEATURES_PATH, "utf-8");
  const legacy: LegacyFeaturesFile = JSON.parse(content);

  console.log(`Found ${legacy.features.length} features`);
  console.log(`Current version: ${legacy.version}`);
  console.log("");

  // Check if already migrated
  const alreadyMigrated = legacy.features.some(
    (f) => "acceptance_criteria" in f || "timestamps" in f,
  );

  if (alreadyMigrated && !force) {
    console.log("Some features appear to already have new schema fields.");
    console.log("Use --force to migrate anyway.");
    process.exit(1);
  }

  // Migrate features
  const timestamp = getTimestamp();
  const migratedFeatures = legacy.features.map((f) => migrateFeature(f, legacy.source, timestamp));

  // Build new file structure
  const newFile = {
    version: "2.0",
    features: migratedFeatures,
  };

  // Print summary
  console.log("Migration summary:");
  console.log(`  Features: ${migratedFeatures.length}`);
  console.log(`  New version: 2.0`);
  console.log("");

  // Show sample
  console.log("Sample migrated feature:");
  console.log(JSON.stringify(migratedFeatures[0], null, 2).split("\n").slice(0, 25).join("\n"));
  console.log("  ...");
  console.log("");

  if (dryRun) {
    console.log("Dry run - no changes written");
    return;
  }

  // Backup original
  copyFileSync(FEATURES_PATH, BACKUP_PATH);
  console.log(`✓ Backed up to ${BACKUP_PATH}`);

  // Write migrated file
  writeFileSync(FEATURES_PATH, JSON.stringify(newFile, null, 2), "utf-8");
  console.log(`✓ Migrated features.json to version 2.0`);
}

function migrateFeature(
  legacy: LegacyFeature,
  sourcePrd: string | undefined,
  timestamp: string,
): Record<string, any> {
  // Map legacy status to new status
  const statusMap: Record<string, string> = {
    pending: "planned",
    in_progress: "in_progress",
    blocked: "in_progress", // Blocked features stay in_progress, need human attention
    awaiting_review: "review",
    completed: "completed",
  };

  const newStatus = statusMap[legacy.status] || legacy.status;

  // Convert steps to acceptance criteria
  // Steps are implementation steps, but they're the closest we have to criteria
  // Mark them as converted so they can be reviewed
  const acceptanceCriteria = legacy.steps
    ? legacy.steps.map((s) => s.replace(/^- \[ \] /, "").trim())
    : [`${legacy.name} implemented per ${legacy.description}`];

  // Build context from deliverable and notes
  const contextNotes = [legacy.note, legacy.notes, legacy.deliverable]
    .filter(Boolean)
    .join("; ")
    .slice(0, 200);

  // Build validation from verification type
  const validation = legacy.verification
    ? {
        commands: getValidationCommands(legacy.verification),
        manual_checks: legacy.requires_human_review ? ["Human review required"] : [],
      }
    : undefined;

  return {
    // Hot fields
    id: legacy.id,
    title: legacy.name,
    status: newStatus,
    acceptance_criteria: acceptanceCriteria.slice(0, 5), // Enforce limit
    depends_on: legacy.depends_on || [],
    context: {
      files: [],
      notes: contextNotes,
    },

    // Cold fields
    source_prd: sourcePrd || null,
    source_prd_hash: null, // Cannot compute without original PRD
    category: legacy.phase || "uncategorized",
    validation,
    timestamps: {
      created_at: legacy.completed_at || timestamp,
      updated_at: timestamp,
      completed_at: legacy.status === "completed" ? legacy.completed_at : undefined,
    },

    // Preserve legacy fields for reference (will be removed in future)
    _legacy: {
      description: legacy.description,
      phase: legacy.phase,
      verification: legacy.verification,
      source_line: legacy.source_line,
      deliverable: legacy.deliverable,
    },
  };
}

function getValidationCommands(verificationType: string): { cmd: string; expect: string }[] {
  const commands: Record<string, { cmd: string; expect: string }[]> = {
    build_succeeds: [
      {
        cmd: 'xcodebuild build -scheme ViaVeredaApp -destination "platform=iOS Simulator,name=iPhone 14 Pro" 2>&1 | xcsift -f toon',
        expect: "exit 0",
      },
    ],
    tests_pass: [
      {
        cmd: 'xcodebuild test -scheme ViaVeredaApp -destination "platform=iOS Simulator,name=iPhone 14 Pro" 2>&1 | xcsift -f toon',
        expect: "exit 0",
      },
    ],
    viewinspector_test: [
      {
        cmd: 'xcodebuild test -scheme ViaVeredaApp -destination "platform=iOS Simulator,name=iPhone 14 Pro" 2>&1 | xcsift -f toon',
        expect: "exit 0",
      },
    ],
    file_exists: [],
    manual: [],
  };

  return commands[verificationType] || [];
}

main();
