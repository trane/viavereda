#!/usr/bin/env node
// scripts/roadmapping/archive-prd.ts
// Archive a completed PRD
//
// Usage: node archive-prd.ts docs/prd/example.md
//
// Verifies all features from that PRD are "completed",
// moves features to features-archive.json,
// moves PRD to docs/archive/prd/,
// and generates a changelog entry.

import {
  readFileSync,
  writeFileSync,
  existsSync,
  mkdirSync,
  renameSync,
  appendFileSync,
} from "node:fs";
import { join, basename, dirname } from "node:path";
import {
  readFeatures,
  writeFeatures,
  readPRD,
  logProgress,
  getTimestamp,
  PROJECT_ROOT,
  FEATURES_ARCHIVE_PATH,
} from "./utils.ts";
import type { Feature, FeaturesFile, FeatureStatus } from "./types.ts";

const ARCHIVE_DIR = join(PROJECT_ROOT, "docs/archive/prd");
const CHANGELOG_PATH = join(PROJECT_ROOT, "docs/CHANGELOG.md");

interface ArchiveFile {
  version: string;
  archived_at: string;
  features: Feature[];
}

function main(): void {
  const args = process.argv.slice(2);
  const prdPath = args.find((a) => !a.startsWith("--"));
  const dryRun = args.includes("--dry-run");
  const force = args.includes("--force");

  if (!prdPath || args.includes("--help")) {
    console.log(`
Usage: node archive-prd.ts <prd-path> [options]

Archive a completed PRD.

Arguments:
  <prd-path>  Path to PRD file (e.g., docs/prd/example.md)

Options:
  --dry-run   Preview changes without writing
  --force     Archive even if some features are not completed

This command:
  1. Verifies all features from the PRD are "completed"
  2. Updates feature status to "archived"
  3. Moves features to features-archive.json
  4. Moves PRD to docs/archive/prd/
  5. Appends entry to CHANGELOG.md

Examples:
  node archive-prd.ts docs/prd/auth.md
  node archive-prd.ts docs/prd/auth.md --dry-run
  node archive-prd.ts docs/prd/auth.md --force
`);
    process.exit(args.includes("--help") ? 0 : 1);
  }

  try {
    // Read and validate PRD
    const prd = readPRD(prdPath);
    const absolutePrdPath = prdPath.startsWith("/") ? prdPath : join(PROJECT_ROOT, prdPath);

    console.log(`PRD: ${prd.name}`);
    console.log(`Hash: ${prd.hash}`);
    console.log("");

    // Find all features from this PRD
    const data = readFeatures();
    const prdFeatures = data.features.filter((f) => f.source_prd === prdPath);

    if (prdFeatures.length === 0) {
      console.error(`No features found for PRD: ${prdPath}`);
      console.error("Make sure the PRD was parsed with parse-prd.ts first.");
      process.exit(1);
    }

    console.log(`Found ${prdFeatures.length} features from this PRD:`);
    console.log("");

    // Check completion status
    const statusCounts: Record<string, number> = {};
    const incompleteFeatures: Feature[] = [];

    for (const feature of prdFeatures) {
      statusCounts[feature.status] = (statusCounts[feature.status] || 0) + 1;

      const isComplete = feature.status === "completed" || feature.status === "archived";
      const statusIcon = isComplete ? "✓" : "○";
      console.log(`  ${statusIcon} ${feature.id} (${feature.status})`);

      if (!isComplete) {
        incompleteFeatures.push(feature);
      }
    }

    console.log("");
    console.log("Status summary:");
    for (const [status, count] of Object.entries(statusCounts).sort()) {
      console.log(`  ${status}: ${count}`);
    }
    console.log("");

    // Check if all features are completed
    if (incompleteFeatures.length > 0 && !force) {
      console.error(`Error: ${incompleteFeatures.length} feature(s) not completed:`);
      for (const f of incompleteFeatures) {
        console.error(`  ${f.id} (${f.status})`);
      }
      console.error("");
      console.error("Complete all features first, or use --force to archive anyway.");
      process.exit(1);
    }

    if (incompleteFeatures.length > 0 && force) {
      console.log(
        `Warning: Archiving with ${incompleteFeatures.length} incomplete feature(s) (--force)`,
      );
      console.log("");
    }

    // Prepare archive
    const timestamp = getTimestamp();
    const archiveDestPath = join(ARCHIVE_DIR, basename(prdPath));

    // Update feature statuses to archived
    const archivedFeatures: Feature[] = [];
    for (const feature of prdFeatures) {
      const updated: Feature = {
        ...feature,
        status: "archived" as FeatureStatus,
        timestamps: {
          ...feature.timestamps,
          updated_at: timestamp,
        },
      };
      archivedFeatures.push(updated);
    }

    // Generate changelog entry
    const changelogEntry = generateChangelogEntry(prd.name, archivedFeatures, timestamp);

    if (dryRun) {
      console.log("Dry run - no changes written");
      console.log("");
      console.log("Would perform:");
      console.log(`  1. Update ${archivedFeatures.length} features to "archived" status`);
      console.log(`  2. Move features to ${FEATURES_ARCHIVE_PATH}`);
      console.log(`  3. Remove features from features.json`);
      console.log(`  4. Move PRD: ${absolutePrdPath} → ${archiveDestPath}`);
      console.log(`  5. Append to CHANGELOG.md`);
      console.log("");
      console.log("Changelog entry:");
      console.log(changelogEntry);
      return;
    }

    // Create archive directory if needed
    if (!existsSync(ARCHIVE_DIR)) {
      mkdirSync(ARCHIVE_DIR, { recursive: true });
    }

    // Load or create archive file
    let archiveData: ArchiveFile;
    if (existsSync(FEATURES_ARCHIVE_PATH)) {
      const content = readFileSync(FEATURES_ARCHIVE_PATH, "utf-8");
      archiveData = JSON.parse(content);
    } else {
      archiveData = {
        version: "2.0",
        archived_at: timestamp,
        features: [],
      };
    }

    // Add archived features
    archiveData.features.push(...archivedFeatures);
    archiveData.archived_at = timestamp;

    // Write archive file
    writeFileSync(FEATURES_ARCHIVE_PATH, JSON.stringify(archiveData, null, 2), "utf-8");

    // Remove features from features.json
    const prdFeatureIds = new Set(prdFeatures.map((f) => f.id));
    data.features = data.features.filter((f) => !prdFeatureIds.has(f.id));
    writeFeatures(data);

    // Move PRD to archive
    if (existsSync(archiveDestPath)) {
      console.log(`Warning: Archive destination already exists: ${archiveDestPath}`);
      console.log("Overwriting...");
    }
    renameSync(absolutePrdPath, archiveDestPath);

    // Append to changelog
    appendToChangelog(changelogEntry);

    // Log progress
    logProgress({
      type: "roadmap",
      action: "archive_prd",
      prd: prdPath,
      features_generated: archivedFeatures.length,
    });

    console.log(`✓ Archived PRD: ${prd.name}`);
    console.log(`  Features archived: ${archivedFeatures.length}`);
    console.log(`  PRD moved to: ${archiveDestPath}`);
    console.log(`  Changelog updated`);
  } catch (error) {
    console.error(`Error: ${error instanceof Error ? error.message : error}`);
    process.exit(1);
  }
}

