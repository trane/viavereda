/**
 * Unit Tests for Roadmapping Modules
 *
 * Fast, focused conformance tests (no I/O, no fixtures).
 * Tests pure functions only.
 *
 * Uses Node.js native test framework (node:test).
 * Target execution time: <100ms total.
 */

import { describe, it } from "node:test";
import assert from "node:assert";

// types.ts exports
import {
  parseFeatureId,
  generateFeatureId,
  isValidTransition,
  VALID_TRANSITIONS,
  TOKEN_LIMITS,
  type FeatureStatus,
} from "../types.ts";

// utils.ts exports
import {
  computeHash,
  computeFullHash,
  validateTokenBudgets,
  toKebabCase,
  extractHotFields,
  getTimestamp,
} from "../utils.ts";

// =============================================================================
// types.ts Tests
// =============================================================================

describe("types.ts", () => {
  describe("parseFeatureId()", () => {
    it("parses valid feature ID with simple slug", () => {
      const result = parseFeatureId("auth-abc123-oauth-001-login");
      assert.ok(result, "Should parse successfully");
      assert.strictEqual(result.prdName, "auth");
      assert.strictEqual(result.prdHash, "abc123");
      assert.strictEqual(result.category, "oauth");
      assert.strictEqual(result.sequence, "001");
      assert.strictEqual(result.slug, "login");
    });

    it("parses valid feature ID with hyphenated slug", () => {
      const result = parseFeatureId("myapp-def456-core-042-multi-word-slug");
      assert.ok(result, "Should parse successfully");
      assert.strictEqual(result.prdName, "myapp");
      assert.strictEqual(result.prdHash, "def456");
      assert.strictEqual(result.category, "core");
      assert.strictEqual(result.sequence, "042");
      assert.strictEqual(result.slug, "multi-word-slug");
    });

    it("parses ID with long hyphenated slug", () => {
      const result = parseFeatureId("x-y-z-000-a-b-c-d-e");
      assert.ok(result, "Should parse successfully");
      assert.strictEqual(result.prdName, "x");
      assert.strictEqual(result.prdHash, "y");
      assert.strictEqual(result.category, "z");
      assert.strictEqual(result.sequence, "000");
      assert.strictEqual(result.slug, "a-b-c-d-e");
    });

    it("returns null for ID with fewer than 5 parts", () => {
      assert.strictEqual(parseFeatureId("a-b-c-d"), null);
      assert.strictEqual(parseFeatureId("a-b-c"), null);
      assert.strictEqual(parseFeatureId("a-b"), null);
      assert.strictEqual(parseFeatureId("a"), null);
    });

    it("returns null for empty string", () => {
      assert.strictEqual(parseFeatureId(""), null);
    });

    it("handles exactly 5 parts (minimal valid ID)", () => {
      const result = parseFeatureId("a-b-c-d-e");
      assert.ok(result, "Should parse successfully");
      assert.strictEqual(result.prdName, "a");
      assert.strictEqual(result.prdHash, "b");
      assert.strictEqual(result.category, "c");
      assert.strictEqual(result.sequence, "d");
      assert.strictEqual(result.slug, "e");
    });
  });

  describe("generateFeatureId()", () => {
    it("generates ID in correct format", () => {
      const id = generateFeatureId("myapp", "abc123", "auth", 1, "login-flow");
      assert.strictEqual(id, "myapp-abc123-auth-001-login-flow");
    });

    it("pads single-digit sequence to 3 digits", () => {
      const id = generateFeatureId("prd", "hash", "cat", 5, "slug");
      assert.strictEqual(id, "prd-hash-cat-005-slug");
    });

    it("pads double-digit sequence to 3 digits", () => {
      const id = generateFeatureId("prd", "hash", "cat", 42, "slug");
      assert.strictEqual(id, "prd-hash-cat-042-slug");
    });

    it("preserves triple-digit sequence", () => {
      const id = generateFeatureId("prd", "hash", "cat", 100, "slug");
      assert.strictEqual(id, "prd-hash-cat-100-slug");
    });

    it("handles large sequence numbers (>999)", () => {
      const id = generateFeatureId("prd", "hash", "cat", 1234, "slug");
      assert.strictEqual(id, "prd-hash-cat-1234-slug");
    });

    it("handles sequence of 0", () => {
      const id = generateFeatureId("prd", "hash", "cat", 0, "slug");
      assert.strictEqual(id, "prd-hash-cat-000-slug");
    });

    it("preserves hyphenated slug", () => {
      const id = generateFeatureId("app", "xyz", "ui", 7, "multi-word-feature-name");
      assert.strictEqual(id, "app-xyz-ui-007-multi-word-feature-name");
    });
  });

  describe("isValidTransition()", () => {
    it("allows draft -> planned", () => {
      assert.strictEqual(isValidTransition("draft", "planned"), true);
    });

    it("allows planned -> in_progress", () => {
      assert.strictEqual(isValidTransition("planned", "in_progress"), true);
    });

    it("allows in_progress -> review", () => {
      assert.strictEqual(isValidTransition("in_progress", "review"), true);
    });

    it("allows review -> completed", () => {
      assert.strictEqual(isValidTransition("review", "completed"), true);
    });

    it("allows completed -> archived", () => {
      assert.strictEqual(isValidTransition("completed", "archived"), true);
    });

    it("rejects backwards transition: planned -> draft", () => {
      assert.strictEqual(isValidTransition("planned", "draft"), false);
    });

    it("rejects backwards transition: in_progress -> planned", () => {
      assert.strictEqual(isValidTransition("in_progress", "planned"), false);
    });

    it("rejects backwards transition: review -> in_progress", () => {
      assert.strictEqual(isValidTransition("review", "in_progress"), false);
    });

    it("rejects backwards transition: completed -> review", () => {
      assert.strictEqual(isValidTransition("completed", "review"), false);
    });

    it("rejects backwards transition: archived -> completed", () => {
      assert.strictEqual(isValidTransition("archived", "completed"), false);
    });

    it("rejects skip transition: draft -> in_progress", () => {
      assert.strictEqual(isValidTransition("draft", "in_progress"), false);
    });

    it("rejects skip transition: draft -> review", () => {
      assert.strictEqual(isValidTransition("draft", "review"), false);
    });

    it("rejects skip transition: draft -> completed", () => {
      assert.strictEqual(isValidTransition("draft", "completed"), false);
    });

    it("rejects skip transition: planned -> review", () => {
      assert.strictEqual(isValidTransition("planned", "review"), false);
    });

    it("rejects skip transition: in_progress -> completed", () => {
      assert.strictEqual(isValidTransition("in_progress", "completed"), false);
    });

    it("rejects self-transition: draft -> draft", () => {
      assert.strictEqual(isValidTransition("draft", "draft"), false);
    });

    it("rejects any transition from archived", () => {
      const allStatuses: FeatureStatus[] = [
        "draft",
        "planned",
        "in_progress",
        "review",
        "completed",
        "archived",
      ];
      for (const status of allStatuses) {
        assert.strictEqual(
          isValidTransition("archived", status),
          false,
          `archived -> ${status} should be invalid`,
        );
      }
    });
  });

  describe("VALID_TRANSITIONS constant", () => {
    it("has exactly 6 status keys", () => {
      const keys = Object.keys(VALID_TRANSITIONS);
      assert.strictEqual(keys.length, 6);
    });

    it("includes all required statuses", () => {
      const expectedStatuses: FeatureStatus[] = [
        "draft",
        "planned",
        "in_progress",
        "review",
        "completed",
        "archived",
      ];
      for (const status of expectedStatuses) {
        assert.ok(status in VALID_TRANSITIONS, `Missing status: ${status}`);
      }
    });

    it("each non-terminal status has exactly one valid transition", () => {
      assert.strictEqual(VALID_TRANSITIONS.draft.length, 1);
      assert.strictEqual(VALID_TRANSITIONS.planned.length, 1);
      assert.strictEqual(VALID_TRANSITIONS.in_progress.length, 1);
      assert.strictEqual(VALID_TRANSITIONS.review.length, 1);
      assert.strictEqual(VALID_TRANSITIONS.completed.length, 1);
    });

    it("archived (terminal) has no valid transitions", () => {
      assert.strictEqual(VALID_TRANSITIONS.archived.length, 0);
    });

    it("transitions form a linear chain", () => {
      assert.deepStrictEqual(VALID_TRANSITIONS.draft, ["planned"]);
      assert.deepStrictEqual(VALID_TRANSITIONS.planned, ["in_progress"]);
      assert.deepStrictEqual(VALID_TRANSITIONS.in_progress, ["review"]);
      assert.deepStrictEqual(VALID_TRANSITIONS.review, ["completed"]);
      assert.deepStrictEqual(VALID_TRANSITIONS.completed, ["archived"]);
      assert.deepStrictEqual(VALID_TRANSITIONS.archived, []);
    });
  });

  describe("TOKEN_LIMITS constant", () => {
    it("has correct acceptance criteria max", () => {
      assert.strictEqual(TOKEN_LIMITS.ACCEPTANCE_CRITERIA_MAX, 5);
    });

    it("has correct context notes max chars", () => {
      assert.strictEqual(TOKEN_LIMITS.CONTEXT_NOTES_MAX_CHARS, 200);
    });

    it("has correct file description max chars", () => {
      assert.strictEqual(TOKEN_LIMITS.FILE_DESCRIPTION_MAX_CHARS, 100);
    });
  });
});

