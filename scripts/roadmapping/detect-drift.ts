#!/usr/bin/env node
// scripts/roadmapping/detect-drift.ts
// Detect drift between features and the current git state
//
// Drift detection scope (per spec):
// - Semantic drift only (PRD requirements, architecture, behavior)
// - Ignore implementation details
// - Check at session start, compare against tagged releases
// - Auto-reconcile trivial drift (typos, renames)
// - Flag semantic drift for human review

import { execSync } from "node:child_process";
import { existsSync, readFileSync } from "node:fs";
import { join, basename } from "node:path";
import {
  readFeatures,
  writeFeatures,
  readPRD,
  computeHash,
  logProgress,
  getTimestamp,
  PROJECT_ROOT,
  PRD_DIR,
} from "./utils.ts";
import { parseFeatureId, type Feature } from "./types.ts";

/**
 * Drift types
 */
type DriftType = "trivial" | "semantic";

/**
 * Drift category for detailed classification
 */
type DriftCategory =
  | "file_moved" // File moved to a new location
  | "file_deleted" // File no longer exists
  | "file_renamed" // File renamed (similar content)
  | "prd_modified" // PRD hash changed
  | "prd_deleted" // PRD file deleted
  | "dependency_missing" // Depends on non-existent feature
  | "typo_in_path"; // Minor path typo (auto-fixable)

/**
 * Individual drift finding
 */
interface DriftFinding {
  type: DriftType;
  category: DriftCategory;
  description: string;
  oldValue?: string;
  newValue?: string;
  autoFixable: boolean;
  suggestedAction: string;
}

/**
 * Drift report for a single feature
 */
interface FeatureDriftReport {
  featureId: string;
  featureTitle: string;
  status: string;
  findings: DriftFinding[];
  hasTrivialDrift: boolean;
  hasSemanticDrift: boolean;
}

/**
 * Full drift report
 */
interface DriftReport {
  timestamp: string;
  totalFeatures: number;
  featuresWithDrift: number;
  trivialDriftCount: number;
  semanticDriftCount: number;
  features: FeatureDriftReport[];
}

function main(): void {
  const args = process.argv.slice(2);
  const fix = args.includes("--fix");
  const prdFilter = args.find((a) => a.startsWith("--prd="))?.split("=")[1];
  const featureFilter = args.find((a) => a.startsWith("--feature="))?.split("=")[1];
  const jsonOutput = args.includes("--json");
  const verbose = args.includes("--verbose");

  if (args.includes("--help")) {
    console.log(`
Usage: node detect-drift.ts [options]

Detect drift between features and the current git state.

Options:
  --fix                Auto-reconcile trivial drift (update file paths, etc.)
  --prd=<path>         Check only features from a specific PRD
  --feature=<id>       Check only a specific feature
  --json               Output as JSON (for machine consumption)
  --verbose            Show detailed progress

Drift Types:
  trivial    Auto-reconcilable issues (file moved/renamed, typos)
  semantic   Requires human review (PRD modified, file deleted)

Drift Categories:
  file_moved        File moved to a new location (trivial if found)
  file_renamed      File renamed with similar content (trivial)
  file_deleted      File no longer exists (semantic)
  prd_modified      PRD content hash changed (semantic)
  prd_deleted       PRD file was deleted (semantic)
  dependency_missing  Depends on non-existent feature (semantic)
  typo_in_path      Minor path typo in context.files (trivial)

Exit Codes:
  0   No drift detected (or all drift was auto-fixed with --fix)
  1   Semantic drift detected (requires human review)
  2   Error during execution

Examples:
  # Check all features
  node detect-drift.ts

  # Check and auto-fix trivial drift
  node detect-drift.ts --fix

  # Check only features from a specific PRD
  node detect-drift.ts --prd=docs/prd/auth.md

  # Check a specific feature
  node detect-drift.ts --feature=auth-a7b3c2-oauth-001-login-flow

  # JSON output for CI integration
  node detect-drift.ts --json
`);
    process.exit(0);
  }

  try {
    const report = detectDrift({ prdFilter, featureFilter, verbose });

    if (jsonOutput) {
      console.log(JSON.stringify(report, null, 2));
    } else {
      printReport(report, verbose);
    }

    // Handle --fix for trivial drift
    if (fix && report.trivialDriftCount > 0) {
      const fixedCount = applyTrivialFixes(report, verbose);
      if (!jsonOutput) {
        console.log("");
        console.log(`✓ Applied ${fixedCount} trivial fix(es)`);
      }
    }

    // Exit with appropriate code
    if (report.semanticDriftCount > 0) {
      process.exit(1);
    }
    process.exit(0);
  } catch (error) {
    console.error(`Error: ${error instanceof Error ? error.message : error}`);
    process.exit(2);
  }
}

