# Sentence Review & Rollback System

**Date:** 2025-12-31  
**Status:** Approved Design  
**Dependencies:**  
- Any system that modifies sentences (regeneration, validation fixes, etc.)

**Estimated Time:** 4-5 hours

## Problem Statement

When regenerating or modifying sentences, we need safety and quality control:

1. **No undo mechanism** - Changes are permanent, mistakes can't be easily reverted
2. **No visibility into changes** - Hard to see what was changed and why
3. **No batch review** - Must review changes one-by-one during generation
4. **No git-friendly workflow** - Large commits with mixed good/bad changes
5. **Risk aversion** - Fear of making changes because they're hard to undo

**Current workflow issues:**
```
1. Run regeneration script
2. Changes written directly to source files
3. Realize some changes are worse than originals
4. Manual file-by-file git revert
5. Lose good changes along with bad ones
```

## Goals

Build a review system that:
1. **Creates backups** before any sentence modifications
2. **Tracks reasons** for each change (too-short, trigger-saturation, etc.)
3. **Enables review** through interactive CLI
4. **Supports selective rollback** (keep good, revert bad)
5. **Git-friendly** with individual commit-ready files

## Solution Architecture

### Backup-First Modification Flow

```
┌────────────────────┐
│ Regeneration       │
│ (or any modifier)  │
└─────────┬──────────┘
          │
          ▼
┌────────────────────┐
│ 1. Create Backup   │ → Data/source/sentences/.backups/
│                    │   2025-12-31-run-001/
└─────────┬──────────┘
          │
          ▼
┌────────────────────┐
│ 2. Write New       │ → Data/source/sentences/
│    Sentence        │   (modified files)
└─────────┬──────────┘
          │
          ▼
┌────────────────────┐
│ 3. Interactive     │ → User decisions:
│    Review          │   [a]ccept, [r]eject, [s]kip
└─────────┬──────────┘
          │
          ▼
┌────────────────────┐
│ 4. Apply Decisions │ → Accept: delete backup
│                    │   Reject: restore original
│                    │   Skip: leave for later
└────────────────────┘
```

### File-Based Backup Structure

```
Data/source/sentences/.backups/
└── 2025-12-31-regeneration-001/
    ├── manifest.json
    ├── replacements/
    │   ├── voltar-futuro-subjuntivo-001.json
    │   └── fazer-presente-subjuntivo-042.json
    └── additions/
        ├── gostar-presente-regencia-de-003.json
        └── assistir-presente-regencia-a-004.json
```

**Why file-based?**
- Git-friendly (can review in diffs)
- Persistent across sessions
- Easy to share/discuss specific changes
- No database dependency

## Data Structures

### Backup Manifest

```typescript
interface BackupManifest {
  runId: string;              // "2025-12-31-regeneration-001"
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
```

### Individual Backup File

```typescript
interface SentenceBackup {
  sentenceId: string;         // "voltar-futuro-subjuntivo-001"
  action: 'replace' | 'add';
  reason: 'too-short' | 'trigger-saturation' | 'placement-imbalance' | 'regencia-gap' | 'manual';
  details: Record<string, unknown>;  // Reason-specific details
  
  // For replacements
  original?: {
    template: string;
    blanks: BlankData[];
    vocabLevel: string;
    metadata?: Record<string, unknown>;
  };
  
  // For all backups
  new: {
    template: string;
    blanks: BlankData[];
    vocabLevel: string;
    metadata?: Record<string, unknown>;
  };
  
  // File paths for restoration
  targetFile: string;         // Relative to Data/source/sentences/
  backupFile: string;         // Relative to .backups/
  
  // Review decision
  decision?: 'accept' | 'reject' | 'skip';
  reviewedAt?: string;
}
```

### Example Backup File

```json
{
  "sentenceId": "voltar-futuro-subjuntivo-ligarei-001",
  "action": "replace",
  "reason": "too-short",
  "details": {
    "wordCount": 5,
    "minRequired": 7
  },
  "original": {
    "template": "Ligarei quando ____ para casa.",
    "blanks": [{
      "correctAnswer": "voltar",
      "position": 3,
      "person": 1,
      "number": "singular",
      "tense": "futuro-do-subjuntivo"
    }],
    "vocabLevel": "A2"
  },
  "new": {
    "template": "Vou ligar para você assim que ____ para casa depois do trabalho.",
    "blanks": [{
      "correctAnswer": "voltar",
      "position": 7,
      "person": 1,
      "number": "singular",
      "tense": "futuro-do-subjuntivo"
    }],
    "vocabLevel": "A2",
    "metadata": {
      "corpusGuidance": {
        "selectedTrigger": "assim que",
        "triggerWeight": 0.15,
        "verbPlacement": "late",
        "wordPosition": 7
      }
    }
  },
  "targetFile": "voltar/futuro-subjuntivo.json",
  "backupFile": "2025-12-31-regeneration-001/replacements/voltar-futuro-subjuntivo-001.json"
}
```

