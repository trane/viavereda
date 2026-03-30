# Review & Rollback System Implementation Plan

> **For Claude:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan task-by-task.

**Goal:** Build a file-based backup and interactive review system that creates backups before sentence modifications, enables selective rollback, and provides git-friendly change tracking.

**Architecture:** Backup-first modification flow → File-based backup storage → Interactive CLI review → Selective accept/reject/skip decisions

**Tech Stack:** TypeScript, Node.js 24.11.0, file-based JSON backups, CLI prompts (readline), diff visualization

---

## Task 1: Create Backup Data Structures

**Files:**
- Create: `scripts/lib/backup-system.ts`

**Step 1: Write interface definitions**

```typescript
export interface BackupManifest {
  runId: string;              // "2026-01-01-regeneration-001"
  createdAt: string;          // ISO timestamp
  purpose: string;            // "Fix too-short sentences"
  totalBackups: number;
  status: 'pending' | 'reviewed' | 'partial';
  stats: {
    replacements: number;
    additions: number;
    accepted: number;
    rejected: number;
    skipped: number;
  };
}

export interface SentenceBackup {
  sentenceId: string;
  action: 'replace' | 'add';
  reason: 'too-short' | 'trigger-saturation' | 'placement-imbalance' | 'regencia-gap' | 'manual';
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
  targetFile: string;         // Relative to Data/source/sentences/
  backupFile: string;         // Relative to .backups/

  // Review decision
  decision?: 'accept' | 'reject' | 'skip';
  reviewedAt?: string;
}
```

**Step 2: Commit interfaces**

```bash
git add scripts/lib/backup-system.ts
git commit -m "feat(backup): add TypeScript interfaces for backup system"
```

---

## Task 2: Implement Backup Creation

**Files:**
- Modify: `scripts/lib/backup-system.ts`

**Step 1: Write failing test**

Create: `scripts/lib/backup-system.test.ts`

```typescript
import { describe, test, expect, beforeEach, afterEach } from '@jest/globals';
import { mkdirSync, rmSync, existsSync, readFileSync } from 'fs';
import { createSentenceBackup, generateRunId } from './backup-system.js';

describe('createSentenceBackup', () => {
  const testBackupDir = 'Data/source/sentences/.backups-test';

  beforeEach(() => {
    mkdirSync(testBackupDir, { recursive: true });
  });

  afterEach(() => {
    rmSync(testBackupDir, { recursive: true, force: true });
  });

  test('creates backup file', async () => {
    const runId = 'test-run-001';
    const sentenceId = 'fazer-presente-001';

    const backupPath = await createSentenceBackup(
      sentenceId,
      'replace',
      'too-short',
      { wordCount: 5 },
      { template: 'Eu ____.', blanks: [], vocabLevel: 'A1' },
      { template: 'Eu ____ isso amanhã na cidade.', blanks: [], vocabLevel: 'A1' },
      runId,
      testBackupDir
    );

    expect(existsSync(backupPath)).toBe(true);
  });

  test('creates manifest', async () => {
    const runId = 'test-run-002';

    await createSentenceBackup(
      'test-001',
      'replace',
      'too-short',
      {},
      { template: 'Old', blanks: [], vocabLevel: 'A1' },
      { template: 'New', blanks: [], vocabLevel: 'A1' },
      runId,
      testBackupDir
    );

    const manifestPath = `${testBackupDir}/${runId}/manifest.json`;
    expect(existsSync(manifestPath)).toBe(true);

    const manifest = JSON.parse(readFileSync(manifestPath, 'utf-8'));
    expect(manifest.totalBackups).toBe(1);
    expect(manifest.stats.replacements).toBe(1);
  });
});

describe('generateRunId', () => {
  test('generates valid run ID', () => {
    const runId = generateRunId('Fix too-short sentences');
    expect(runId).toMatch(/^\d{4}-\d{2}-\d{2}-fix-too-short/);
  });
});
```

**Step 2: Run test to verify failure**

