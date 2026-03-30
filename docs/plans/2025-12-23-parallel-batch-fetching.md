# Parallel Batch Fetching Implementation Plan

> **For Claude:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan task-by-task.

**Goal:** Improve conjugacao.com.br fetching performance by processing verbs in parallel batches of 5.

**Architecture:** Add a `processBatchInParallel` helper function that processes verbs in chunks of 5 concurrently, then update the `generateMissingTenses` function to use parallel processing instead of sequential.

**Tech Stack:** TypeScript, Node.js, Promise.all

---

## Task 1: Add Parallel Batch Processing Helper Function

**Files:**
- Modify: `scripts/2-parse-verb-data.ts` (add after updateFromWebsite, around line 177)

**Step 1: Add processBatchInParallel function**

Add this function after the `updateFromWebsite` function (around line 177):

```typescript
async function processBatchInParallel(
  verbs: IntermediateVerb[],
  validationState: any,
  parallelBatchSize: number = 5
): Promise<{ totalFixed: number; totalNeedsReview: number }> {
  let totalFixed = 0;
  let totalNeedsReview = 0;

  // Process in parallel batches of N
  for (let i = 0; i < verbs.length; i += parallelBatchSize) {
    const parallelBatch = verbs.slice(i, Math.min(i + parallelBatchSize, verbs.length));

    console.log(`  Processing ${parallelBatch.length} verbs in parallel (${i + 1}-${i + parallelBatch.length} of ${verbs.length})...`);

    // Process all verbs in this parallel batch concurrently
    const results = await Promise.all(
      parallelBatch.map(async (verb) => {
        console.log(`    • ${verb.infinitive}...`);

        if (!validationState.verbs[verb.infinitive]) {
          validationState.verbs[verb.infinitive] = {};
        }

        const result = await updateFromWebsite(verb);
        validationState.verbs[verb.infinitive].conjugations = result;

        return result;
      })
    );

    // Count results
    for (const result of results) {
      if (result.needsManualReview) {
        totalNeedsReview++;
      } else if (result.fixAttempts > 0) {
        totalFixed++;
      }
    }

    console.log(`  ✓ Completed parallel batch of ${parallelBatch.length} verbs`);
  }

  return { totalFixed, totalNeedsReview };
}
```

**Step 2: Verify syntax**

Run: `npx tsc --noEmit scripts/2-parse-verb-data.ts`

**Step 3: Commit**

```bash
git add scripts/2-parse-verb-data.ts
git commit -m "feat: add parallel batch processing helper for conjugacao.com.br fetching"
```

---

## Task 2: Update generateMissingTenses to Use Parallel Processing

**Files:**
- Modify: `scripts/2-parse-verb-data.ts:253-268` (replace sequential loop)

**Step 1: Replace sequential processing with parallel batch call**

Find the section around lines 253-268 that currently does:
```typescript
    // Update from website
    console.log(`\n  Updating batch from conjugacao.com.br...`);
    for (const verb of batch) {
      if (!validationState.verbs[verb.infinitive]) {
        validationState.verbs[verb.infinitive] = {};
      }

      console.log(`  Processing ${verb.infinitive}...`);
      const result = await updateFromWebsite(verb);
      validationState.verbs[verb.infinitive].conjugations = result;

      if (result.needsManualReview) {
        totalNeedsReview++;
      } else if (result.fixAttempts > 0) {
        totalFixed++;
      }
    }
```

Replace it with:
```typescript
    // Update from website (in parallel batches of 5)
    console.log(`\n  Updating batch from conjugacao.com.br (parallel batches of 5)...`);
    const batchResults = await processBatchInParallel(batch, validationState, 5);
    totalFixed += batchResults.totalFixed;
    totalNeedsReview += batchResults.totalNeedsReview;
```

**Step 2: Verify syntax**

Run: `npx tsc --noEmit scripts/2-parse-verb-data.ts`

**Step 3: Test with small batch**

Run the script on a few verbs to verify parallel processing works:
```bash
# Should see multiple verbs being processed concurrently
ANTHROPIC_API_KEY=<key> node --loader ts-node/esm scripts/2-parse-verb-data.ts
```

Expected output should show verbs processing in parallel (e.g., "• ser...", "• estar...", "• ter..." appearing together).

**Step 4: Commit**

```bash
git add scripts/2-parse-verb-data.ts
git commit -m "feat: update generateMissingTenses to use parallel batch processing"
```

---

## Success Criteria

1. ✓ processBatchInParallel function processes verbs in chunks of configurable size (default 5)
2. ✓ Promise.all used to run fetches concurrently within each batch
3. ✓ generateMissingTenses uses new parallel processing instead of sequential loop
4. ✓ Validation state tracking still works correctly
5. ✓ Error handling preserved (updateFromWebsite has try-catch)
6. ✓ Progress tracking still accurate (totalFixed, totalNeedsReview)
7. ✓ Console output shows parallel processing (multiple verbs at once)
8. ✓ TypeScript compilation succeeds
9. ✓ All changes committed

## Notes

- Parallel batch size of 5 balances performance with API rate limits
- Each parallel batch still processes sequentially (batch 1, then batch 2, etc.)
- Within each batch of 5, all verbs fetch concurrently
- updateFromWebsite already has retry logic and error handling
- This should significantly speed up large batches (20+ verbs)
