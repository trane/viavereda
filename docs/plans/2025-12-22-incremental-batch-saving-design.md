# Incremental Batch Saving for Verb Data Parser

**Date**: 2025-12-22
**Status**: Approved
**Context**: Stage 2 of verb content pipeline (`2-parse-verb-data.ts`)

## Problem

LLM generation is expensive and sometimes produces bad data. The script processes 150 verbs in batches of 20 but saves only at the end. A mid-processing error loses all previously generated batches, requiring expensive re-generation.

## Solution

Save progress after each successful batch to preserve completed work. Add retry logic for transient failures. Resume from last saved state.

## Architecture

### High-Level Flow

1. Load existing progress from `intermediate-verbs.json` if present
2. Parse CSV data
3. Filter already-processed verbs (check `missingData` array)
4. Process remaining verbs in batches of 20:
   - Generate missing tenses via LLM with retry logic
   - Merge generated data into verbs array
   - Save entire verbs array to disk
5. Final save to ensure persistence

### Resume Logic

On script start:
- Load existing verbs from `intermediate-verbs.json` if present, otherwise parse from CSV
- Existing verbs may contain partial progress

Before processing:
- Filter verbs: `verbs.filter(v => v.missingData && v.missingData.length > 0)`
- Process only incomplete verbs in batches
- Preserve completed verbs in final output

Example: If 60 of 150 verbs completed before crash, the next run processes the remaining 90.

### Retry Logic

Wrap LLM calls in a retry function with exponential backoff:

```typescript
async function generateWithRetry<T>(
  fn: () => Promise<T>,
  maxRetries: number = 3
): Promise<T> {
  for (let attempt = 0; attempt <= maxRetries; attempt++) {
    try {
      return await fn();
    } catch (error) {
      if (attempt === maxRetries) throw error;
      const delay = Math.pow(2, attempt) * 1000; // 1s, 2s, 4s
      console.log(`  Retry ${attempt + 1}/${maxRetries} after ${delay}ms...`);
      await new Promise(resolve => setTimeout(resolve, delay));
    }
  }
  throw new Error('Unreachable');
}
```

Retry delays: 1s, 2s, 4s (exponential backoff)
Handles: Rate limits, temporary outages, transient network errors
On final failure: Stop script, preserve saved batches, show error

### Incremental Saving

After each successful batch:

```typescript
// Merge generated data
for (const gen of generated) {
  const verb = batch.find((v) => v.infinitive === gen.infinitive);
  if (verb) {
    verb.conjugations.futuroDoPreterito = gen.futuroDoPreterito;
    verb.conjugations.imperativo = gen.imperativo;
    verb.conjugations.gerundioParticipio = gen.gerundioParticipio;
    verb.missingData = [];
  }
}

// Save immediately
writeJSON('../Data/intermediate/intermediate-verbs.json', { verbs: allVerbs });
console.log(`✓ Generated tenses for batch (saved progress)`);
```

**Critical**: Pass the full `verbs` array (not just incomplete ones) to `generateMissingTenses()` to save the complete dataset including processed verbs.

## Error Handling

### Partial Batch Failures

When LLM returns partial data (e.g., 15 of 20 verbs):
- Merge successful verbs
- Keep `missingData` populated for missing verbs
- Save progress to prevent re-generation of successful verbs
- Retry missing verbs on next run

### File Corruption Protection

Use atomic writes via temporary file:

```typescript
const tempPath = `${outputPath}.tmp`;
writeJSON(tempPath, data);
fs.renameSync(tempPath, outputPath);
```

Prevents partial writes from corrupting the progress file.

### Progress Logging

Clear indicators show state:
- "Loaded 60 complete verbs, processing remaining 90..."
- "Batch 3/8 complete (saved)"
- "Retry 2/3 after 2000ms..."

### Validation After Load

When loading existing progress:
1. Verify JSON structure validity
2. Verify verbs array exists and is an array
3. On corruption: Log warning and parse fresh from CSV

## Implementation Changes

### Modified Function Signature

```typescript
async function generateMissingTenses(
  verbs: IntermediateVerb[],        // Full array for saving
  incompleteVerbs: IntermediateVerb[], // Only these get processed
  existingVerbs: any[]
): Promise<void>
```

### Main Flow Changes

```typescript
// After parsing CSV...

// Load existing progress or use freshly parsed verbs
let verbs = parsedVerbs;
const progressPath = '../Data/intermediate/intermediate-verbs.json';
if (fs.existsSync(progressPath)) {
  const progressData = readJSON(progressPath);
  if (progressData && Array.isArray(progressData.verbs)) {
    verbs = progressData.verbs;
    console.log('Loaded existing progress');
  }
}

// Filter incomplete verbs
const incompleteVerbs = verbs.filter(v => v.missingData && v.missingData.length > 0);
console.log(`Found ${incompleteVerbs.length} verbs needing generation`);

if (incompleteVerbs.length > 0) {
  await generateMissingTenses(verbs, incompleteVerbs, existingData.verbs);
}
```

## Benefits

1. **Cost savings**: Never re-generate successfully completed batches
2. **Resilience**: Handles transient API errors via retry logic
3. **Transparency**: Clear progress indicators show resume state
4. **Safety**: Atomic writes prevent file corruption
5. **Flexibility**: Partial batch failures don't block entire run

## Trade-offs

- Increased disk I/O (write after each batch vs once at end)
- More complex resume detection logic
- File corruption risk (mitigated by atomic writes)

The trade-offs are minimal; the benefits are significant for expensive LLM operations.
