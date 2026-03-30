#!/usr/bin/env node
// scripts/roadmapping/approve-feature.ts
// Human approval to move feature from review to completed
//
// Usage: node approve-feature.ts <feature-id>
//
// Verifies feature is in "review" status, lists any manual_checks,
// prompts for confirmation, and updates status to "completed".

import * as readline from "node:readline";
import { readFeatures, writeFeatures, logProgress, getTimestamp } from "./utils.ts";
import { isValidTransition, type FeatureStatus } from "./types.ts";

async function main(): Promise<void> {
  const args = process.argv.slice(2);
  const featureId = args.find((a) => !a.startsWith("--"));
  const skipPrompt = args.includes("--yes") || args.includes("-y");
  const showChecks = args.includes("--show-checks");

  if (!featureId || args.includes("--help")) {
    console.log(`
Usage: node approve-feature.ts <feature-id> [options]

Human approval to move feature from review to completed.

Arguments:
  <feature-id>  The feature ID to approve

Options:
  --yes, -y       Skip confirmation prompt
  --show-checks   Only show manual checks without approving

Status flow:
  review → completed

This command:
  1. Verifies feature is in "review" status
  2. Lists any manual_checks from validation
  3. Prompts for confirmation (unless --yes)
  4. Updates status to "completed"
  5. Sets completed_at timestamp

Examples:
  node approve-feature.ts auth-a7b3c2-oauth-001-login-flow
  node approve-feature.ts auth-a7b3c2-oauth-001-login-flow --yes
  node approve-feature.ts auth-a7b3c2-oauth-001-login-flow --show-checks
`);
    process.exit(args.includes("--help") ? 0 : 1);
  }

  try {
    const data = readFeatures();
    const featureIndex = data.features.findIndex((f) => f.id === featureId);

    if (featureIndex === -1) {
      console.error(`Feature not found: ${featureId}`);

      // Suggest features in review status
      const reviewFeatures = data.features.filter((f) => f.status === "review");
      if (reviewFeatures.length > 0) {
        console.error(`\nFeatures awaiting review:`);
        for (const f of reviewFeatures.slice(0, 10)) {
          console.error(`  ${f.id}`);
        }
      }

      process.exit(1);
    }

    const feature = data.features[featureIndex];

    // Verify status is "review"
    if (feature.status !== "review") {
      console.error(`Error: Feature is not in review status`);
      console.error(`Current status: ${feature.status}`);

      if (feature.status === "in_progress") {
        console.error(`\nHint: Use update-feature.ts to move to review first:`);
        console.error(`  node update-feature.ts ${featureId} --status review`);
      } else if (feature.status === "completed") {
        console.error(`\nFeature is already completed.`);
      }

      process.exit(1);
    }

    // Show feature info
    console.log(`Feature: ${featureId}`);
    console.log(`Title: ${feature.title}`);
    console.log(`Status: ${feature.status}`);
    console.log("");

    // Show acceptance criteria
    console.log("Acceptance Criteria:");
    if (feature.acceptance_criteria?.length > 0) {
      for (let i = 0; i < feature.acceptance_criteria.length; i++) {
        console.log(`  ${i + 1}. ${feature.acceptance_criteria[i]}`);
      }
    } else {
      console.log("  (none defined)");
    }
    console.log("");

    // Show manual checks from validation
    const manualChecks = feature.validation?.manual_checks || [];
    if (manualChecks.length > 0) {
      console.log("Manual Checks Required:");
      for (let i = 0; i < manualChecks.length; i++) {
        console.log(`  □ ${manualChecks[i]}`);
      }
      console.log("");
    }

    // Show validation commands if any
    const validationCommands = feature.validation?.commands || [];
    if (validationCommands.length > 0) {
      console.log("Validation Commands (should have been run):");
      for (const cmd of validationCommands) {
        console.log(`  $ ${cmd.cmd}`);
        console.log(`    Expected: ${cmd.expect}`);
      }
      console.log("");
    }

    // If only showing checks, exit here
    if (showChecks) {
      return;
    }

    // Prompt for confirmation
    if (!skipPrompt) {
      const rl = readline.createInterface({
        input: process.stdin,
        output: process.stdout,
      });

      const answer = await new Promise<string>((resolve) => {
        rl.question("Approve this feature and mark as completed? [y/N] ", (ans) => {
          rl.close();
          resolve(ans);
        });
      });

      if (answer.toLowerCase() !== "y" && answer.toLowerCase() !== "yes") {
        console.log("Approval cancelled.");
        process.exit(0);
      }
    }

    // Update feature status
    const oldStatus = feature.status;
    feature.status = "completed" as FeatureStatus;

    if (feature.timestamps) {
      feature.timestamps.updated_at = getTimestamp();
      feature.timestamps.completed_at = getTimestamp();
    }

    // Write back
    writeFeatures(data);

    // Log progress
    logProgress({
      type: "roadmap",
      action: "update_status",
      feature: featureId,
      from: oldStatus as FeatureStatus,
      to: "completed" as FeatureStatus,
    });

    console.log(`✓ Approved ${featureId}`);
    console.log(`  Status: ${oldStatus} → completed`);
    console.log(`  Completed at: ${feature.timestamps?.completed_at || getTimestamp()}`);
  } catch (error) {
    console.error(`Error: ${error instanceof Error ? error.message : error}`);
    process.exit(1);
  }
}

main();