Run: `cd scripts && npm test -- backup-system.test.ts`
Expected: FAIL with "Cannot find module"

**Step 3: Implement backup creation**

Add to `scripts/lib/backup-system.ts`:

```typescript
import { mkdirSync, writeFileSync, readFileSync, existsSync } from 'fs';
import path from 'path';

/**
 * Create backup before modifying sentence
 */
export async function createSentenceBackup(
  sentenceId: string,
  action: 'replace' | 'add',
  reason: string,
  details: Record<string, unknown>,
  original: any | null,
  newSentence: any,
  runId: string,
  baseDir: string = 'Data/source/sentences/.backups'
): Promise<string> {

  // Ensure backup directory exists
  const backupDir = path.join(baseDir, runId);
  const subDir = action === 'replace' ? 'replacements' : 'additions';
  const backupPath = path.join(backupDir, subDir);
  mkdirSync(backupPath, { recursive: true });

  // Create backup file
  const backup: SentenceBackup = {
    sentenceId,
    action,
    reason,
    details,
    original: original || undefined,
    new: newSentence,
    targetFile: getTargetFilePath(sentenceId),
    backupFile: `${runId}/${subDir}/${sentenceId}.json`
  };

  const backupFilePath = path.join(backupPath, `${sentenceId}.json`);
  writeFileSync(backupFilePath, JSON.stringify(backup, null, 2), 'utf-8');

  // Update manifest
  await updateManifest(runId, action, baseDir);

  return backupFilePath;
}

/**
 * Update backup manifest
 */
async function updateManifest(
  runId: string,
  action: 'replace' | 'add',
  baseDir: string = 'Data/source/sentences/.backups'
): Promise<void> {

  const manifestPath = path.join(baseDir, runId, 'manifest.json');

  let manifest: BackupManifest;
  if (existsSync(manifestPath)) {
    manifest = JSON.parse(readFileSync(manifestPath, 'utf-8'));
  } else {
    manifest = {
      runId,
      createdAt: new Date().toISOString(),
      purpose: 'Sentence regeneration',
      totalBackups: 0,
      status: 'pending',
      stats: {
        replacements: 0,
        additions: 0,
        accepted: 0,
        rejected: 0,
        skipped: 0
      }
    };
  }

  manifest.totalBackups++;
  if (action === 'replace') {
    manifest.stats.replacements++;
  } else {
    manifest.stats.additions++;
  }

  writeFileSync(manifestPath, JSON.stringify(manifest, null, 2), 'utf-8');
}

/**
 * Get target file path from sentence ID
 */
function getTargetFilePath(sentenceId: string): string {
  // Extract lemma and tense from sentence ID
  // Format: "lemma-tense-variation-001"
  const parts = sentenceId.split('-');
  const lemma = parts[0];
  const tenseId = parts.slice(1, -1).join('-');
  return `${lemma}/${tenseId}.json`;
}

/**
 * Generate backup run ID
 */
export function generateRunId(purpose?: string): string {
  const date = new Date().toISOString().split('T')[0];
  const timestamp = Date.now().toString(36);
  const slug = purpose ? slugify(purpose) : 'regeneration';
  return `${date}-${slug}-${timestamp}`;
}

function slugify(text: string): string {
  return text
    .toLowerCase()
    .replace(/[^a-z0-9]+/g, '-')
    .replace(/^-|-$/g, '')
    .substring(0, 30);
}
```

**Step 4: Run test to verify pass**

Run: `cd scripts && npm test -- backup-system.test.ts`
Expected: All tests PASS

**Step 5: Commit backup creation**

```bash
git add scripts/lib/backup-system.ts scripts/lib/backup-system.test.ts
git commit -m "feat(backup): implement backup creation and manifest management"
```

---

## Task 3: Create Interactive Review CLI

**Files:**
- Create: `scripts/review-backups.ts`

**Step 1: Install readline for prompts**

Run: `cd scripts && npm install @types/node --save-dev`
Expected: Types installed (readline is built-in to Node.js)

