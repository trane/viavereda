# Backup and Review System - User Guide

## Overview

The backup and review system provides a safety mechanism for sentence regeneration operations. It tracks all changes before they happen, allows interactive review, and enables rollback of unwanted modifications.

**Key Features:**

- **Safety First** - Changes are backed up before files are modified
- **Interactive Review** - Review each change with accept/reject/skip options
- **Automatic Rollback** - Rejected changes are automatically reverted
- **Audit Trail** - Complete history of all changes with metadata
- **Batch Operations** - Process multiple sentences in a single run

## Architecture

### Directory Structure

```
.backups/
└── 2026-01-01-fix-too-short-sentences-001/
    ├── manifest.json              ← Run metadata and statistics
    ├── replacements/              ← Sentence replacements
    │   └── fizer-conditional-1s-001.json
    └── additions/                 ← New sentence additions
        └── fizer-subjunctive-1s-001.json
```

### Core Components

1. **Backup System** (`lib/backup-system.ts`)
   - Core functions for creating and managing backups
   - Types and interfaces for backup data
   - Accept/reject/skip operations

2. **Review CLI** (`review-backups.ts`)
   - Interactive review interface
   - Displays diffs and metadata
   - Processes user decisions

3. **List Utility** (`list-backup-runs.ts`)
   - Lists all backup runs
   - Shows statistics and progress
   - Color-coded status display

4. **Cleanup Utility** (`cleanup-backups.ts`)
   - Deletes reviewed backup runs
   - Confirms before deletion
   - Shows warnings for unreviewed backups

## Workflow

### 1. Create Backups During Regeneration

When regenerating sentences, create backups **before** modifying files:

```typescript
import { createSentenceBackup, generateRunId } from './lib/backup-system.ts';

// Generate a unique run ID for this regeneration session
const runId = generateRunId("Fix too-short sentences");

// Create backup for a sentence replacement
const backup: SentenceBackup = {
  sentenceId: "fizer-conditional-1s-001",
  action: "replace",
  reason: "too-short",
  details: {
    originalWordCount: 4,
    targetWordCount: 7,
  },
  original: {
    template: "Eu ___ isso.",
    blanks: [{ form: "faria", person: "1s" }],
    vocabLevel: "A1",
  },
  new: {
    template: "Eu ___ isso sem problemas.",
    blanks: [{ form: "faria", person: "1s" }],
    vocabLevel: "A1",
  },
  targetFile: "../Data/source/sentences/A1/fizer.json",
  backupFile: `${runId}/replacements/fizer-conditional-1s-001.json`,
};

// Create the backup
createSentenceBackup(backup, runId, ".backups", "Fix too-short sentences");

// NOW modify the target file
// (The backup is created first for safety)
```

### 2. List All Backup Runs

View all backup runs with statistics:

```bash
cd scripts
node list-backup-runs.ts
```

**Output:**

```
================================================================================
BACKUP RUNS
================================================================================

Run ID: 2026-01-01-fix-too-short-sentences-001
Purpose:       Fix too-short sentences
Created:       1/1/2026, 10:30:00 AM
Status:        pending

Summary:
  Total backups:  15
    Replacements: 12
    Additions:    3

Review Status:
  Pending:        15
  Accepted:       0
  Rejected:       0
  Skipped:        0

Progress:       [                                                  ] 0%

--------------------------------------------------------------------------------
```

### 3. Review Backups Interactively

Review a specific backup run:

```bash
cd scripts
node review-backups.ts 2026-01-01-fix-too-short-sentences-001
```

**Review Interface:**

```
================================================================================
REVIEW BACKUP [1/15]
================================================================================

Sentence ID:  fizer-conditional-1s-001
Action:       replace
Reason:       too-short
Target File:  ../Data/source/sentences/A1/fizer.json

--------------------------------------------------------------------------------
ORIGINAL:
--------------------------------------------------------------------------------
Template:     Eu ___ isso.
Vocab Level:  A1
Blanks:       [{"form":"faria","person":"1s"}]

--------------------------------------------------------------------------------
NEW:
--------------------------------------------------------------------------------
Template:     Eu ___ isso sem problemas.
Vocab Level:  A1
Blanks:       [{"form":"faria","person":"1s"}]

--------------------------------------------------------------------------------
DIFF:
--------------------------------------------------------------------------------
  - Eu ___ isso.
  + Eu ___ isso sem problemas.

================================================================================
Decision:
  [a] Accept   - Apply this change
  [r] Reject   - Discard this change
  [s] Skip     - Review later
  [q] Quit     - Exit review session
================================================================================

Your choice [a/r/s/q]:
```

