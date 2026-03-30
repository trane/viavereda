# docs/ Folder Cleanup Specification

**Date:** 2026-01-13
**Status:** Implementation-ready
**Audience:** User + AI agents

---

## Executive Summary

This spec reorganizes `docs/` from a mixed dump of 70+ files into a lean, token-efficient structure optimized for AI agent workflows. Key changes:

1. **Delete** one-time analysis files and ephemeral test results
2. **Archive** completed plans with a generated changelog
3. **Create** a ViewInspector skill in `.claude/skills/`
4. **Move** stable reference docs to `reference/`
5. **Establish** clear zones: `reference/`, `experiments/`, `ideas/`
6. **Auto-generate** `data-summary.md` via pipeline

---

## Current State Analysis

### File Categories (70+ files)

| Category | Files | Disposition |
|----------|-------|-------------|
| One-time analysis | 4 | Delete |
| Test results/triage | 4 | Delete |
| Completed plans | ~45 | Archive → changelog |
| ViewInspector guides | 4 | Move to skill |
| Historical PRDs | 3 | Archive as historical |
| Agent harness (active) | 3 | Keep (features.json, agent-constraints.md, agent-progress.jsonl) |
| Agent harness (stale) | 1 | Delete (xcode-journal.jsonl) |
| Reference material | 5 | Consolidate in reference/ |
| Ideas/speculation | 2 | Keep in ideas/ |
| Experiments/scratch | 3 | Move to experiments/ |
| Empty folders | 1 | Repurpose (reviews/) |

---

## Target Structure

```
docs/
├── README.md                    # NEW: Index/navigation for docs/
├── agent-constraints.md         # KEEP: Critical for agent workflow
├── agent-progress.jsonl         # KEEP: Session logging
├── features.json                # KEEP: Large refactor tracking
├── CHANGELOG.md                 # NEW: Generated from plan/git analysis
├── REQUIREMENTS.md              # NEW: Living requirements document
├── reference/
│   ├── code-architecture.md     # MOVED from docs/
│   ├── token-efficiency-strategy.md  # MOVED from docs/
│   ├── data-summary.md          # MOVED from docs/ (auto-generated)
│   ├── data-ops.md              # KEEP
│   ├── data-schemas.md          # KEEP
│   └── domain-logic.md          # KEEP
├── ideas/
│   ├── 2026-01-08-modularize-codebase.md   # KEEP
│   ├── fix-code-generator-compile-bug.md    # KEEP
│   └── 2026-01-13-roadmapping-skill.md      # NEW
├── experiments/
│   ├── next-feature-plz.md      # MOVED from docs/
│   └── BROWSER_PILOT_PLAN.md    # MOVED from docs/
├── archive/
│   ├── prd/
│   │   ├── PRD.md               # Historical
│   │   ├── PRD_COMPLIANCE_STATUS.md
│   │   └── PRD_VERIFICATION_NOTES.md
│   └── plans/
│       └── (completed plans, grouped by quarter)
└── reviews/
    └── plan-gaps.md             # NEW: Unimplemented items from plans

.claude/skills/
└── view-inspector/
    ├── SKILL.md                 # Main entry point
    ├── gestures.md              # Progressive disclosure
    ├── popups.md
    └── styles.md
```

---

## Files to Delete

These are one-time artifacts with no ongoing value:

```bash
# One-time analysis (total: ~100KB)
rm docs/sentences-needing-slots.md          # 84KB, one-time
rm docs/analysis/quality-summary.md
rm docs/analysis/existing-sentences-analysis.md
rmdir docs/analysis

# Test results/triage (ephemeral)
rm docs/test-triage.md
rm docs/coverage-report.md
rm docs/UI_TESTS.md
rm docs/testing/2025-12-23-cache-testing-results.md
rm docs/testing/person-persistence-verification.md
rmdir docs/testing

# Stale agent harness
rm docs/xcode-journal.jsonl

# Redundant after skill creation
rm docs/viewinspector-guide.md
rm docs/viewinspector-gestures.md
rm docs/viewinspector-popups.md
rm docs/viewinspector-styles.md
```

