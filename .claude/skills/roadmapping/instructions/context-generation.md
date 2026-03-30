# Context Generation Instructions

## Purpose

Context injection helps implementation agents start work without re-discovering the codebase. PRD parsing does discovery once; agents reuse that knowledge.

---

## What Context Contains

### Files Array

Paths to files that will need modification, with terse descriptions.

```json
{
  "files": [
    {"path": "src/auth/oauth.ts", "description": "Modify initiateOAuth()"},
    {"path": "src/auth/session.ts", "description": "Use createSession() after auth"}
  ]
}
```

**Rules:**
- Path is relative to repo root
- Description ≤100 characters
- Description is an action hint, not an explanation
- No file content - agent reads files as needed

### Notes Field

Brief guidance for the implementing agent.

```json
{
  "notes": "Uses PKCE flow per RFC 7636"
}
```

**Rules:**
- ≤200 characters
- Guidance, not documentation
- Things the agent needs to know that aren't obvious from files

---

## Token Efficiency

Context is loaded into every implementation session. Keep it minimal to preserve context window for actual work.

**Target:** ~200 tokens per feature for hot fields (including context)

### Good Context

```json
{
  "files": [
    {"path": "src/auth/oauth.ts", "description": "Modify initiateOAuth()"}
  ],
  "notes": "Uses PKCE flow"
}
```

### Bad Context (Too Verbose)

```json
{
  "files": [
    {"path": "src/auth/oauth.ts", "description": "This file contains the OAuth implementation including the initiateOAuth function which handles the initial redirect to the OAuth provider and needs to be updated to support the new PKCE flow as specified in RFC 7636"}
  ],
  "notes": "The OAuth implementation should follow the PKCE (Proof Key for Code Exchange) flow as defined in RFC 7636. This provides additional security for public clients. Make sure to generate a code verifier and code challenge."
}
```

---

## Generating Context

### During PRD Parsing

When extracting features, explore the codebase to identify relevant files:

1. Search for related code using file patterns
2. Read key files to understand current structure
3. Note which functions/methods need modification
4. Record paths with action-oriented descriptions

### Using the Script

```bash
node scripts/roadmapping/generate-context.ts <feature-id>
```

This can regenerate context for an existing feature if the codebase has changed.

---

## File Description Guidelines

| Good | Bad |
|------|-----|
| "Modify initiateOAuth()" | "This file handles OAuth" |
| "Add new route handler" | "Contains routing logic" |
| "Update test fixtures" | "Test file for auth" |

Descriptions should answer: "What action does the agent take in this file?"

---

## Notes Guidelines

Use notes for:
- Standards/protocols to follow (e.g., "Uses PKCE flow")
- Non-obvious constraints (e.g., "Must support IE11")
- Important context not in the files (e.g., "Replaces deprecated v1 API")

Don't use notes for:
- Restating acceptance criteria
- General documentation
- Implementation instructions (that's what the agent figures out)

---

## Hot vs Cold Fields

Context is a **hot field** - always loaded.

Traceability info (source_prd, source_excerpt) is **cold** - loaded only with `--full` flag.

This separation keeps implementation sessions lean while preserving full traceability for auditing.
