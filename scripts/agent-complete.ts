#!/usr/bin/env node
/**
 * agent-complete.ts - Post-flight script for Claude Code sessions
 *
 * Run AFTER Claude completes work to:
 * 1. Update feature status in features.json
 * 2. Log completion to agent-progress.jsonl
 * 3. Commit tracking files
 * 4. Clean up simulators
 *
 * Usage:
 *   node agent-complete.ts --feature-id <id> --status completed [--commit <sha>]
 *   node agent-complete.ts --feature-id <id> --status blocked --reason "description"
 *   node agent-complete.ts --feature-id <id> --status awaiting_review
 */

import { execSync } from "node:child_process";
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
  status: string;
  blocked_reason?: string;
  completed_at?: string;
  [key: string]: unknown;
}

interface FeaturesFile {
  features: Feature[];
}

// Parse CLI args
const args = process.argv.slice(2);

function getArg(name: string): string | null {
  const idx = args.indexOf(`--${name}`);
  return idx !== -1 && args[idx + 1] ? args[idx + 1] : null;
}

const featureId = getArg("feature-id");
const status = getArg("status");
const reason = getArg("reason");
const commitSha = getArg("commit");
const notes = getArg("notes");

function exec(cmd: string): string {
  try {
    return execSync(cmd, { encoding: "utf-8", cwd: ROOT }).trim();
  } catch (e: unknown) {
    const error = e as { stdout?: Buffer; stderr?: Buffer };
    return error.stdout?.toString() || error.stderr?.toString() || "";
  }
}

function updateFeature(features: FeaturesFile, id: string, updates: Partial<Feature>): boolean {
  const feature = features.features.find((f) => f.id === id);
  if (!feature) return false;

  Object.assign(feature, updates);
  writeFileSync(FEATURES_PATH, JSON.stringify(features, null, 2) + "\n");
  return true;
}

function logProgress(entry: Record<string, unknown>): void {
  appendFileSync(PROGRESS_PATH, JSON.stringify(entry) + "\n");
}

function cleanupSimulators(): void {
  console.log("Cleaning up simulators...");
  exec("xcrun simctl shutdown all");
  exec("xcrun simctl delete unavailable");
  console.log("Done.");
}

function commitTracking(featureId: string): void {
  console.log("Committing tracking files...");
  exec("git add docs/agent-progress.jsonl docs/features.json");
  exec(`git commit -m "chore: update tracking for ${featureId}"`);
  console.log("Done.");
}

// Main
function main(): void {
  if (!featureId) {
    console.error("ERROR: --feature-id is required");
    console.error(
      "Usage: node agent-complete.ts --feature-id <id> --status <completed|blocked|awaiting_review>",
    );
    process.exit(1);
  }

  if (!status || !["completed", "blocked", "awaiting_review"].includes(status)) {
    console.error("ERROR: --status must be one of: completed, blocked, awaiting_review");
    process.exit(1);
  }

  if (status === "blocked" && !reason) {
    console.error("ERROR: --reason is required when status is blocked");
    process.exit(1);
  }

  // Load features
  const features: FeaturesFile = JSON.parse(readFileSync(FEATURES_PATH, "utf-8"));

  // Update feature
  const updates: Partial<Feature> = { status };

  if (status === "completed") {
    updates.completed_at = new Date().toISOString();
  } else if (status === "blocked") {
    updates.blocked_reason = reason!;
  }

  if (!updateFeature(features, featureId, updates)) {
    console.error(`ERROR: Feature not found: ${featureId}`);
    process.exit(1);
  }

  console.log(`Updated ${featureId} → ${status}`);

  // Log progress
  const progressEntry: Record<string, unknown> = {
    timestamp: new Date().toISOString(),
    feature_id: featureId,
    status,
    agent: "claude-code",
  };

  if (commitSha) progressEntry.commit = commitSha;
  if (notes) progressEntry.notes = notes;
  if (reason) progressEntry.blocker = reason;

  logProgress(progressEntry);
  console.log("Logged to agent-progress.jsonl");

  // Cleanup simulators (only for iOS features)
  const feature = features.features.find((f) => f.id === featureId);
  const stepsText = ((feature?.steps as string[]) || []).join(" ").toLowerCase();
  if (!stepsText.includes("scripts/") && !stepsText.includes("docs/")) {
    cleanupSimulators();
  }

  // Commit tracking files
  commitTracking(featureId);

  // Summary
  console.log("");
  console.log("=== COMPLETE ===");
  console.log(`Feature: ${featureId}`);
  console.log(`Status: ${status}`);
  if (commitSha) console.log(`Commit: ${commitSha}`);
  console.log("================");
}

main();
