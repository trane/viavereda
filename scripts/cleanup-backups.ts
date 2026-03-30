/**
 * Cleanup Backups Utility
 *
 * Deletes a reviewed backup run after confirmation.
 *
 * Usage: node cleanup-backups.ts <runId>
 * Example: node cleanup-backups.ts 2026-01-01-fix-too-short-sentences-001
 */

import fs from "node:fs";
import path from "node:path";
import * as readline from "readline/promises";
import chalk from "chalk";
import type { BackupManifest } from "./lib/backup-system.ts";

/**
 * Deletes a backup run directory
 *
 * @param runId - The run ID to delete
 * @param baseDir - Base directory for backups (default: .backups)
 * @returns True if deletion was successful
 */
export function cleanupBackupRun(runId: string, baseDir: string = ".backups"): boolean {
  const runDir = path.join(baseDir, runId);

  if (!fs.existsSync(runDir)) {
    return false;
  }

  // Recursively delete directory
  fs.rmSync(runDir, { recursive: true, force: true });

  return true;
}

/**
 * Main cleanup orchestrator with interactive confirmation
 *
 * @param runId - The run ID to clean up
 * @param baseDir - Base directory for backups (default: .backups)
 */
async function cleanupBackupRunInteractive(
  runId: string,
  baseDir: string = ".backups",
): Promise<void> {
  const runDir = path.join(baseDir, runId);
  const manifestPath = path.join(runDir, "manifest.json");

  // Validate run exists
  if (!fs.existsSync(manifestPath)) {
    console.error(chalk.red(`Error: Backup run "${runId}" not found at ${manifestPath}`));
    console.error();
    console.error("Available runs:");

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
  console.log();
  console.log(chalk.bold("=".repeat(80)));
  console.log(chalk.bold("CLEANUP BACKUP RUN"));
  console.log(chalk.bold("=".repeat(80)));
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
  console.log();
  console.log("Review Status:");
  console.log(`  Accepted:       ${manifest.stats.accepted}`);
  console.log(`  Rejected:       ${manifest.stats.rejected}`);
  console.log(`  Skipped:        ${manifest.stats.skipped}`);
  console.log();

  // Check if there are pending reviews
  const reviewedCount = manifest.stats.accepted + manifest.stats.rejected + manifest.stats.skipped;
  const pendingCount = manifest.totalBackups - reviewedCount;

  if (pendingCount > 0) {
    console.log(
      chalk.yellow.bold(`⚠️  WARNING: ${pendingCount} backup(s) have not been reviewed yet!`),
    );
    console.log(chalk.yellow("   Deleting this run will lose any unreviewed backups."));
    console.log();
  }

  console.log(chalk.bold("=".repeat(80)));
  console.log();

  // Calculate directory size
  const dirSize = getDirectorySize(runDir);
  const sizeInMB = (dirSize / (1024 * 1024)).toFixed(2);
  console.log(`This will delete ${chalk.cyan(runDir)}`);
  console.log(`Directory size: ${sizeInMB} MB`);
  console.log();

  // Prompt for confirmation
  const rl = readline.createInterface({
    input: process.stdin,
    output: process.stdout,
  });

  const answer = await rl.question(
    chalk.red.bold("Are you sure you want to delete this backup run? [yes/no] "),
  );
  rl.close();

  if (answer.toLowerCase() !== "yes") {
    console.log();
    console.log(chalk.yellow("Cleanup cancelled."));
    console.log();
    return;
  }

  // Perform deletion
  console.log();
  console.log("Deleting backup run...");

  const success = cleanupBackupRun(runId, baseDir);

  if (success) {
    console.log();
    console.log(chalk.green("✓ Backup run deleted successfully."));
    console.log();
  } else {
    console.log();
    console.error(chalk.red("✗ Failed to delete backup run."));
    console.log();
    process.exit(1);
  }
}

/**
 * Calculates the total size of a directory in bytes
 *
 * @param dirPath - Path to the directory
 * @returns Size in bytes
 */
function getDirectorySize(dirPath: string): number {
  let totalSize = 0;

  const items = fs.readdirSync(dirPath);

  for (const item of items) {
    const itemPath = path.join(dirPath, item);
    const stat = fs.statSync(itemPath);

    if (stat.isDirectory()) {
      totalSize += getDirectorySize(itemPath);
    } else {
      totalSize += stat.size;
    }
  }

  return totalSize;
}

// CLI entry point
if (import.meta.url === `file://${process.argv[1]}`) {
  const runId = process.argv[2];

  if (!runId) {
    console.error("Usage: node cleanup-backups.ts <runId>");
    console.error("Example: node cleanup-backups.ts 2026-01-01-fix-too-short-sentences-001");
    console.error();
    console.error("To list all backup runs, use:");
    console.error("  node list-backup-runs.ts");
    process.exit(1);
  }

  await cleanupBackupRunInteractive(runId);
}
