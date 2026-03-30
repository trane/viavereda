/**
 * Backup System Integration Example
 *
 * This file demonstrates how to integrate the backup system into
 * sentence regeneration workflows.
 *
 * The backup system provides:
 * 1. Safety - Track all changes before they happen
 * 2. Reviewability - Interactive review of all changes
 * 3. Rollback - Reject unwanted changes automatically
 *
 * Example workflow shown:
 * - Replace a sentence (e.g., too short)
 * - Add a new sentence (e.g., fill gap)
 * - Review and approve/reject changes
 */

import fs from "node:fs";
import path from "node:path";
import { createSentenceBackup, generateRunId, type SentenceBackup } from "./backup-system.ts";

/**
 * Example: Replace a sentence that's too short
 *
 * This demonstrates the typical pattern for replacing sentences:
 * 1. Generate a run ID for this regeneration session
 * 2. Create backup BEFORE modifying the file
 * 3. Modify the target file
 * 4. User reviews later with review-backups.ts
 */
export function exampleReplaceSentence(): string {
  const runId = generateRunId("Fix too-short sentences");

  // Original sentence data (loaded from file in real usage)
  const sentenceId = "fizer-conditional-1s-001";
  const targetFile = "../Data/source/sentences/A1/fizer.json";

  // Create backup BEFORE changing file
  const backup: SentenceBackup = {
    sentenceId,
    action: "replace",
    reason: "too-short",
    details: {
      originalWordCount: 4,
      targetWordCount: 7,
      originalLength: 23,
    },
    original: {
      template: "Eu ___ isso.",
      blanks: [{ form: "faria", person: "1s" as const }],
      vocabLevel: "A1",
    },
    new: {
      template: "Eu ___ isso sem problemas.",
      blanks: [{ form: "faria", person: "1s" as const }],
      vocabLevel: "A1",
    },
    targetFile,
    backupFile: `${runId}/replacements/${sentenceId}.json`,
  };

  createSentenceBackup(backup, runId, ".backups", "Fix too-short sentences");

  // NOW modify the target file
  // (In real code, you'd load the file, find the sentence, and update it)

  console.log("✓ Backup created and sentence replaced");
  console.log(`  Run ID: ${runId}`);
  console.log(`  Review with: node review-backups.ts ${runId}`);

  return runId;
}

/**
 * Example: Add a new sentence to fill a gap
 *
 * This demonstrates the pattern for adding new sentences:
 * 1. Generate or reuse run ID
 * 2. Create backup with action="add"
 * 3. Add sentence to target file
 * 4. User reviews later
 */
export function exampleAddSentence(runId: string): void {
  const sentenceId = "fizer-subjunctive_present-1s-001";
  const targetFile = "../Data/source/sentences/B1/fizer.json";

  // Create backup for the addition
  const backup: SentenceBackup = {
    sentenceId,
    action: "add",
    reason: "trigger-saturation",
    details: {
      trigger: "talvez",
      currentCount: 2,
      targetCount: 3,
    },
    // No "original" for additions
    new: {
      template: "Talvez eu ___ isso amanhã.",
      blanks: [{ form: "faça", person: "1s" as const }],
      vocabLevel: "B1",
      metadata: {
        triggers: ["talvez"],
        subjunctiveTrigger: "talvez",
      },
    },
    targetFile,
    backupFile: `${runId}/additions/${sentenceId}.json`,
  };

  createSentenceBackup(backup, runId, ".backups", "Fix too-short sentences");

  // NOW add the sentence to the target file
  // (In real code, you'd load the file, append sentence, and save)

  console.log("✓ Backup created and sentence added");
  console.log(`  Run ID: ${runId}`);
}

/**
 * Example: Full regeneration workflow with backups
 *
 * This shows a complete workflow:
 * 1. Start a regeneration run
 * 2. Process multiple sentences
 * 3. Create backups for each change
 * 4. Print summary
 */
