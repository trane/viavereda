#!/usr/bin/env node
// scripts/agent-init.ts
/**
 * Agent Session Initialization
 *
 * Run this at the start of each agent session to:
 * 1. Verify working directory and git status
 * 2. Run baseline tests (optional, use --skip-tests)
 * 3. Review recent progress entries
 * 4. Find the next pending feature from features.json
 * 5. Output a session briefing
 *
 * Usage:
 *   cd scripts && node agent-init.ts              # Full init with tests
 *   cd scripts && node agent-init.ts --skip-tests # Skip baseline tests
 *   cd scripts && node agent-init.ts --json       # Output JSON instead of text
 *
 * Reference: https://www.anthropic.com/engineering/effective-harnesses-for-long-running-agents
 */

import { readFileSync, existsSync } from "node:fs";
import { execSync } from "node:child_process";
import { join, dirname } from "node:path";
import { fileURLToPath } from "node:url";

const __dirname = dirname(fileURLToPath(import.meta.url));
const PROJECT_ROOT = join(__dirname, "..");

interface Feature {
  id: string;
  name: string;
  description: string;
  phase: string;
  requires_human_review: boolean;
  deliverable: string | null;
  verification: string;
  source_line: number;
  steps: string[];
  status: string;
  depends_on?: string[];
  blocked_reason?: string;
  completed_at?: string;
  completed_commit?: string;
}

interface FeaturesFile {
  version: string;
  source: string;
  features: Feature[];
}

interface ProgressEntry {
  timestamp: string;
  session: number;
  feature_id: string;
  status: string;
  commit?: string;
  blocker?: string;
  notes?: string;
  agent?: string;
}

interface ProgressiveDisclosure {
  read_first: string;
  reason: string;
}

interface SessionBriefing {
  environment: {
    working_directory: string;
    git_branch: string;
    git_clean: boolean;
    uncommitted_changes: string[];
  };
  baseline: {
    tests_passed: boolean | null;
    skipped: boolean;
    error?: string;
  };
  recent_progress: ProgressEntry[];
  next_feature: Feature | null;
  progressive_disclosure: ProgressiveDisclosure | null;
  blocked_features: Feature[];
  awaiting_review: Feature[];
  stats: {
    total: number;
    completed: number;
    pending: number;
    blocked: number;
    awaiting_review: number;
    in_progress: number;
  };
}

function getGitStatus(): { branch: string; clean: boolean; changes: string[] } {
  try {
    const branch = execSync("git branch --show-current", {
      cwd: PROJECT_ROOT,
      encoding: "utf8",
    }).trim();

    const status = execSync("git status --porcelain", {
      cwd: PROJECT_ROOT,
      encoding: "utf8",
    });

    const changes = status
      .trim()
      .split("\n")
      .filter((line) => line.length > 0);

    return {
      branch,
      clean: changes.length === 0,
      changes,
    };
  } catch {
    return { branch: "unknown", clean: false, changes: ["Error reading git status"] };
  }
}

function runBaselineTests(): { passed: boolean; error?: string } {
  try {
    console.log("Running baseline tests...\n");
    execSync(
      "xcodebuild test -workspace viavereda.xcworkspace -scheme ViaVeredaApp -destination 'platform=iOS Simulator,name=iPhone 14 Pro' -quiet 2>&1",
      {
        cwd: PROJECT_ROOT,
        encoding: "utf8",
        stdio: "pipe",
      },
    );
    return { passed: true };
  } catch (error) {
    const message = error instanceof Error ? error.message : String(error);
    return { passed: false, error: message.slice(0, 500) };
  }
}

function loadFeatures(): FeaturesFile | null {
  const featuresPath = join(PROJECT_ROOT, "docs", "features.json");
  if (!existsSync(featuresPath)) {
    return null;
  }
  const content = readFileSync(featuresPath, "utf8");
  return JSON.parse(content) as FeaturesFile;
}

function loadRecentProgress(limit = 10): ProgressEntry[] {
  const progressPath = join(PROJECT_ROOT, "docs", "agent-progress.jsonl");
  if (!existsSync(progressPath)) {
    return [];
  }

  const content = readFileSync(progressPath, "utf8");
  const lines = content.trim().split("\n").filter(Boolean);

  // Skip schema line and parse entries
  const entries: ProgressEntry[] = [];
  for (const line of lines) {
    try {
      const entry = JSON.parse(line);
      if (!entry._schema) {
        entries.push(entry);
      }
    } catch {
      // Skip malformed lines
    }
  }

  return entries.slice(-limit);
}

