# Task 10: Integration Test - Execution Guide

**Date:** 2025-12-22
**Prerequisites:** API keys already configured in environment

---

## Overview

This task validates the complete incremental LLM validation system end-to-end with real API calls. You'll run the full pipeline and verify that validation, auto-fix, and manual review workflows function correctly.

**Expected Duration:** 1-2 hours (depending on verb count)
**Expected Cost:** ~$0.01-0.02 in Gemini API calls for full dataset

---

## Pre-flight Checks

### 1. Verify API Keys

```bash
# Confirm both keys are set
echo "Anthropic API key: ${ANTHROPIC_API_KEY:0:10}..."
echo "Gemini API key: ${GEMINI_API_KEY:0:10}..."

# Both should show truncated keys, not empty
```

### 2. Verify Environment

```bash
cd /Users/andrewkuhnhausen/code/viavereda/scripts

# Check all scripts are present
ls -la 2-parse-verb-data.ts 4-generate-sentences.ts 6-validate-verbs.ts 7-repair-verbs.ts

# Verify all are executable
chmod +x *.ts
```

### 3. Create Data Directory

```bash
# Create intermediate directory if it doesn't exist
mkdir -p ../Data/intermediate

# Verify it exists
ls -ld ../Data/intermediate/
```

---

## Step 1: Run Script 2 (Conjugation Generation + Validation)

This script generates missing conjugation tenses and validates them with Gemini.

```bash
cd /Users/andrewkuhnhausen/code/viavereda/scripts

# Run with full logging
./2-parse-verb-data.ts 2>&1 | tee ../Data/intermediate/test-script-2.log

# Expected output:
# - "Loaded existing progress with N verbs"
# - "Found X verbs needing generation"
# - "Generating missing tenses for verbs..."
# - "Validating batch with Gemini..."
# - For each verb: either "✓" (success) or "⚠️" (issues found)
# - Batch Summary: "X verbs processed, Y auto-fixed, Z need manual review"
```

**What to look for:**
- ✅ Script completes without errors
- ✅ Validation runs after each batch
- ✅ Auto-fix attempts are logged
- ✅ Summary shows counts (processed, fixed, needs review)

**Record in test results:**
```
Script 2 Results:
- Total verbs processed: ____
- Auto-fixed: ____
- Needs manual review: ____
- Any errors: ____
```

---

## Step 2: Verify Validation State Created

```bash
# Check file exists
ls -lh ../Data/intermediate/validation-state.json

# Expected: File exists with reasonable size (e.g., 10-50KB for 100 verbs)

# Inspect structure
cat ../Data/intermediate/validation-state.json | head -100

# Expected JSON structure:
# {
#   "lastRun": "2025-12-22T...",
#   "verbs": {
#     "falar": {
#       "conjugations": {
#         "hash": "abc123...",
#         "lastValidated": "2025-12-22T...",
#         "issues": [],
#         "needsManualReview": false,
#         "fixAttempts": 0
#       }
#     },
#     ...
#   }
# }
```

**What to verify:**
- ✅ `lastRun` timestamp is recent
- ✅ `verbs` object contains processed verbs
- ✅ Each verb has `conjugations` component
- ✅ Hash values are 64-character hex strings
- ✅ `issues` arrays are present (empty if no issues)

**Record in test results:**
```
Validation State:
- File size: ____
- Number of verbs: ____
- Verbs with needsManualReview=true: ____
- Example verb with issues (if any): ____
```

---

## Step 3: Inspect a Validation State Entry (Optional Deep Dive)

```bash
# Use jq to inspect specific verb (if jq installed)
cat ../Data/intermediate/validation-state.json | jq '.verbs.falar'

# Or use grep to find verbs with issues
cat ../Data/intermediate/validation-state.json | grep -A 10 '"needsManualReview": true'
```

**Look for:**
- Verbs with `needsManualReview: true`
- Non-empty `issues` arrays
- `fixAttempts` counts (should be 0 or 1)

