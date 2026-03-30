#!/usr/bin/env node
/**
 * agent-prep.ts - Pre-flight script for Claude Code sessions
 *
 * Run BEFORE starting Claude to:
 * 1. Validate git status
 * 2. Run baseline tests (optional)
 * 3. Get next feature and update status
 * 4. Output TOON-formatted context for minimal token usage
 *
 * Usage:
 *   node agent-prep.ts                    # Auto-select next feature
 *   node agent-prep.ts --feature-id <id>  # Specific feature
 *   node agent-prep.ts --skip-baseline    # Skip baseline tests
 *   node agent-prep.ts --model haiku      # Suggest haiku model
 */

import { execSync, spawnSync } from "node:child_process";
import { readFileSync, writeFileSync, appendFileSync } from "node:fs";
import { resolve, dirname } from "node:path";
import { fileURLToPath } from "node:url";

const __dirname = dirname(fileURLToPath(import.meta.url));
const ROOT = resolve(__dirname, "..");
const FEATURES_PATH = resolve(ROOT, "docs/features.json");
const PROGRESS_PATH = resolve(ROOT, "docs/agent-progress.jsonl");

interface Feature {
  id: string;
  name: string;
  description?: string;
  status: string;
  depends_on?: string[];
  steps?: string[];
  verification?: string;
  deliverable?: string;
  complexity?: "simple" | "medium" | "complex";
  requires_human_review?: boolean;
}

interface FeaturesFile {
  features: Feature[];
}

// Parse CLI args
const args = process.argv.slice(2);
const featureIdArg = args.includes("--feature-id") ? args[args.indexOf("--feature-id") + 1] : null;
const skipBaseline = args.includes("--skip-baseline");
const modelHint = args.includes("--model") ? args[args.indexOf("--model") + 1] : null;

function exec(cmd: string): string {
  try {
    return execSync(cmd, { encoding: "utf-8", cwd: ROOT }).trim();
  } catch (e: unknown) {
    const error = e as { stdout?: Buffer; stderr?: Buffer };
    return error.stdout?.toString() || error.stderr?.toString() || "";
  }
}

function checkGitStatus(): boolean {
  const status = exec("git status --porcelain");
  if (status) {
    console.error("ERROR: Working tree not clean. Commit or stash changes first.");
    console.error(status);
    return false;
  }
  return true;
}

function runBaseline(): { passed: boolean; summary: string } {
  console.error("Running baseline tests...");

  // Determine test scope - for now assume iOS
  const result = spawnSync(
    "sh",
    [
      "-c",
      "xcodebuild test -scheme ViaVeredaApp -destination 'platform=iOS Simulator,name=iPhone 14 Pro' 2>&1 | xcsift -f toon",
    ],
    { cwd: ROOT, encoding: "utf-8", timeout: 300000 },
  );

  const output = result.stdout || "";
  const passed = result.status === 0;

  // Extract summary from xcsift toon output
  // Format varies, but typically includes test counts
  const summaryMatch = output.match(/tests?:\s*(\d+)\s*passed/i);
  const summary = summaryMatch ? `PASS(${summaryMatch[1]})` : passed ? "PASS" : "FAIL";

  return { passed, summary };
}

function getNextFeature(features: FeaturesFile): Feature | null {
  const completed = new Set(
    features.features.filter((f) => f.status === "completed").map((f) => f.id),
  );

  return (
    features.features.find(
      (f) => f.status === "pending" && (f.depends_on || []).every((dep) => completed.has(dep)),
    ) || null
  );
}

function getFeatureById(features: FeaturesFile, id: string): Feature | null {
  return features.features.find((f) => f.id === id) || null;
}

function updateFeatureStatus(features: FeaturesFile, featureId: string, status: string): void {
  const feature = features.features.find((f) => f.id === featureId);
  if (feature) {
    feature.status = status;
    writeFileSync(FEATURES_PATH, JSON.stringify(features, null, 2) + "\n");
  }
}

function logProgress(featureId: string, status: string): void {
  const entry = {
    timestamp: new Date().toISOString(),
    feature_id: featureId,
    status,
    agent: "claude-code",
  };
  appendFileSync(PROGRESS_PATH, JSON.stringify(entry) + "\n");
}

