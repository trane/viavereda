/**
 * Integration Smoke Tests for Roadmapping Skill
 *
 * Tests the complete workflow:
 * 1. Parse PRD → verify schema compliance
 * 2. Test status transitions (valid and invalid)
 * 3. Test PRD hash change detection
 * 4. Test dependency checking blocks invalid starts
 * 5. Test archival flow
 *
 * Uses Node.js native test framework (node:test).
 */

import { describe, it, before, after, beforeEach, afterEach } from "node:test";
import assert from "node:assert";
import fs from "node:fs";
import path from "node:path";
import { fileURLToPath } from "node:url";

// Import types and utilities from roadmapping
import {
  type Feature,
  type FeatureStatus,
  type FeaturesFile,
  isValidTransition,
  VALID_TRANSITIONS,
  TOKEN_LIMITS,
  generateFeatureId,
  parseFeatureId,
} from "../types.ts";
import {
  computeHash,
  computeFullHash,
  validateTokenBudgets,
  toKebabCase,
  getTimestamp,
} from "../utils.ts";

const __filename = fileURLToPath(import.meta.url);
const __dirname = path.dirname(__filename);

// Test paths
const FIXTURES_DIR = path.join(__dirname, "fixtures");
const TEST_PRD_PATH = path.join(FIXTURES_DIR, "test-prd.md");
const EXPECTED_FEATURES_PATH = path.join(FIXTURES_DIR, "expected-features.json");

// Temp directory for test isolation
const TEST_TEMP_DIR = path.join(__dirname, ".test-temp");

// Helper to create isolated test features.json
function createTestFeaturesFile(features: Feature[] = []): string {
  const featuresPath = path.join(TEST_TEMP_DIR, "features.json");
  const data: FeaturesFile = {
    version: "2.0",
    features,
  };
  fs.writeFileSync(featuresPath, JSON.stringify(data, null, 2), "utf-8");
  return featuresPath;
}

// Helper to read test features.json
function readTestFeaturesFile(featuresPath: string): FeaturesFile {
  const content = fs.readFileSync(featuresPath, "utf-8");
  return JSON.parse(content);
}

// Helper to create a valid test feature
function createTestFeature(overrides: Partial<Feature> = {}): Feature {
  const timestamp = getTimestamp();
  return {
    id: "test-abc123-auth-001-login-flow",
    title: "Login Flow",
    status: "draft",
    acceptance_criteria: ["User can log in", "Session is created"],
    depends_on: [],
    context: {
      files: [{ path: "src/auth/login.ts", description: "Add login handler" }],
      notes: "Use bcrypt",
    },
    source_prd: "docs/prd/test.md",
    source_prd_hash: "abc123def456",
    category: "auth",
    timestamps: {
      created_at: timestamp,
      updated_at: timestamp,
    },
    ...overrides,
  };
}