**Step 2: Write basic review structure**

```typescript
import { readFileSync, readdirSync, existsSync } from 'fs';
import * as readline from 'readline/promises';
import path from 'path';
import type { BackupManifest, SentenceBackup } from './lib/backup-system.js';

/**
 * Interactive review of backup run
 */
export async function reviewBackupRun(runId: string): Promise<void> {
  const backupDir = `Data/source/sentences/.backups/${runId}`;
  const manifestPath = path.join(backupDir, 'manifest.json');

  if (!existsSync(manifestPath)) {
    console.error(`Backup run not found: ${runId}`);
    process.exit(1);
  }

  const manifest: BackupManifest = JSON.parse(
    readFileSync(manifestPath, 'utf-8')
  );

  console.log('='.repeat(60));
  console.log(`BACKUP RUN: ${manifest.runId}`);
  console.log(`Purpose: ${manifest.purpose}`);
  console.log(`Created: ${new Date(manifest.createdAt).toLocaleString()}`);
  console.log(`Total backups: ${manifest.totalBackups}`);
  console.log('='.repeat(60));
  console.log('');

  // Load all backup files
  const backups = await loadAllBackups(backupDir);

  // Filter by review status
  const pending = backups.filter(b => !b.decision);
  const reviewed = backups.filter(b => b.decision);

  console.log(`Pending: ${pending.length}`);
  console.log(`Reviewed: ${reviewed.length}`);
  console.log('');

  if (pending.length === 0) {
    console.log('✓ All backups have been reviewed!');
    return;
  }

  // Review pending backups
  for (const backup of pending) {
    await reviewSingleBackup(backup, manifest);
  }

  console.log('');
  console.log('✓ Review complete!');
}

/**
 * Load all backup files from a backup run
 */
async function loadAllBackups(backupDir: string): Promise<SentenceBackup[]> {
  const backups: SentenceBackup[] = [];

  const replacementsDir = path.join(backupDir, 'replacements');
  const additionsDir = path.join(backupDir, 'additions');

  if (existsSync(replacementsDir)) {
    const files = readdirSync(replacementsDir).filter(f => f.endsWith('.json'));
    for (const file of files) {
      const backup = JSON.parse(
        readFileSync(path.join(replacementsDir, file), 'utf-8')
      );
      backups.push(backup);
    }
  }

  if (existsSync(additionsDir)) {
    const files = readdirSync(additionsDir).filter(f => f.endsWith('.json'));
    for (const file of files) {
      const backup = JSON.parse(
        readFileSync(path.join(additionsDir, file), 'utf-8')
      );
      backups.push(backup);
    }
  }

  return backups;
}

/**
 * Review single backup interactively
 */
async function reviewSingleBackup(
  backup: SentenceBackup,
  manifest: BackupManifest
): Promise<void> {

  console.clear();
  console.log('='.repeat(60));
  console.log(`Sentence ID: ${backup.sentenceId}`);
  console.log(`Action: ${backup.action}`);
  console.log(`Reason: ${backup.reason}`);
  console.log('='.repeat(60));
  console.log('');

  if (backup.original) {
    console.log('ORIGINAL:');
    console.log(`  ${backup.original.template}`);
    console.log('');
  }

  console.log('NEW:');
  console.log(`  ${backup.new.template}`);
  console.log('');

  console.log('Options:');
  console.log('  [a]ccept - Keep new sentence, delete backup');
  console.log('  [r]eject - Restore original, delete new & backup');
  console.log('  [s]kip - Leave for later review');
  console.log('  [q]uit - Exit review (progress saved)');
  console.log('');

  const rl = readline.createInterface({
    input: process.stdin,
    output: process.stdout
  });

  const answer = await rl.question('Decision: ');
  rl.close();

  switch (answer.toLowerCase()) {
    case 'a':
      await acceptBackup(backup, manifest);
      break;
    case 'r':
      await rejectBackup(backup, manifest);
      break;
    case 's':
      await skipBackup(backup, manifest);
      break;
    case 'q':
      process.exit(0);
    default:
      console.log('Invalid choice, skipping...');
      await skipBackup(backup, manifest);
  }
}

// Stub implementations
async function acceptBackup(backup: SentenceBackup, manifest: BackupManifest): Promise<void> {
  console.log('✓ Accepted');
}

async function rejectBackup(backup: SentenceBackup, manifest: BackupManifest): Promise<void> {
  console.log('✓ Rejected');
}

async function skipBackup(backup: SentenceBackup, manifest: BackupManifest): Promise<void> {
  console.log('⏭ Skipped');
}

// CLI entry point
if (import.meta.url === `file://${process.argv[1]}`) {
  const runId = process.argv[2];
  if (!runId) {
    console.error('Usage: node review-backups.ts <run-id>');
    process.exit(1);
  }
  reviewBackupRun(runId);
}
```

**Step 3: Test basic review flow**

Create test backup directory manually:

Run: `mkdir -p Data/source/sentences/.backups/test-run-001/replacements`

Create test manifest and backup files, then run:

Run: `cd scripts && node review-backups.ts test-run-001`
Expected: Shows review interface

**Step 4: Commit basic review CLI**

```bash
git add scripts/review-backups.ts
git commit -m "feat(backup): add interactive review CLI skeleton"
```

---

## Task 4: Implement Accept/Reject/Skip Actions

**Files:**
- Modify: `scripts/review-backups.ts`

**Step 1: Write failing test for accept action**

Add to `scripts/lib/backup-system.test.ts`:

```typescript
import { acceptBackup, rejectBackup, skipBackup } from './backup-system.js';