## Implementation Details

### Backup Creation

```typescript
/**
 * Create backup before modifying sentence
 */
export async function createSentenceBackup(
  sentenceId: string,
  action: 'replace' | 'add',
  reason: string,
  details: Record<string, unknown>,
  original: SentenceData | null,  // null for additions
  newSentence: SentenceData,
  runId: string
): Promise<string> {
  
  // Ensure backup directory exists
  const backupDir = `Data/source/sentences/.backups/${runId}`;
  const subDir = action === 'replace' ? 'replacements' : 'additions';
  const backupPath = path.join(backupDir, subDir);
  await ensureDir(backupPath);
  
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
  await writeJSON(backupFilePath, backup);
  
  // Update manifest
  await updateManifest(runId, action);
  
  return backupFilePath;
}

/**
 * Update backup manifest
 */
async function updateManifest(
  runId: string,
  action: 'replace' | 'add'
): Promise<void> {
  
  const manifestPath = `Data/source/sentences/.backups/${runId}/manifest.json`;
  
  let manifest: BackupManifest;
  if (existsSync(manifestPath)) {
    manifest = await loadJSON(manifestPath);
  } else {
    manifest = {
      runId,
      createdAt: new Date().toISOString(),
      purpose: 'Sentence regeneration',  // Can be customized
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
  
  await writeJSON(manifestPath, manifest);
}
```

### Interactive Review CLI

```typescript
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
  
  const manifest: BackupManifest = await loadJSON(manifestPath);
  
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
  console.log(`Reviewed: ${reviewed.length} (${manifest.stats.accepted} accepted, ${manifest.stats.rejected} rejected, ${manifest.stats.skipped} skipped)`);
  console.log('');
  
  if (pending.length === 0) {
    console.log('✓ All backups have been reviewed!');
    console.log('');
    console.log('Options:');
    console.log('  [c]lean - Remove backup directory (accepted changes stay)');
    console.log('  [q]uit - Exit without cleaning');
    
    const answer = await prompt('Choice: ');
    if (answer === 'c') {
      await cleanupBackupRun(runId);
    }
    return;
  }
  
  // Review pending backups
  for (const backup of pending) {
    await reviewSingleBackup(backup, manifest);
  }
  
  console.log('');
  console.log('✓ Review complete!');
  await updateManifestStatus(manifest);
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
  console.log(`Details: ${JSON.stringify(backup.details, null, 2)}`);
  console.log('='.repeat(60));
  console.log('');
  
  if (backup.original) {
    console.log('ORIGINAL:');
    console.log(`  ${backup.original.template}`);
    console.log(`  Vocab Level: ${backup.original.vocabLevel}`);
    console.log('');
  }
  
  console.log('NEW:');
  console.log(`  ${backup.new.template}`);
  console.log(`  Vocab Level: ${backup.new.vocabLevel}`);
  if (backup.new.metadata?.corpusGuidance) {
    console.log(`  Trigger: ${backup.new.metadata.corpusGuidance.selectedTrigger}`);
    console.log(`  Placement: ${backup.new.metadata.corpusGuidance.verbPlacement}`);
  }
  console.log('');
  
  // Show diff
  if (backup.original) {
    console.log('DIFF:');
    showDiff(backup.original.template, backup.new.template);
    console.log('');
  }
  
  console.log('Options:');
  console.log('  [a]ccept - Keep new sentence, delete backup');
  console.log('  [r]eject - Restore original, delete new & backup');
  console.log('  [s]kip - Leave for later review');
  console.log('  [q]uit - Exit review (progress saved)');
  console.log('');
  
  const answer = await prompt('Decision: ');
  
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
      await updateManifestStatus(manifest);
      process.exit(0);
    default:
      console.log('Invalid choice, skipping...');
      await skipBackup(backup, manifest);
  }
}

/**
 * Accept backup (keep new sentence)
 */
async function acceptBackup(
  backup: SentenceBackup,
  manifest: BackupManifest
): Promise<void> {
  
  // Mark as accepted
  backup.decision = 'accept';
  backup.reviewedAt = new Date().toISOString();
  
  // Update backup file
  const backupPath = `Data/source/sentences/.backups/${backup.backupFile}`;
  await writeJSON(backupPath, backup);
  
  // Update manifest
  manifest.stats.accepted++;
  await saveManifest(manifest);
  
  console.log('✓ Accepted - new sentence kept');
}

/**
 * Reject backup (restore original)
 */
async function rejectBackup(
  backup: SentenceBackup,
  manifest: BackupManifest
): Promise<void> {
  
  if (backup.action === 'replace' && backup.original) {
    // Restore original sentence
    const targetPath = `Data/source/sentences/${backup.targetFile}`;
    const targetData = await loadJSON(targetPath);
    
    // Find and replace the sentence
    const sentenceIndex = targetData.sentences.findIndex(
      (s: SentenceData) => s.id === backup.sentenceId
    );
    
    if (sentenceIndex !== -1) {
      targetData.sentences[sentenceIndex] = backup.original;
      await writeJSON(targetPath, targetData);
      console.log('✓ Original sentence restored');
    }
  } else if (backup.action === 'add') {
    // Remove added sentence
    const targetPath = `Data/source/sentences/${backup.targetFile}`;
    const targetData = await loadJSON(targetPath);
    
    targetData.sentences = targetData.sentences.filter(
      (s: SentenceData) => s.id !== backup.sentenceId
    );
    
    await writeJSON(targetPath, targetData);
    console.log('✓ Added sentence removed');
  }
  
  // Mark as rejected
  backup.decision = 'reject';
  backup.reviewedAt = new Date().toISOString();
  
  const backupPath = `Data/source/sentences/.backups/${backup.backupFile}`;
  await writeJSON(backupPath, backup);
  
  // Update manifest
  manifest.stats.rejected++;
  await saveManifest(manifest);
  
  console.log('✓ Rejected - changes reverted');
}

/**
 * Skip backup for later review
 */
async function skipBackup(
  backup: SentenceBackup,
  manifest: BackupManifest
): Promise<void> {
  
  backup.decision = 'skip';
  
  const backupPath = `Data/source/sentences/.backups/${backup.backupFile}`;
  await writeJSON(backupPath, backup);
  
  manifest.stats.skipped++;
  await saveManifest(manifest);
  
  console.log('⏭ Skipped - will review later');
}

/**
 * Show diff between original and new
 */
function showDiff(original: string, newText: string): void {
  const originalWords = original.split(/\s+/);
  const newWords = newText.split(/\s+/);
  
  console.log(chalk.red(`  - ${original}`));
  console.log(chalk.green(`  + ${newText}`));
}

/**
 * Cleanup backup run after all reviewed
 */
async function cleanupBackupRun(runId: string): Promise<void> {
  const backupDir = `Data/source/sentences/.backups/${runId}`;
  
  // Delete entire backup directory
  await fs.rm(backupDir, { recursive: true, force: true });
  
  console.log(`✓ Cleaned up backup run: ${runId}`);
}
```