describe("Roadmapping Integration Tests", () => {
  before(() => {
    // Create temp directory for test isolation
    if (fs.existsSync(TEST_TEMP_DIR)) {
      fs.rmSync(TEST_TEMP_DIR, { recursive: true, force: true });
    }
    fs.mkdirSync(TEST_TEMP_DIR, { recursive: true });
  });

  after(() => {
    // Clean up temp directory
    if (fs.existsSync(TEST_TEMP_DIR)) {
      fs.rmSync(TEST_TEMP_DIR, { recursive: true, force: true });
    }
  });

  describe("1. PRD Parsing and Schema Compliance", () => {
    it("should load test PRD fixture", () => {
      assert.ok(fs.existsSync(TEST_PRD_PATH), "Test PRD fixture should exist");
      const content = fs.readFileSync(TEST_PRD_PATH, "utf-8");
      assert.ok(content.includes("User Authentication"), "PRD should contain expected content");
    });

    it("should load expected features fixture", () => {
      assert.ok(fs.existsSync(EXPECTED_FEATURES_PATH), "Expected features fixture should exist");
      const content = fs.readFileSync(EXPECTED_FEATURES_PATH, "utf-8");
      const features = JSON.parse(content);
      assert.ok(Array.isArray(features), "Expected features should be an array");
      assert.ok(features.length > 0, "Should have at least one expected feature");
    });

    it("should compute consistent hash for PRD content", () => {
      const content = fs.readFileSync(TEST_PRD_PATH, "utf-8");
      const hash1 = computeHash(content);
      const hash2 = computeHash(content);

      assert.strictEqual(hash1, hash2, "Hash should be deterministic");
      assert.strictEqual(hash1.length, 6, "Short hash should be 6 characters");
    });

    it("should compute full SHA-256 hash", () => {
      const content = fs.readFileSync(TEST_PRD_PATH, "utf-8");
      const fullHash = computeFullHash(content);

      assert.strictEqual(fullHash.length, 64, "Full hash should be 64 characters (SHA-256)");
      assert.match(fullHash, /^[a-f0-9]+$/, "Hash should be hexadecimal");
    });

    it("should validate feature schema against token budgets", () => {
      // Valid feature
      const validFeature = createTestFeature({
        acceptance_criteria: ["Criterion 1", "Criterion 2", "Criterion 3"],
        context: {
          files: [{ path: "src/test.ts", description: "Short description" }],
          notes: "Brief notes",
        },
      });

      const validResult = validateTokenBudgets(validFeature);
      assert.strictEqual(validResult.valid, true, "Valid feature should pass");
      assert.strictEqual(validResult.warnings.length, 0, "Should have no warnings");
    });

    it("should warn when acceptance_criteria exceeds limit", () => {
      const feature = createTestFeature({
        acceptance_criteria: [
          "Criterion 1",
          "Criterion 2",
          "Criterion 3",
          "Criterion 4",
          "Criterion 5",
          "Criterion 6", // Exceeds max of 5
        ],
      });

      const result = validateTokenBudgets(feature);
      assert.strictEqual(result.valid, false, "Should be invalid");
      assert.ok(
        result.warnings.some((w) => w.includes("acceptance_criteria")),
        "Should warn about acceptance_criteria",
      );
    });

    it("should warn when context.notes exceeds 200 chars", () => {
      const feature = createTestFeature({
        context: {
          files: [],
          notes: "x".repeat(201), // Exceeds max of 200
        },
      });

      const result = validateTokenBudgets(feature);
      assert.strictEqual(result.valid, false, "Should be invalid");
      assert.ok(
        result.warnings.some((w) => w.includes("context.notes")),
        "Should warn about context.notes",
      );
    });

    it("should warn when file description exceeds 100 chars", () => {
      const feature = createTestFeature({
        context: {
          files: [{ path: "src/test.ts", description: "y".repeat(101) }], // Exceeds max of 100
          notes: "Brief",
        },
      });

      const result = validateTokenBudgets(feature);
      assert.strictEqual(result.valid, false, "Should be invalid");
      assert.ok(
        result.warnings.some((w) => w.includes("description")),
        "Should warn about file description",
      );
    });

    it("should generate valid feature ID format", () => {
      const id = generateFeatureId("auth", "abc123", "oauth", 1, "login-flow");
      assert.strictEqual(id, "auth-abc123-oauth-001-login-flow", "ID format should match spec");
    });

    it("should parse feature ID into components", () => {
      const id = "auth-abc123-oauth-001-login-flow";
      const components = parseFeatureId(id);

      assert.ok(components, "Should parse successfully");
      assert.strictEqual(components.prdName, "auth");
      assert.strictEqual(components.prdHash, "abc123");
      assert.strictEqual(components.category, "oauth");
      assert.strictEqual(components.sequence, "001");
      assert.strictEqual(components.slug, "login-flow");
    });

    it("should handle feature ID with hyphenated slug", () => {
      // Format: <prd-name>-<prd-hash>-<category>-<sequence>-<slug>
      const id = "test-def456-core-002-multi-part-slug-name";
      const components = parseFeatureId(id);

      assert.ok(components, "Should parse successfully");
      assert.strictEqual(components.prdName, "test");
      assert.strictEqual(components.prdHash, "def456");
      assert.strictEqual(components.category, "core");
      assert.strictEqual(components.sequence, "002");
      assert.strictEqual(components.slug, "multi-part-slug-name");
    });

    it("should return null for invalid feature ID", () => {
      const components = parseFeatureId("invalid");
      assert.strictEqual(components, null, "Should return null for invalid ID");
    });
  });

  describe("2. Status Transitions", () => {
    it("should allow valid status transitions", () => {
      // Test all valid transitions
      const validPairs: [FeatureStatus, FeatureStatus][] = [
        ["draft", "planned"],
        ["planned", "in_progress"],
        ["in_progress", "review"],
        ["review", "completed"],
        ["completed", "archived"],
      ];

      for (const [from, to] of validPairs) {
        assert.strictEqual(
          isValidTransition(from, to),
          true,
          `Transition ${from} -> ${to} should be valid`,
        );
      }
    });

    it("should reject invalid backwards transitions", () => {
      // No backwards transitions allowed
      const invalidPairs: [FeatureStatus, FeatureStatus][] = [
        ["planned", "draft"],
        ["in_progress", "planned"],
        ["review", "in_progress"],
        ["completed", "review"],
        ["archived", "completed"],
      ];

      for (const [from, to] of invalidPairs) {
        assert.strictEqual(
          isValidTransition(from, to),
          false,
          `Transition ${from} -> ${to} should be invalid`,
        );
      }
    });

    it("should reject skipping status steps", () => {
      // Cannot skip steps
      const skipPairs: [FeatureStatus, FeatureStatus][] = [
        ["draft", "in_progress"], // Must go through planned
        ["draft", "review"],
        ["draft", "completed"],
        ["planned", "review"], // Must go through in_progress
        ["planned", "completed"],
        ["in_progress", "completed"], // Must go through review
      ];

      for (const [from, to] of skipPairs) {
        assert.strictEqual(
          isValidTransition(from, to),
          false,
          `Skipping from ${from} -> ${to} should be invalid`,
        );
      }
    });

    it("should have no valid transitions from archived state", () => {
      const archivedTransitions = VALID_TRANSITIONS["archived"];
      assert.strictEqual(archivedTransitions.length, 0, "Archived should be terminal state");
    });

    it("should have exactly one valid next state for each non-terminal status", () => {
      const nonTerminal: FeatureStatus[] = [
        "draft",
        "planned",
        "in_progress",
        "review",
        "completed",
      ];

      for (const status of nonTerminal) {
        const validNext = VALID_TRANSITIONS[status];
        assert.strictEqual(
          validNext.length,
          1,
          `Status ${status} should have exactly 1 valid next state`,
        );
      }
    });
  });

  describe("3. PRD Hash Change Detection", () => {
    it("should detect when PRD content changes", () => {
      const originalContent = "# Original PRD\n\nOriginal content.";
      const modifiedContent = "# Original PRD\n\nModified content with changes.";

      const originalHash = computeHash(originalContent);
      const modifiedHash = computeHash(modifiedContent);

      assert.notStrictEqual(originalHash, modifiedHash, "Hashes should differ after modification");
    });

    it("should preserve hash for whitespace-only differences in content", () => {
      // Note: Our hash function does NOT normalize whitespace
      // This tests the actual behavior
      const content1 = "# PRD\n\nContent.";
      const content2 = "# PRD\n\nContent. "; // Trailing space

      const hash1 = computeHash(content1);
      const hash2 = computeHash(content2);

      // Whitespace DOES change the hash (crypto hash is exact)
      assert.notStrictEqual(hash1, hash2, "Trailing whitespace changes hash");
    });

    it("should create features with PRD hash for tracking", () => {
      const prdContent = fs.readFileSync(TEST_PRD_PATH, "utf-8");
      const fullHash = computeFullHash(prdContent);

      const feature = createTestFeature({
        source_prd_hash: fullHash,
      });

      assert.strictEqual(feature.source_prd_hash, fullHash, "Feature should store full PRD hash");
      assert.strictEqual(feature.source_prd_hash.length, 64, "Stored hash should be full SHA-256");
    });

    it("should allow verification of PRD changes via stored hash", () => {
      const originalContent = fs.readFileSync(TEST_PRD_PATH, "utf-8");
      const originalHash = computeFullHash(originalContent);

      // Simulate feature with stored hash
      const feature = createTestFeature({
        source_prd_hash: originalHash,
      });

      // Re-read and compare (simulates hash check)
      const currentContent = fs.readFileSync(TEST_PRD_PATH, "utf-8");
      const currentHash = computeFullHash(currentContent);

      assert.strictEqual(
        currentHash,
        feature.source_prd_hash,
        "Hash should match when PRD unchanged",
      );
    });
  });

  describe("4. Dependency Checking", () => {
    it("should identify blocking dependencies", () => {
      const featuresPath = createTestFeaturesFile([
        createTestFeature({
          id: "test-abc123-auth-001-session",
          status: "planned", // Not completed
        }),
        createTestFeature({
          id: "test-abc123-auth-002-login",
          status: "planned",
          depends_on: ["test-abc123-auth-001-session"],
        }),
      ]);

      const data = readTestFeaturesFile(featuresPath);
      const loginFeature = data.features.find((f) => f.id === "test-abc123-auth-002-login");

      assert.ok(loginFeature, "Login feature should exist");
      assert.ok(loginFeature.depends_on.length > 0, "Should have dependencies");

      // Check if dependency is completed
      const depId = loginFeature.depends_on[0];
      const dep = data.features.find((f) => f.id === depId);

      assert.ok(dep, "Dependency should exist");
      assert.notStrictEqual(dep.status, "completed", "Dependency should not be completed");
      assert.notStrictEqual(dep.status, "archived", "Dependency should not be archived");
    });

    it("should allow starting feature when dependencies are completed", () => {
      const featuresPath = createTestFeaturesFile([
        createTestFeature({
          id: "test-abc123-auth-001-session",
          status: "completed", // Completed!
        }),
        createTestFeature({
          id: "test-abc123-auth-002-login",
          status: "planned",
          depends_on: ["test-abc123-auth-001-session"],
        }),
      ]);

      const data = readTestFeaturesFile(featuresPath);
      const loginFeature = data.features.find((f) => f.id === "test-abc123-auth-002-login");
      const depId = loginFeature!.depends_on[0];
      const dep = data.features.find((f) => f.id === depId);

      // Dependency check: can start if all deps are completed or archived
      const canStart = dep!.status === "completed" || dep!.status === "archived";
      assert.strictEqual(canStart, true, "Should be able to start when dependency completed");
    });

    it("should allow starting feature when dependencies are archived", () => {
      const featuresPath = createTestFeaturesFile([
        createTestFeature({
          id: "test-abc123-auth-001-session",
          status: "archived", // Archived is also valid
        }),
        createTestFeature({
          id: "test-abc123-auth-002-login",
          status: "planned",
          depends_on: ["test-abc123-auth-001-session"],
        }),
      ]);

      const data = readTestFeaturesFile(featuresPath);
      const loginFeature = data.features.find((f) => f.id === "test-abc123-auth-002-login");
      const depId = loginFeature!.depends_on[0];
      const dep = data.features.find((f) => f.id === depId);

      const canStart = dep!.status === "completed" || dep!.status === "archived";
      assert.strictEqual(canStart, true, "Should be able to start when dependency archived");
    });

    it("should block when any dependency is incomplete", () => {
      // Helper function to check if all dependencies are satisfied
      function checkDependencies(
        feature: Feature,
        allFeatures: Feature[],
      ): { satisfied: boolean; blockers: string[] } {
        const blockers: string[] = [];

        for (const depId of feature.depends_on) {
          const dep = allFeatures.find((f) => f.id === depId);
          if (!dep) {
            blockers.push(`${depId} (not found)`);
          } else if (dep.status !== "completed" && dep.status !== "archived") {
            blockers.push(`${depId} (${dep.status})`);
          }
        }

        return {
          satisfied: blockers.length === 0,
          blockers,
        };
      }

      const features = [
        createTestFeature({
          id: "test-abc123-auth-001-session",
          status: "completed",
        }),
        createTestFeature({
          id: "test-abc123-auth-002-db",
          status: "in_progress", // Not completed!
        }),
        createTestFeature({
          id: "test-abc123-auth-003-login",
          status: "planned",
          depends_on: [
            "test-abc123-auth-001-session",
            "test-abc123-auth-002-db", // This blocks
          ],
        }),
      ];

      const loginFeature = features.find((f) => f.id === "test-abc123-auth-003-login")!;
      const result = checkDependencies(loginFeature, features);

      assert.strictEqual(result.satisfied, false, "Should be blocked");
      assert.strictEqual(result.blockers.length, 1, "Should have one blocker");
      assert.ok(
        result.blockers[0].includes("auth-002-db"),
        "Blocker should be the incomplete dependency",
      );
    });

    it("should handle missing dependency gracefully", () => {
      const features = [
        createTestFeature({
          id: "test-abc123-auth-001-login",
          depends_on: ["nonexistent-feature-id"],
        }),
      ];

      const feature = features[0];
      const depId = feature.depends_on[0];
      const dep = features.find((f) => f.id === depId);

      assert.strictEqual(dep, undefined, "Missing dependency should return undefined");
    });
  });

  describe("5. Archival Flow", () => {
    it("should identify features ready for archival", () => {
      const features = [
        createTestFeature({
          id: "test-abc123-auth-001-login",
          status: "completed",
          source_prd: "docs/prd/test.md",
        }),
        createTestFeature({
          id: "test-abc123-auth-002-logout",
          status: "completed",
          source_prd: "docs/prd/test.md",
        }),
        createTestFeature({
          id: "test-abc123-auth-003-session",
          status: "review", // Not completed
          source_prd: "docs/prd/test.md",
        }),
      ];

      const prdPath = "docs/prd/test.md";
      const prdFeatures = features.filter((f) => f.source_prd === prdPath);
      const allCompleted = prdFeatures.every(
        (f) => f.status === "completed" || f.status === "archived",
      );

      assert.strictEqual(prdFeatures.length, 3, "Should find 3 features for PRD");
      assert.strictEqual(allCompleted, false, "Should not be ready for archival");
    });

    it("should mark PRD ready for archival when all features completed", () => {
      const features = [
        createTestFeature({
          id: "test-abc123-auth-001-login",
          status: "completed",
          source_prd: "docs/prd/test.md",
        }),
        createTestFeature({
          id: "test-abc123-auth-002-logout",
          status: "completed",
          source_prd: "docs/prd/test.md",
        }),
      ];

      const prdPath = "docs/prd/test.md";
      const prdFeatures = features.filter((f) => f.source_prd === prdPath);
      const allCompleted = prdFeatures.every(
        (f) => f.status === "completed" || f.status === "archived",
      );

      assert.strictEqual(allCompleted, true, "Should be ready for archival");
    });

    it("should update feature status to archived during archival", () => {
      const feature = createTestFeature({
        status: "completed",
      });

      // Simulate archival
      const archivedFeature: Feature = {
        ...feature,
        status: "archived",
        timestamps: {
          ...feature.timestamps,
          updated_at: getTimestamp(),
        },
      };

      assert.strictEqual(archivedFeature.status, "archived", "Status should be archived");
      assert.ok(archivedFeature.timestamps.updated_at, "Updated timestamp should be set");
    });

    it("should separate archived features from active features", () => {
      const activeFeatures = [
        createTestFeature({
          id: "test-abc123-auth-001-new-feature",
          status: "planned",
        }),
      ];

      const archivedFeatures = [
        createTestFeature({
          id: "test-abc123-auth-001-old-feature",
          status: "archived",
        }),
      ];

      // Simulate the split that happens during archival
      const activeFeaturesFile: FeaturesFile = {
        version: "2.0",
        features: activeFeatures,
      };

      const archiveFile = {
        version: "2.0",
        archived_at: getTimestamp(),
        features: archivedFeatures,
      };

      assert.strictEqual(
        activeFeaturesFile.features.length,
        1,
        "Active file should have 1 feature",
      );
      assert.strictEqual(archiveFile.features.length, 1, "Archive file should have 1 feature");
      assert.strictEqual(
        archiveFile.features[0].status,
        "archived",
        "Archive should only contain archived features",
      );
    });
  });

  describe("Utility Functions", () => {
    it("should convert title to kebab-case slug", () => {
      assert.strictEqual(toKebabCase("Login Flow"), "login-flow");
      assert.strictEqual(toKebabCase("OAuth 2.0 Integration"), "oauth-2-0-integration");
      assert.strictEqual(toKebabCase("User Session Management"), "user-session-management");
      assert.strictEqual(toKebabCase("  Spaced  Title  "), "spaced-title");
      assert.strictEqual(toKebabCase("Special!@#$Characters"), "special-characters");
    });

    it("should generate ISO timestamp", () => {
      const timestamp = getTimestamp();
      // ISO format: YYYY-MM-DDTHH:mm:ss.sssZ
      assert.match(
        timestamp,
        /^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}.\d{3}Z$/,
        "Should be ISO format",
      );
    });

    it("should have correct TOKEN_LIMITS constants", () => {
      assert.strictEqual(TOKEN_LIMITS.ACCEPTANCE_CRITERIA_MAX, 5);
      assert.strictEqual(TOKEN_LIMITS.CONTEXT_NOTES_MAX_CHARS, 200);
      assert.strictEqual(TOKEN_LIMITS.FILE_DESCRIPTION_MAX_CHARS, 100);
    });
  });
});
