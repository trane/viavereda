# Roadmapping Skill Idea

**Date:** 2026-01-13
**Status:** Speculation
**Category:** Agent Infrastructure

---

## Problem Statement

Large development efforts require coordination between:
- **High-level vision** (PRDs, roadmaps)
- **Mid-level planning** (feature breakdowns, design docs)
- **Low-level execution** (implementation tasks, features.json)

Currently this is ad-hoc:
- PRDs are written manually and drift from reality
- features.json is manually curated
- Agents lack context to understand where a task fits in the bigger picture
- No systematic way to track what was planned vs what shipped

## Vision

An agent-driven roadmapping skill that:

1. **Distills PRDs into features.json** - Given a PRD or high-level plan, automatically break it down into discrete, implementable features with clear acceptance criteria

2. **Maintains living requirements** - As features are completed, update the living requirements doc to reflect current state

3. **Tracks plan-to-implementation drift** - Compare what was planned (in design docs) to what actually shipped (in git commits)

4. **Provides context to subagents** - When an agent picks up a feature, it has all the context it needs: why this feature exists, what depends on it, what it depends on, and how to validate completion

## Key Capabilities

### 1. PRD Parsing & Decomposition
```
Input: A PRD or roadmap document
Output: Structured features.json entries

Agent should:
- Identify discrete features from prose
- Extract acceptance criteria
- Infer dependencies between features
- Assign rough complexity/scope
- Generate validation steps
```

### 2. Feature Lifecycle Management
```
States: draft → planned → in_progress → review → completed → archived

Transitions:
- draft → planned: User approves feature definition
- planned → in_progress: Agent begins work
- in_progress → review: Implementation complete, needs verification
- review → completed: Verification passed
- completed → archived: Feature documented in changelog
```

### 3. Context Injection for Subagents
```
When agent starts a feature, inject:
- Feature definition and acceptance criteria
- Related features (dependencies, dependents)
- Relevant prior decisions (from changelog/ADRs)
- Validation commands/scripts
- Links to relevant reference docs
```

### 4. Drift Detection
```
Periodically compare:
- Planned features vs git commit history
- Design doc promises vs actual implementation
- Generate reports on:
  - Features implemented but not planned (scope creep)
  - Features planned but not implemented (gaps)
  - Features that diverged from original design
```

## Proposed Skill Structure

```
.claude/skills/roadmapping/
├── SKILL.md                    # Entry point, when to use
├── prd-parsing.md              # How to parse PRDs into features
├── feature-lifecycle.md        # State machine and transitions
├── context-injection.md        # What context subagents need
├── drift-detection.md          # Comparing plans to reality
└── scripts/
    ├── parse-prd.ts            # Extract features from PRD
    ├── update-features.ts      # Modify features.json
    ├── inject-context.ts       # Generate context for subagent
    └── detect-drift.ts         # Compare plans to git
```

## Integration Points

### With features.json
- Skill generates and maintains features.json entries
- Existing features.json format may need extension:
  ```json
  {
    "id": "feature-123",
    "title": "...",
    "status": "planned",
    "source_prd": "docs/archive/prd/PRD.md#section",
    "acceptance_criteria": ["...", "..."],
    "depends_on": ["feature-122"],
    "blocks": ["feature-124"],
    "validation": {
      "commands": ["npm test", "npm run build"],
      "manual_checks": ["UI renders correctly"]
    }
  }
  ```

### With agent-constraints.md
- Roadmapping skill respects existing constraints
- May add new constraints around feature workflow

### With CHANGELOG.md
- Completed features automatically added to changelog
- Drift detection references changelog for history

## Open Questions

1. **Granularity**: How small should features be? Single PR? Single session? Day of work?

2. **Human-in-the-loop**: Should all feature definitions require human approval, or can agent auto-approve obvious breakdowns?

3. **Multiple PRDs**: How to handle when there are multiple roadmap docs with different priorities?

4. **Versioning**: Should features.json be versioned? What happens when requirements change mid-implementation?

5. **Scope**: Should this skill also handle sprint planning, or stay focused on feature breakdown?

## Next Steps

1. Review this idea in a future session
2. Design the features.json schema extension
3. Prototype PRD parsing with a real PRD
4. Build minimal viable skill with just decomposition
5. Iterate based on real usage

## Related

- `docs/agent-constraints.md` - Current agent workflow rules
- `docs/features.json` - Current feature tracking format
- Anthropic's [Agent Skills Best Practices](https://platform.claude.com/docs/en/agents-and-tools/agent-skills/best-practices)
