# Incremental Batch Saving Implementation Plan

> **For Claude:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan task-by-task.

**Goal:** Implement incremental batch saving in the verb data parser to preserve LLM-generated work and enable resume from failures.

**Architecture:** Add retry logic with exponential backoff, save after each batch to `intermediate-verbs.json`, load and validate existing progress on startup, skip already-processed verbs using `missingData` array.

**Tech Stack:** TypeScript, Node.js, file-system operations (atomic writes)

---

## Task 1: Add Retry Function with Exponential Backoff

**Files:**
- Modify: `scripts/2-parse-verb-data.ts:14-69`

**Step 1: Add retry function above generateMissingTenses**

Add this function between line 13 and line 14:

```typescript
async function generateWithRetry<T>(
  fn: () => Promise<T>,
  maxRetries: number = 3
): Promise<T> {
  for (let attempt = 0; attempt <= maxRetries; attempt++) {
    try {
      return await fn();
    } catch (error) {
      if (attempt === maxRetries) {
        throw error;
      }
      const delay = Math.pow(2, attempt) * 1000; // 1s, 2s, 4s
      console.log(`  ⚠️  Retry ${attempt + 1}/${maxRetries} after ${delay}ms...`);
      await new Promise(resolve => setTimeout(resolve, delay));
    }
  }
  throw new Error('Unreachable');
}
```

**Step 2: Wrap LLM call in retry function**

Replace line 54:
```typescript
const generated = await client.generateJSON<any[]>(prompt, systemPrompt);
```

With:
```typescript
const generated = await generateWithRetry(() =>
  client.generateJSON<any[]>(prompt, systemPrompt)
);
```

**Step 3: Test retry logic manually**

Run: `npm run pipeline:parse-verbs` (or equivalent command)
Expected: Script should retry on transient failures

**Step 4: Commit**

```bash
git add scripts/2-parse-verb-data.ts
git commit -m "feat: add retry logic with exponential backoff for LLM calls"
```

---

## Task 2: Add Atomic Write Function

**Files:**
- Create: `scripts/lib/file-utils.ts` (if functions need to be added)
- Modify: `scripts/lib/file-utils.ts`

**Step 1: Check if writeJSON supports atomic writes**

Read: `scripts/lib/file-utils.ts`
Check if atomic write functionality exists.

**Step 2: Add atomic write function if needed**

If not present, add to `scripts/lib/file-utils.ts`:

```typescript
export function writeJSONAtomic(filePath: string, data: any): void {
  const tempPath = `${filePath}.tmp`;
  const content = JSON.stringify(data, null, 2);
  fs.writeFileSync(tempPath, content, 'utf-8');
  fs.renameSync(tempPath, filePath);
}
```

If already atomic, skip to Step 4.

**Step 3: Export atomic write function**

Ensure `writeJSONAtomic` is exported from `scripts/lib/file-utils.ts`.

**Step 4: Commit**

```bash
git add scripts/lib/file-utils.ts
git commit -m "feat: add atomic write function for safe file updates"
```

---

## Task 3: Modify generateMissingTenses Function Signature

**Files:**
- Modify: `scripts/2-parse-verb-data.ts:14-69`

**Step 1: Update function signature**

Change line 14-17 from:
```typescript
async function generateMissingTenses(
  verbs: IntermediateVerb[],
  existingVerbs: any[]
): Promise<void> {
```

To:
```typescript
async function generateMissingTenses(
  allVerbs: IntermediateVerb[],
  incompleteVerbs: IntermediateVerb[],
  existingVerbs: any[],
  outputPath: string
): Promise<void> {
```

**Step 2: Update loop to use incompleteVerbs**

Change line 26 from:
```typescript
for (let i = 0; i < verbs.length; i += batchSize) {
```

To:
```typescript
for (let i = 0; i < incompleteVerbs.length; i += batchSize) {
```

**Step 3: Update batch slicing**

Change line 27 from:
```typescript
const batch = verbs.slice(i, i + batchSize);
```

To:
```typescript
const batch = incompleteVerbs.slice(i, i + batchSize);
```

**Step 4: Update progress log**

Change line 28 from:
```typescript
console.log(`Generating missing tenses for verbs ${i + 1}-${Math.min(i + batchSize, verbs.length)}...`);
```

To:
```typescript
console.log(`Generating missing tenses for verbs ${i + 1}-${Math.min(i + batchSize, incompleteVerbs.length)} of ${incompleteVerbs.length}...`);
```

