#!/usr/bin/env node
// scripts/roadmapping/generate-context.ts
// Generate or regenerate context for a feature
//
// Usage: node generate-context.ts <feature-id>
//
// Outputs the context section (files + notes) for a feature.
// Validates token budgets and provides warnings if exceeded.

import { readFileSync, existsSync } from "node:fs";
import { join } from "node:path";
import {
  readFeatures,
  writeFeatures,
  validateTokenBudgets,
  logProgress,
  getTimestamp,
  PROJECT_ROOT,
} from "./utils.ts";
import { TOKEN_LIMITS, type Feature, type FileContext } from "./types.ts";

interface ContextInput {
  files?: FileContext[];
  notes?: string;
}

function main(): void {
  const args = process.argv.slice(2);
  const featureId = args.find((a) => !a.startsWith("--"));
  const showCurrent = args.includes("--show");
  const validateOnly = args.includes("--validate");
  const contextFile = args.find((a) => a.startsWith("--context-file="))?.split("=")[1];

  if (!featureId || args.includes("--help")) {
    console.log(`
Usage: node generate-context.ts <feature-id> [options]

Generate or regenerate context for a feature.

Arguments:
  <feature-id>  The feature ID to update context for

Options:
  --show                    Show current context only (no modifications)
  --validate                Validate context against token budgets
  --context-file=<path>     Import context from JSON file

Context JSON format:
  {
    "files": [
      {"path": "src/auth.ts", "description": "Modify login() function"},
      {"path": "src/oauth.ts", "description": "Add PKCE flow"}
    ],
    "notes": "Uses PKCE flow per RFC 7636"
  }

Token budgets:
  - context.notes: max ${TOKEN_LIMITS.CONTEXT_NOTES_MAX_CHARS} chars
  - file descriptions: max ${TOKEN_LIMITS.FILE_DESCRIPTION_MAX_CHARS} chars each

Examples:
  node generate-context.ts auth-a7b3c2-oauth-001-login-flow --show
  node generate-context.ts auth-a7b3c2-oauth-001-login-flow --validate
  node generate-context.ts auth-a7b3c2-oauth-001-login-flow --context-file=context.json
`);
    process.exit(args.includes("--help") ? 0 : 1);
  }

  try {
    const data = readFeatures();
    const featureIndex = data.features.findIndex((f) => f.id === featureId);

    if (featureIndex === -1) {
      console.error(`Feature not found: ${featureId}`);

      // Suggest similar features
      const similar = data.features
        .filter((f) => f.id.includes(featureId.split("-")[0]))
        .slice(0, 5);

      if (similar.length > 0) {
        console.error(`\nDid you mean:`);
        for (const f of similar) {
          console.error(`  ${f.id}`);
        }
      }

      process.exit(1);
    }

    const feature = data.features[featureIndex];

    // Show current context
    if (showCurrent) {
      console.log(`Context for ${featureId}:`);
      console.log("");
      console.log("Files:");
      if (feature.context?.files?.length > 0) {
        for (const file of feature.context.files) {
          console.log(`  ${file.path}`);
          console.log(`    → ${file.description}`);
        }
      } else {
        console.log("  (none)");
      }
      console.log("");
      console.log("Notes:");
      console.log(`  ${feature.context?.notes || "(none)"}`);
      return;
    }

    // Validate current context
    if (validateOnly) {
      const validation = validateTokenBudgets(feature);
      console.log(`Validation for ${featureId}:`);
      console.log("");

      if (validation.valid) {
        console.log("✓ All token budgets within limits");
      } else {
        console.log("Token budget warnings:");
        for (const warning of validation.warnings) {
          console.log(`  ⚠ ${warning}`);
        }
      }

      // Show current stats
      console.log("");
      console.log("Current stats:");
      console.log(`  Files: ${feature.context?.files?.length || 0}`);
      console.log(
        `  Notes length: ${feature.context?.notes?.length || 0} / ${TOKEN_LIMITS.CONTEXT_NOTES_MAX_CHARS} chars`,
      );

      if (feature.context?.files) {
        for (const file of feature.context.files) {
          const status =
            file.description.length > TOKEN_LIMITS.FILE_DESCRIPTION_MAX_CHARS ? "⚠" : "✓";
          console.log(
            `  ${status} ${file.path}: ${file.description.length} / ${TOKEN_LIMITS.FILE_DESCRIPTION_MAX_CHARS} chars`,
          );
        }
      }

      process.exit(validation.valid ? 0 : 1);
    }

    // Import context from file
    if (contextFile) {
      const contextPath = contextFile.startsWith("/")
        ? contextFile
        : join(process.cwd(), contextFile);

      if (!existsSync(contextPath)) {
        console.error(`Context file not found: ${contextPath}`);
        process.exit(1);
      }

      const content = readFileSync(contextPath, "utf-8");
      const contextInput: ContextInput = JSON.parse(content);

      // Validate the new context
      const testFeature: Partial<Feature> = {
        context: {
          files: contextInput.files || [],
          notes: contextInput.notes || "",
        },
      };

      const validation = validateTokenBudgets(testFeature);

      if (!validation.valid) {
        console.error("Token budget warnings:");
        for (const warning of validation.warnings) {
          console.error(`  ⚠ ${warning}`);
        }
        console.error("");
        console.error("Context not updated. Fix warnings or use --force (not implemented).");
        process.exit(1);
      }

      // Validate file paths exist (optional - just warn)
      const missingFiles: string[] = [];
      for (const file of contextInput.files || []) {
        const absolutePath = join(PROJECT_ROOT, file.path);
        if (!existsSync(absolutePath)) {
          missingFiles.push(file.path);
        }
      }

      if (missingFiles.length > 0) {
        console.log("Warning: Some referenced files do not exist:");
        for (const path of missingFiles) {
          console.log(`  ⚠ ${path}`);
        }
        console.log("");
      }

      // Update feature context
      feature.context = {
        files: contextInput.files || [],
        notes: contextInput.notes || "",
      };

      if (feature.timestamps) {
        feature.timestamps.updated_at = getTimestamp();
      }

      // Write back
      writeFeatures(data);

      // Log progress
      logProgress({
        type: "roadmap",
        action: "generate_context",
        feature: featureId,
      });

      console.log(`✓ Updated context for ${featureId}`);
      console.log(`  Files: ${feature.context.files.length}`);
      console.log(`  Notes: ${feature.context.notes.length} chars`);
      return;
    }

    // No action specified - show help
    console.log("No action specified. Use one of:");
    console.log("  --show             Show current context");
    console.log("  --validate         Validate token budgets");
    console.log("  --context-file=X   Import context from JSON file");
    process.exit(1);
  } catch (error) {
    console.error(`Error: ${error instanceof Error ? error.message : error}`);
    process.exit(1);
  }
}

main();