/**
 * Detect drift for all features (or filtered subset)
 */
function detectDrift(options: {
  prdFilter?: string;
  featureFilter?: string;
  verbose?: boolean;
}): DriftReport {
  const { prdFilter, featureFilter, verbose } = options;
  const { features } = readFeatures();

  const report: DriftReport = {
    timestamp: getTimestamp(),
    totalFeatures: 0,
    featuresWithDrift: 0,
    trivialDriftCount: 0,
    semanticDriftCount: 0,
    features: [],
  };

  // Filter features
  let targetFeatures = features;

  if (featureFilter) {
    targetFeatures = features.filter((f) => f.id === featureFilter);
    if (targetFeatures.length === 0) {
      throw new Error(`Feature not found: ${featureFilter}`);
    }
  } else if (prdFilter) {
    targetFeatures = features.filter((f) => f.source_prd === prdFilter);
    if (targetFeatures.length === 0) {
      throw new Error(`No features found for PRD: ${prdFilter}`);
    }
  }

  report.totalFeatures = targetFeatures.length;

  if (verbose) {
    console.log(`Checking ${targetFeatures.length} feature(s)...`);
    console.log("");
  }

  // Check each feature
  for (const feature of targetFeatures) {
    const featureReport = checkFeatureDrift(feature, features, verbose);

    if (featureReport.findings.length > 0) {
      report.featuresWithDrift++;
      report.features.push(featureReport);

      if (featureReport.hasTrivialDrift) {
        report.trivialDriftCount += featureReport.findings.filter(
          (f) => f.type === "trivial",
        ).length;
      }
      if (featureReport.hasSemanticDrift) {
        report.semanticDriftCount += featureReport.findings.filter(
          (f) => f.type === "semantic",
        ).length;
      }
    }
  }

  return report;
}

/**
 * Check a single feature for drift
 */
function checkFeatureDrift(
  feature: Feature,
  allFeatures: Feature[],
  verbose?: boolean,
): FeatureDriftReport {
  const findings: DriftFinding[] = [];

  if (verbose) {
    console.log(`  Checking: ${feature.id}`);
  }

  // 1. Check if context files still exist
  if (feature.context?.files) {
    for (const file of feature.context.files) {
      const finding = checkFileDrift(file.path);
      if (finding) {
        findings.push(finding);
      }
    }
  }

  // 2. Check if PRD hash has changed
  if (feature.source_prd && feature.source_prd_hash) {
    const prdFinding = checkPrdDrift(feature.source_prd, feature.source_prd_hash);
    if (prdFinding) {
      findings.push(prdFinding);
    }
  }

  // 3. Check if dependencies exist
  if (feature.depends_on?.length > 0) {
    for (const depId of feature.depends_on) {
      const depExists = allFeatures.some((f) => f.id === depId);
      if (!depExists) {
        findings.push({
          type: "semantic",
          category: "dependency_missing",
          description: `Dependency feature not found: ${depId}`,
          oldValue: depId,
          autoFixable: false,
          suggestedAction: `Remove dependency or create the missing feature`,
        });
      }
    }
  }

  return {
    featureId: feature.id,
    featureTitle: feature.title,
    status: feature.status,
    findings,
    hasTrivialDrift: findings.some((f) => f.type === "trivial"),
    hasSemanticDrift: findings.some((f) => f.type === "semantic"),
  };
}

/**
 * Check if a file path has drifted
 */