### Utility Functions

```typescript
/**
 * List all backup runs
 */
export async function listBackupRuns(): Promise<BackupManifest[]> {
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
      manifests.push(await loadJSON(manifestPath));
    }
  }
  
  return manifests.sort((a, b) => 
    new Date(b.createdAt).getTime() - new Date(a.createdAt).getTime()
  );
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

## Integration with Regeneration

### Example Usage in Regeneration Script

```typescript
async function regenerateSentence(
  sentenceId: string,
  reason: string,
  details: Record<string, unknown>,
  runId: string
): Promise<void> {
  
  // Load original sentence
  const original = await loadSentence(sentenceId);
  
  // Generate new sentence
  const newSentence = await generateSentenceWithBlanking(
    form,
    corpusConfig,
    stats
  );
  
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
  await saveSentence(sentenceId, newSentence);
  
  console.log(`✓ Regenerated ${sentenceId} (backup created)`);
}
```

## Implementation Plan

### Phase 1: Backup Infrastructure (2 hours)

**Tasks:**
- Create backup directory structure
- Implement `createSentenceBackup()`
- Implement manifest management
- Write unit tests

**Deliverable:** Working backup creation

### Phase 2: Review CLI (2-3 hours)

**Tasks:**
- Implement `reviewBackupRun()`
- Build interactive prompts
- Add diff display
- Implement accept/reject/skip logic

**Deliverable:** Interactive review system

### Phase 3: Utilities (1 hour)

**Tasks:**
- List backup runs
- Cleanup functionality
- Generate run IDs
- Filter and search

**Deliverable:** Complete utility suite

## Success Metrics

**Safety:**
- 100% of modifications create backups
- All backups contain complete original data
- Rejected changes fully restored

**Usability:**
- Review process < 5 seconds per sentence
- Diff clearly shows changes
- Can resume review later

**Git-Friendliness:**
- Each backup is a separate file
- Can review in git diffs
- Easy to share specific backups

## Future Enhancements

1. **Batch operations** - Accept/reject multiple at once by filter
2. **Export reports** - Markdown summary of review decisions
3. **Undo review** - Change decision after review
4. **Compare mode** - Side-by-side comparison tool
5. **Web UI** - Browser-based review interface
6. **Automated quality checks** - Flag suspicious changes automatically

## Notes

**Why interactive CLI instead of automated?**
- Human judgment is essential for quality
- Some "improvements" may be subjective
- Cultural context hard to validate automatically
- Builds confidence in the regeneration process

**What if review is interrupted?**
- All decisions saved immediately
- Can resume from where you left off
- Manifest tracks progress
- Nothing lost on crash/exit

**Can I review later?**
- Yes, backups persist indefinitely
- Can review days/weeks later
- Multiple runs can exist simultaneously
- Cleanup is manual and explicit
