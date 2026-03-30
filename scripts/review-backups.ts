/**
 * Interactive Backup Review CLI
 *
 * Allows reviewing backup runs and making accept/reject/skip decisions
 * for each backed-up sentence.
 *
 * Usage: node review-backups.ts <runId>
 * Example: node review-backups.ts 2026-01-01-fix-too-short-sentences-001
 */

import fs from "node:fs";
import path from "node:path";
import * as readline from "readline/promises";
import chalk from "chalk";
import {
  acceptBackup,
  rejectBackup,
  skipBackup,
  type BackupManifest,
  type SentenceBackup,
} from "./lib/backup-system.ts";

/**
 * Show diff between original and new
 */
function showDiff(original: string, newText: string): void {
  console.log(chalk.red(`  - ${original}`));
  console.log(chalk.green(`  + ${newText}`));
}

/**
 * Main review orchestrator
 *
 * Loads a backup run and guides user through reviewing each backup
 *
 * @param runId - The backup run ID to review
 * @param baseDir - Base directory for backups (default: .backups)
 */
async function reviewBackupRun(runId: string, baseDir: string = ".backups"): Promise<void> {
  const runDir = path.join(baseDir, runId);
  const manifestPath = path.join(runDir, "manifest.json");

  // Validate run exists
  if (!fs.existsSync(manifestPath)) {
    console.error(`Error: Backup run "${runId}" not found at ${manifestPath}`);
    console.error(`\nAvailable runs:`);

    if (fs.existsSync(baseDir)) {
      const runs = fs.readdirSync(baseDir).filter((name) => {
        const stat = fs.statSync(path.join(baseDir, name));
        return stat.isDirectory();
      });

      if (runs.length === 0) {
        console.error("  (no backup runs found)");
      } else {
        runs.forEach((run) => console.error(`  - ${run}`));
      }
    } else {
      console.error("  (backup directory not found)");
    }

    process.exit(1);
  }

  // Load manifest
  const manifest: BackupManifest = JSON.parse(fs.readFileSync(manifestPath, "utf-8"));

  // Display run summary
  console.clear();
  console.log("=".repeat(80));
  console.log("BACKUP REVIEW SESSION");
  console.log("=".repeat(80));
  console.log();
  console.log(`Run ID:       ${manifest.runId}`);
  console.log(`Purpose:      ${manifest.purpose}`);
  console.log(`Created:      ${new Date(manifest.createdAt).toLocaleString()}`);
  console.log(`Status:       ${manifest.status}`);
  console.log();
  console.log("Summary:");
  console.log(`  Total backups:  ${manifest.totalBackups}`);
  console.log(`  Replacements:   ${manifest.stats.replacements}`);
  console.log(`  Additions:      ${manifest.stats.additions}`);
  console.log(`  Accepted:       ${manifest.stats.accepted}`);
  console.log(`  Rejected:       ${manifest.stats.rejected}`);
  console.log(`  Skipped:        ${manifest.stats.skipped}`);
  console.log("=".repeat(80));
  console.log();

  // Load all backups
  const allBackups = loadAllBackups(runDir);
  console.log(`Loaded ${allBackups.length} backup files`);

  // Filter to pending backups
  const pendingBackups = allBackups.filter((b) => !b.decision);
  const reviewedBackups = allBackups.filter((b) => b.decision);

  console.log(`  - ${pendingBackups.length} pending review`);
  console.log(`  - ${reviewedBackups.length} already reviewed`);
  console.log();

  if (pendingBackups.length === 0) {
    console.log("All backups have been reviewed!");
    return;
  }

  // Prompt to start review
  const rl = readline.createInterface({
    input: process.stdin,
    output: process.stdout,
  });

  const startReview = await rl.question(`Review ${pendingBackups.length} pending backups? [y/n] `);

  if (startReview.toLowerCase() !== "y") {
    console.log("Review cancelled.");
    rl.close();
    return;
  }

  // Review each backup
  let reviewedCount = 0;
  for (const backup of pendingBackups) {
    reviewedCount++;
    const decision = await reviewSingleBackup(
      backup,
      manifest,
      rl,
      reviewedCount,
      pendingBackups.length,
      baseDir,
    );

    if (decision === "quit") {
      console.log("\nReview session ended by user.");
      break;
    }
  }

  rl.close();
  console.log("\nReview session complete!");
}

/**
 * Loads all backup files from a run directory
 *
 * Scans both replacements/ and additions/ subdirectories
 *
 * @param runDir - Path to the backup run directory
 * @returns Array of loaded backup objects
 */