function checkFileDrift(filePath: string): DriftFinding | null {
  const absolutePath = join(PROJECT_ROOT, filePath);

  // File exists - no drift
  if (existsSync(absolutePath)) {
    return null;
  }

  // File doesn't exist - try to find it
  const fileName = basename(filePath);

  // Try to find the file using git ls-files
  try {
    const gitFiles = execSync(`git ls-files "*${fileName}"`, {
      cwd: PROJECT_ROOT,
      encoding: "utf-8",
    })
      .trim()
      .split("\n")
      .filter(Boolean);

    if (gitFiles.length === 1) {
      // Found exactly one match - likely moved
      return {
        type: "trivial",
        category: "file_moved",
        description: `File moved: ${filePath} → ${gitFiles[0]}`,
        oldValue: filePath,
        newValue: gitFiles[0],
        autoFixable: true,
        suggestedAction: `Update path to: ${gitFiles[0]}`,
      };
    } else if (gitFiles.length > 1) {
      // Multiple matches - could be renamed or there are duplicates
      return {
        type: "trivial",
        category: "file_renamed",
        description: `File possibly moved: ${filePath}. Candidates: ${gitFiles.join(", ")}`,
        oldValue: filePath,
        newValue: gitFiles[0], // Use first match as suggestion
        autoFixable: false,
        suggestedAction: `Manually verify correct path from: ${gitFiles.join(", ")}`,
      };
    }
  } catch {
    // git command failed - fall through to deleted
  }

  // Check for typos using fuzzy matching on directory
  const typoMatch = findTypoMatch(filePath);
  if (typoMatch) {
    return {
      type: "trivial",
      category: "typo_in_path",
      description: `Possible typo in path: ${filePath} → ${typoMatch}`,
      oldValue: filePath,
      newValue: typoMatch,
      autoFixable: true,
      suggestedAction: `Update path to: ${typoMatch}`,
    };
  }

  // File is truly deleted
  return {
    type: "semantic",
    category: "file_deleted",
    description: `File no longer exists: ${filePath}`,
    oldValue: filePath,
    autoFixable: false,
    suggestedAction: `Remove from context or create the file`,
  };
}

/**
 * Check if PRD has drifted
 */
function checkPrdDrift(prdPath: string, storedHash: string): DriftFinding | null {
  const absolutePath = prdPath.startsWith("/") ? prdPath : join(PROJECT_ROOT, prdPath);

  if (!existsSync(absolutePath)) {
    return {
      type: "semantic",
      category: "prd_deleted",
      description: `PRD file no longer exists: ${prdPath}`,
      oldValue: prdPath,
      autoFixable: false,
      suggestedAction: `Archive features or restore the PRD`,
    };
  }

  try {
    const content = readFileSync(absolutePath, "utf-8");
    const currentHash = computeHash(content);

    // Compare first 6 characters (standard short hash)
    const shortStoredHash = storedHash.slice(0, 6);
    const shortCurrentHash = currentHash.slice(0, 6);

    if (shortStoredHash !== shortCurrentHash) {
      return {
        type: "semantic",
        category: "prd_modified",
        description: `PRD content changed: ${prdPath} (hash: ${shortStoredHash} → ${shortCurrentHash})`,
        oldValue: shortStoredHash,
        newValue: shortCurrentHash,
        autoFixable: false,
        suggestedAction: `Re-parse PRD with: node scripts/roadmapping/parse-prd.ts ${prdPath}`,
      };
    }
  } catch (error) {
    // Error reading PRD - treat as semantic issue
    return {
      type: "semantic",
      category: "prd_modified",
      description: `Error reading PRD: ${prdPath}`,
      oldValue: prdPath,
      autoFixable: false,
      suggestedAction: `Check PRD file integrity`,
    };
  }

  return null;
}

/**
 * Find typo matches using simple heuristics
 */
