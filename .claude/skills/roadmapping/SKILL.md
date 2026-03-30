---
name: roadmapping
description: Parses PRDs into actionable features with context, tracks feature lifecycle, and detects drift. Use when working with docs/prd/*.md files, planning features, updating feature status, or generating implementation context.
---

# Roadmapping Skill

Bridges high-level PRDs with low-level features.json implementation tasks. Uses `AskUserQuestion` tool whenever it needs input.

## When to Use

- Parsing a new PRD into features
- Updating feature status
- Generating context for implementation
- Running drift detection
- Answering questions about requirements


## Session Types

**Roadmapping sessions** (this skill) do planning. **Implementation sessions** consume the context generated here.

| Roadmapping Session | Implementation Session |
|---------------------|------------------------|
| Parse PRDs into features | Execute one feature |
| Update feature metadata | Use provided context |
| Generate context | Read files as guided |
| Run drift detection | Run validation commands |
| NO source code changes | Make source code changes |

---

## Quick Reference

### Feature ID Format

```
<prd-name>-<prd-hash>-<category>-<sequence>-<slug>
```

Example: `auth-a7b3c2-oauth-001-login-flow`

### Feature Status Flow

```
draft → planned → in_progress → review → completed → archived
```

No backwards transitions. If completed feature has bugs, create new feature.

### Token Budgets

| Field | Limit |
|-------|-------|
| `acceptance_criteria` | 5 items max |
| `context.notes` | 200 chars |
| `context.files[].description` | 100 chars each |

---

## Workflows

### Parse a PRD

```
PRD Parsing Progress:
- [ ] Step 1: Read full PRD document
- [ ] Step 2: Ask clarifying questions (iterate until unambiguous)
- [ ] Step 3: Extract features with acceptance criteria
- [ ] Step 4: Identify dependencies between features
- [ ] Step 5: Generate context for each feature
- [ ] Step 6: Validate token budgets
- [ ] Step 7: Write features to features.json
```

**Step 2**: Use `AskUserQuestion` tool. Never guess. Ask specific questions iteratively.

**Step 6**: Check limits before writing:
- ≤5 acceptance criteria per feature
- ≤200 chars for context.notes
- ≤100 chars per file description

If limits exceeded, decompose the feature.

### Update Feature Status

```bash
node scripts/roadmapping/update-feature.ts <feature-id> --status in_progress
```

Before starting a feature:
1. Verify PRD hash matches: `node scripts/roadmapping/check-prd-hash.ts <prd-path>`
2. If hash differs, block work until human re-parses

### Generate Context

```bash
node scripts/roadmapping/generate-context.ts <feature-id>
```

Outputs paths + terse descriptions. Agent reads files as needed.

### Approve Feature (Human)

```bash
node scripts/roadmapping/approve-feature.ts <feature-id>
```

Moves feature from `review` to `completed` after human verification.

### Archive PRD

When all features from a PRD are `completed`:

```bash
node scripts/roadmapping/archive-prd.ts docs/prd/auth.md
```

Moves features to features-archive.json, generates changelog entry, moves PRD to docs/archive/prd/.

---

## Script Reference

| Script | Purpose |
|--------|---------|
| `parse-prd.ts <prd-path>` | Parse PRD into features |
| `check-prd-hash.ts <prd-path>` | Verify PRD unchanged |
| `get-feature.ts <id> [--full]` | Get feature (hot fields only by default) |
| `update-feature.ts <id> --status <status>` | Update status/fields |
| `generate-context.ts <id>` | Generate context for feature |
| `approve-feature.ts <id>` | Human signoff |
| `archive-prd.ts <prd-path>` | Archive completed PRD |
| `detect-drift.ts` | Compare features to git (low priority) |

---

## Error Handling

**Immediately escalate** on any failure:
1. Stop work
2. Log failure with details
3. Surface to human
4. Await guidance

No retry loops or heroic recovery.

**Large features**: If feature can't complete in one session:
1. Stop implementation
2. Return to roadmapping session
3. Decompose into sub-features

---

## Detailed Guides

| Guide | Content |
|-------|---------|
| [instructions/prd-parsing.md](instructions/prd-parsing.md) | PRD parsing workflow details |
| [instructions/context-generation.md](instructions/context-generation.md) | Context generation rules |
| [instructions/session-workflow.md](instructions/session-workflow.md) | Session type rules |
| [reference/feature-schema.md](reference/feature-schema.md) | Full schema with cold fields |

---

## Validation Feedback Loop

Implementation agents run this loop:

```
Validation Loop:
- [ ] Run validation.commands[0]
- [ ] If fail: fix issue, re-run (max 2 attempts per command)
- [ ] If still fail: STOP, escalate to human
- [ ] Repeat for each command
- [ ] All pass → move to review status
```

Command assertions:
```json
{"cmd": "npm test -- --grep 'OAuth'", "expect": "exit 0"}
```

---

## PRD Location

All PRDs live in `docs/prd/*.md`. One PRD per markdown file.

---

## Progress Logging

Log roadmapping actions to `docs/agent-progress.jsonl`:

```json
{"timestamp": "...", "type": "roadmap", "action": "parse_prd", "prd": "docs/prd/auth.md", "features_generated": 5}
```
