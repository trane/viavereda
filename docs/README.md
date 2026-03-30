# Documentation

## For Agents

Start here based on your task:

| Task | Read This |
|------|-----------|
| Understanding codebase structure | reference/code-architecture.md |
| Working with data pipeline | reference/data-ops.md, reference/data-schemas.md |
| Large refactor | features.json (query with jq), agent-constraints.md |
| Writing ViewInspector tests | `.claude/skills/view-inspector/SKILL.md` |

## Directory Structure

- `reference/` - Stable, curated knowledge (low churn)
- `ideas/` - Speculative work, not committed
- `experiments/` - Working scratch files
- `archive/` - Historical plans and PRDs
- `reviews/` - Pending review items

## Key Files

| File | Purpose |
|------|---------|
| `features.json` | Feature backlog for large refactors |
| `agent-progress.jsonl` | Append-only session log |
| `agent-constraints.md` | Non-negotiable rules for agents |
| `CHANGELOG.md` | Generated from plans + git history |
| `REQUIREMENTS.md` | Living requirements document |

## Quick Links

- [Code Architecture](reference/code-architecture.md)
- [Token Efficiency Strategy](reference/token-efficiency-strategy.md)
- [Data Summary](reference/data-summary.md)
- [Agent Constraints](agent-constraints.md)