function findTypoMatch(filePath: string): string | null {
  // Try common typo corrections
  const corrections = [
    // Common typos
    (p: string) => p.replace(/teh/g, "the"),
    (p: string) => p.replace(/src\//g, "Sources/"),
    (p: string) => p.replace(/Sources\//g, "src/"),
    (p: string) => p.replace(/test\//g, "tests/"),
    (p: string) => p.replace(/tests\//g, "test/"),
    (p: string) => p.replace(/\.ts$/g, ".tsx"),
    (p: string) => p.replace(/\.tsx$/g, ".ts"),
    (p: string) => p.replace(/\.js$/g, ".ts"),
  ];

  for (const correction of corrections) {
    const corrected = correction(filePath);
    if (corrected !== filePath && existsSync(join(PROJECT_ROOT, corrected))) {
      return corrected;
    }
  }

  return null;
}

/**
 * Print the drift report to console
 */
function printReport(report: DriftReport, verbose?: boolean): void {
  console.log("Drift Detection Report");
  console.log("======================");
  console.log("");
  console.log(`Timestamp: ${report.timestamp}`);
  console.log(`Features checked: ${report.totalFeatures}`);
  console.log(`Features with drift: ${report.featuresWithDrift}`);
  console.log("");

  if (report.featuresWithDrift === 0) {
    console.log("✓ No drift detected");
    return;
  }

  console.log("Summary:");
  console.log(`  Trivial drift (auto-fixable): ${report.trivialDriftCount}`);
  console.log(`  Semantic drift (needs review): ${report.semanticDriftCount}`);
  console.log("");

  // Group by drift type
  const trivialFeatures = report.features.filter((f) => f.hasTrivialDrift && !f.hasSemanticDrift);
  const semanticFeatures = report.features.filter((f) => f.hasSemanticDrift);

  if (trivialFeatures.length > 0) {
    console.log("Trivial Drift (--fix to auto-reconcile):");
    console.log("-".repeat(40));
    for (const feature of trivialFeatures) {
      console.log(`\n  ${feature.featureId}`);
      console.log(`  Title: ${feature.featureTitle}`);
      console.log(`  Status: ${feature.status}`);
      for (const finding of feature.findings.filter((f) => f.type === "trivial")) {
        console.log(`    → [${finding.category}] ${finding.description}`);
        if (verbose && finding.suggestedAction) {
          console.log(`      Action: ${finding.suggestedAction}`);
        }
      }
    }
    console.log("");
  }

  if (semanticFeatures.length > 0) {
    console.log("Semantic Drift (requires human review):");
    console.log("-".repeat(40));
    for (const feature of semanticFeatures) {
      console.log(`\n  ${feature.featureId}`);
      console.log(`  Title: ${feature.featureTitle}`);
      console.log(`  Status: ${feature.status}`);
      for (const finding of feature.findings.filter((f) => f.type === "semantic")) {
        console.log(`    ✗ [${finding.category}] ${finding.description}`);
        console.log(`      Action: ${finding.suggestedAction}`);
      }
      // Also show trivial findings if present
      for (const finding of feature.findings.filter((f) => f.type === "trivial")) {
        console.log(`    → [${finding.category}] ${finding.description}`);
      }
    }
    console.log("");
  }
}

/**
 * Apply trivial fixes to features
 */
function applyTrivialFixes(report: DriftReport, verbose?: boolean): number {
  const data = readFeatures();
  let fixedCount = 0;

  for (const featureReport of report.features) {
    const featureIndex = data.features.findIndex((f) => f.id === featureReport.featureId);
    if (featureIndex === -1) continue;

    const feature = data.features[featureIndex];
    let modified = false;

    for (const finding of featureReport.findings) {
      if (!finding.autoFixable || finding.type !== "trivial") continue;

      // Apply fix based on category
      switch (finding.category) {
        case "file_moved":
        case "file_renamed":
        case "typo_in_path":
          if (finding.oldValue && finding.newValue && feature.context?.files) {
            const fileIndex = feature.context.files.findIndex((f) => f.path === finding.oldValue);
            if (fileIndex !== -1) {
              feature.context.files[fileIndex].path = finding.newValue;
              modified = true;
              fixedCount++;
              if (verbose) {
                console.log(`  Fixed: ${finding.oldValue} → ${finding.newValue}`);
              }
            }
          }
          break;
      }
    }

    if (modified) {
      // Update timestamp
      if (feature.timestamps) {
        feature.timestamps.updated_at = getTimestamp();
      }
    }
  }

  if (fixedCount > 0) {
    writeFeatures(data);

    // Log progress
    logProgress({
      type: "roadmap",
      action: "update_status",
      feature: `drift-fix:${fixedCount}`,
    });
  }

  return fixedCount;
}

main();