function findNextFeature(features: Feature[]): Feature | null {
  const completedIds = new Set(features.filter((f) => f.status === "completed").map((f) => f.id));

  for (const feature of features) {
    if (feature.status !== "pending") continue;

    // Check dependencies
    const deps = feature.depends_on || [];
    const allDepsMet = deps.every((depId) => completedIds.has(depId));

    if (allDepsMet) {
      return feature;
    }
  }

  return null;
}

function computeStats(features: Feature[]) {
  return {
    total: features.length,
    completed: features.filter((f) => f.status === "completed").length,
    pending: features.filter((f) => f.status === "pending").length,
    blocked: features.filter((f) => f.status === "blocked").length,
    awaiting_review: features.filter((f) => f.status === "awaiting_review").length,
    in_progress: features.filter((f) => f.status === "in_progress").length,
  };
}

interface SpecializedGuides {
  gestures?: string;
  popups?: string;
  styles?: string;
}

interface ExtendedProgressiveDisclosure extends ProgressiveDisclosure {
  specialized_guides?: SpecializedGuides;
  note?: string;
}

const PROGRESSIVE_DISCLOSURE: Record<string, ExtendedProgressiveDisclosure> = {
  viewinspector_test: {
    read_first: "docs/viewinspector-guide.md",
    reason:
      "Contains patterns, limitations (CRITICAL: what CANNOT be tested), and project-specific examples",
    specialized_guides: {
      gestures: "docs/viewinspector-gestures.md",
      popups: "docs/viewinspector-popups.md",
      styles: "docs/viewinspector-styles.md",
    },
    note: "Read specialized guides only when feature involves that specific testing",
  },
};

function getProgressiveDisclosure(feature: Feature | null): ProgressiveDisclosure | null {
  if (!feature) return null;
  return PROGRESSIVE_DISCLOSURE[feature.verification] || null;
}

function printTextBriefing(briefing: SessionBriefing): void {
  console.log("╔════════════════════════════════════════════════════════════╗");
  console.log("║              AGENT SESSION BRIEFING                        ║");
  console.log("╚════════════════════════════════════════════════════════════╝\n");

  // Environment
  console.log("── Environment ──────────────────────────────────────────────");
  console.log(`  Working Directory: ${briefing.environment.working_directory}`);
  console.log(`  Git Branch: ${briefing.environment.git_branch}`);
  console.log(
    `  Git Status: ${briefing.environment.git_clean ? "✓ Clean" : "⚠️  Uncommitted changes"}`,
  );
  if (!briefing.environment.git_clean) {
    briefing.environment.uncommitted_changes.slice(0, 5).forEach((c) => {
      console.log(`    ${c}`);
    });
    if (briefing.environment.uncommitted_changes.length > 5) {
      console.log(`    ... and ${briefing.environment.uncommitted_changes.length - 5} more`);
    }
  }
  console.log();

  // Baseline Tests
  console.log("── Baseline Tests ───────────────────────────────────────────");
  if (briefing.baseline.skipped) {
    console.log("  ⏭️  Skipped (use without --skip-tests to run)");
  } else if (briefing.baseline.tests_passed) {
    console.log("  ✓ All tests passed");
  } else {
    console.log("  ❌ Tests failed!");
    if (briefing.baseline.error) {
      console.log(`  Error: ${briefing.baseline.error.slice(0, 200)}...`);
    }
  }
  console.log();

  // Progress Stats
  console.log("── Progress ─────────────────────────────────────────────────");
  const s = briefing.stats;
  console.log(
    `  Completed: ${s.completed}/${s.total} (${Math.round((s.completed / s.total) * 100)}%)`,
  );
  console.log(
    `  Pending: ${s.pending} | Blocked: ${s.blocked} | Awaiting Review: ${s.awaiting_review}`,
  );
  if (s.in_progress > 0) {
    console.log(`  ⚠️  In Progress: ${s.in_progress} (should be 0 at session start)`);
  }
  console.log();

  // Recent Progress
  if (briefing.recent_progress.length > 0) {
    console.log("── Recent Activity ──────────────────────────────────────────");
    briefing.recent_progress.slice(-5).forEach((entry) => {
      const time = entry.timestamp.split("T")[0];
      const status = entry.status === "completed" ? "✓" : entry.status === "blocked" ? "⛔" : "→";
      console.log(`  ${status} [${time}] ${entry.feature_id.split(":").pop()}`);
      if (entry.notes) console.log(`      ${entry.notes}`);
    });
    console.log();
  }

  // Blocked Features
  if (briefing.blocked_features.length > 0) {
    console.log("── Blocked Features ─────────────────────────────────────────");
    briefing.blocked_features.forEach((f) => {
      console.log(`  ⛔ ${f.id}`);
      if (f.blocked_reason) console.log(`     Reason: ${f.blocked_reason}`);
    });
    console.log();
  }

  // Awaiting Review
  if (briefing.awaiting_review.length > 0) {
    console.log("── Awaiting Human Review ────────────────────────────────────");
    briefing.awaiting_review.forEach((f) => {
      console.log(`  👁️  ${f.id}`);
    });
    console.log();
  }

  // Next Feature
  console.log("══════════════════════════════════════════════════════════════");
  if (briefing.next_feature) {
    const f = briefing.next_feature;
    console.log("NEXT FEATURE:");
    console.log(`  ID: ${f.id}`);
    console.log(`  Name: ${f.name}`);
    console.log(`  Phase: ${f.phase}`);
    console.log(`  Verification: ${f.verification}`);
    console.log(`  Human Review Required: ${f.requires_human_review ? "Yes" : "No"}`);
    if (f.deliverable) console.log(`  Deliverable: ${f.deliverable}`);

    // Progressive disclosure reminder
    if (briefing.progressive_disclosure) {
      const pd = briefing.progressive_disclosure as ExtendedProgressiveDisclosure;
      console.log();
      console.log(`  ⚠️  BEFORE STARTING: Read ${pd.read_first}`);
      console.log(`     ${pd.reason}`);
      if (pd.specialized_guides) {
        console.log();
        console.log("     Specialized guides (read only if needed):");
        if (pd.specialized_guides.gestures)
          console.log(`       - Gestures: ${pd.specialized_guides.gestures}`);
        if (pd.specialized_guides.popups)
          console.log(`       - Popups: ${pd.specialized_guides.popups}`);
        if (pd.specialized_guides.styles)
          console.log(`       - Styles: ${pd.specialized_guides.styles}`);
      }
      if (pd.note) {
        console.log(`     Note: ${pd.note}`);
      }
    }

    console.log();
    console.log("  Steps:");
    f.steps.forEach((step, i) => {
      console.log(`    ${i + 1}. ${step}`);
    });
    if (f.depends_on && f.depends_on.length > 0) {
      console.log();
      console.log(`  Dependencies (completed): ${f.depends_on.join(", ")}`);
    }
  } else {
    console.log("NO PENDING FEATURES");
    console.log("  All features are completed, blocked, or awaiting review.");
  }
  console.log("══════════════════════════════════════════════════════════════\n");
}

