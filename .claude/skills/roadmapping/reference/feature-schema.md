# Feature Schema Reference

## Feature ID Format

```
<prd-name>-<prd-hash>-<category>-<sequence>-<slug>
```

- **prd-name**: Filename without extension (e.g., `auth` from `docs/prd/auth.md`)
- **prd-hash**: First 6 characters of PRD content hash (SHA-256)
- **category**: Feature category from PRD (e.g., `oauth`, `core`, `ui`)
- **sequence**: 3-digit sequence number within category (e.g., `001`)
- **slug**: Kebab-case feature name (e.g., `login-flow`)

Example: `auth-a7b3c2-oauth-001-login-flow`

---

## Hot Fields (Always Loaded)

These fields are returned by default. Target: ~200 tokens per feature.

```typescript
interface FeatureHot {
  id: string;                    // Feature ID per format above
  title: string;                 // Human-readable title
  status: FeatureStatus;         // Current lifecycle state
  acceptance_criteria: string[]; // Max 5 items
  depends_on: string[];          // Feature IDs this depends on
  context: {
    files: FileContext[];        // Paths + terse descriptions
    notes: string;               // Max 200 chars
  };
}

interface FileContext {
  path: string;                  // Relative path from repo root
  description: string;           // Max 100 chars - action hint, not explanation
}

type FeatureStatus =
  | "draft"        // Parsed from PRD, not yet approved
  | "planned"      // Human approved feature definition
  | "in_progress"  // Agent actively working
  | "review"       // Implementation done, awaiting human signoff
  | "completed"    // Human verified
  | "archived";    // Added to changelog, PRD fully delivered
```

---

## Cold Fields (On-Demand via --full)

These fields are only loaded when explicitly requested. They add traceability and validation details.

```typescript
interface FeatureCold {
  source_prd: string;            // Path to source PRD
  source_prd_hash: string;       // SHA-256 of PRD content at parse time
  source_excerpt: string;        // Relevant PRD section (for reference)
  category: string;              // Feature category
  tags: string[];                // Optional tags for filtering
  validation: {
    commands: ValidationCommand[];
    manual_checks: string[];
  };
  timestamps: {
    created_at: string;          // ISO 8601
    updated_at: string;          // ISO 8601
    completed_at?: string;       // ISO 8601, when status became "completed"
  };
}

interface ValidationCommand {
  cmd: string;                   // Command to run
  expect: "exit 0" | `exit ${number}`;
}
```

---

## Full Feature Type

```typescript
interface Feature extends FeatureHot, FeatureCold {}
```

---

## Token Budget Limits

| Field | Limit | Enforcement |
|-------|-------|-------------|
| `acceptance_criteria` | 5 items max | parse-prd.ts warns if exceeded |
| `context.notes` | 200 chars | parse-prd.ts truncates with warning |
| `context.files[].description` | 100 chars each | parse-prd.ts truncates with warning |
| `context.files` | No hard limit | But descriptions must be terse |

---

## Status State Machine

Linear progression only. No backwards transitions.

```
draft → planned → in_progress → review → completed → archived
```

If a completed feature has bugs, create a new feature with same tags rather than reverting status.

---

## Example: Hot Fields Only (Default Output)

```json
{
  "id": "auth-a7b3c2-oauth-001-login-flow",
  "title": "OAuth Login Flow",
  "status": "planned",
  "acceptance_criteria": [
    "User can initiate OAuth flow from login screen",
    "OAuth callback exchanges code for tokens",
    "Session established after successful auth"
  ],
  "depends_on": ["auth-a7b3c2-core-001-session-management"],
  "context": {
    "files": [
      {"path": "src/auth/oauth.ts", "description": "Modify initiateOAuth() and handleCallback()"},
      {"path": "src/auth/session.ts", "description": "Use createSession() after auth"}
    ],
    "notes": "Uses PKCE flow per RFC 7636"
  }
}
```

---

## Example: Full Feature (--full flag)

```json
{
  "id": "auth-a7b3c2-oauth-001-login-flow",
  "title": "OAuth Login Flow",
  "status": "planned",
  "acceptance_criteria": [
    "User can initiate OAuth flow from login screen",
    "OAuth callback exchanges code for tokens",
    "Session established after successful auth"
  ],
  "depends_on": ["auth-a7b3c2-core-001-session-management"],
  "context": {
    "files": [
      {"path": "src/auth/oauth.ts", "description": "Modify initiateOAuth() and handleCallback()"},
      {"path": "src/auth/session.ts", "description": "Use createSession() after auth"}
    ],
    "notes": "Uses PKCE flow per RFC 7636"
  },
  "source_prd": "docs/prd/auth.md",
  "source_prd_hash": "a7b3c2d4e5f6...",
  "source_excerpt": "## OAuth Integration\n\nUsers should be able to...",
  "category": "oauth",
  "tags": ["authentication", "security"],
  "validation": {
    "commands": [
      {"cmd": "npm test -- --grep 'OAuth'", "expect": "exit 0"}
    ],
    "manual_checks": [
      "Verify OAuth redirect URL is correct in provider dashboard"
    ]
  },
  "timestamps": {
    "created_at": "2026-01-13T10:00:00Z",
    "updated_at": "2026-01-13T10:00:00Z"
  }
}
```

---

## Acceptance Criteria Guidelines

**Good criteria** are testable, specific, and outcome-focused:

```
"User can export data as CSV with all session records included"
```

**Too vague** (not testable):

```
"Export works"
```

**Too rigid** (implementation detail):

```
"Export button at (450, 320) triggers download of export-{timestamp}.csv"
```

---

## Dependency Rules

1. A feature can only start (`in_progress`) if all `depends_on` features are `completed`
2. Dependencies can cross PRD boundaries (use full feature ID)
3. Circular dependencies are invalid and will be rejected by parse-prd.ts