// =============================================================================
// utils.ts Tests
// =============================================================================

describe("utils.ts", () => {
  describe("computeHash()", () => {
    it("returns exactly 6 characters", () => {
      const hash = computeHash("test content");
      assert.strictEqual(hash.length, 6);
    });

    it("returns hexadecimal string", () => {
      const hash = computeHash("any content");
      assert.match(hash, /^[a-f0-9]{6}$/);
    });

    it("is deterministic (same input -> same output)", () => {
      const input = "deterministic test";
      const hash1 = computeHash(input);
      const hash2 = computeHash(input);
      assert.strictEqual(hash1, hash2);
    });

    it("produces different hashes for different inputs", () => {
      const hash1 = computeHash("input one");
      const hash2 = computeHash("input two");
      assert.notStrictEqual(hash1, hash2);
    });

    it("handles empty string", () => {
      const hash = computeHash("");
      assert.strictEqual(hash.length, 6);
      assert.match(hash, /^[a-f0-9]{6}$/);
    });

    it("handles unicode content", () => {
      const hash = computeHash("Unicode: \u00e1\u00e9\u00ed\u00f3\u00fa \u4e2d\u6587 \ud83d\ude00");
      assert.strictEqual(hash.length, 6);
      assert.match(hash, /^[a-f0-9]{6}$/);
    });

    it("handles very long content", () => {
      const longContent = "x".repeat(100000);
      const hash = computeHash(longContent);
      assert.strictEqual(hash.length, 6);
    });
  });

  describe("computeFullHash()", () => {
    it("returns exactly 64 characters (SHA-256)", () => {
      const hash = computeFullHash("test content");
      assert.strictEqual(hash.length, 64);
    });

    it("returns hexadecimal string", () => {
      const hash = computeFullHash("any content");
      assert.match(hash, /^[a-f0-9]{64}$/);
    });

    it("is deterministic (same input -> same output)", () => {
      const input = "deterministic test";
      const hash1 = computeFullHash(input);
      const hash2 = computeFullHash(input);
      assert.strictEqual(hash1, hash2);
    });

    it("produces different hashes for different inputs", () => {
      const hash1 = computeFullHash("input one");
      const hash2 = computeFullHash("input two");
      assert.notStrictEqual(hash1, hash2);
    });

    it("handles empty string", () => {
      const hash = computeFullHash("");
      assert.strictEqual(hash.length, 64);
      // SHA-256 of empty string is well-known
      assert.strictEqual(hash, "e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855");
    });

    it("short hash is prefix of full hash", () => {
      const content = "verify prefix relationship";
      const shortHash = computeHash(content);
      const fullHash = computeFullHash(content);
      assert.strictEqual(fullHash.slice(0, 6), shortHash);
    });
  });

  describe("validateTokenBudgets()", () => {
    it("returns valid for empty feature", () => {
      const result = validateTokenBudgets({});
      assert.strictEqual(result.valid, true);
      assert.strictEqual(result.warnings.length, 0);
    });

    it("returns valid for feature within all limits", () => {
      const result = validateTokenBudgets({
        acceptance_criteria: ["a", "b", "c", "d", "e"], // exactly 5
        context: {
          files: [{ path: "test.ts", description: "x".repeat(100) }], // exactly 100
          notes: "y".repeat(200), // exactly 200
        },
      });
      assert.strictEqual(result.valid, true);
      assert.strictEqual(result.warnings.length, 0);
    });

    it("warns when acceptance_criteria exceeds 5 items", () => {
      const result = validateTokenBudgets({
        acceptance_criteria: ["1", "2", "3", "4", "5", "6"],
      });
      assert.strictEqual(result.valid, false);
      assert.strictEqual(result.warnings.length, 1);
      assert.ok(result.warnings[0].includes("acceptance_criteria"));
      assert.ok(result.warnings[0].includes("6"));
    });

    it("warns when context.notes exceeds 200 chars", () => {
      const result = validateTokenBudgets({
        context: {
          files: [],
          notes: "x".repeat(201),
        },
      });
      assert.strictEqual(result.valid, false);
      assert.strictEqual(result.warnings.length, 1);
      assert.ok(result.warnings[0].includes("context.notes"));
      assert.ok(result.warnings[0].includes("201"));
    });

    it("warns when file description exceeds 100 chars", () => {
      const result = validateTokenBudgets({
        context: {
          files: [{ path: "src/test.ts", description: "z".repeat(101) }],
          notes: "",
        },
      });
      assert.strictEqual(result.valid, false);
      assert.strictEqual(result.warnings.length, 1);
      assert.ok(result.warnings[0].includes("description"));
      assert.ok(result.warnings[0].includes("101"));
    });

    it("warns for each file with long description", () => {
      const result = validateTokenBudgets({
        context: {
          files: [
            { path: "file1.ts", description: "a".repeat(150) },
            { path: "file2.ts", description: "b".repeat(120) },
            { path: "file3.ts", description: "short" }, // valid
          ],
          notes: "",
        },
      });
      assert.strictEqual(result.valid, false);
      assert.strictEqual(result.warnings.length, 2);
    });

    it("accumulates multiple warnings", () => {
      const result = validateTokenBudgets({
        acceptance_criteria: ["1", "2", "3", "4", "5", "6", "7"],
        context: {
          files: [{ path: "x.ts", description: "d".repeat(150) }],
          notes: "n".repeat(300),
        },
      });
      assert.strictEqual(result.valid, false);
      assert.strictEqual(result.warnings.length, 3);
    });

    it("handles missing context gracefully", () => {
      const result = validateTokenBudgets({
        acceptance_criteria: ["valid"],
      });
      assert.strictEqual(result.valid, true);
      assert.strictEqual(result.warnings.length, 0);
    });

    it("handles missing context.files gracefully", () => {
      const result = validateTokenBudgets({
        context: {
          files: undefined as any,
          notes: "short note",
        },
      });
      assert.strictEqual(result.valid, true);
    });
  });

  describe("toKebabCase()", () => {
    it("converts simple title", () => {
      assert.strictEqual(toKebabCase("Login Flow"), "login-flow");
    });

    it("converts multi-word title", () => {
      assert.strictEqual(toKebabCase("User Session Management"), "user-session-management");
    });

    it("handles numbers", () => {
      assert.strictEqual(toKebabCase("OAuth 2.0 Integration"), "oauth-2-0-integration");
    });

    it("handles special characters", () => {
      assert.strictEqual(toKebabCase("Special!@#$Characters"), "special-characters");
    });

    it("trims leading/trailing whitespace", () => {
      assert.strictEqual(toKebabCase("  Spaced Title  "), "spaced-title");
    });

    it("collapses multiple spaces", () => {
      assert.strictEqual(toKebabCase("Multiple   Spaces   Here"), "multiple-spaces-here");
    });

    it("handles already kebab-case input", () => {
      assert.strictEqual(toKebabCase("already-kebab-case"), "already-kebab-case");
    });

    it("handles uppercase input", () => {
      assert.strictEqual(toKebabCase("ALL UPPERCASE"), "all-uppercase");
    });

    it("handles mixed case", () => {
      assert.strictEqual(toKebabCase("CamelCaseInput"), "camelcaseinput");
    });

    it("handles empty string", () => {
      assert.strictEqual(toKebabCase(""), "");
    });

    it("handles string of only special chars", () => {
      assert.strictEqual(toKebabCase("!@#$%"), "");
    });

    it("handles leading/trailing hyphens after conversion", () => {
      assert.strictEqual(toKebabCase("---test---"), "test");
    });

    it("handles underscores", () => {
      assert.strictEqual(toKebabCase("snake_case_input"), "snake-case-input");
    });
  });

  describe("extractHotFields()", () => {
    it("extracts hot fields from new schema feature", () => {
      const feature = {
        id: "test-abc123-auth-001-login",
        title: "Login Feature",
        status: "planned" as const,
        acceptance_criteria: ["AC1", "AC2"],
        depends_on: ["other-feature"],
        context: {
          files: [{ path: "src/auth.ts", description: "Auth handler" }],
          notes: "Implementation notes",
        },
        source_prd: "docs/prd/test.md",
        source_prd_hash: "abc123def456",
        category: "auth",
        timestamps: {
          created_at: "2025-01-01T00:00:00.000Z",
          updated_at: "2025-01-01T00:00:00.000Z",
        },
      };

      const hot = extractHotFields(feature);

      assert.strictEqual(hot.id, "test-abc123-auth-001-login");
      assert.strictEqual(hot.title, "Login Feature");
      assert.strictEqual(hot.status, "planned");
      assert.deepStrictEqual(hot.acceptance_criteria, ["AC1", "AC2"]);
      assert.deepStrictEqual(hot.depends_on, ["other-feature"]);
      assert.deepStrictEqual(hot.context.files, [
        { path: "src/auth.ts", description: "Auth handler" },
      ]);
      assert.strictEqual(hot.context.notes, "Implementation notes");
    });

    it("extracts hot fields from legacy schema (name -> title)", () => {
      const legacyFeature = {
        id: "legacy-abc123-core-001-feature",
        name: "Legacy Feature Name", // Legacy field
        status: "draft" as const,
        steps: ["Step 1", "Step 2"], // Legacy field
        depends_on: [],
        context: {
          files: [],
          notes: "",
        },
      };

      const hot = extractHotFields(legacyFeature);

      assert.strictEqual(hot.id, "legacy-abc123-core-001-feature");
      assert.strictEqual(hot.title, "Legacy Feature Name"); // Mapped from 'name'
      assert.strictEqual(hot.status, "draft");
      assert.deepStrictEqual(hot.acceptance_criteria, ["Step 1", "Step 2"]); // Mapped from 'steps'
    });

    it("handles missing depends_on", () => {
      const feature = {
        id: "test-id",
        title: "Test",
        status: "draft" as const,
        acceptance_criteria: [],
        // depends_on missing
        context: { files: [], notes: "" },
      };

      const hot = extractHotFields(feature);
      assert.deepStrictEqual(hot.depends_on, []);
    });

    it("handles missing context", () => {
      const feature = {
        id: "test-id",
        title: "Test",
        status: "draft" as const,
        acceptance_criteria: [],
        depends_on: [],
        // context missing
      };

      const hot = extractHotFields(feature);
      assert.deepStrictEqual(hot.context, { files: [], notes: "" });
    });

    it("handles missing acceptance_criteria in new schema", () => {
      const feature = {
        id: "test-id",
        title: "Test",
        status: "draft" as const,
        // acceptance_criteria missing
        depends_on: [],
        context: { files: [], notes: "" },
      };

      const hot = extractHotFields(feature);
      assert.deepStrictEqual(hot.acceptance_criteria, []);
    });

    it("handles legacy feature with missing steps", () => {
      const legacyFeature = {
        id: "legacy-id",
        name: "Legacy Name",
        status: "draft" as const,
        // steps missing
        depends_on: [],
      };

      const hot = extractHotFields(legacyFeature);
      assert.deepStrictEqual(hot.acceptance_criteria, []);
    });
  });

  describe("getTimestamp()", () => {
    it("returns ISO 8601 format", () => {
      const timestamp = getTimestamp();
      // ISO format: YYYY-MM-DDTHH:mm:ss.sssZ
      assert.match(timestamp, /^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}.\d{3}Z$/);
    });

    it("returns UTC timezone (Z suffix)", () => {
      const timestamp = getTimestamp();
      assert.ok(timestamp.endsWith("Z"));
    });

    it("returns current time (within reasonable tolerance)", () => {
      const before = Date.now();
      const timestamp = getTimestamp();
      const after = Date.now();

      const timestampMs = new Date(timestamp).getTime();
      assert.ok(timestampMs >= before, "Timestamp should be >= start time");
      assert.ok(timestampMs <= after, "Timestamp should be <= end time");
    });

    it("is parseable by Date constructor", () => {
      const timestamp = getTimestamp();
      const date = new Date(timestamp);
      assert.ok(!isNaN(date.getTime()), "Should be valid Date");
    });

    it("includes milliseconds", () => {
      const timestamp = getTimestamp();
      const parts = timestamp.split(".");
      assert.strictEqual(parts.length, 2);
      // Milliseconds part before 'Z' should be 3 digits
      assert.match(parts[1], /^\d{3}Z$/);
    });
  });
});