function determineTestCommand(feature: Feature): string {
  const stepsText = (feature.steps || []).join(" ").toLowerCase();
  const deliverable = (feature.deliverable || "").toLowerCase();
  const verification = (feature.verification || "").toLowerCase();

  if (stepsText.includes("scripts/") || deliverable.includes("scripts/")) {
    return "cd scripts && npm test";
  }
  if (
    stepsText.includes("docs/") &&
    !stepsText.includes(".swift") &&
    !deliverable.includes(".swift") &&
    (verification.includes("file_exists") || verification.includes("manual"))
  ) {
    return "N/A (docs-only)";
  }
  return "xcodebuild test -scheme ViaVeredaApp -destination 'platform=iOS Simulator,name=iPhone 14 Pro' 2>&1|xcsift -f toon";
}

function toTOON(feature: Feature, baseline: string, testCmd: string, model: string | null): string {
  const lines: string[] = [];

  lines.push(`=== AGENT CONTEXT ===`);
  lines.push(`F:${feature.id}`);
  lines.push(`N:${feature.name}`);
  if (feature.verification) lines.push(`V:${feature.verification}`);
  if (model) lines.push(`MODEL:${model}`);
  lines.push(`BASELINE:${baseline}`);
  lines.push(`TEST:${testCmd}`);
  lines.push(``);

  if (baseline === "PASS") lines.push("SKIP baseline tests, already passed");
  if (feature.steps && feature.steps.length > 0) {
    lines.push(`STEPS:`);
    feature.steps.forEach((step, i) => {
      // Compress step text
      const compressed = step.replace(/\s+/g, " ").trim();
      lines.push(`${i + 1}.${compressed}`);
    });
    lines.push(``);
  }

  if (feature.description) {
    lines.push(`DESC:${feature.description.replace(/\s+/g, " ").trim()}`);
    lines.push(``);
  }

  lines.push(`---`);
  lines.push(`Implement above. Commit with "Feature: {F}".`);
  lines.push(`Report: DONE|BLOCKED <reason>`);
  lines.push(`=== END CONTEXT ===`);

  return lines.join("\n");
}

// Main
async function main(): Promise<void> {
  // 1. Check git status
  if (!checkGitStatus()) {
    process.exit(1);
  }

  // 2. Load features
  const features: FeaturesFile = JSON.parse(readFileSync(FEATURES_PATH, "utf-8"));

  // 3. Get feature
  let feature: Feature | null;
  if (featureIdArg) {
    feature = getFeatureById(features, featureIdArg);
    if (!feature) {
      console.error(`ERROR: Feature not found: ${featureIdArg}`);
      process.exit(1);
    }
  } else {
    feature = getNextFeature(features);
    if (!feature) {
      console.error("No pending features with satisfied dependencies.");
      process.exit(0);
    }
  }

  console.error(`Selected feature: ${feature.id}`);

  // 4. Run baseline (optional)
  let baselineSummary = "SKIPPED";
  if (!skipBaseline) {
    const testCmd = determineTestCommand(feature);
    if (testCmd !== "N/A (docs-only)") {
      const baseline = runBaseline();
      baselineSummary = baseline.summary;
      if (!baseline.passed) {
        console.error("ERROR: Baseline tests failed. Fix before proceeding.");
        process.exit(1);
      }
    } else {
      baselineSummary = "N/A";
    }
  }

  // 5. Update status
  updateFeatureStatus(features, feature.id, "in_progress");
  logProgress(feature.id, "started");
  console.error(`Updated status: in_progress`);

  // 6. Determine model suggestion
  let suggestedModel = modelHint;
  if (!suggestedModel && feature.complexity === "simple") {
    suggestedModel = "haiku";
  }

  // 7. Output TOON context
  const testCmd = determineTestCommand(feature);
  const toon = toTOON(feature, baselineSummary, testCmd, suggestedModel);

  console.log("");
  console.log(toon);
  console.log("");
  console.error("Copy the above context and paste into Claude.");
}

main().catch((err) => {
  console.error(err);
  process.exit(1);
});