function generateChangelogEntry(prdName: string, features: Feature[], timestamp: string): string {
  const date = timestamp.split("T")[0];
  const title = prdName
    .split("-")
    .map((word) => word.charAt(0).toUpperCase() + word.slice(1))
    .join(" ");

  const lines = [
    `### Feature: ${title} (${date})`,
    `- **PRD**: \`${prdName}.md\``,
    `- **Features**: ${features.length} completed`,
  ];

  // Add feature list (abbreviated if too many)
  if (features.length <= 5) {
    for (const f of features) {
      lines.push(`  - ${f.title}`);
    }
  } else {
    for (const f of features.slice(0, 3)) {
      lines.push(`  - ${f.title}`);
    }
    lines.push(`  - ... and ${features.length - 3} more`);
  }

  lines.push(`- **Status**: Archived`);
  lines.push("");

  return lines.join("\n");
}

function appendToChangelog(entry: string): void {
  if (!existsSync(CHANGELOG_PATH)) {
    // Create changelog with header
    const header = `# Changelog

All notable changes to Via Vereda, documented through plan-based development.

`;
    writeFileSync(CHANGELOG_PATH, header + entry, "utf-8");
    return;
  }

  // Read existing changelog
  const content = readFileSync(CHANGELOG_PATH, "utf-8");

  // Find insertion point (after the current month header or at the start of content)
  const now = new Date();
  const yearMonth = `${now.getFullYear()}-${String(now.getMonth() + 1).padStart(2, "0")}`;
  const monthHeader = `## ${yearMonth}`;

  let newContent: string;

  if (content.includes(monthHeader)) {
    // Insert after the month header
    const headerIndex = content.indexOf(monthHeader);
    const headerEnd = content.indexOf("\n", headerIndex) + 1;
    newContent = content.slice(0, headerEnd) + "\n" + entry + content.slice(headerEnd);
  } else {
    // Find the first ## header and insert new month section before it
    const firstHeaderMatch = content.match(/\n## \d{4}-\d{2}/);
    if (firstHeaderMatch && firstHeaderMatch.index !== undefined) {
      const insertPoint = firstHeaderMatch.index + 1;
      newContent =
        content.slice(0, insertPoint) +
        `${monthHeader} (Current)\n\n` +
        entry +
        content.slice(insertPoint);
    } else {
      // No headers found, append at end
      newContent = content + `\n${monthHeader} (Current)\n\n` + entry;
    }
  }

  writeFileSync(CHANGELOG_PATH, newContent, "utf-8");
}

main();
