# Next Feature Workflow

## Token-Efficient Workflow (Recommended)

Use Node.js scripts to handle housework, minimizing Claude prompts.

### Before Claude Session

```bash
cd scripts && npm run agent:prep
# Or with options:
node agent-prep.ts --skip-baseline     # Skip tests if you know they pass
node agent-prep.ts --feature-id <id>   # Specific feature
node agent-prep.ts --model haiku       # Suggest haiku for simple features
```

**Output:** TOON-formatted context (~150 tokens vs ~800 for full JSON)

### During Claude Session

1. Paste the TOON context output
2. Claude implements the feature
3. Claude commits with `Feature: {feature-id}`
4. Claude reports: `DONE` or `BLOCKED <reason>`

**Mid-session verification:**
```bash
cd scripts && npm run agent:verify
# Outputs compact pass/fail summary
```

### After Claude Session

```bash
cd scripts && node agent-complete.ts --feature-id <id> --status completed --commit <sha>
# Or if blocked:
node agent-complete.ts --feature-id <id> --status blocked --reason "description"
```

---

## Manual Workflow (Legacy)

Use when scripts aren't available or for complex orchestration.

### Before spawning subagent:

1. **Get next feature** (full details):
   ```bash
   jq '(.features | map(select(.status == "completed")) | map(.id)) as $completed | .features | map(select(.status == "pending" and ((.depends_on // []) | all(. as $dep | $completed | contains([$dep]))))) | .[0]' docs/features.json
   ```

2. **Update status** to `"in_progress"` in features.json

3. **Log start** to agent-progress.jsonl:
   ```jsonl
   {"timestamp":"...","session":N,"feature_id":"...","status":"started","agent":"claude-opus-4-5"}
   ```

4. **Determine test command** based on feature scope:
   - If deliverable/steps involve `scripts/` → `cd scripts && npm test`
   - If deliverable/steps involve only `docs/` → no test command (skip in template)
   - Otherwise (iOS app, ViaVeredaCore, etc.) → `xcodebuild test -scheme ViaVeredaApp -destination 'platform=iOS Simulator,name=iPhone 14 Pro' 2>&1 | xcsift -f toon`

   > **xcsift:** Provides 30-60% token reduction. Install: `brew install ldomaradzki/tap/xcsift`

5. **Spawn subagent** with Task tool (`subagent_type: "general-purpose"`), passing the minimal prompt below.

### Minimal Subagent Prompt

```
Implement: {FEATURE_ID}
{DESCRIPTION}

Steps:
{STEPS - numbered}

Test: {TEST_COMMAND}
Verification: {VERIFICATION_TYPE}

Read docs/agent-constraints.md for rules.
Commit with "Feature: {FEATURE_ID}".
Report: DONE|BLOCKED <reason>
```

### After subagent completes:

**If successful:**
- Update status to `"completed"` in features.json
- Log to agent-progress.jsonl
- Commit tracking: `git add docs/agent-progress.jsonl docs/features.json && git commit -m "chore: update tracking for {FEATURE_ID}"`

**If blocked:**
- Update status to `"blocked"`, add `blocked_reason`
- Log blocker to agent-progress.jsonl
- Commit tracking files

---

## Model Selection

| Feature Complexity | Recommended Model |
|--------------------|-------------------|
| Simple (< 20 lines, single file) | haiku |
| Medium (multi-file, straightforward logic) | sonnet |
| Complex (architecture, debugging, multi-step) | opus |

Add `complexity` field to features.json to auto-suggest.