**Decision Options:**

- **Accept (a)** - Keep the change, mark as reviewed
- **Reject (r)** - Revert the change (restores original or removes addition)
- **Skip (s)** - Defer decision, will appear in next review session
- **Quit (q)** - Exit review, remaining backups stay pending

### 4. Clean Up Reviewed Runs

After reviewing, delete backup runs to free disk space:

```bash
cd scripts
node cleanup-backups.ts 2026-01-01-fix-too-short-sentences-001
```

**Safety Features:**

- Shows run summary before deletion
- Warns if there are unreviewed backups
- Displays directory size
- Requires "yes" confirmation

## Data Types

### BackupManifest

Tracks metadata for a backup run:

```typescript
interface BackupManifest {
  runId: string;           // "2026-01-01-fix-too-short-sentences-001"
  createdAt: string;       // ISO timestamp
  purpose: string;         // "Fix too-short sentences"
  totalBackups: number;    // Total number of backups in this run
  status: "pending" | "reviewed" | "partial";
  stats: {
    replacements: number;  // Number of sentence replacements
    additions: number;     // Number of sentence additions
    accepted: number;      // Number of accepted changes
    rejected: number;      // Number of rejected changes
    skipped: number;       // Number of skipped changes
  };
}
```

### SentenceBackup

Individual backup record:

```typescript
interface SentenceBackup {
  sentenceId: string;      // Unique sentence identifier
  action: "replace" | "add";
  reason: "too-short" | "trigger-saturation" | "placement-imbalance" |
          "regencia-gap" | "manual";
  details: Record<string, unknown>;  // Additional metadata

  // For replacements only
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
  targetFile: string;      // Relative path to sentence file
  backupFile: string;      // Relative path to backup file

  // Review decision (set during review)
  decision?: "accept" | "reject" | "skip";
  reviewedAt?: string;     // ISO timestamp
}
```

## CLI Commands Reference

### list-backup-runs.ts

Lists all backup runs with statistics.

**Usage:**

```bash
node list-backup-runs.ts
```

**No arguments required.**

### review-backups.ts

Interactive review session for a backup run.

**Usage:**

```bash
node review-backups.ts <runId>
```

**Arguments:**

- `<runId>` - The backup run ID to review

**Example:**

```bash
node review-backups.ts 2026-01-01-fix-too-short-sentences-001
```

### cleanup-backups.ts

Deletes a backup run after confirmation.

**Usage:**

```bash
node cleanup-backups.ts <runId>
```

**Arguments:**

- `<runId>` - The backup run ID to delete

**Example:**

```bash
node cleanup-backups.ts 2026-01-01-fix-too-short-sentences-001
```

### test-backup-flow.ts

End-to-end test for the backup system.

**Usage:**

```bash
node test-backup-flow.ts
```

**No arguments required.**

## Integration Guide

### Adding Backups to Existing Code

**Before:**

```typescript
async function regenerateSentence(sentenceId: string) {
  const newSentence = await llm.generate(prompt);
  await saveSentence(sentenceId, newSentence);
}
```

**After:**

```typescript
import { createSentenceBackup, generateRunId } from './lib/backup-system.ts';

async function regenerateSentence(
  sentenceId: string,
  runId: string,
  reason: string
) {
  // Load original sentence
  const original = await loadSentence(sentenceId);

  // Generate new sentence
  const newSentence = await llm.generate(prompt);

  // Create backup BEFORE saving
  const backup: SentenceBackup = {
    sentenceId,
    action: "replace",
    reason,
    details: { originalWordCount: countWords(original.template) },
    original: {
      template: original.template,
      blanks: original.blanks,
      vocabLevel: original.vocabLevel,
    },
    new: {
      template: newSentence.template,
      blanks: newSentence.blanks,
      vocabLevel: newSentence.vocabLevel,
    },
    targetFile: getRelativePath(sentenceFile),
    backupFile: `${runId}/replacements/${sentenceId}.json`,
  };

  createSentenceBackup(backup, runId, ".backups", "Regeneration");

  // NOW save the new sentence
  await saveSentence(sentenceId, newSentence);
}
```

### Batch Regeneration Pattern

```typescript
import { generateRunId } from './lib/backup-system.ts';

async function regenerateBatch(sentences: string[], reason: string) {
  // Generate run ID for the entire batch
  const runId = generateRunId(reason);

  console.log(`Starting batch regeneration: ${runId}`);

  // Process each sentence
  for (const sentenceId of sentences) {
    await regenerateSentence(sentenceId, runId, reason);
  }

  console.log(`\nBatch complete! Review with: node review-backups.ts ${runId}`);
}
```

