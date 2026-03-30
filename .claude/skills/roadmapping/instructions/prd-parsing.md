# PRD Parsing Instructions

## Overview

Parsing a PRD is a multi-step process that extracts actionable features from requirements documents. This process happens in a **roadmapping session**, separate from implementation.

---

## Step-by-Step Workflow

### Step 1: Read Full PRD

Read the entire PRD document before extracting any features. Understand:
- Overall goal of the PRD
- Who the users are
- What success looks like
- Any constraints or non-goals

### Step 2: Ask Clarifying Questions

Use the `AskUserQuestion` tool to resolve ambiguity. **Never guess.**

**Good questions:**
- "Should the export include archived records or only active ones?"
- "Is OAuth the only auth method, or should we support email/password too?"
- "What should happen if the user cancels mid-flow?"

**Bad questions (too vague):**
- "Does this look right?"
- "Should I continue?"

**Iterate until unambiguous.** There is no cap on clarification rounds. Ambiguity is dangerous.

### Step 3: Extract Features

For each distinct capability in the PRD:
1. Create a feature with a clear, action-oriented title
2. Write 3-5 acceptance criteria (testable outcomes)
3. Assign a category and sequence number
4. Generate the feature ID

**Feature size guideline:** A feature should be completable in a single agent session. If it feels too big, break it down.

### Step 4: Identify Dependencies

Map dependencies between features:
- Which features must complete before others can start?
- Are there any circular dependencies? (These are invalid)
- Can some features be worked in parallel?

Dependencies can cross PRD boundaries using full feature IDs.

### Step 5: Generate Context

For each feature, identify:
- **Files**: Which files will need modification? Add terse descriptions (≤100 chars each)
- **Notes**: Brief guidance (≤200 chars) for the implementing agent

Context is for orientation, not documentation. Keep it minimal.

### Step 6: Validate Token Budgets

Before writing to features.json, verify:

| Field | Limit | If Exceeded |
|-------|-------|-------------|
| acceptance_criteria | 5 items | Decompose feature |
| context.notes | 200 chars | Truncate or split |
| context.files[].description | 100 chars | Shorten to action hint |

The `parse-prd.ts` script enforces these and warns on violations.

### Step 7: Write to features.json

Run the parse script:

```bash
node scripts/roadmapping/parse-prd.ts docs/prd/example.md
```

This will:
1. Hash the PRD content
2. Generate feature IDs with the hash
3. Append features to `docs/features.json`
4. Log the action to `docs/agent-progress.jsonl`

---

## Content Hashing

Every PRD is hashed (SHA-256) when parsed. Features store this hash in `source_prd_hash`.

**Why:** If the PRD changes after parsing, the hash will differ. This signals that features may be out of sync with requirements.

**When hash differs:** Block all work from that PRD until a human re-parses and approves the updated features.

---

## Acceptance Criteria Guidelines

**Good criteria** are:
- Testable (can verify pass/fail)
- Specific (clear what needs to happen)
- Outcome-focused (what, not how)

Examples:

| Quality | Example |
|---------|---------|
| Good | "User can export data as CSV with all session records" |
| Too vague | "Export works" |
| Too rigid | "Export button at (450, 320) triggers download" |

---

## Feature Decomposition

If a feature is too large (can't complete in one session), decompose it:

1. Split into logical sub-features
2. Add dependencies between sub-features
3. Each sub-feature gets its own ID (same PRD hash, different sequence)

Example:
- `auth-a7b3c2-oauth-001-login-flow` → Parent
- `auth-a7b3c2-oauth-001a-initiate-flow` → Sub-feature
- `auth-a7b3c2-oauth-001b-handle-callback` → Sub-feature
- `auth-a7b3c2-oauth-001c-create-session` → Sub-feature

---

## Common Mistakes

1. **Skipping clarification** - Leads to features that don't match intent
2. **Too many acceptance criteria** - Feature is too big, decompose it
3. **Implementation details in criteria** - Focus on outcomes, not steps
4. **Missing dependencies** - Features fail when prerequisites aren't done
5. **Verbose context** - Context is for orientation, not documentation
