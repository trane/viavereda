/**
 * List Backup Runs Utility
 *
 * Scans the .backups directory and displays all backup runs with their stats.
 *
 * Usage: node list-backup-runs.ts
 */

import fs from "node:fs";
import path from "node:path";
import chalk from "chalk";
import type { BackupManifest } from "./lib/backup-system.ts";

/**
 * Loads all backup run manifests from the .backups directory
 *
 * @param baseDir - Base directory for backups (default: .backups)
 * @returns Array of manifests sorted by creation date (newest first)
 */
export function listBackupRuns(baseDir: string = ".backups"): BackupManifest[] {
  const manifests: BackupManifest[] = [];

  // Check if backup directory exists
  if (!fs.existsSync(baseDir)) {
    return manifests;
  }

  // Read all subdirectories
  const entries = fs.readdirSync(baseDir);

  for (const entry of entries) {
    const entryPath = path.join(baseDir, entry);
    const stat = fs.statSync(entryPath);

    if (!stat.isDirectory()) {
      continue;
    }

    // Try to load manifest
    const manifestPath = path.join(entryPath, "manifest.json");
    if (!fs.existsSync(manifestPath)) {
      continue;
    }

    try {
      const manifest: BackupManifest = JSON.parse(fs.readFileSync(manifestPath, "utf-8"));
      manifests.push(manifest);
    } catch (error) {
      console.error(`Warning: Failed to load manifest from ${manifestPath}:`, error);
    }
  }

  // Sort by creation date (newest first)
  manifests.sort((a, b) => {
    const dateA = new Date(a.createdAt).getTime();
    const dateB = new Date(b.createdAt).getTime();
    return dateB - dateA;
  });

  return manifests;
}

/**
 * Prints all backup runs in a formatted table
 *
 * @param baseDir - Base directory for backups (default: .backups)
 */
export function printBackupRuns(baseDir: string = ".backups"): void {
  const manifests = listBackupRuns(baseDir);

  if (manifests.length === 0) {
    console.log(chalk.yellow("No backup runs found."));
    console.log();
    console.log(`Backup directory: ${baseDir}`);
    console.log();
    console.log("To create a backup, use the backup system during sentence regeneration.");
    return;
  }

  console.log();
  console.log(chalk.bold("=".repeat(100)));
  console.log(chalk.bold("BACKUP RUNS"));
  console.log(chalk.bold("=".repeat(100)));
  console.log();

  for (const manifest of manifests) {
    const createdDate = new Date(manifest.createdAt);
    const formattedDate = createdDate.toLocaleString();

    // Status color
    let statusColor = chalk.yellow;
    if (manifest.status === "reviewed") {
      statusColor = chalk.green;
    } else if (manifest.status === "partial") {
      statusColor = chalk.blue;
    }

    // Header
    console.log(chalk.cyan.bold(`Run ID: ${manifest.runId}`));
    console.log(`Purpose:       ${manifest.purpose}`);
    console.log(`Created:       ${formattedDate}`);
    console.log(`Status:        ${statusColor(manifest.status)}`);
    console.log();

    // Stats
    const { stats, totalBackups } = manifest;
    const reviewedCount = stats.accepted + stats.rejected + stats.skipped;
    const pendingCount = totalBackups - reviewedCount;

    console.log("Summary:");
    console.log(`  Total backups:  ${totalBackups}`);
    console.log(`    Replacements: ${stats.replacements}`);
    console.log(`    Additions:    ${stats.additions}`);
    console.log();
    console.log("Review Status:");
    console.log(`  Pending:        ${chalk.yellow(pendingCount)}`);
    console.log(`  Accepted:       ${chalk.green(stats.accepted)}`);
    console.log(`  Rejected:       ${chalk.red(stats.rejected)}`);
    console.log(`  Skipped:        ${chalk.blue(stats.skipped)}`);
    console.log();

    // Progress bar
    if (totalBackups > 0) {
      const progressPercent = Math.round((reviewedCount / totalBackups) * 100);
      const progressBar = "=".repeat(Math.floor(progressPercent / 2));
      console.log(
        `Progress:       [${progressBar}${" ".repeat(50 - progressBar.length)}] ${progressPercent}%`,
      );
      console.log();
    }

    console.log(chalk.gray("-".repeat(100)));
    console.log();
  }

  console.log(chalk.bold("=".repeat(100)));
  console.log();
  console.log(`Total runs: ${manifests.length}`);
  console.log();
  console.log("To review a backup run, use:");
  console.log(chalk.cyan("  node review-backups.ts <runId>"));
  console.log();
}

// CLI entry point
if (import.meta.url === `file://${process.argv[1]}`) {
  printBackupRuns();
}