**Step 5: Commit**

```bash
git add scripts/2-parse-verb-data.ts
git commit -m "refactor: update generateMissingTenses to accept separate arrays"
```

---

## Task 4: Add Incremental Saving After Each Batch

**Files:**
- Modify: `scripts/2-parse-verb-data.ts:14-69`

**Step 1: Import atomic write function**

At top of file, update line 3:
```typescript
import { readJSON, writeJSON, writeJSONAtomic, ensureDir } from './lib/file-utils.ts';
```

If `writeJSONAtomic` doesn't exist, use `writeJSON`.

**Step 2: Add save after batch merge**

After the batch merge loop (after line 66, before line 67), add:

```typescript
// Save progress immediately after each batch
writeJSON(outputPath, { verbs: allVerbs });
console.log(`✓ Generated tenses for batch ${Math.floor(i / batchSize) + 1} (saved progress)`);
```

**Step 3: Remove old progress log**

Remove or replace line 67:
```typescript
console.log(`✓ Generated tenses for batch`);
```

(Already replaced in Step 2)

**Step 4: Commit**

```bash
git add scripts/2-parse-verb-data.ts
git commit -m "feat: save progress after each successful batch"
```

---

## Task 5: Add Progress Loading and Validation

**Files:**
- Modify: `scripts/2-parse-verb-data.ts:71-209`

**Step 1: Add progress loading function**

Add before `parseVerbData` function (around line 71):

```typescript
function loadExistingProgress(progressPath: string, parsedVerbs: IntermediateVerb[]): IntermediateVerb[] {
  if (!fs.existsSync(progressPath)) {
    console.log('No existing progress found, starting fresh');
    return parsedVerbs;
  }

  try {
    const progressData = readJSON(progressPath);

    // Validate structure
    if (!progressData || !Array.isArray(progressData.verbs)) {
      console.log('⚠️  Invalid progress file structure, starting fresh');
      return parsedVerbs;
    }

    console.log(`Loaded existing progress with ${progressData.verbs.length} verbs`);
    return progressData.verbs;
  } catch (error) {
    console.log(`⚠️  Failed to load progress: ${error.message}, starting fresh`);
    return parsedVerbs;
  }
}
```

**Step 2: Use progress loading in parseVerbData**

After line 196 (after verbs are parsed and before console.log), add:

```typescript
// Load existing progress or use freshly parsed verbs
const progressPath = '../Data/intermediate/intermediate-verbs.json';
const verbsWithProgress = loadExistingProgress(progressPath, verbs);
```

**Step 3: Filter incomplete verbs**

After the progress loading, add:

```typescript
// Filter incomplete verbs
const incompleteVerbs = verbsWithProgress.filter(v => v.missingData && v.missingData.length > 0);
console.log(`Found ${incompleteVerbs.length} verbs needing generation (${verbsWithProgress.length - incompleteVerbs.length} already complete)`);
```

**Step 4: Update generateMissingTenses call**

Replace lines 197-201:
```typescript
console.log(`✓ Parsed ${verbs.length} verbs with 7 tenses each`);
console.log('  Generating 3 missing tenses via LLM...\n');

// Load existing verbs for reference
const existingData = readJSON(config.sources.existingVerbs);
await generateMissingTenses(verbs, existingData.verbs);
```

With:
```typescript
console.log(`✓ Parsed ${verbsWithProgress.length} verbs with 7 tenses each`);

if (incompleteVerbs.length > 0) {
  console.log(`  Generating 3 missing tenses via LLM for ${incompleteVerbs.length} verbs...\n`);

  // Load existing verbs for reference
  const existingData = readJSON(config.sources.existingVerbs);
  await generateMissingTenses(verbsWithProgress, incompleteVerbs, existingData.verbs, progressPath);

  console.log('✓ Generated all missing tenses\n');
} else {
  console.log('✓ All verbs already have complete data\n');
}
```

**Step 5: Update final save**

Replace lines 203-207:
```typescript
console.log('✓ Generated all missing tenses\n');

// Save complete intermediate result
ensureDir('../Data/intermediate');
writeJSON('../Data/intermediate/intermediate-verbs.json', { verbs });
console.log('✅ Stage 2 complete: Complete conjugations saved\n');
```