---

## Step 4: Run Script 4 (Sentence Generation + Validation)

This script generates sentence templates and validates them with Gemini.

**Important:** This requires that prior scripts have run (script 3 adds CEFR levels).

```bash
cd /Users/andrewkuhnhausen/code/viavereda/scripts

# Run with full logging
./4-generate-sentences.ts 2>&1 | tee ../Data/intermediate/test-script-4.log

# Expected output:
# - "Loaded existing progress with N verbs"
# - "Found X verbs needing sentence generation"
# - "Generating sentences for verbs..."
# - "Validating batch with Gemini..."
# - For each verb: validation results
# - Batch Summary: "X verbs processed, Y auto-fixed, Z need manual review"
```

**What to look for:**
- ✅ Script completes without errors
- ✅ Validation runs after each batch
- ✅ Sentences validated for grammar, naturalness, CEFR appropriateness
- ✅ Placeholder "____" presence checked
- ✅ Summary shows statistics

**Record in test results:**
```
Script 4 Results:
- Total verbs processed: ____
- Auto-fixed: ____
- Needs manual review: ____
- Common validation issues: ____
```

---

## Step 5: Verify Validation State Updated

```bash
# Check validation state now includes sentences
cat ../Data/intermediate/validation-state.json | head -150

# Look for verbs with both components:
# "conjugations": { ... },
# "sentences": { ... }
```

**What to verify:**
- ✅ Verbs now have `sentences` component
- ✅ Sentences have their own hash, issues, needsManualReview flags
- ✅ `lastRun` timestamp updated

---

## Step 6: Run Script 6 (Validation Check)

This script performs structural validation and checks for manual review flags.

```bash
cd /Users/andrewkuhnhausen/code/viavereda/scripts

# Run validation
./6-validate-verbs.ts

# Expected output:
# - "✓ Verb count: 150" (or your target count)
# - "CEFR Distribution:" with breakdown
# - "✓ All verbs have complete conjugations and templates"
# - "Checking validation state..."
# - Either "✅ VALIDATION PASSED" or "❌ VALIDATION FAILED"
```

**Possible Outcomes:**

### A) Validation Passes
```
✅ VALIDATION PASSED
==================================================
```
- All structural checks pass
- No verbs flagged for manual review
- Pipeline is complete!

### B) Validation Fails - Manual Review Needed
```
⚠️  3 items need manual review:
  falar (conjugations):
    - [preteritoPerfeito.eu] Conjugation doesn't match irregular pattern
  fazer (sentences):
    - [sentenceTemplates.futuroDoSubjuntivo] Too complex for A1 level

❌ VALIDATION FAILED

Run './scripts/7-repair-verbs.ts' to fix manually.
```
- Proceed to Step 7

**Record in test results:**
```
Script 6 Results:
- Structural validation: PASS/FAIL
- Manual review items: ____
- Verbs needing repair: ____
```

---

## Step 7: Run Manual Repair (If Needed)

Only run this if Step 6 reported verbs needing manual review.

### Option A: Interactive Mode (Recommended for First Run)

```bash
cd /Users/andrewkuhnhausen/code/viavereda/scripts

./7-repair-verbs.ts

# Expected output:
# - "Found X items needing manual review"
# - For each item:
#   - Verb name and component
#   - List of issues
#   - Options: 1. Retry LLM fix, 2. Skip, 3. Mark as reviewed
# - Auto-selects option 1 (retry) for each
```

### Option B: Batch Mode (Auto-retry All)

```bash
cd /Users/andrewkuhnhausen/code/viavereda/scripts

./7-repair-verbs.ts --batch 2>&1 | tee ../Data/intermediate/test-script-7.log

# Expected output:
# - "Found X items needing manual review"
# - For each: "→ Auto-retrying (batch mode)..."
# - Results: "✓ Fix successful" or "⚠️ Still has N issues"
```