---

## Files to Move

### To `reference/`
```bash
mv docs/code-architecture.md docs/reference/
mv docs/token-efficiency-strategy.md docs/reference/
mv docs/data-summary.md docs/reference/
```

### To `experiments/`
```bash
mkdir -p docs/experiments
mv docs/next-feature-plz.md docs/experiments/
mv docs/BROWSER_PILOT_PLAN.md docs/experiments/
mv docs/backup-system-guide.md docs/experiments/
```

### To `archive/prd/`
```bash
mkdir -p docs/archive/prd
mv docs/PRD.md docs/archive/prd/
mv docs/PRD_COMPLIANCE_STATUS.md docs/archive/prd/
mv docs/PRD_VERIFICATION_NOTES.md docs/archive/prd/
```

---

## ViewInspector Skill Creation

### Location
`.claude/skills/view-inspector/`

### Structure (Progressive Disclosure)

**SKILL.md** (~100 lines, entry point):
```yaml
---
name: view-inspector-testing
description: Write ViewInspector tests for SwiftUI views. Use when writing UI tests, testing SwiftUI components, or working with ViewInspector library. Handles view inspection, gesture testing, popup testing, and style verification.
---
```

Body covers:
- Quick start (basic inspection pattern)
- When to use ViewInspector vs XCTest
- Links to detail files

**gestures.md** - Tap, swipe, long press patterns
**popups.md** - Sheets, alerts, popovers, confirmation dialogs
**styles.md** - Font, color, frame, padding inspection

### Migration Steps
1. Read existing ViewInspector docs to extract content
2. Create SKILL.md with description and quick start
3. Organize detailed content into topic files
4. Test skill with sample prompts
5. Delete original docs/ files

---

## Plan Archive & Changelog System

### Changelog Generation Process

1. **Parse plans directory** - Extract plan metadata (date, title, key decisions)
2. **Match to git commits** - Find commits that reference plan files or implement plan features
3. **Generate CHANGELOG.md** - Group entries by plan, show what was implemented

### Changelog Format
```markdown
# Changelog

## 2026-01 (Current)

### Feature: Liquid Glass UX (2026-01-02)
- **Plan**: 2026-01-02-liquid-glass-ux-design.md
- **Commits**: abc123, def456
- **Status**: Completed

### Feature: Generate Data Structures (2026-01-09)
- **Plan**: 2026-01-09-generate-data-structures.md
- **Commits**: 789abc
- **Status**: Completed

## 2025-12

### Feature: CEFR Presets (2025-12-30)
...
```

### Unimplemented Items Review

Generate `docs/reviews/plan-gaps.md`:
```markdown
# Plan Gap Analysis

Items from plans that were NOT implemented (for review):

## From 2025-12-19-vereda-br-design.md
- [ ] Item X was planned but not found in commits
- [ ] Item Y was partially implemented

## From 2025-12-20-verb-content-pipeline-design.md
...
```

### Archive Structure
```
docs/archive/plans/
├── 2025-Q4/
│   ├── 2025-12-19-vereda-br-design.md
│   ├── 2025-12-19-vereda-br-v1-implementation.md
│   └── ...
└── 2026-Q1/
    ├── 2026-01-02-liquid-glass-ux-design.md
    └── ...
```

---

## New Files to Create

### 1. `docs/README.md` (Index)

```markdown
# Documentation

## For Agents

Start here based on your task:

| Task | Read This |
|------|-----------|
| Understanding codebase structure | reference/code-architecture.md |
| Working with data pipeline | reference/data-ops.md, reference/data-schemas.md |
| Large refactor | features.json (query with jq), agent-constraints.md |
| Writing ViewInspector tests | Run: /view-inspector-testing skill |

## Directory Structure

- `reference/` - Stable, curated knowledge (low churn)
- `ideas/` - Speculative work, not committed
- `experiments/` - Working scratch files
- `archive/` - Historical plans and PRDs
- `reviews/` - Pending review items
```

### 2. `docs/REQUIREMENTS.md` (Living Requirements)

