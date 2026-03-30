# Agent Constraints

**Source:** [Effective Harnesses for Long-Running Agents](https://www.anthropic.com/engineering/effective-harnesses-for-long-running-agents)

These rules are non-negotiable. Violating them wastes human time and creates regressions.

---

## Orchestrator/Subagent Model

> **Note:** When using `docs/next-feature-plz.md`, an **orchestrator** spawns a **subagent** to implement features.
>
> **Orchestrator handles:** Reading features.json, updating status, logging to agent-progress.jsonl, committing tracking files
>
> **Subagent handles:** Implementation, verification, committing feature code — following the rules below
>
> The "File Update Protocol" section documents the tracking format but subagents should NOT write to these files directly.

---

## Absolute Rules

### 1. One Feature Per Session

**You may only work on ONE feature per session.**

- Read `docs/features.json` at session start
- Select the first `pending` feature where all `depends_on` are `completed`
- Do not start another feature until the current one is done
- If blocked, stop the session — do not pivot to a different feature

### 2. Tests Must Pass

**It is unacceptable to commit with failing tests.**

- Run the full test suite before committing
- If tests fail, fix them before proceeding
- If you cannot fix them after 2 attempts, mark the feature as `blocked` and stop

### 3. No Test Removal

**Tests can only be migrated or added, never deleted without explicit approval.**

- Removing a test requires `requires_human_review: true` on the feature
- Migrating tests (XCUITest → ViewInspector) is allowed
- Adding new tests is encouraged

### 4. Baseline First

**Always run tests before making changes.**

Session start sequence:
1. Verify working directory
2. Check git status (must be clean)
3. Run baseline tests (see below)
4. Only then begin implementation

**Test commands by scope:**
| Feature touches | Test command |
|-----------------|--------------|
| `scripts/` (pipeline) | `cd scripts && npm test` |
| `docs/` only | None (skip baseline) |
| iOS app (full) | `xcodebuild test -scheme ViaVeredaApp -destination 'platform=iOS Simulator,name=iPhone 14 Pro' 2>&1 \| xcsift -f toon && echo "✅" \|\| echo "❌"` |
| `Packages/ViaVeredaCore/` | `swift test --package-path Packages/ViaVeredaCore 2>&1 \| xcsift -f toon && echo "✅" \|\| echo "❌"` |
| `Packages/ViaVeredaUI/` | `swift test --package-path Packages/ViaVeredaUI 2>&1 \| xcsift -f toon && echo "✅" \|\| echo "❌"` |
| All packages (fast) | `swift test --package-path Packages/ViaVeredaCore && swift test --package-path Packages/ViaVeredaUI` |

> **xcsift:** All `xcodebuild` and `swift test` output must be piped through `xcsift -f toon` for token-efficient structured output. Install: `brew install ldomaradzki/tap/xcsift` or see https://github.com/ldomaradzki/xcsift

> Steps 4-5 from original (review progress, get next feature) are now **orchestrator responsibilities** when using the subagent model.

### 5. Human Review Gates

**Stop at features marked `requires_human_review: true`.**

When completing a feature that requires human review:
1. Commit your work
2. Report back that feature is complete but needs review
3. **Orchestrator** sets status to `awaiting_review` and logs to agent-progress.jsonl
4. **Stop** — do not proceed to the next feature
5. Wait for human to approve and set status to `completed`

---

## Code Architecture Rules

**Read `docs/code-architecture.md`** before adding new code.

### Module Boundaries (Non-Negotiable)

| Module | May Import | May NOT Import |
|--------|------------|----------------|
| `ViaVeredaCore` | Foundation, SwiftData | ViaVeredaUI, SwiftUI |
| `ViaVeredaUI` | SwiftUI, Foundation | ViaVeredaCore |
| `ViaVeredaApp` | Both Core and UI | (can import anything) |

**Violation = Architectural regression.** Fix before committing.

### Where to Put Code

| Code Type | Location |
|-----------|----------|
| Domain models, repositories, services | `Packages/ViaVeredaCore/` |
| Reusable UI components, theme | `Packages/ViaVeredaUI/` |
| Feature screens, ViewModels | `ViaVeredaApp/Sources/Features/` |
| App entry, DI | `ViaVeredaApp/Sources/App/` |
| App-level tests | `ViaVeredaApp/Tests/UnitTests/` |

When unsure, read `docs/code-architecture.md` for the full decision tree.

---

## Hard Stops (from PRD)

These conditions require immediate stop. Do not attempt workarounds.

| Condition | Action |
|-----------|--------|
| Test suite won't compile after 2 attempts | STOP, describe error, await guidance |
| Same MCP/CLI command fails twice | STOP, don't retry, describe what was tried |
| Uncertainty about desired behavior | ASK before implementing |
| Xcode project file changes (`.xcodeproj`/`.xcworkspace`) | REQUEST REVIEW before committing |

---

## File Update Protocol

> **Orchestrator responsibility** — Subagents report back; orchestrator updates these files.

### features.json (Mutable)

Status transitions:
- `pending` → `in_progress` when you start
- `in_progress` → `completed` when done (with `completed_at`; commit SHA goes in agent-progress.jsonl only)
- `in_progress` → `blocked` if stuck (with `blocked_reason`)
- `in_progress` → `awaiting_review` if `requires_human_review: true`

### agent-progress.jsonl (Append-Only)

Log every state transition:
```jsonl
{"timestamp":"2025-01-07T10:00:00Z","session":1,"feature_id":"prd-2025-01-06:phase-0:test-triage","status":"started","agent":"claude-opus-4-5"}
{"timestamp":"2025-01-07T10:45:00Z","session":1,"feature_id":"prd-2025-01-06:phase-0:test-triage","status":"completed","commit":"abc1234","notes":"Analyzed 4 test targets"}
```

**Never edit existing entries.** Append only.

### xcode-journal.jsonl (Append-Only)

Log every build/test command (xcodebuild or swift test):
```jsonl
{"timestamp":"2025-01-07T10:23:00Z","command":"xcodebuild test -scheme ViaVeredaApp ... 2>&1 | xcsift -f toon","success":true,"duration_seconds":45,"tests_passed":34,"tests_failed":0}
{"timestamp":"2025-01-07T10:45:00Z","command":"swift test 2>&1 | xcsift -f toon","success":true,"duration_seconds":12,"tests_passed":18,"tests_failed":0}
```

**Schema fields:**
| Field | Type | Required | Description |
|-------|------|----------|-------------|
| `timestamp` | string | Yes | ISO 8601 datetime (e.g., "2025-01-07T10:23:00Z") |
| `command` | string | Yes | Full command executed (xcodebuild or swift test, always with `2>&1 \| xcsift -f toon`) |
| `success` | boolean | Yes | `true` if build/test passed, `false` otherwise |
| `duration_seconds` | number | Yes | Execution time in seconds |
| `tests_passed` | number | No | Number of passing tests (for test commands) |
| `tests_failed` | number | No | Number of failing tests (for test commands) |
| `notes` | string | No | Additional context (e.g., error messages) |

**Never edit existing entries.** Append only.

---

## Token Efficiency

### Never Read Large Data Files

The `data/` directory contains large JSON files (~7MB+). **Never read these during normal work.**

Instead:
- `docs/data-summary.md` — Distilled facts about the data
- `scripts/CLAUDE.md` — Pipeline-specific context
- Only read raw JSON when explicitly changing the data pipeline

### Query Before Full Read

For progress/journal files, use grep/jq to query specific entries rather than reading entire files.

#### features.json Queries

**Get next actionable feature** (first pending where all deps are satisfied):
```bash
jq -r '
  (.features | map(select(.status == "completed")) | map(.id)) as $completed |
  .features | map(select(
    .status == "pending" and
    ((.depends_on // []) | all(. as $dep | $completed | contains([$dep])))
  )) | .[0]
' docs/features.json
```

**List pending features** (compact):
```bash
jq -r '.features[] | select(.status == "pending") | "\(.id) - \(.name)"' docs/features.json
```

**Count by status**:
```bash
jq '.features | group_by(.status) | map({status: .[0].status, count: length})' docs/features.json
```

**Get specific feature by ID**:
```bash
jq '.features[] | select(.id == "prd-2025-01-06:phase-0:xcode-journal")' docs/features.json
```

#### Progress/Journal Queries

```bash
# Latest status for a feature
grep "port-xcuitests" docs/agent-progress.jsonl | tail -1

# Recent Xcode commands
tail -5 docs/xcode-journal.jsonl
```

---

## Verification Requirements

| Verification Type | What It Means | Action |
|-------------------|---------------|--------|
| `file_exists` | Deliverable file was created | Check file exists |
| `build_succeeds` | `xcodebuild build ... 2>&1 \| xcsift -f toon` passes | Run build with xcsift |
| `tests_pass` | `xcodebuild test ... 2>&1 \| xcsift -f toon` or `swift test 2>&1 \| xcsift -f toon` passes | Run tests with xcsift |
| `viewinspector_test` | ViewInspector tests verify the UI behavior | **Read guide first** |
| `manual` | Human must verify; automatically `requires_human_review` | Stop and await |

### ViewInspector Testing (Progressive Disclosure)

**When working on features with `verification: "viewinspector_test"`:**

#### Step 1: Read Main Guide

**Always read `docs/viewinspector-guide.md` first** — Contains:
- Core patterns and common pitfalls
- **CRITICAL: What ViewInspector CANNOT test** (plan around this!)
- Project-specific examples

#### Step 2: Read Specialized Guides (Only If Needed)

| If Testing... | Read |
|---------------|------|
| Gestures (tap, drag, swipe, rotation) | `docs/viewinspector-gestures.md` |
| Popups (sheets, alerts, modals, popovers) | `docs/viewinspector-popups.md` |
| Custom styles (ButtonStyle, ToggleStyle, etc.) | `docs/viewinspector-styles.md` |

**Do NOT read all guides upfront** — only read specialized guides when the feature requires that specific testing.

#### Step 3: Plan Tests

Before writing tests, check the "CANNOT Test" section in the main guide:
- **Completely unsupported**: Use simulator test or skip
- **Limited support**: Use documented workarounds
- **Requires setup**: Follow guide for wrapper modifiers

#### Key Limitations Quick Reference

| Cannot Test | Alternative |
|-------------|-------------|
| Charts, Table, Gauge, Map | Manual simulator test |
| Animation states | Test before/after only |
| @GestureState values | Test callback invocation |
| Keyboard behavior | Manual simulator test |
| System UI (ShareLink, PhotosPicker) | Manual simulator test |

**If ViewInspector cannot verify a behavior**, document it in the test file:
```swift
// MARK: - Manual Verification Required
// - Keyboard avoidance animation
// - Haptic feedback
```

---

## Commit Message Format

```
<type>(<scope>): <description>

<body - what and why>

Feature: <feature_id>
```

Example:
```
feat(practice): add scene-setting display above card

Display Portuguese scene context from enriched sentence data
in the practice view, positioned above the card template.

Feature: prd-2025-01-06:phase-2:practice-view-scene-setting
```

Types: `feat`, `fix`, `refactor`, `test`, `docs`, `chore`