**What to look for:**
- ✅ Script loads validation state correctly
- ✅ Identifies all flagged verbs
- ✅ Attempts regeneration with Gemini
- ✅ Re-validates after fix
- ✅ Updates validation state (clears flag if successful)
- ✅ Saves changes back to data files

**Record in test results:**
```
Script 7 Results:
- Items attempted: ____
- Successfully fixed: ____
- Still need review: ____
- Verbs that couldn't be fixed: ____
```

---

## Step 8: Re-run Validation (After Repairs)

```bash
cd /Users/andrewkuhnhausen/code/viavereda/scripts

# Run validation again
./6-validate-verbs.ts

# Expected: Either passes now, or shows remaining issues
```

**If still failing:**
- Document which verbs couldn't be auto-fixed
- These may need manual data correction
- Consider the validation criteria (may be too strict)

---

## Step 9: Document Test Results

Create a comprehensive test results document:

```bash
# Create test results file
cat > /Users/andrewkuhnhausen/code/viavereda/docs/plans/2025-12-22-test-results.md << 'EOF'
# Integration Test Results

**Date:** 2025-12-22
**Tester:** [Your name]
**Environment:** macOS (Darwin 25.1.0)

## Test Summary

- ✅/❌ Script 2 (Conjugations + Validation)
- ✅/❌ Script 4 (Sentences + Validation)
- ✅/❌ Script 6 (Structural Validation)
- ✅/❌ Script 7 (Manual Repair) [if needed]

## Script 2: Conjugation Generation + Validation

### Execution
- Start time: ____
- End time: ____
- Duration: ____

### Results
- Total verbs processed: ____
- Verbs with validation issues: ____
- Auto-fixed: ____
- Needs manual review: ____

### Issues Found
[List verbs that had conjugation issues, what the issues were]

Example:
- `falar` - preteritoPerfeito.eu: Conjugation doesn't match expected pattern
- `fazer` - imperativo.voce_ele_ela: Incorrect irregular form

### Auto-Fix Success Rate
- Attempted: ____
- Successful: ____
- Failed: ____
- Success rate: ____%

## Script 4: Sentence Generation + Validation

### Execution
- Start time: ____
- End time: ____
- Duration: ____

### Results
- Total verbs processed: ____
- Verbs with validation issues: ____
- Auto-fixed: ____
- Needs manual review: ____

### Common Issues
[Categorize common validation failures]

Examples:
- Too complex for CEFR level
- Unnatural phrasing
- Missing placeholder
- Grammar errors

### Auto-Fix Success Rate
- Attempted: ____
- Successful: ____
- Failed: ____
- Success rate: ____%

## Script 6: Structural Validation

### Results
- ✅/❌ Verb count matches target
- ✅/❌ CEFR distribution correct
- ✅/❌ All conjugations present
- ✅/❌ All sentence templates present
- ✅/❌ No manual review flags

### Manual Review Items
[List verbs that need manual review after auto-fix attempts]

- `verb1` (component): [issues]
- `verb2` (component): [issues]

## Script 7: Manual Repair (If Run)

### Results
- Items attempted: ____
- Successfully fixed: ____
- Still need review: ____

### Unfixable Items
[List verbs that couldn't be auto-fixed even after manual retry]

- `verb` (component): [reason why it can't be fixed]

## Validation State Analysis

### File Structure
- File size: ____ KB
- Number of verbs tracked: ____
- Verbs with conjugations validated: ____
- Verbs with sentences validated: ____

### State Quality
- ✅/❌ All processed verbs have validation state
- ✅/❌ Hashes are properly formatted (64-char hex)
- ✅/❌ Timestamps are valid ISO format
- ✅/❌ Issue arrays are structured correctly

## Cost Analysis

### API Usage
- Estimated Anthropic API calls: ____
- Estimated Gemini API calls: ____
- Estimated cost: $____

## Performance

### Script 2
- Verbs per minute: ____
- Average time per batch: ____

### Script 4
- Verbs per minute: ____
- Average time per batch: ____

## Issues Encountered

[List any problems, errors, or unexpected behavior]

1. Issue: ____
   Solution: ____

2. Issue: ____
   Solution: ____

## Recommendations

[Based on test results, suggest improvements]

1. ____
2. ____
3. ____

## Conclusion

[Overall assessment]

- ✅/❌ Validation system works as designed
- ✅/❌ Auto-fix reduces manual work significantly
- ✅/❌ Manual repair tool handles edge cases
- ✅/❌ Ready for production use

**Final Status:** PASS / FAIL / NEEDS WORK

---

**Tester Signature:** ____
**Date:** ____
EOF

# Edit the file and fill in your results
code /Users/andrewkuhnhausen/code/viavereda/docs/plans/2025-12-22-test-results.md
# or
nano /Users/andrewkuhnhausen/code/viavereda/docs/plans/2025-12-22-test-results.md
```

