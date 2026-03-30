#!/usr/bin/env node
// scripts/roadmapping/update-feature.ts
// Update a feature's status or other fields

import { readFeatures, writeFeatures, logProgress, getTimestamp } from "./utils.ts";
import { isValidTransition, type FeatureStatus } from "./types.ts";

const VALID_STATUSES: FeatureStatus[] = [
  "draft",
  "planned",
  "in_progress",
  "review",
  "completed",
  "archived",
];

function main(): void {
  const args = process.argv.slice(2);
  const featureId = args[0];
  const statusIndex = args.indexOf("--status");
  const newStatus = statusIndex >= 0 ? args[statusIndex + 1] : null;

  if (!featureId || args.includes("--help")) {
    console.log(`
Usage: node update-feature.ts <feature-id> --status <status>

Update a feature's status.

Arguments:
  <feature-id>  The feature ID to update

Options:
  --status <status>  New status (draft, planned, in_progress, review, completed, archived)

Status flow (linear, no backwards):
  draft → planned → in_progress → review → completed → archived

Examples:
  node update-feature.ts auth-a7b3c2-oauth-001-login-flow --status in_progress
  node update-feature.ts auth-a7b3c2-oauth-001-login-flow --status review
`);
    process.exit(args.includes("--help") ? 0 : 1);
  }

  if (!newStatus) {
    console.error("Error: --status is required");
    console.error("Run with --help for usage");
    process.exit(1);
  }

  if (!VALID_STATUSES.includes(newStatus as FeatureStatus)) {
    console.error(`Error: Invalid status "${newStatus}"`);
    console.error(`Valid statuses: ${VALID_STATUSES.join(", ")}`);
    process.exit(1);
  }

  try {
    const data = readFeatures();
    const featureIndex = data.features.findIndex((f) => f.id === featureId);

    if (featureIndex === -1) {
      console.error(`Feature not found: ${featureId}`);
      process.exit(1);
    }

    const feature = data.features[featureIndex];
    const oldStatus = feature.status;

    // Validate transition
    if (!isValidTransition(oldStatus as FeatureStatus, newStatus as FeatureStatus)) {
      console.error(`Error: Invalid status transition`);
      console.error(`Cannot go from "${oldStatus}" to "${newStatus}"`);
      console.error(
        `Valid transitions from "${oldStatus}": ${getValidNextStatuses(oldStatus as FeatureStatus)}`,
      );
      process.exit(1);
    }

    // Check dependencies if moving to in_progress
    if (newStatus === "in_progress" && feature.depends_on?.length > 0) {
      const blockers = checkDependencies(feature.depends_on, data.features);
      if (blockers.length > 0) {
        console.error(`Error: Cannot start feature - dependencies not completed:`);
        for (const blocker of blockers) {
          console.error(`  ${blocker.id} (${blocker.status})`);
        }
        process.exit(1);
      }
    }

    // Update feature
    feature.status = newStatus as FeatureStatus;
    if (feature.timestamps) {
      feature.timestamps.updated_at = getTimestamp();
      if (newStatus === "completed") {
        feature.timestamps.completed_at = getTimestamp();
      }
    }

    // Write back
    writeFeatures(data);

    // Log progress
    logProgress({
      type: "roadmap",
      action: "update_status",
      feature: featureId,
      from: oldStatus as FeatureStatus,
      to: newStatus as FeatureStatus,
    });

    console.log(`✓ Updated ${featureId}`);
    console.log(`  Status: ${oldStatus} → ${newStatus}`);
  } catch (error) {
    console.error(`Error: ${error instanceof Error ? error.message : error}`);
    process.exit(1);
  }
}

function getValidNextStatuses(status: FeatureStatus): string {
  const transitions: Record<FeatureStatus, FeatureStatus[]> = {
    draft: ["planned"],
    planned: ["in_progress"],
    in_progress: ["review"],
    review: ["completed"],
    completed: ["archived"],
    archived: [],
  };
  const next = transitions[status];
  return next.length > 0 ? next.join(", ") : "(none - terminal state)";
}

function checkDependencies(
  dependsOn: string[],
  allFeatures: any[],
): { id: string; status: string }[] {
  const blockers: { id: string; status: string }[] = [];

  for (const depId of dependsOn) {
    const dep = allFeatures.find((f) => f.id === depId);
    if (!dep) {
      blockers.push({ id: depId, status: "not found" });
    } else if (dep.status !== "completed" && dep.status !== "archived") {
      blockers.push({ id: depId, status: dep.status });
    }
  }

  return blockers;
}

main();
