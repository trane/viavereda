/**
 * Tests for Backup System
 *
 * Tests backup creation, manifest management, and run ID generation.
 * Uses Node.js native test framework (node:test).
 */

import { describe, it, before, after } from "node:test";
import assert from "node:assert";
import fs from "node:fs";
import path from "node:path";
import {
  createSentenceBackup,
  generateRunId,
  acceptBackup,
  rejectBackup,
  skipBackup,
  saveManifest,
  type SentenceBackup,
  type BackupManifest,
} from "../../lib/backup-system.ts";

const TEST_BACKUP_DIR = path.join(process.cwd(), ".backups-test");

describe("Backup System", () => {
  before(() => {
    // Clean up any existing test backup directory
    if (fs.existsSync(TEST_BACKUP_DIR)) {
      fs.rmSync(TEST_BACKUP_DIR, { recursive: true, force: true });
    }
  });

  after(() => {
    // Clean up test backup directory
    if (fs.existsSync(TEST_BACKUP_DIR)) {
      fs.rmSync(TEST_BACKUP_DIR, { recursive: true, force: true });
    }
  });

  describe("generateRunId", () => {
    it("generates valid run ID with timestamp and purpose", () => {
      const runId = generateRunId("Fix too-short sentences");

      // Should match pattern: YYYY-MM-DD-slugified-purpose-NNN
      const pattern = /^\d{4}-\d{2}-\d{2}-[\w-]+-\d{3}$/;
      assert.match(runId, pattern, "Run ID should match expected pattern");

      // Should contain slugified purpose
      assert.match(runId, /fix-too-short-sentences/, "Run ID should contain slugified purpose");

      // Should end with 3-digit counter
      assert.match(runId, /-\d{3}$/, "Run ID should end with 3-digit counter");
    });

    it("generates unique run IDs for same purpose", () => {
      const runId1 = generateRunId("Test purpose");
      const runId2 = generateRunId("Test purpose");

      assert.notEqual(runId1, runId2, "Run IDs should be unique");
    });

    it("handles special characters in purpose", () => {
      const runId = generateRunId("Fix: Regência & Transitivity (100% coverage!)");

      // Should only contain alphanumeric and hyphens
      const pattern = /^[\w-]+$/;
      assert.match(runId, pattern, "Run ID should only contain alphanumeric and hyphens");
    });
  });

  describe("createSentenceBackup", () => {
    it("creates backup file for replacement action", () => {
      const runId = generateRunId("Test replacement");
      const sentenceId = "amar-present-indicative-1s";

      const backup: SentenceBackup = {
        sentenceId,
        action: "replace",
        reason: "too-short",
        details: { originalLength: 5, minRequired: 7 },
        original: {
          template: "Eu [verb].",
          blanks: [{ verbForm: "amo" }],
          vocabLevel: "A1",
        },
        new: {
          template: "Eu [verb] música brasileira.",
          blanks: [{ verbForm: "amo" }],
          vocabLevel: "A1",
        },
        targetFile: "amar/amar-present-indicative.json",
        backupFile: `${runId}/replacements/${sentenceId}.json`,
      };

      createSentenceBackup(backup, runId, TEST_BACKUP_DIR, "Test replacement");

      // Verify backup file exists
      const backupPath = path.join(TEST_BACKUP_DIR, runId, "replacements", `${sentenceId}.json`);
      assert.ok(fs.existsSync(backupPath), "Backup file should exist");

      // Verify backup content
      const savedBackup = JSON.parse(fs.readFileSync(backupPath, "utf-8"));
      assert.deepEqual(savedBackup, backup, "Saved backup should match original");
    });

    it("creates backup file for addition action", () => {
      const runId = generateRunId("Test addition");
      const sentenceId = "fazer-imperfect-subjunctive-1s";

      const backup: SentenceBackup = {
        sentenceId,
        action: "add",
        reason: "trigger-saturation",
        details: { currentCount: 0, targetCount: 1 },
        new: {
          template: "Se eu [verb] isso, tudo seria diferente.",
          blanks: [{ verbForm: "fizesse" }],
          vocabLevel: "B2",
        },
        targetFile: "fazer/fazer-imperfect-subjunctive.json",
        backupFile: `${runId}/additions/${sentenceId}.json`,
      };

      createSentenceBackup(backup, runId, TEST_BACKUP_DIR, "Test addition");

      // Verify backup file exists
      const backupPath = path.join(TEST_BACKUP_DIR, runId, "additions", `${sentenceId}.json`);
      assert.ok(fs.existsSync(backupPath), "Backup file should exist");

      // Verify backup content
      const savedBackup = JSON.parse(fs.readFileSync(backupPath, "utf-8"));
      assert.deepEqual(savedBackup, backup, "Saved backup should match original");
    });

    it("creates manifest on first backup", () => {
      const runId = generateRunId("Test manifest");
      const sentenceId = "ser-present-indicative-1s";

      const backup: SentenceBackup = {
        sentenceId,
        action: "replace",
        reason: "too-short",
        details: {},
        original: {
          template: "Eu [verb].",
          blanks: [{ verbForm: "sou" }],
          vocabLevel: "A1",
        },
        new: {
          template: "Eu [verb] estudante.",
          blanks: [{ verbForm: "sou" }],
          vocabLevel: "A1",
        },
        targetFile: "ser/ser-present-indicative.json",
        backupFile: `${runId}/replacements/${sentenceId}.json`,
      };

      createSentenceBackup(backup, runId, TEST_BACKUP_DIR, "Test manifest");

      // Verify manifest exists
      const manifestPath = path.join(TEST_BACKUP_DIR, runId, "manifest.json");
      assert.ok(fs.existsSync(manifestPath), "Manifest file should exist");

      // Verify manifest content
      const manifest: BackupManifest = JSON.parse(fs.readFileSync(manifestPath, "utf-8"));
      assert.equal(manifest.runId, runId, "Manifest should have correct runId");
      assert.equal(manifest.purpose, "Test manifest", "Manifest should have correct purpose");
      assert.equal(manifest.totalBackups, 1, "Manifest should have totalBackups = 1");
      assert.equal(manifest.status, "pending", "Manifest should have pending status");
      assert.equal(manifest.stats.replacements, 1, "Manifest should have 1 replacement");
      assert.equal(manifest.stats.additions, 0, "Manifest should have 0 additions");
    });

    it("updates manifest with multiple backups", () => {
      const runId = generateRunId("Test update");
      const purpose = "Test update manifest";

      // Create first backup (replacement)
      const backup1: SentenceBackup = {
        sentenceId: "ter-present-indicative-1s",
        action: "replace",
        reason: "too-short",
        details: {},
        original: {
          template: "Eu [verb].",
          blanks: [{ verbForm: "tenho" }],
          vocabLevel: "A1",
        },
        new: {
          template: "Eu [verb] um carro.",
          blanks: [{ verbForm: "tenho" }],
          vocabLevel: "A1",
        },
        targetFile: "ter/ter-present-indicative.json",
        backupFile: `${runId}/replacements/ter-present-indicative-1s.json`,
      };

      createSentenceBackup(backup1, runId, TEST_BACKUP_DIR, purpose);

      // Create second backup (addition)
      const backup2: SentenceBackup = {
        sentenceId: "ter-imperfect-subjunctive-1s",
        action: "add",
        reason: "trigger-saturation",
        details: {},
        new: {
          template: "Se eu [verb] tempo, viajaria mais.",
          blanks: [{ verbForm: "tivesse" }],
          vocabLevel: "B2",
        },
        targetFile: "ter/ter-imperfect-subjunctive.json",
        backupFile: `${runId}/additions/ter-imperfect-subjunctive-1s.json`,
      };

      createSentenceBackup(backup2, runId, TEST_BACKUP_DIR, purpose);

      // Create third backup (another replacement)
      const backup3: SentenceBackup = {
        sentenceId: "ter-present-indicative-2s",
        action: "replace",
        reason: "too-short",
        details: {},
        original: {
          template: "Tu [verb].",
          blanks: [{ verbForm: "tens" }],
          vocabLevel: "A1",
        },
        new: {
          template: "Tu [verb] uma casa.",
          blanks: [{ verbForm: "tens" }],
          vocabLevel: "A1",
        },
        targetFile: "ter/ter-present-indicative.json",
        backupFile: `${runId}/replacements/ter-present-indicative-2s.json`,
      };

      createSentenceBackup(backup3, runId, TEST_BACKUP_DIR, purpose);

      // Verify manifest has correct counts
      const manifestPath = path.join(TEST_BACKUP_DIR, runId, "manifest.json");
      const manifest: BackupManifest = JSON.parse(fs.readFileSync(manifestPath, "utf-8"));

      assert.equal(manifest.totalBackups, 3, "Manifest should have 3 total backups");
      assert.equal(manifest.stats.replacements, 2, "Manifest should have 2 replacements");
      assert.equal(manifest.stats.additions, 1, "Manifest should have 1 addition");
    });
  });

  describe("Review Actions", () => {
    it("acceptBackup marks decision and updates manifest", () => {
      const runId = generateRunId("Test accept");
      const sentenceId = "falar-present-indicative-1s";

      // Create a backup first
      const backup: SentenceBackup = {
        sentenceId,
        action: "replace",
        reason: "too-short",
        details: {},
        original: {
          template: "Eu [verb].",
          blanks: [{ verbForm: "falo" }],
          vocabLevel: "A1",
        },
        new: {
          template: "Eu [verb] português.",
          blanks: [{ verbForm: "falo" }],
          vocabLevel: "A1",
        },
        targetFile: "falar/falar-present-indicative.json",
        backupFile: `${runId}/replacements/${sentenceId}.json`,
      };

      createSentenceBackup(backup, runId, TEST_BACKUP_DIR, "Test accept");

      // Load manifest
      const manifestPath = path.join(TEST_BACKUP_DIR, runId, "manifest.json");
      const manifest: BackupManifest = JSON.parse(fs.readFileSync(manifestPath, "utf-8"));

      // Accept the backup
      acceptBackup(backup, manifest, TEST_BACKUP_DIR);

      // Verify backup file has decision and reviewedAt
      const backupPath = path.join(TEST_BACKUP_DIR, backup.backupFile);
      const updatedBackup: SentenceBackup = JSON.parse(fs.readFileSync(backupPath, "utf-8"));
      assert.equal(updatedBackup.decision, "accept", "Backup should have decision 'accept'");
      assert.ok(updatedBackup.reviewedAt, "Backup should have reviewedAt timestamp");

      // Verify manifest stats
      const updatedManifest: BackupManifest = JSON.parse(fs.readFileSync(manifestPath, "utf-8"));
      assert.equal(updatedManifest.stats.accepted, 1, "Manifest should have 1 accepted backup");
    });

    it("rejectBackup restores original sentence for replace action", () => {
      const runId = generateRunId("Test reject replace");
      const sentenceId = "ver-present-indicative-1s";

      // Create a target file
      const targetDir = path.join(TEST_BACKUP_DIR, "test-sentences", "ver");
      fs.mkdirSync(targetDir, { recursive: true });
      const targetFile = path.join(targetDir, "ver-present-indicative.json");

      const sentenceData = {
        tenseId: "present-indicative",
        sentences: [
          {
            id: sentenceId,
            template: "Eu [verb] televisão.",
            blanks: [{ verbForm: "vejo" }],
            vocabLevel: "A1",
          },
        ],
      };
      fs.writeFileSync(targetFile, JSON.stringify(sentenceData, null, 2), "utf-8");

      // Create a backup
      const backup: SentenceBackup = {
        sentenceId,
        action: "replace",
        reason: "too-short",
        details: {},
        original: {
          template: "Eu [verb].",
          blanks: [{ verbForm: "vejo" }],
          vocabLevel: "A1",
        },
        new: {
          template: "Eu [verb] televisão.",
          blanks: [{ verbForm: "vejo" }],
          vocabLevel: "A1",
        },
        targetFile: "test-sentences/ver/ver-present-indicative.json",
        backupFile: `${runId}/replacements/${sentenceId}.json`,
      };

      createSentenceBackup(backup, runId, TEST_BACKUP_DIR, "Test reject replace");

      // Load manifest
      const manifestPath = path.join(TEST_BACKUP_DIR, runId, "manifest.json");
      const manifest: BackupManifest = JSON.parse(fs.readFileSync(manifestPath, "utf-8"));

      // Reject the backup
      rejectBackup(backup, manifest, TEST_BACKUP_DIR);

      // Verify target file has original sentence
      const updatedSentenceData = JSON.parse(fs.readFileSync(targetFile, "utf-8"));
      const sentence = updatedSentenceData.sentences.find((s: any) => s.id === sentenceId);
      assert.equal(sentence.template, "Eu [verb].", "Target file should have original template");

      // Verify backup file has decision
      const backupPath = path.join(TEST_BACKUP_DIR, backup.backupFile);
      const updatedBackup: SentenceBackup = JSON.parse(fs.readFileSync(backupPath, "utf-8"));
      assert.equal(updatedBackup.decision, "reject", "Backup should have decision 'reject'");

      // Verify manifest stats
      const updatedManifest: BackupManifest = JSON.parse(fs.readFileSync(manifestPath, "utf-8"));
      assert.equal(updatedManifest.stats.rejected, 1, "Manifest should have 1 rejected backup");
    });

    it("rejectBackup removes added sentence for add action", () => {
      const runId = generateRunId("Test reject add");
      const sentenceId = "poder-imperfect-subjunctive-1s";

      // Create a target file with the new sentence already added
      const targetDir = path.join(TEST_BACKUP_DIR, "test-sentences", "poder");
      fs.mkdirSync(targetDir, { recursive: true });
      const targetFile = path.join(targetDir, "poder-imperfect-subjunctive.json");

      const sentenceData = {
        tenseId: "imperfect-subjunctive",
        sentences: [
          {
            id: "poder-imperfect-subjunctive-existing",
            template: "Se eu [verb], ajudaria.",
            blanks: [{ verbForm: "pudesse" }],
            vocabLevel: "B2",
          },
          {
            id: sentenceId,
            template: "Se eu [verb] ir, iria agora.",
            blanks: [{ verbForm: "pudesse" }],
            vocabLevel: "B2",
          },
        ],
      };
      fs.writeFileSync(targetFile, JSON.stringify(sentenceData, null, 2), "utf-8");

      // Create a backup
      const backup: SentenceBackup = {
        sentenceId,
        action: "add",
        reason: "trigger-saturation",
        details: {},
        new: {
          template: "Se eu [verb] ir, iria agora.",
          blanks: [{ verbForm: "pudesse" }],
          vocabLevel: "B2",
        },
        targetFile: "test-sentences/poder/poder-imperfect-subjunctive.json",
        backupFile: `${runId}/additions/${sentenceId}.json`,
      };

      createSentenceBackup(backup, runId, TEST_BACKUP_DIR, "Test reject add");

      // Load manifest
      const manifestPath = path.join(TEST_BACKUP_DIR, runId, "manifest.json");
      const manifest: BackupManifest = JSON.parse(fs.readFileSync(manifestPath, "utf-8"));

      // Reject the backup
      rejectBackup(backup, manifest, TEST_BACKUP_DIR);

      // Verify target file no longer has the added sentence
      const updatedSentenceData = JSON.parse(fs.readFileSync(targetFile, "utf-8"));
      assert.equal(
        updatedSentenceData.sentences.length,
        1,
        "Target file should have only 1 sentence",
      );
      const sentence = updatedSentenceData.sentences.find((s: any) => s.id === sentenceId);
      assert.equal(sentence, undefined, "Added sentence should be removed");

      // Verify backup file has decision
      const backupPath = path.join(TEST_BACKUP_DIR, backup.backupFile);
      const updatedBackup: SentenceBackup = JSON.parse(fs.readFileSync(backupPath, "utf-8"));
      assert.equal(updatedBackup.decision, "reject", "Backup should have decision 'reject'");

      // Verify manifest stats
      const updatedManifest: BackupManifest = JSON.parse(fs.readFileSync(manifestPath, "utf-8"));
      assert.equal(updatedManifest.stats.rejected, 1, "Manifest should have 1 rejected backup");
    });

    it("skipBackup marks decision without modifying files", () => {
      const runId = generateRunId("Test skip");
      const sentenceId = "ir-present-indicative-1s";

      // Create a backup
      const backup: SentenceBackup = {
        sentenceId,
        action: "replace",
        reason: "too-short",
        details: {},
        original: {
          template: "Eu [verb].",
          blanks: [{ verbForm: "vou" }],
          vocabLevel: "A1",
        },
        new: {
          template: "Eu [verb] ao mercado.",
          blanks: [{ verbForm: "vou" }],
          vocabLevel: "A1",
        },
        targetFile: "ir/ir-present-indicative.json",
        backupFile: `${runId}/replacements/${sentenceId}.json`,
      };

      createSentenceBackup(backup, runId, TEST_BACKUP_DIR, "Test skip");

      // Load manifest
      const manifestPath = path.join(TEST_BACKUP_DIR, runId, "manifest.json");
      const manifest: BackupManifest = JSON.parse(fs.readFileSync(manifestPath, "utf-8"));

      // Skip the backup
      skipBackup(backup, manifest, TEST_BACKUP_DIR);

      // Verify backup file has decision
      const backupPath = path.join(TEST_BACKUP_DIR, backup.backupFile);
      const updatedBackup: SentenceBackup = JSON.parse(fs.readFileSync(backupPath, "utf-8"));
      assert.equal(updatedBackup.decision, "skip", "Backup should have decision 'skip'");
      assert.ok(updatedBackup.reviewedAt, "Backup should have reviewedAt timestamp");

      // Verify manifest stats
      const updatedManifest: BackupManifest = JSON.parse(fs.readFileSync(manifestPath, "utf-8"));
      assert.equal(updatedManifest.stats.skipped, 1, "Manifest should have 1 skipped backup");
    });

    it("saveManifest writes manifest to correct location", () => {
      const runId = generateRunId("Test save manifest");

      // Create a manifest
      const manifest: BackupManifest = {
        runId,
        createdAt: new Date().toISOString(),
        purpose: "Test save manifest",
        totalBackups: 5,
        status: "reviewed",
        stats: {
          replacements: 3,
          additions: 2,
          accepted: 3,
          rejected: 1,
          skipped: 1,
        },
      };

      // Save manifest
      saveManifest(manifest, TEST_BACKUP_DIR);

      // Verify manifest exists at correct location
      const manifestPath = path.join(TEST_BACKUP_DIR, runId, "manifest.json");
      assert.ok(fs.existsSync(manifestPath), "Manifest file should exist");

      // Verify manifest content
      const savedManifest: BackupManifest = JSON.parse(fs.readFileSync(manifestPath, "utf-8"));
      assert.deepEqual(savedManifest, manifest, "Saved manifest should match original");
    });
  });
});
