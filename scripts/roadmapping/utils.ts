// scripts/roadmapping/utils.ts
// Utility functions for roadmapping scripts

import { createHash } from "node:crypto";
import { readFileSync, writeFileSync, existsSync, appendFileSync } from "node:fs";
import { join, dirname, basename } from "node:path";
import { fileURLToPath } from "node:url";
import type {
  Feature,
  FeatureHot,
  FeaturesFile,
  PRDMetadata,
  RoadmapProgressEntry,
  TOKEN_LIMITS,
} from "./types.ts";

const __filename = fileURLToPath(import.meta.url);
const __dirname = dirname(__filename);

/** Project root directory */
export const PROJECT_ROOT = join(__dirname, "../..");

/** Path to features.json */
export const FEATURES_PATH = join(PROJECT_ROOT, "docs/features.json");

/** Path to features-archive.json */
export const FEATURES_ARCHIVE_PATH = join(PROJECT_ROOT, "docs/features-archive.json");

/** Path to agent-progress.jsonl */
export const PROGRESS_LOG_PATH = join(PROJECT_ROOT, "docs/agent-progress.jsonl");

/** Path to PRD directory */
export const PRD_DIR = join(PROJECT_ROOT, "docs/prd");

/**
 * Compute SHA-256 hash of content, returning first 6 characters
 */
export function computeHash(content: string): string {
  const hash = createHash("sha256").update(content).digest("hex");
  return hash.slice(0, 6);
}

/**
 * Compute full SHA-256 hash of content
 */
export function computeFullHash(content: string): string {
  return createHash("sha256").update(content).digest("hex");
}

/**
 * Read and hash a PRD file
 */
export function readPRD(prdPath: string): PRDMetadata {
  const absolutePath = prdPath.startsWith("/") ? prdPath : join(PROJECT_ROOT, prdPath);

  if (!existsSync(absolutePath)) {
    throw new Error(`PRD not found: ${prdPath}`);
  }

  const content = readFileSync(absolutePath, "utf-8");
  const hash = computeHash(content);
  const name = basename(prdPath, ".md");

  return {
    path: prdPath,
    hash,
    name,
  };
}

/**
 * Read features.json file
 */
export function readFeatures(): FeaturesFile {
  if (!existsSync(FEATURES_PATH)) {
    return {
      version: "2.0",
      features: [],
    };
  }

  const content = readFileSync(FEATURES_PATH, "utf-8");
  return JSON.parse(content);
}

/**
 * Write features.json file (atomic)
 */
export function writeFeatures(data: FeaturesFile): void {
  const tempPath = `${FEATURES_PATH}.tmp`;
  const content = JSON.stringify(data, null, 2);

  try {
    writeFileSync(tempPath, content, "utf-8");
    const { renameSync } = require("node:fs");
    renameSync(tempPath, FEATURES_PATH);
  } catch (error) {
    if (existsSync(tempPath)) {
      const { unlinkSync } = require("node:fs");
      unlinkSync(tempPath);
    }
    throw error;
  }
}

/**
 * Find a feature by ID
 */
export function findFeature(id: string): Feature | undefined {
  const { features } = readFeatures();
  return features.find((f) => f.id === id);
}

/**
 * Extract hot fields from a feature (handles both legacy and new schema)
 */
export function extractHotFields(feature: Feature | Record<string, any>): FeatureHot {
  // Handle legacy schema (has 'name' instead of 'title', 'steps' instead of 'acceptance_criteria')
  const isLegacy = "name" in feature && !("title" in feature);

  return {
    id: feature.id,
    title: isLegacy ? (feature as any).name : feature.title,
    status: feature.status,
    acceptance_criteria: isLegacy
      ? (feature as any).steps || []
      : feature.acceptance_criteria || [],
    depends_on: feature.depends_on || [],
    context: feature.context || { files: [], notes: "" },
  };
}

/**
 * Log a roadmapping action to agent-progress.jsonl
 */
export function logProgress(entry: Omit<RoadmapProgressEntry, "timestamp">): void {
  const fullEntry: RoadmapProgressEntry = {
    ...entry,
    timestamp: new Date().toISOString(),
  };

  const line = JSON.stringify(fullEntry) + "\n";
  appendFileSync(PROGRESS_LOG_PATH, line, "utf-8");
}

/**
 * Validate token budgets for a feature
 */
export function validateTokenBudgets(feature: Partial<Feature>): {
  valid: boolean;
  warnings: string[];
} {
  const warnings: string[] = [];

  // Check acceptance criteria count
  if (feature.acceptance_criteria && feature.acceptance_criteria.length > 5) {
    warnings.push(
      `acceptance_criteria has ${feature.acceptance_criteria.length} items (max 5) - consider decomposing feature`,
    );
  }

  // Check context.notes length
  if (feature.context?.notes && feature.context.notes.length > 200) {
    warnings.push(`context.notes is ${feature.context.notes.length} chars (max 200)`);
  }

  // Check file description lengths
  if (feature.context?.files) {
    for (const file of feature.context.files) {
      if (file.description.length > 100) {
        warnings.push(`${file.path} description is ${file.description.length} chars (max 100)`);
      }
    }
  }

  return {
    valid: warnings.length === 0,
    warnings,
  };
}

/**
 * Convert slug to kebab-case
 */
export function toKebabCase(str: string): string {
  return str
    .toLowerCase()
    .replace(/[^a-z0-9]+/g, "-")
    .replace(/^-|-$/g, "");
}

/**
 * Get ISO timestamp
 */
export function getTimestamp(): string {
  return new Date().toISOString();
}