## Best Practices

### 1. Always Backup Before Modifying

Create backups **before** modifying files, not after. This ensures data integrity even if the modification fails.

### 2. Use Descriptive Run IDs

Use clear, descriptive purposes for run IDs:

```typescript
// Good
generateRunId("Fix too-short sentences in A1 level");
generateRunId("Add talvez trigger sentences");

// Less helpful
generateRunId("Fix sentences");
generateRunId("Update");
```

### 3. Review Regularly

Don't let backup runs accumulate. Review them regularly to:

- Catch problems early
- Free disk space
- Maintain clean audit trail

### 4. Fill in Details

Provide detailed metadata in the `details` field:

```typescript
details: {
  originalWordCount: 4,
  targetWordCount: 7,
  trigger: "talvez",
  cefrLevel: "B1",
  regenerationMethod: "llm",
}
```

This helps during review to understand why changes were made.

### 5. Test in Isolation

Before integrating into production scripts, test the backup system:

```bash
node test-backup-flow.ts
```

## Troubleshooting

### Manifest Not Found

**Problem:** `Error: Backup run "xxx" not found`

**Solution:** Use `list-backup-runs.ts` to see available runs. Check the run ID spelling.

### Rejected Changes Not Reverted

**Problem:** Rejecting a backup doesn't restore the original sentence.

**Cause:** The backup system modifies files during rejection. If the target file has been moved or deleted, restoration will fail.

**Solution:** Ensure target files exist before reviewing. Check file paths in backup records.

### Run ID Collisions

**Problem:** Multiple runs created in the same millisecond have the same ID.

**Solution:** The system uses a counter to prevent this. If you see collisions, there may be a bug. Report it.

### Large Backup Directories

**Problem:** `.backups` directory is consuming too much disk space.

**Solution:** Clean up reviewed runs regularly:

```bash
node list-backup-runs.ts            # Find reviewed runs
node cleanup-backups.ts <runId>     # Delete each one
```

## File Format Reference

### manifest.json

```json
{
  "runId": "2026-01-01-fix-too-short-sentences-001",
  "createdAt": "2026-01-01T10:30:00.000Z",
  "purpose": "Fix too-short sentences",
  "totalBackups": 15,
  "status": "pending",
  "stats": {
    "replacements": 12,
    "additions": 3,
    "accepted": 0,
    "rejected": 0,
    "skipped": 0
  }
}
```

### Backup File (replacement)

```json
{
  "sentenceId": "fizer-conditional-1s-001",
  "action": "replace",
  "reason": "too-short",
  "details": {
    "originalWordCount": 4,
    "targetWordCount": 7
  },
  "original": {
    "template": "Eu ___ isso.",
    "blanks": [{ "form": "faria", "person": "1s" }],
    "vocabLevel": "A1"
  },
  "new": {
    "template": "Eu ___ isso sem problemas.",
    "blanks": [{ "form": "faria", "person": "1s" }],
    "vocabLevel": "A1"
  },
  "targetFile": "../Data/source/sentences/A1/fizer.json",
  "backupFile": "2026-01-01-fix-too-short-sentences-001/replacements/fizer-conditional-1s-001.json",
  "decision": "accept",
  "reviewedAt": "2026-01-01T10:45:00.000Z"
}
```

### Backup File (addition)

```json
{
  "sentenceId": "fizer-subjunctive-1s-001",
  "action": "add",
  "reason": "trigger-saturation",
  "details": {
    "trigger": "talvez",
    "currentCount": 2,
    "targetCount": 3
  },
  "new": {
    "template": "Talvez eu ___ isso amanhã.",
    "blanks": [{ "form": "faça", "person": "1s" }],
    "vocabLevel": "B1",
    "metadata": {
      "triggers": ["talvez"],
      "subjunctiveTrigger": "talvez"
    }
  },
  "targetFile": "../Data/source/sentences/B1/fizer.json",
  "backupFile": "2026-01-01-fix-too-short-sentences-001/additions/fizer-subjunctive-1s-001.json"
}
```

## Related Documentation

- **scripts/CLAUDE.md** - Quick reference for backup system
- **scripts/lib/backup-integration-example.ts** - Code examples
- **scripts/lib/backup-system.ts** - API documentation
- **scripts/review-backups.ts** - Review interface code

## Version History

**v1.0.0** (2026-01-01)
- Initial release
- Basic backup and review functionality
- Interactive CLI tools
- End-to-end tests