describe('Review Actions', () => {
  test('acceptBackup marks decision and updates manifest', async () => {
    const backup: SentenceBackup = {
      sentenceId: 'test-001',
      action: 'replace',
      reason: 'too-short',
      details: {},
      new: { template: 'New', blanks: [], vocabLevel: 'A1' },
      targetFile: 'test/presente.json',
      backupFile: 'test-run/replacements/test-001.json'
    };

    const manifest: BackupManifest = {
      runId: 'test-run',
      createdAt: new Date().toISOString(),
      purpose: 'test',
      totalBackups: 1,
      status: 'pending',
      stats: { replacements: 1, additions: 0, accepted: 0, rejected: 0, skipped: 0 }
    };

    await acceptBackup(backup, manifest, 'test-backup-dir');

    expect(backup.decision).toBe('accept');
    expect(manifest.stats.accepted).toBe(1);
  });
});
```

**Step 2: Run test to verify failure**

Run: `cd scripts && npm test -- backup-system.test.ts`
Expected: FAIL - functions not exported

**Step 3: Implement accept/reject/skip in backup-system.ts**

Add to `scripts/lib/backup-system.ts`:

```typescript
/**
 * Accept backup (keep new sentence)
 */
export async function acceptBackup(
  backup: SentenceBackup,
  manifest: BackupManifest,
  baseDir: string = 'Data/source/sentences/.backups'
): Promise<void> {

  // Mark as accepted
  backup.decision = 'accept';
  backup.reviewedAt = new Date().toISOString();

  // Update backup file
  const backupPath = path.join(baseDir, backup.backupFile);
  writeFileSync(backupPath, JSON.stringify(backup, null, 2), 'utf-8');

  // Update manifest
  manifest.stats.accepted++;
  await saveManifest(manifest, baseDir);

  console.log('✓ Accepted - new sentence kept');
}

/**
 * Reject backup (restore original)
 */