async function main() {
  const skipTests = process.argv.includes("--skip-tests");
  const jsonOutput = process.argv.includes("--json");

  // 1. Environment check
  const gitStatus = getGitStatus();

  // 2. Baseline tests (optional)
  let baselineResult: { passed: boolean | null; skipped: boolean; error?: string };
  if (skipTests) {
    baselineResult = { passed: null, skipped: true };
  } else {
    const testResult = runBaselineTests();
    baselineResult = { ...testResult, skipped: false };
  }

  // 3. Load features
  const featuresFile = loadFeatures();
  if (!featuresFile) {
    console.error("ERROR: docs/features.json not found");
    process.exit(1);
  }

  // 4. Load recent progress
  const recentProgress = loadRecentProgress(10);

  // 5. Find next feature
  const nextFeature = findNextFeature(featuresFile.features);
  const blockedFeatures = featuresFile.features.filter((f) => f.status === "blocked");
  const awaitingReview = featuresFile.features.filter((f) => f.status === "awaiting_review");
  const stats = computeStats(featuresFile.features);

  // Build briefing
  const briefing: SessionBriefing = {
    environment: {
      working_directory: PROJECT_ROOT,
      git_branch: gitStatus.branch,
      git_clean: gitStatus.clean,
      uncommitted_changes: gitStatus.changes,
    },
    baseline: baselineResult,
    recent_progress: recentProgress,
    next_feature: nextFeature,
    progressive_disclosure: getProgressiveDisclosure(nextFeature),
    blocked_features: blockedFeatures,
    awaiting_review: awaitingReview,
    stats,
  };

  // Output
  if (jsonOutput) {
    console.log(JSON.stringify(briefing, null, 2));
  } else {
    printTextBriefing(briefing);
  }

  // Exit code reflects test status
  if (!baselineResult.skipped && !baselineResult.passed) {
    process.exit(1);
  }
}

main().catch(console.error);
