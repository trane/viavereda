# CEFR Level Adjustment Plan

## Problem Statement

The current pipeline generates no B2, C1, or C2 forms because:
1. Maximum tense base level is B1
2. Frequency modifier thresholds (≤100, ≤500, >500) don't match our 150-verb dataset
3. With 150 verbs, no verb reaches rank 501+ to get the +1 modifier needed for B2/C1/C2

Current output: A1: 3100 forms, A2: 2950 forms, B1: 1000 forms, B2: 0, C1: 0, C2: 0

## Analysis

### Current System
- **Tense base levels**: A1, A2, B1 only
- **Frequency modifiers**: -1 (rank ≤100), 0 (rank ≤500), +1 (rank >500)
- **Result**: Max level = B1 + 0 = B1

### Target Distribution
Based on the legacy format assembler's frequency-based approach (25/25/30/35/25/10 verbs):
- Each verb has ~47 forms (7,050 forms / 150 verbs)
- Desired distribution:
  - A1: ~1,175 forms (25 verbs × 47)
  - A2: ~1,175 forms (25 verbs × 47)
  - B1: ~1,410 forms (30 verbs × 47)
  - B2: ~1,645 forms (35 verbs × 47)
  - C1: ~1,175 forms (25 verbs × 47)
  - C2: ~470 forms (10 verbs × 47)

## Solution: Hybrid Approach

Adjust both tense base levels AND frequency modifiers to properly distribute forms across all CEFR levels.

### Part 1: Increase Compound Tense Base Levels

Update `Data/source/tenses/*.json`:
- `mais-que-perfeito-composto.json`: Change baseLevel from "A2" → "B2"
- `futuro-composto.json`: Change baseLevel from "A2" → "B2"

**Rationale**: Compound tenses are pedagogically more advanced and typically taught at intermediate/advanced levels.

### Part 2: Adjust Frequency Modifiers

Update `scripts/compute-cefr.ts` lines 17-21:

**Current**:
```typescript
function getFrequencyModifier(rank: number): number {
  if (rank <= 100) return -1;
  if (rank <= 500) return 0;
  return 1;
}
```

**New**:
```typescript
function getFrequencyModifier(rank: number): number {
  // Adjusted for 150-verb dataset
  if (rank <= 50) return -1;    // Top 50: reduce by 1 level
  if (rank <= 100) return 0;    // Middle 50: no change
  return 1;                      // Bottom 50: increase by 1 level
}
```

**Rationale**:
- Most frequent verbs (1-50) should have easier conjugations
- Middle frequency (51-100) at base level
- Least frequent (101-150) should have more advanced conjugations

### Expected Results

With these changes:
- **A1 forms**: High-frequency verbs (ranks 1-50) with A1/A2 tenses, modified -1
- **A2 forms**: High-frequency verbs with A2 tenses, mid-frequency verbs with A1 tenses
- **B1 forms**: Various combinations reaching B1
- **B2 forms**: Low-frequency verbs (101-150) with B1 tenses (+1 = B2), OR any verb with new B2 compound tenses
- **C1 forms**: Low-frequency verbs with B2 compound tenses (+1 = C1)
- **C2 forms**: Low-frequency verbs with highest-level conjugations

## Implementation Tasks

### Task 1: Update Compound Tense Base Levels
**File**: `Data/source/tenses/mais-que-perfeito-composto.json`
- Change `baseLevel` from "A2" to "B2"

**File**: `Data/source/tenses/futuro-composto.json`
- Change `baseLevel` from "A2" to "B2"

**Verification**: Read both files to confirm changes

### Task 2: Update Frequency Modifier Logic
**File**: `scripts/compute-cefr.ts`
- Update `getFrequencyModifier()` function (lines 17-21)
- Change thresholds from 100/500 to 50/100
- Add comment explaining 150-verb dataset rationale

**Verification**: Read file to confirm changes

### Task 3: Regenerate Forms with New CEFR Levels
**Commands**:
```bash
cd scripts
node compute-cefr.ts
```

**Verification**: Check `Data/derived/forms/*.json` files to ensure B2/C1/C2 levels exist

### Task 4: Run Full Pipeline
**Commands**:
```bash
cd scripts
export ANTHROPIC_API_KEY="..."
node run-dataset-pipeline.ts
```

**Expected output**: All CEFR levels (A1-C2) should have forms

### Task 5: Verify Distribution
**File**: `docs/coverage-report.md`
- Check form distribution across CEFR levels
- Verify B2, C1, C2 levels now have forms
- Compare actual distribution to target distribution

**Success criteria**:
- B2 forms > 0
- C1 forms > 0
- C2 forms > 0
- Distribution roughly matches target (±20%)

## Testing Strategy

1. **Unit test**: Verify `getFrequencyModifier()` returns correct values for ranks 1, 50, 51, 100, 101, 150
2. **Integration test**: Verify specific forms have expected CEFR levels (e.g., "pagar" rank 106 + B2 tense = C1)
3. **System test**: Run full pipeline and verify output distribution

## Rollback Plan

If results are unsatisfactory:
1. Revert tense base levels: `git checkout Data/source/tenses/*.json`
2. Revert frequency modifier: `git checkout scripts/compute-cefr.ts`
3. Regenerate forms: `cd scripts && node compute-cefr.ts`

## Success Metrics

- ✅ B2 forms generated: target ~1,645 (20-30% of total)
- ✅ C1 forms generated: target ~1,175 (15-20% of total)
- ✅ C2 forms generated: target ~470 (5-10% of total)
- ✅ No regression in A1/A2/B1 distribution
- ✅ All existing tests pass