export async function rejectBackup(
  backup: SentenceBackup,
  manifest: BackupManifest,
  baseDir: string = 'Data/source/sentences/.backups'
): Promise<void> {

  if (backup.action === 'replace' && backup.original) {
    // Restore original sentence to target file
    const targetPath = path.join('Data/source/sentences', backup.targetFile);
    const targetData = JSON.parse(readFileSync(targetPath, 'utf-8'));

    // Find and replace the sentence
    const sentenceIndex = targetData.sentences.findIndex(
      (s: any) => s.id === backup.sentenceId
    );

    if (sentenceIndex !== -1) {
      targetData.sentences[sentenceIndex] = backup.original;
      writeFileSync(targetPath, JSON.stringify(targetData, null, 2), 'utf-8');
      console.log('✓ Original sentence restored');
    }
  } else if (backup.action === 'add') {
    // Remove added sentence
    const targetPath = path.join('Data/source/sentences', backup.targetFile);
    const targetData = JSON.parse(readFileSync(targetPath, 'utf-8'));

    targetData.sentences = targetData.sentences.filter(
      (s: any) => s.id !== backup.sentenceId
    );

    writeFileSync(targetPath, JSON.stringify(targetData, null, 2), 'utf-8');
    console.log('✓ Added sentence removed');
  }

  // Mark as rejected
  backup.decision = 'reject';
  backup.reviewedAt = new Date().toISOString();

  const backupPath = path.join(baseDir, backup.backupFile);
  writeFileSync(backupPath, JSON.stringify(backup, null, 2), 'utf-8');

  // Update manifest
  manifest.stats.rejected++;
  await saveManifest(manifest, baseDir);

  console.log('✓ Rejected - changes reverted');
}

/**
 * Skip backup for later review
 */
export async function skipBackup(
  backup: SentenceBackup,
  manifest: BackupManifest,
  baseDir: string = 'Data/source/sentences/.backups'
): Promise<void> {

  backup.decision = 'skip';

  const backupPath = path.join(baseDir, backup.backupFile);
  writeFileSync(backupPath, JSON.stringify(backup, null, 2), 'utf-8');

  manifest.stats.skipped++;
  await saveManifest(manifest, baseDir);

  console.log('⏭ Skipped - will review later');
}

/**
 * Save manifest to disk
 */
async function saveManifest(
  manifest: BackupManifest,
  baseDir: string = 'Data/source/sentences/.backups'
): Promise<void> {
  const manifestPath = path.join(baseDir, manifest.runId, 'manifest.json');
  writeFileSync(manifestPath, JSON.stringify(manifest, null, 2), 'utf-8');
}
```

**Step 4: Run test to verify pass**

Run: `cd scripts && npm test -- backup-system.test.ts`
Expected: All tests PASS

**Step 5: Update review-backups.ts to use these functions**

Replace stub implementations:

```typescript
import { acceptBackup, rejectBackup, skipBackup } from './lib/backup-system.js';

// In reviewSingleBackup():
switch (answer.toLowerCase()) {
  case 'a':
    await acceptBackup(backup, manifest);
    break;
  case 'r':
    await rejectBackup(backup, manifest);
    break;
  case 's':
    await skipBackup(backup, manifest);
    break;
  // ... etc
}
```

**Step 6: Commit review actions**

```bash
git add scripts/lib/backup-system.ts scripts/lib/backup-system.test.ts scripts/review-backups.ts
git commit -m "feat(backup): implement accept/reject/skip review actions"
```

---

## Task 5: Add Diff Visualization

**Files:**
- Modify: `scripts/review-backups.ts`

**Step 1: Install chalk for colored output**

Run: `cd scripts && npm install chalk`
Expected: Package installed

**Step 2: Implement diff function**

Add to `scripts/review-backups.ts`:

```typescript
import chalk from 'chalk';

/**
 * Show diff between original and new
 */
function showDiff(original: string, newText: string): void {
  console.log(chalk.red(`  - ${original}`));
  console.log(chalk.green(`  + ${newText}`));
}
```

**Step 3: Add diff to review display**

Update `reviewSingleBackup()`:

```typescript
if (backup.original) {
  console.log('ORIGINAL:');
  console.log(`  ${backup.original.template}`);
  console.log('');
}

console.log('NEW:');
console.log(`  ${backup.new.template}`);
console.log('');