---

## Step 10: Commit Test Results

```bash
cd /Users/andrewkuhnhausen/code/viavereda

# Add test results
git add docs/plans/2025-12-22-test-results.md

# Commit
git commit -m "test: document integration test results

Completed end-to-end integration test of incremental LLM validation system.
Verified conjugation and sentence validation, auto-fix, and manual repair workflows.

🤖 Generated with [Claude Code](https://claude.com/claude-code)

Co-Authored-By: Claude Sonnet 4.5 <noreply@anthropic.com>"
```

---

## Expected Behavior Summary

### Happy Path (All Tests Pass)
1. Script 2 generates conjugations → validates → all pass or auto-fix → no manual review needed
2. Script 4 generates sentences → validates → all pass or auto-fix → no manual review needed
3. Script 6 passes structural validation, no manual review flags
4. Pipeline complete!

### Auto-Fix Path (Some Issues Fixed)
1. Script 2/4 finds issues → auto-fix attempts → some succeed, some fail
2. Script 6 reports manual review needed for failed fixes
3. Script 7 attempts re-fix → most succeed
4. Re-run Script 6 → passes

### Manual Intervention Path (Edge Cases)
1. Script 2/4 finds issues → auto-fix attempts → some persistently fail
2. Script 6 reports manual review needed
3. Script 7 attempts re-fix → still failing
4. Manual data correction needed (edit intermediate JSON files)
5. Re-run Script 6 → passes

---

## Troubleshooting

### Script fails with "ANTHROPIC_API_KEY not set"
```bash
# Verify environment variable
echo $ANTHROPIC_API_KEY

# If empty, set it (should already be done per task description)
export ANTHROPIC_API_KEY="your_key"
```

### Script fails with "GEMINI_API_KEY not set"
```bash
# Verify environment variable
echo $GEMINI_API_KEY

# If empty, set it
export GEMINI_API_KEY="your_key"
```

### "Rate limit hit" errors
```bash
# Wait 60 seconds and retry
sleep 60
./script-name.ts
```

### Validation state file corrupted
```bash
# Backup current state
cp ../Data/intermediate/validation-state.json ../Data/intermediate/validation-state.json.backup

# Delete corrupted file (will regenerate on next run)
rm ../Data/intermediate/validation-state.json

# Re-run script
./script-name.ts
```

### Script hangs or takes too long
```bash
# Check if API is responding
curl -H "x-api-key: $GEMINI_API_KEY" \
  "https://generativelanguage.googleapis.com/v1beta/models/gemini-2.0-flash-exp?key=$GEMINI_API_KEY"

# Expected: JSON response with model info
```

---

## Success Criteria

Task 10 is complete when:

- ✅ All scripts (2, 4, 6) run without fatal errors
- ✅ Validation state file created and structurally valid
- ✅ Auto-fix attempted for validation issues
- ✅ Manual repair tool (script 7) successfully processes flagged verbs
- ✅ Test results documented in `docs/plans/2025-12-22-test-results.md`
- ✅ Test results committed to git

**After completing this task, the entire implementation plan will be finished!**
