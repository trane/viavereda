/**
 * Backup System - TypeScript Interfaces and Functions
 *
 * Provides type definitions and implementation for the sentence backup and review system.
 * Used for tracking sentence modifications before regeneration operations.
 */

import fs from "node:fs";
import path from "node:path";

/**
 * BackupManifest - Tracks a backup run
 *
 * Stored in: .backups/{runId}/manifest.json
 */
export interface BackupManifest {
  runId: string; // "2026-01-01-regeneration-001"
  createdAt: string; // ISO timestamp
  purpose: string; // "Fix too-short sentences"
  totalBackups: number;
  status: "pending" | "reviewed" | "partial";
  stats: {
    replacements: number;
    additions: number;
    accepted: number;
    rejected: number;
    skipped: number;
  };
}

/**
 * SentenceBackup - Individual backup record
 *
 * Stored in: .backups/{runId}/backups/{sentenceId}.json
 */
export interface SentenceBackup {
  sentenceId: string;
  action: "replace" | "add";
  reason: "too-short" | "trigger-saturation" | "placement-imbalance" | "regencia-gap" | "manual";
  details: Record<string, unknown>;

  // For replacements
  original?: {
    template: string;
    blanks: any[];
    vocabLevel: string;
    metadata?: Record<string, unknown>;
  };

  // For all backups
  new: {
    template: string;
    blanks: any[];
    vocabLevel: string;
    metadata?: Record<string, unknown>;
  };

  // File paths
  targetFile: string; // Relative to Data/source/sentences/
  backupFile: string; // Relative to .backups/

  // Review decision
  decision?: "accept" | "reject" | "skip";
  reviewedAt?: string;
}

/**
 * Counter for generating unique run IDs within the same millisecond
 */
let runIdCounter = 0;

/**
 * Generates a unique run ID for a backup run
 *
 * Format: YYYY-MM-DD-slugified-purpose-NNN
 * Example: 2026-01-01-fix-too-short-sentences-001
 *
 * @param purpose - Human-readable purpose of the backup run
 * @returns Unique run ID
 */
export function generateRunId(purpose: string): string {
  const now = new Date();
  const date = now.toISOString().split("T")[0]; // YYYY-MM-DD
  const slug = slugify(purpose);
  const counter = String(++runIdCounter).padStart(3, "0");

  return `${date}-${slug}-${counter}`;
}

/**
 * Slugifies a string for use in file names
 *
 * Converts to lowercase, replaces non-alphanumeric with hyphens,
 * removes leading/trailing hyphens, and collapses multiple hyphens.
 *
 * @param text - Text to slugify
 * @returns Slugified text
 */
function slugify(text: string): string {
  return text
    .toLowerCase()
    .replace(/[^a-z0-9]+/g, "-") // Replace non-alphanumeric with hyphens
    .replace(/^-+|-+$/g, "") // Remove leading/trailing hyphens
    .replace(/-+/g, "-"); // Collapse multiple hyphens
}

/**
 * Creates a sentence backup and updates the manifest
 *
 * Writes the backup to:
 * - {baseDir}/{runId}/replacements/{sentenceId}.json (for replacements)
 * - {baseDir}/{runId}/additions/{sentenceId}.json (for additions)
 *
 * Creates or updates manifest at:
 * - {baseDir}/{runId}/manifest.json
 *
 * @param backup - The backup data to save
 * @param runId - The run ID for this backup session
 * @param baseDir - Base directory for backups (default: .backups)
 * @param purpose - Human-readable purpose for the backup run
 */
export function createSentenceBackup(
  backup: SentenceBackup,
  runId: string,
  baseDir: string = ".backups",
  purpose: string,
): void {
  const runDir = path.join(baseDir, runId);
  const subdirectory = backup.action === "replace" ? "replacements" : "additions";
  const backupDir = path.join(runDir, subdirectory);

  // Create backup directory if it doesn't exist
  fs.mkdirSync(backupDir, { recursive: true });

  // Write backup file
  const backupPath = path.join(backupDir, `${backup.sentenceId}.json`);
  fs.writeFileSync(backupPath, JSON.stringify(backup, null, 2), "utf-8");

  // Update manifest
  updateManifest(runDir, runId, purpose, backup.action);
}

/**
 * Updates or creates the manifest file for a backup run
 *
 * If manifest doesn't exist, creates a new one.
 * If it exists, increments the appropriate counters.
 *
 * @param runDir - Directory containing the manifest
 * @param runId - The run ID
 * @param purpose - Human-readable purpose
 * @param action - The action being performed (replace or add)
 */
function updateManifest(
  runDir: string,
  runId: string,
  purpose: string,
  action: "replace" | "add",
): void {
  const manifestPath = path.join(runDir, "manifest.json");

  let manifest: BackupManifest;

  if (fs.existsSync(manifestPath)) {
    // Load existing manifest
    manifest = JSON.parse(fs.readFileSync(manifestPath, "utf-8"));
  } else {
    // Create new manifest
    manifest = {
      runId,
      createdAt: new Date().toISOString(),
      purpose,
      totalBackups: 0,
      status: "pending",
      stats: {
        replacements: 0,
        additions: 0,
        accepted: 0,
        rejected: 0,
        skipped: 0,
      },
    };
  }

  // Update counters
  manifest.totalBackups++;
  if (action === "replace") {
    manifest.stats.replacements++;
  } else {
    manifest.stats.additions++;
  }

  // Write manifest
  fs.writeFileSync(manifestPath, JSON.stringify(manifest, null, 2), "utf-8");
}