export function exampleRegenerationWorkflow(): void {
  console.log("Starting regeneration workflow with backup system...");
  console.log();

  // Step 1: Generate run ID
  const runId = generateRunId("Fix too-short sentences");
  console.log(`Run ID: ${runId}`);
  console.log();

  // Step 2: Process sentences
  console.log("Processing sentences...");

  // Replace short sentences
  const sentencesToReplace = [
    { id: "fizer-conditional-1s-001", wordCount: 4 },
    { id: "fizer-imperfect-3s-002", wordCount: 5 },
  ];

  for (const sentence of sentencesToReplace) {
    console.log(`  - Replacing ${sentence.id} (${sentence.wordCount} words)`);

    const backup: SentenceBackup = {
      sentenceId: sentence.id,
      action: "replace",
      reason: "too-short",
      details: { originalWordCount: sentence.wordCount },
      original: {
        template: "Placeholder original",
        blanks: [],
        vocabLevel: "A1",
      },
      new: {
        template: "Placeholder new sentence with more words",
        blanks: [],
        vocabLevel: "A1",
      },
      targetFile: "../Data/source/sentences/A1/fizer.json",
      backupFile: `${runId}/replacements/${sentence.id}.json`,
    };

    createSentenceBackup(backup, runId, ".backups", "Fix too-short sentences");
  }

  // Add new sentences
  const sentencesToAdd = [{ id: "fizer-subjunctive_present-1s-001", trigger: "talvez" }];

  for (const sentence of sentencesToAdd) {
    console.log(`  - Adding ${sentence.id} (trigger: ${sentence.trigger})`);

    const backup: SentenceBackup = {
      sentenceId: sentence.id,
      action: "add",
      reason: "trigger-saturation",
      details: { trigger: sentence.trigger },
      new: {
        template: `${sentence.trigger.charAt(0).toUpperCase() + sentence.trigger.slice(1)} ___ isso.`,
        blanks: [],
        vocabLevel: "B1",
      },
      targetFile: "../Data/source/sentences/B1/fizer.json",
      backupFile: `${runId}/additions/${sentence.id}.json`,
    };

    createSentenceBackup(backup, runId, ".backups", "Fix too-short sentences");
  }

  console.log();
  console.log("✓ Regeneration complete!");
  console.log();
  console.log("Next steps:");
  console.log(`  1. Review changes: node review-backups.ts ${runId}`);
  console.log(`  2. List all runs:  node list-backup-runs.ts`);
  console.log(`  3. Clean up:       node cleanup-backups.ts ${runId}`);
}

/**
 * Integration Pattern: How to add backups to existing regeneration code
 *
 * Before:
 * ```typescript
 * async function regenerateSentence(sentenceId: string) {
 *   const newSentence = await llm.generate(prompt);
 *   await saveSentence(sentenceId, newSentence);
 * }
 * ```
 *
 * After:
 * ```typescript
 * async function regenerateSentence(sentenceId: string, runId: string) {
 *   const original = await loadSentence(sentenceId);
 *   const newSentence = await llm.generate(prompt);
 *
 *   // Create backup BEFORE saving
 *   const backup: SentenceBackup = {
 *     sentenceId,
 *     action: "replace",
 *     reason: "too-short",
 *     details: { originalWordCount: countWords(original.template) },
 *     original: {
 *       template: original.template,
 *       blanks: original.blanks,
 *       vocabLevel: original.vocabLevel,
 *     },
 *     new: {
 *       template: newSentence.template,
 *       blanks: newSentence.blanks,
 *       vocabLevel: newSentence.vocabLevel,
 *     },
 *     targetFile: `../Data/source/sentences/${level}/${lemma}.json`,
 *     backupFile: `${runId}/replacements/${sentenceId}.json`,
 *   };
 *
 *   createSentenceBackup(backup, runId, ".backups", "Fix too-short sentences");
 *
 *   // NOW save the new sentence
 *   await saveSentence(sentenceId, newSentence);
 * }
 * ```
 */

// Example CLI for demonstration
if (import.meta.url === `file://${process.argv[1]}`) {
  console.log("Backup System Integration Examples");
  console.log("=".repeat(80));
  console.log();

  // Run example workflow
  exampleRegenerationWorkflow();
}