// Show diff
if (backup.original) {
  console.log('DIFF:');
  showDiff(backup.original.template, backup.new.template);
  console.log('');
}
```

**Step 4: Test diff display**

Run: `cd scripts && node review-backups.ts test-run-001`
Expected: Shows colored diff (red for removed, green for added)

**Step 5: Commit diff visualization**

```bash
git add scripts/review-backups.ts scripts/package.json scripts/package-lock.json
git commit -m "feat(backup): add colored diff visualization to review CLI"
```

---

## Task 6: Add Utility Functions

**Files:**
- Create: `scripts/list-backup-runs.ts`

**Step 1: Implement list utility**

```typescript
import { readdirSync, readFileSync, existsSync } from 'fs';
import path from 'path';
import type { BackupManifest } from './lib/backup-system.js';

/**
 * List all backup runs
 */
export function listBackupRuns(): BackupManifest[] {
  const backupsDir = 'Data/source/sentences/.backups';

  if (!existsSync(backupsDir)) {
    return [];
  }

  const runs = readdirSync(backupsDir, { withFileTypes: true })
    .filter(d => d.isDirectory())
    .map(d => d.name);

  const manifests: BackupManifest[] = [];

  for (const runId of runs) {
    const manifestPath = path.join(backupsDir, runId, 'manifest.json');
    if (existsSync(manifestPath)) {
      manifests.push(JSON.parse(readFileSync(manifestPath, 'utf-8')));
    }
  }

  return manifests.sort((a, b) =>
    new Date(b.createdAt).getTime() - new Date(a.createdAt).getTime()
  );
}

/**
 * Print backup runs to console
 */
function printBackupRuns(): void {
  const runs = listBackupRuns();

  if (runs.length === 0) {
    console.log('No backup runs found.');
    return;
  }

  console.log('BACKUP RUNS:');
  console.log('');

  for (const run of runs) {
    console.log(`ID: ${run.runId}`);
    console.log(`  Purpose: ${run.purpose}`);
    console.log(`  Created: ${new Date(run.createdAt).toLocaleString()}`);
    console.log(`  Status: ${run.status}`);
    console.log(`  Total: ${run.totalBackups} backups`);
    console.log(`  Stats: ${run.stats.accepted} accepted, ${run.stats.rejected} rejected, ${run.stats.skipped} skipped`);
    console.log('');
  }
}

// CLI entry point
if (import.meta.url === `file://${process.argv[1]}`) {
  printBackupRuns();
}
```

**Step 2: Test list utility**

Run: `cd scripts && node list-backup-runs.ts`
Expected: Shows all backup runs

**Step 3: Commit list utility**

```bash
git add scripts/list-backup-runs.ts
git commit -m "feat(backup): add utility to list all backup runs"
```

---

## Task 7: Create Cleanup Utility

**Files:**
- Create: `scripts/cleanup-backups.ts`

**Step 1: Implement cleanup function**

```typescript
import { rmSync, existsSync } from 'fs';

/**
 * Cleanup backup run after all reviewed
 */
export async function cleanupBackupRun(runId: string): Promise<void> {
  const backupDir = `Data/source/sentences/.backups/${runId}`;

  if (!existsSync(backupDir)) {
    console.error(`Backup run not found: ${runId}`);
    process.exit(1);
  }

  // Delete entire backup directory
  rmSync(backupDir, { recursive: true, force: true });

  console.log(`✓ Cleaned up backup run: ${runId}`);
}