/**
 * Accepts a backup - marks decision and updates manifest
 *
 * @param backup - The backup to accept
 * @param manifest - The backup manifest to update
 * @param baseDir - Base directory for backups (default: .backups)
 */
export function acceptBackup(
  backup: SentenceBackup,
  manifest: BackupManifest,
  baseDir: string = ".backups",
): void {
  // Mark backup as accepted
  backup.decision = "accept";
  backup.reviewedAt = new Date().toISOString();

  // Write updated backup
  const backupPath = path.join(baseDir, backup.backupFile);
  fs.writeFileSync(backupPath, JSON.stringify(backup, null, 2), "utf-8");

  // Update manifest stats
  manifest.stats.accepted++;

  // Save manifest
  saveManifest(manifest, baseDir);
}

/**
 * Rejects a backup - restores original or removes added sentence
 *
 * For replace actions: restores original sentence to target file
 * For add actions: removes added sentence from target file
 *
 * @param backup - The backup to reject
 * @param manifest - The backup manifest to update
 * @param baseDir - Base directory for backups (default: .backups)
 */
export function rejectBackup(
  backup: SentenceBackup,
  manifest: BackupManifest,
  baseDir: string = ".backups",
): void {
  // Modify target file based on action
  const targetPath = path.join(baseDir, backup.targetFile);

  if (backup.action === "replace") {
    // Restore original sentence
    if (!backup.original) {
      throw new Error(
        `Cannot reject replacement: original sentence missing for ${backup.sentenceId}`,
      );
    }

    const sentenceData = JSON.parse(fs.readFileSync(targetPath, "utf-8"));
    const sentenceIndex = sentenceData.sentences.findIndex((s: any) => s.id === backup.sentenceId);

    if (sentenceIndex === -1) {
      throw new Error(
        `Cannot reject replacement: sentence ${backup.sentenceId} not found in ${targetPath}`,
      );
    }

    // Replace with original
    sentenceData.sentences[sentenceIndex] = {
      id: backup.sentenceId,
      template: backup.original.template,
      blanks: backup.original.blanks,
      vocabLevel: backup.original.vocabLevel,
      ...(backup.original.metadata && { metadata: backup.original.metadata }),
    };

    fs.writeFileSync(targetPath, JSON.stringify(sentenceData, null, 2), "utf-8");
  } else if (backup.action === "add") {
    // Remove added sentence
    const sentenceData = JSON.parse(fs.readFileSync(targetPath, "utf-8"));
    const sentenceIndex = sentenceData.sentences.findIndex((s: any) => s.id === backup.sentenceId);

    if (sentenceIndex === -1) {
      throw new Error(
        `Cannot reject addition: sentence ${backup.sentenceId} not found in ${targetPath}`,
      );
    }

    // Remove the sentence
    sentenceData.sentences.splice(sentenceIndex, 1);

    fs.writeFileSync(targetPath, JSON.stringify(sentenceData, null, 2), "utf-8");
  }

  // Mark backup as rejected
  backup.decision = "reject";
  backup.reviewedAt = new Date().toISOString();

  // Write updated backup
  const backupPath = path.join(baseDir, backup.backupFile);
  fs.writeFileSync(backupPath, JSON.stringify(backup, null, 2), "utf-8");

  // Update manifest stats
  manifest.stats.rejected++;

  // Save manifest
  saveManifest(manifest, baseDir);
}

/**
 * Skips a backup - marks decision without modifying files
 *
 * @param backup - The backup to skip
 * @param manifest - The backup manifest to update
 * @param baseDir - Base directory for backups (default: .backups)
 */
export function skipBackup(
  backup: SentenceBackup,
  manifest: BackupManifest,
  baseDir: string = ".backups",
): void {
  // Mark backup as skipped
  backup.decision = "skip";
  backup.reviewedAt = new Date().toISOString();

  // Write updated backup
  const backupPath = path.join(baseDir, backup.backupFile);
  fs.writeFileSync(backupPath, JSON.stringify(backup, null, 2), "utf-8");

  // Update manifest stats
  manifest.stats.skipped++;

  // Save manifest
  saveManifest(manifest, baseDir);
}

/**
 * Saves a manifest to disk
 *
 * @param manifest - The manifest to save
 * @param baseDir - Base directory for backups (default: .backups)
 */
export function saveManifest(manifest: BackupManifest, baseDir: string = ".backups"): void {
  const manifestPath = path.join(baseDir, manifest.runId, "manifest.json");

  // Ensure directory exists
  const runDir = path.join(baseDir, manifest.runId);
  fs.mkdirSync(runDir, { recursive: true });

  // Write manifest
  fs.writeFileSync(manifestPath, JSON.stringify(manifest, null, 2), "utf-8");
}