function loadAllBackups(runDir: string): SentenceBackup[] {
  const backups: SentenceBackup[] = [];

  // Load replacements
  const replacementsDir = path.join(runDir, "replacements");
  if (fs.existsSync(replacementsDir)) {
    const files = fs.readdirSync(replacementsDir).filter((f) => f.endsWith(".json"));
    for (const file of files) {
      const filePath = path.join(replacementsDir, file);
      const backup: SentenceBackup = JSON.parse(fs.readFileSync(filePath, "utf-8"));
      backups.push(backup);
    }
  }

  // Load additions
  const additionsDir = path.join(runDir, "additions");
  if (fs.existsSync(additionsDir)) {
    const files = fs.readdirSync(additionsDir).filter((f) => f.endsWith(".json"));
    for (const file of files) {
      const filePath = path.join(additionsDir, file);
      const backup: SentenceBackup = JSON.parse(fs.readFileSync(filePath, "utf-8"));
      backups.push(backup);
    }
  }

  return backups;
}

/**
 * Reviews a single backup interactively
 *
 * Displays backup details and prompts for decision
 *
 * @param backup - The backup to review
 * @param manifest - The run manifest
 * @param rl - Readline interface
 * @param current - Current backup number
 * @param total - Total backups to review
 * @param baseDir - Base directory for backups (default: .backups)
 * @returns Decision made ("accept", "reject", "skip", "quit")
 */
async function reviewSingleBackup(
  backup: SentenceBackup,
  manifest: BackupManifest,
  rl: readline.Interface,
  current: number,
  total: number,
  baseDir: string = ".backups",
): Promise<string> {
  console.clear();
  console.log("=".repeat(80));
  console.log(`REVIEW BACKUP [${current}/${total}]`);
  console.log("=".repeat(80));
  console.log();
  console.log(`Sentence ID:  ${backup.sentenceId}`);
  console.log(`Action:       ${backup.action}`);
  console.log(`Reason:       ${backup.reason}`);
  console.log(`Target File:  ${backup.targetFile}`);
  console.log();

  // Show details if available
  if (Object.keys(backup.details).length > 0) {
    console.log("Details:");
    console.log(JSON.stringify(backup.details, null, 2));
    console.log();
  }

  // Show original (for replacements)
  if (backup.action === "replace" && backup.original) {
    console.log("-".repeat(80));
    console.log("ORIGINAL:");
    console.log("-".repeat(80));
    console.log(`Template:     ${backup.original.template}`);
    console.log(`Vocab Level:  ${backup.original.vocabLevel}`);
    console.log(`Blanks:       ${JSON.stringify(backup.original.blanks)}`);
    if (backup.original.metadata) {
      console.log("Metadata:");
      console.log(JSON.stringify(backup.original.metadata, null, 2));
    }
    console.log();
  }

  // Show new sentence
  console.log("-".repeat(80));
  console.log(backup.action === "replace" ? "NEW:" : "ADDITION:");
  console.log("-".repeat(80));
  console.log(`Template:     ${backup.new.template}`);
  console.log(`Vocab Level:  ${backup.new.vocabLevel}`);
  console.log(`Blanks:       ${JSON.stringify(backup.new.blanks)}`);
  if (backup.new.metadata) {
    console.log("Metadata:");
    console.log(JSON.stringify(backup.new.metadata, null, 2));
  }
  console.log();

  // Show diff (only for replacements)
  if (backup.action === "replace" && backup.original) {
    console.log("-".repeat(80));
    console.log("DIFF:");
    console.log("-".repeat(80));
    showDiff(backup.original.template, backup.new.template);
    console.log();
  }

  // Prompt for decision
  console.log("=".repeat(80));
  console.log("Decision:");
  console.log("  [a] Accept   - Apply this change");
  console.log("  [r] Reject   - Discard this change");
  console.log("  [s] Skip     - Review later");
  console.log("  [q] Quit     - Exit review session");
  console.log("=".repeat(80));
  console.log();

  const answer = await rl.question("Your choice [a/r/s/q]: ");
  const choice = answer.toLowerCase().trim();

  switch (choice) {
    case "a":
      acceptBackup(backup, manifest, baseDir);
      console.log("\nBackup ACCEPTED.");
      await new Promise((resolve) => setTimeout(resolve, 1000));
      return "accept";
    case "r":
      rejectBackup(backup, manifest, baseDir);
      console.log("\nBackup REJECTED. Changes have been reverted.");
      await new Promise((resolve) => setTimeout(resolve, 1000));
      return "reject";
    case "s":
      skipBackup(backup, manifest, baseDir);
      console.log("\nBackup SKIPPED. Will remain pending.");
      await new Promise((resolve) => setTimeout(resolve, 1000));
      return "skip";
    case "q":
      return "quit";
    default:
      console.log(`\nInvalid choice: "${answer}". Treating as skip.`);
      skipBackup(backup, manifest, baseDir);
      await new Promise((resolve) => setTimeout(resolve, 1000));
      return "skip";
  }
}

// CLI entry point
if (import.meta.url === `file://${process.argv[1]}`) {
  const runId = process.argv[2];

  if (!runId) {
    console.error("Usage: node review-backups.ts <runId>");
    console.error("Example: node review-backups.ts 2026-01-01-fix-too-short-sentences-001");
    process.exit(1);
  }

  await reviewBackupRun(runId);
}
