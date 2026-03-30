// scripts/roadmapping/types.ts
// Type definitions for the roadmapping skill

/**
 * Feature status - linear progression only, no backwards transitions
 */
export type FeatureStatus =
  | "draft" // Parsed from PRD, not yet approved
  | "planned" // Human approved feature definition
  | "in_progress" // Agent actively working
  | "review" // Implementation done, awaiting human signoff
  | "completed" // Human verified
  | "archived"; // Added to changelog, PRD fully delivered

/**
 * File context for implementation guidance
 */
export interface FileContext {
  path: string; // Relative path from repo root
  description: string; // Max 100 chars - action hint
}

/**
 * Validation command assertion
 */
export interface ValidationCommand {
  cmd: string;
  expect: "exit 0" | `exit ${number}`;
}

/**
 * Hot fields - always loaded (~200 tokens per feature)
 */
export interface FeatureHot {
  id: string;
  title: string;
  status: FeatureStatus;
  acceptance_criteria: string[]; // Max 5 items
  depends_on: string[];
  context: {
    files: FileContext[];
    notes: string; // Max 200 chars
  };
}

/**
 * Cold fields - loaded on-demand via --full flag
 */
export interface FeatureCold {
  source_prd: string;
  source_prd_hash: string;
  source_excerpt?: string;
  category: string;
  tags?: string[];
  validation?: {
    commands: ValidationCommand[];
    manual_checks: string[];
  };
  timestamps: {
    created_at: string;
    updated_at: string;
    completed_at?: string;
  };
}

/**
 * Full feature type (hot + cold)
 */
export interface Feature extends FeatureHot, FeatureCold {}

/**
 * Features file structure
 */
export interface FeaturesFile {
  version: string;
  features: Feature[];
}

/**
 * Token budget limits
 */
export const TOKEN_LIMITS = {
  ACCEPTANCE_CRITERIA_MAX: 5,
  CONTEXT_NOTES_MAX_CHARS: 200,
  FILE_DESCRIPTION_MAX_CHARS: 100,
} as const;

/**
 * Status transition rules - defines valid transitions
 */
export const VALID_TRANSITIONS: Record<FeatureStatus, FeatureStatus[]> = {
  draft: ["planned"],
  planned: ["in_progress"],
  in_progress: ["review"],
  review: ["completed"],
  completed: ["archived"],
  archived: [],
};

/**
 * Check if a status transition is valid
 */
export function isValidTransition(from: FeatureStatus, to: FeatureStatus): boolean {
  return VALID_TRANSITIONS[from].includes(to);
}

/**
 * Progress log entry for roadmapping actions
 */
export interface RoadmapProgressEntry {
  timestamp: string;
  type: "roadmap";
  action: "parse_prd" | "update_status" | "generate_context" | "archive_prd";
  prd?: string;
  feature?: string;
  features_generated?: number;
  from?: FeatureStatus;
  to?: FeatureStatus;
}

/**
 * Parsed PRD metadata
 */
export interface PRDMetadata {
  path: string;
  hash: string;
  name: string; // Filename without extension
}

/**
 * Feature ID components
 */
export interface FeatureIdComponents {
  prdName: string;
  prdHash: string;
  category: string;
  sequence: string;
  slug: string;
}

/**
 * Parse a feature ID into its components
 */
export function parseFeatureId(id: string): FeatureIdComponents | null {
  // Format: <prd-name>-<prd-hash>-<category>-<sequence>-<slug>
  const parts = id.split("-");
  if (parts.length < 5) return null;

  return {
    prdName: parts[0],
    prdHash: parts[1],
    category: parts[2],
    sequence: parts[3],
    slug: parts.slice(4).join("-"),
  };
}

/**
 * Generate a feature ID
 */
export function generateFeatureId(
  prdName: string,
  prdHash: string,
  category: string,
  sequence: number,
  slug: string,
): string {
  const seq = sequence.toString().padStart(3, "0");
  return `${prdName}-${prdHash}-${category}-${seq}-${slug}`;
}