```markdown
# Via Vereda Requirements

Living document of current app features and requirements.
Last updated: 2026-01-13

## Core Features

### Practice Mode
- Cloze-deletion exercises for verb conjugation
- Swipe-based answer input
- Immediate feedback (correct/incorrect)
- Progress tracking per verb/tense

### Statistics
- Historical accuracy tracking
- Verb-by-verb breakdown
- Session summaries

### Settings
- CEFR level selection
- Verb tense filtering
- UI preferences

## Technical Requirements

- iOS 17.0+
- SwiftUI + SwiftData
- Offline-first (no network required for practice)

## Out of Scope (Current Version)
- User accounts / cloud sync
- Multiple languages
- Social features
```

### 3. `docs/ideas/2026-01-13-roadmapping-skill.md`

See separate file creation below.

---

## Automation: Auto-generate data-summary.md

Add to `scripts/run-pipeline.ts`:

```typescript
// After data generation completes
await generateDataSummary();

async function generateDataSummary() {
  const summary = {
    generatedAt: new Date().toISOString(),
    files: {},
  };

  // Scan data/ for JSON files
  for (const file of await glob('data/*.json')) {
    const stats = await stat(file);
    const content = JSON.parse(await readFile(file, 'utf-8'));
    summary.files[basename(file)] = {
      size: stats.size,
      records: Array.isArray(content) ? content.length : Object.keys(content).length,
      schema: inferSchema(content),
    };
  }

  await writeFile('docs/reference/data-summary.md', formatSummary(summary));
}
```

---

## Implementation Checklist

### Phase 1: Delete (5 min)
- [ ] Delete one-time analysis files
- [ ] Delete test results/triage files
- [ ] Delete xcode-journal.jsonl
- [ ] Remove empty directories

### Phase 2: Move (5 min)
- [ ] Move reference docs to reference/
- [ ] Move experiment files to experiments/
- [ ] Move PRD files to archive/prd/

### Phase 3: Create ViewInspector Skill (30 min)
- [ ] Create `.claude/skills/view-inspector/` directory
- [ ] Write SKILL.md with frontmatter and quick start
- [ ] Extract gestures content to gestures.md
- [ ] Extract popups content to popups.md
- [ ] Extract styles content to styles.md
- [ ] Delete original ViewInspector files from docs/
- [ ] Test skill invocation

### Phase 4: Plan Archive (45 min)
- [ ] Create archive directory structure
- [ ] Write script to analyze plans vs git commits
- [ ] Generate CHANGELOG.md
- [ ] Generate reviews/plan-gaps.md
- [ ] Move completed plans to archive/
- [ ] Delete plans/ directory

### Phase 5: New Files (15 min)
- [ ] Write docs/README.md
- [ ] Write docs/REQUIREMENTS.md
- [ ] Write docs/ideas/2026-01-13-roadmapping-skill.md

### Phase 6: Automation (20 min)
- [ ] Add data-summary.md generation to pipeline
- [ ] Test pipeline generates summary correctly
- [ ] Update CLAUDE.md if needed

---

## Update CLAUDE.md

After cleanup, update the Agent Harness section in CLAUDE.md:

```markdown
### Key Files

| File | Purpose |
|------|---------|
| `docs/features.json` | Feature backlog for large refactors |
| `docs/agent-progress.jsonl` | Append-only session log |
| `docs/agent-constraints.md` | Non-negotiable rules for agents |
| `docs/reference/data-summary.md` | Auto-generated data/ summary |
| `docs/REQUIREMENTS.md` | Living requirements document |
| `docs/CHANGELOG.md` | Generated from plans + git |
```

Remove references to:
- xcode-journal.jsonl
- plans/ directory (now archived)

---

## Validation

After implementation, verify:

1. `ls docs/` shows only: README.md, REQUIREMENTS.md, CHANGELOG.md, agent-*.*, features.json, and directories
2. `ls docs/reference/` shows 6 files
3. `ls .claude/skills/view-inspector/` shows 4 files
4. `ls docs/archive/plans/` shows grouped historical plans
5. Skill invocation works: mention "ViewInspector" in a prompt
6. Pipeline regenerates data-summary.md correctly
