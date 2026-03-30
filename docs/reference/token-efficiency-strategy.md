# Token Efficiency Strategy for Claude Pro

## Problem

Claude Pro limits: ~10-40 prompts per 5 hours for Claude Code. Current `next-feature-plz.md` workflow burns prompts on:

1. **Orchestrator overhead** - Reading features.json, jq queries, status updates
2. **Subagent context** - Long prompts, reading constraints, baseline tests
3. **Build/test output** - Even with xcsift, still significant
4. **Repeated file reads** - Same files read multiple sessions
5. **Verbose tracking** - JSON updates, commit messages

## Strategy: Shift Work Outside the LLM

**Principle:** The LLM should only do what requires reasoning. Everything else runs in Node.js.

```
BEFORE (burns 3-5 prompts):
┌─────────────┐    ┌─────────────┐    ┌─────────────┐
│ Orchestrator│───▶│  Subagent   │───▶│ Orchestrator│
│ (read, jq,  │    │ (baseline,  │    │ (update,    │
│  update)    │    │  implement) │    │  commit)    │
└─────────────┘    └─────────────┘    └─────────────┘

AFTER (burns 1 prompt):
┌─────────────┐    ┌─────────────┐    ┌─────────────┐
│ agent-prep  │───▶│   Claude    │───▶│agent-complete│
│ (Node.js)   │    │ (implement  │    │ (Node.js)    │
│             │    │  only)      │    │              │
└─────────────┘    └─────────────┘    └─────────────┘
```

## TOON Format Specification

Token-Oriented Object Notation for LLM consumption:

```
# Minimal whitespace, short keys, essential info only
F:prd-2025-01-06:phase-2:practice-audio
N:Add audio playback to practice view
S:pending→in_progress
V:tests_pass
T:xcodebuild test ... 2>&1|xcsift -f toon

STEPS:
1.Add AVFoundation import to PracticeView
2.Create AudioPlayer service
3.Add play button to card template
4.Wire up pronunciation audio URL

CONTEXT:
- PracticeView.swift:L45 has card template
- AudioService exists at Services/AudioService.swift
- Pronunciation URLs in app-data.json under .audio.pronunciation
```

**Comparison:**
- Full JSON feature object: ~800 tokens
- TOON format: ~150 tokens (80% reduction)

## Node.js Scripts

### 1. `agent-prep.ts` - Pre-flight (run BEFORE Claude)

```bash
cd scripts && node agent-prep.ts [--feature-id <id>]
```

**Does:**
- Validates git status (clean working tree)
- Runs baseline tests via xcsift
- Queries next feature (or uses provided ID)
- Updates features.json status → in_progress
- Appends to agent-progress.jsonl
- Outputs TOON-formatted context to stdout

**Output (copy-paste to Claude):**
```
=== AGENT CONTEXT (152 tokens) ===
F:prd-2025-01-06:phase-2:practice-audio
N:Add audio playback
V:tests_pass
BASELINE:PASS(34/34)

STEPS:
1.Add AVFoundation import
2.Create AudioPlayer service
...

Implement above. Commit with "Feature: {F}". Report: DONE|BLOCKED <reason>
=== END CONTEXT ===
```

### 2. `agent-complete.ts` - Post-flight (run AFTER Claude)

```bash
cd scripts && node agent-complete.ts --feature-id <id> --status <completed|blocked> [--reason <text>] [--commit <sha>]
```

**Does:**
- Updates features.json status
- Appends completion to agent-progress.jsonl
- Commits tracking files
- Cleans up simulators
- Outputs summary

### 3. `agent-verify.ts` - Verification (optional mid-flight)

```bash
cd scripts && node agent-verify.ts
```

**Does:**
- Runs tests via xcsift
- Outputs TOON pass/fail summary
- Returns exit code for scripting

## Workflow Comparison

### Current (3-5 prompts per feature)

1. **Prompt 1:** User says "next feature plz"
2. **Prompt 2:** Orchestrator reads features.json, jq, updates status
3. **Prompt 3:** Orchestrator spawns subagent with long prompt
4. **Prompt 4:** Subagent reads files, runs baseline, implements
5. **Prompt 5:** Orchestrator updates tracking, commits

### New (1 prompt per feature)

1. **Terminal:** `node agent-prep.ts` → outputs TOON context
2. **Prompt 1:** Paste TOON context, Claude implements and commits
3. **Terminal:** `node agent-complete.ts --status completed --commit abc123`

**Result:** 80% reduction in prompts

## Additional Optimizations

### A. Feature Batching

For tiny features (< 10 lines of code), batch 2-3 into one prompt:

```
=== BATCH: 3 features ===
F1:add-loading-indicator (5 lines)
F2:fix-typo-in-settings (1 line)
F3:update-version-number (2 lines)
...
```

### B. Context Caching

Create `docs/context-cache.toon` with pre-computed context:
- File locations for common components
- Import patterns
- Test file locations

Regenerate weekly or when structure changes.

### C. Progressive CLAUDE.md

Split CLAUDE.md into:
- `CLAUDE.md` - 50 lines, essential every-session info
- `docs/claude-ios.md` - iOS-specific (read on demand)
- `docs/claude-scripts.md` - Scripts-specific (read on demand)

### D. Haiku for Simple Features

```bash
node agent-prep.ts --model haiku  # Adds "MODEL:haiku" to output
```

Features with `complexity: "simple"` in features.json automatically suggest haiku.

## Implementation Plan

### Phase 1: Core Scripts
- [ ] `agent-prep.ts` - TOON output, status updates
- [ ] `agent-complete.ts` - Completion tracking
- [ ] `agent-verify.ts` - Test runner wrapper

### Phase 2: Integration
- [ ] Update `next-feature-plz.md` with new workflow
- [ ] Add `complexity` field to features.json schema
- [ ] Create `docs/context-cache.toon`

### Phase 3: Refinement
- [ ] Split CLAUDE.md files
- [ ] Add feature batching support
- [ ] Metrics: track tokens saved per session

## Metrics

Track in `docs/token-metrics.jsonl`:
```jsonl
{"date":"2025-01-09","session":1,"features":2,"prompts":3,"tokens_in":4500,"tokens_out":2100}
```

Goal: Average < 2 prompts per feature (down from 4-5).