// CLI entry point
if (import.meta.url === `file://${process.argv[1]}`) {
  const runId = process.argv[2];
  if (!runId) {
    console.error('Usage: node cleanup-backups.ts <run-id>');
    process.exit(1);
  }

  console.log(`⚠️  This will permanently delete backup run: ${runId}`);
  console.log('Are you sure? (yes/no)');

  const readline = await import('readline/promises');
  const rl = readline.createInterface({
    input: process.stdin,
    output: process.stdout
  });

  const answer = await rl.question('> ');
  rl.close();

  if (answer.toLowerCase() === 'yes') {
    await cleanupBackupRun(runId);
  } else {
    console.log('Cancelled.');
  }
}
```

**Step 2: Test cleanup (careful!)**

Create a test backup run, then:

Run: `cd scripts && node cleanup-backups.ts test-run-001`
Expected: Prompts for confirmation, deletes on "yes"

**Step 3: Commit cleanup utility**

```bash
git add scripts/cleanup-backups.ts
git commit -m "feat(backup): add cleanup utility for reviewed backups"
```

---

## Task 8: Integration with Regeneration

**Files:**
- Create example integration in: `scripts/lib/backup-integration-example.ts`

**Step 1: Write example usage**

```typescript
import { createSentenceBackup, generateRunId } from './backup-system.js';

/**
 * Example: Regenerate sentence with backup
 */
async function regenerateSentenceWithBackup(
  sentenceId: string,
  reason: string,
  details: Record<string, unknown>,
  original: any,
  newSentence: any
): Promise<void> {

  // Generate run ID (in production, reuse same run ID for batch)
  const runId = generateRunId('Sentence regeneration');

  // Create backup BEFORE modifying
  await createSentenceBackup(
    sentenceId,
    'replace',
    reason,
    details,
    original,
    newSentence,
    runId
  );

  // Write new sentence to file
  // (Implementation depends on your sentence storage format)
  console.log(`✓ Regenerated ${sentenceId} (backup created in run ${runId})`);
  console.log('');
  console.log('To review:');
  console.log(`  node review-backups.ts ${runId}`);
}

export { regenerateSentenceWithBackup };
```

**Step 2: Document integration pattern**

Add to `scripts/CLAUDE.md`:

```markdown
## Backup System Integration

**Before modifying any sentence:**

```typescript
import { createSentenceBackup, generateRunId } from './lib/backup-system.js';

// At start of batch operation
const runId = generateRunId('Fix too-short sentences');

// For each sentence modification
await createSentenceBackup(
  sentenceId,
  'replace',
  'too-short',
  { wordCount: 5, minRequired: 7 },
  originalSentence,
  newSentence,
  runId
);

// Modify the file
await saveSentence(sentenceId, newSentence);
```

**After batch operation:**

```bash
# Review all changes
node review-backups.ts 2026-01-01-fix-too-short-sentences-abc123

# List all runs
node list-backup-runs.ts

# Cleanup after review
node cleanup-backups.ts 2026-01-01-fix-too-short-sentences-abc123
```
```

**Step 3: Commit integration example**

```bash
git add scripts/lib/backup-integration-example.ts scripts/CLAUDE.md
git commit -m "docs(backup): add integration example and documentation"
```

---

## Task 9: End-to-End Test

**Files:**
- Create: `scripts/test-backup-flow.ts`

**Step 1: Write end-to-end test script**

```typescript
import { createSentenceBackup, generateRunId } from './lib/backup-system.js';
import { mkdirSync, rmSync } from 'fs';

/**
 * Test full backup and review flow
 */
async function testBackupFlow(): Promise<void> {
  const testDir = 'Data/source/sentences/.backups-test';

  console.log('Setting up test...');
  mkdirSync(testDir, { recursive: true });

  const runId = generateRunId('Test backup flow');

  console.log('Creating test backups...');

  // Create a few test backups
  await createSentenceBackup(
    'fazer-presente-001',
    'replace',
    'too-short',
    { wordCount: 5 },
    { template: 'Eu ____.', blanks: [], vocabLevel: 'A1' },
    { template: 'Eu ____ isso amanhã na cidade.', blanks: [], vocabLevel: 'A1' },
    runId,
    testDir
  );

  await createSentenceBackup(
    'ir-futuro-001',
    'add',
    'regencia-gap',
    { preposition: 'para' },
    null,
    { template: 'Quando ____ para casa, me ligue.', blanks: [], vocabLevel: 'A2' },
    runId,
    testDir
  );

  console.log('✓ Test backups created');
  console.log('');
  console.log(`Run ID: ${runId}`);
  console.log('');
  console.log('To test review:');
  console.log(`  node review-backups.ts ${runId}`);
  console.log('');
  console.log('To cleanup:');
  rmSync(testDir, { recursive: true, force: true });
  console.log('✓ Test cleanup complete');
}