With:
```typescript
// Final save to ensure everything persisted
ensureDir('../Data/intermediate');
writeJSON(progressPath, { verbs: verbsWithProgress });
console.log('✅ Stage 2 complete: Complete conjugations saved\n');
```

**Step 6: Commit**

```bash
git add scripts/2-parse-verb-data.ts
git commit -m "feat: add progress loading, validation, and resume capability"
```

---

## Task 6: Handle Partial Batch Failures

**Files:**
- Modify: `scripts/2-parse-verb-data.ts:56-66`

**Step 1: Update batch merge logic to preserve missingData**

The current merge logic (lines 57-65) already handles this correctly by only clearing `missingData` for verbs that were successfully returned by the LLM. Verify the logic:

```typescript
// Merge generated tenses into verbs
for (const gen of generated) {
  const verb = batch.find((v) => v.infinitive === gen.infinitive);
  if (verb) {
    verb.conjugations.futuroDoPreterito = gen.futuroDoPreterito;
    verb.conjugations.imperativo = gen.imperativo;
    verb.conjugations.gerundioParticipio = gen.gerundioParticipio;
    verb.missingData = [];
  }
}
```

This logic already:
- Only updates verbs found in `generated`
- Only clears `missingData` for successfully processed verbs
- Leaves `missingData` intact for verbs not returned by LLM

**Step 2: Add logging for partial batches**

After the merge loop, before the save, add:

```typescript
const successCount = generated.length;
const expectedCount = batch.length;
if (successCount < expectedCount) {
  console.log(`  ⚠️  Partial batch: ${successCount}/${expectedCount} verbs generated`);
}
```

**Step 3: Commit**

```bash
git add scripts/2-parse-verb-data.ts
git commit -m "feat: add logging for partial batch generation"
```

---

## Task 7: Test Resume Functionality

**Files:**
- Test manually with the script

**Step 1: Run script to generate first few batches**

Run: `npm run pipeline:parse-verbs` (or equivalent)
Let it complete 1-2 batches, then stop with Ctrl+C.

**Step 2: Verify progress file exists**

Check: `../Data/intermediate/intermediate-verbs.json` should exist with partial data.

**Step 3: Run script again**

Run: `npm run pipeline:parse-verbs`
Expected: Should load existing progress and skip already-completed verbs.

**Step 4: Verify completion**

Check logs show:
- "Loaded existing progress with N verbs"
- "Found X verbs needing generation (Y already complete)"
- Script completes successfully

**Step 5: Document test results**

No commit needed (manual testing).

---

## Task 8: Update Documentation

**Files:**
- Modify: `docs/pipeline-stages.md` (if exists) or create documentation

**Step 1: Check if pipeline documentation exists**

Look for: `docs/pipeline-stages.md` or similar.

**Step 2: Add resume instructions**

If documentation exists, add section:

```markdown
### Stage 2: Parse Verb Data - Resume Capability

The parser automatically saves progress after each batch. If interrupted:
- Progress is saved to `Data/intermediate/intermediate-verbs.json`
- Simply re-run the script to resume from last saved state
- Already-processed verbs are automatically skipped
- Partial batches are handled gracefully
```

**Step 3: Commit**

```bash
git add docs/
git commit -m "docs: add resume capability documentation for stage 2"
```

---

## Completion Checklist

After all tasks:
- [ ] Retry logic works (test with simulated failures)
- [ ] Progress saves after each batch
- [ ] Resume skips completed verbs
- [ ] Partial batches handled correctly
- [ ] Atomic writes prevent corruption
- [ ] Clear progress logging
- [ ] Documentation updated

## Testing Strategy

**Manual Integration Test:**
1. Delete `../Data/intermediate/intermediate-verbs.json`
2. Run script
3. Interrupt after 2 batches (Ctrl+C)
4. Verify progress file has 40 complete verbs (2 batches × 20)
5. Re-run script
6. Verify it loads progress and continues from verb 41
7. Let it complete
8. Verify final output has all 150 verbs

**Retry Test:**
1. Temporarily modify LLM client to fail randomly
2. Run script
3. Verify retries occur with exponential backoff
4. Verify eventual success or proper error after max retries

---

## Notes

- All file paths assume running from `scripts/` directory
- The script uses relative paths like `../Data/intermediate/`
- Progress file location: `../Data/intermediate/intermediate-verbs.json`
- Batch size is currently 20 verbs per batch
- Max retries is 3 with delays: 1s, 2s, 4s