if (import.meta.url === `file://${process.argv[1]}`) {
  testBackupFlow();
}
```

**Step 2: Run end-to-end test**

Run: `cd scripts && node test-backup-flow.ts`
Expected: Creates test backups successfully

**Step 3: Manually test review with test data**

Run: `cd scripts && node review-backups.ts <test-run-id>`
Expected: Interactive review works correctly

**Step 4: Verify accept/reject/skip work**

Test each action and verify:
- Accept: backup marked, manifest updated
- Reject: would restore original (test carefully!)
- Skip: backup marked as skipped

**Step 5: Commit test script**

```bash
git add scripts/test-backup-flow.ts
git commit -m "test(backup): add end-to-end test script"
```

---

## Task 10: Documentation and Final Testing

**Files:**
- Create: `docs/backup-system-guide.md`

**Step 1: Write user guide**

```markdown
# Backup System User Guide

## Overview

The backup system creates file-based backups before any sentence modification, enabling selective review and rollback.

## Workflow

### 1. Create Backups During Modification

```typescript
import { createSentenceBackup, generateRunId } from './lib/backup-system.js';

const runId = generateRunId('Fix quality issues');

// Before each modification
await createSentenceBackup(
  sentenceId,
  'replace',  // or 'add'
  'too-short',
  { wordCount: 5 },
  originalSentence,
  newSentence,
  runId
);
```

### 2. Review Changes

```bash
# List all backup runs
node list-backup-runs.ts

# Review specific run
node review-backups.ts 2026-01-01-fix-quality-issues-abc123
```

### 3. Accept/Reject/Skip

- **[a]ccept**: Keep new sentence, mark backup as accepted
- **[r]eject**: Restore original, revert changes
- **[s]kip**: Mark for later review
- **[q]uit**: Exit (progress saved)

### 4. Cleanup

```bash
# After all reviews complete
node cleanup-backups.ts 2026-01-01-fix-quality-issues-abc123
```

## File Structure

```
Data/source/sentences/.backups/
└── 2026-01-01-fix-quality-issues-abc123/
    ├── manifest.json
    ├── replacements/
    │   └── fazer-presente-001.json
    └── additions/
        └── ir-futuro-001.json
```

## Safety Features

- All backups created before modifications
- Interactive review prevents bulk mistakes
- Rejected changes fully restored
- Progress saved on quit
- Git-friendly (each backup is a file)
```

**Step 2: Run full test suite**

Run: `cd scripts && npm test`
Expected: All tests PASS

**Step 3: Test all CLI commands**

```bash
cd scripts

# List runs
node list-backup-runs.ts

# Create test backup
node test-backup-flow.ts

# Review (manual)
# node review-backups.ts <test-run-id>

# Cleanup test
# node cleanup-backups.ts <test-run-id>
```

**Step 4: Commit documentation**

```bash
git add docs/backup-system-guide.md
git commit -m "docs(backup): add comprehensive user guide"
```

**Step 5: Final commit**

```bash
git add -A
git commit -m "feat(backup): complete backup and review system implementation"
```

---

## Success Criteria

- [ ] Backup creation works for replace and add actions
- [ ] Manifest tracks all stats correctly
- [ ] Interactive review displays original/new/diff
- [ ] Accept action marks backup and updates manifest
- [ ] Reject action restores original sentence
- [ ] Skip action marks for later review
- [ ] All backups are git-friendly individual files
- [ ] Cleanup utility removes completed runs
- [ ] List utility shows all runs with stats
- [ ] All tests passing
- [ ] Documentation complete

## Next Steps After Completion

1. Integrate backup creation into all sentence modification scripts
2. Use review system to QA regenerated sentences
3. Track acceptance rate to measure generation quality
4. Build confidence in making bulk changes safely
