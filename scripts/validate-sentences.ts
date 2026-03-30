#!/usr/bin/env node
import { readJSON, writeJSON } from "./lib/file-utils.ts";
import type { IntermediateVerb } from "./lib/types.ts";
import {
  analyzeLengths,
  analyzeTriggers,
  analyzeVerbPlacement,
  type SentenceData,
  type QualityReport as AnalysisQualityReport,
  type Recommendation,
  type TriggerAnalysis as AnalysisTriggerAnalysis,
  type VerbPlacementAnalysis,
} from "./lib/sentence-analyzer.ts";
import { generateMarkdownSummary } from "./lib/markdown-reporter.ts";
import { writeFileSync, mkdirSync } from "node:fs";
import { dirname } from "node:path";

// Types for validation results
export interface StructuralIssue {
  verb: string;
  field: string;
  severity: "error" | "warning";
  message: string;
}

export interface QualityIssue {
  verb: string;
  field: string;
  severity: "error" | "warning";
  message: string;
}

export interface CoverageReport {
  totalVerbs: number;
  verbsWithSentences: number;
  verbsWithoutSentences: number;
  verbsNeedingSentences: string[];
  tenseCoverage: Record<string, number>;
  cefrDistribution: Record<string, { withSentences: number; total: number }>;
  sentencesPerVerbDistribution: Record<number, number>;
}

export interface ValidationReport {
  structural: {
    issues: StructuralIssue[];
    errorCount: number;
    warningCount: number;
  };
  quality: {
    issues: QualityIssue[];
    errorCount: number;
    warningCount: number;
  };
  coverage: CoverageReport;
  summary: {
    totalIssues: number;
    totalErrors: number;
    totalWarnings: number;
    verbsWithIssues: number;
    verbsClean: number;
  };
}

const REQUIRED_TENSES = [
  "presente",
  "preteritoPerfeito",
  "preteritoImperfeito",
  "futuroDoPresente",
  "futuroDoPreterito",
  "presenteDoSubjuntivo",
  "preteritoImperfeitoDoSubjuntivo",
  "futuroDoSubjuntivo",
  "imperativo",
];

const SUBJECT_PRONOUNS = [
  "Eu ",
  "Tu ",
  "Você ",
  "Ele ",
  "Ela ",
  "Nós ",
  "Vocês ",
  "Eles ",
  "Elas ",
];

const COMMON_ENGLISH_WORDS = [
  "the",
  "and",
  "is",
  "are",
  "was",
  "were",
  "have",
  "has",
  "had",
  "will",
  "would",
  "can",
  "could",
  "should",
  "today",
  "tomorrow",
  "yesterday",
  "very",
  "much",
  "many",
  "some",
  "any",
  "all",
];

// ============================================================================
// STRUCTURAL VALIDATION
// ============================================================================

export function validateStructure(verb: IntermediateVerb): StructuralIssue[] {
  const issues: StructuralIssue[] = [];

  if (!verb.sentenceTemplates) {
    issues.push({
      verb: verb.infinitive,
      field: "sentenceTemplates",
      severity: "error",
      message: "Missing sentenceTemplates object",
    });
    return issues;
  }

  // Check each required tense
  for (const tense of REQUIRED_TENSES) {
    const template = verb.sentenceTemplates[tense];
    const field = `sentenceTemplates.${tense}`;

    // Check if tense exists
    if (!template) {
      issues.push({
        verb: verb.infinitive,
        field,
        severity: "error",
        message: `Missing sentence template for ${tense}`,
      });
      continue;
    }

    // Check for blank placeholder
    const blankCount = (template.match(/____/g) || []).length;

    if (blankCount === 0) {
      issues.push({
        verb: verb.infinitive,
        field,
        severity: "error",
        message: "Template must contain exactly one blank placeholder (____)",
      });
    } else if (blankCount > 1) {
      issues.push({
        verb: verb.infinitive,
        field,
        severity: "error",
        message: `Template contains ${blankCount} blanks, must have exactly one`,
      });
    }

    // Check for explicit subject pronouns (linguistically aware)
    // Only flag if the pronoun is the subject of the BLANK verb, not other verbs
    for (const pronoun of SUBJECT_PRONOUNS) {
      if (template.includes(pronoun)) {
        // Check if pronoun is the subject of the blank verb
        // Heuristic: pronoun should be within 3 words before blank, with no conjunctions/punctuation breaking the link
        const blankIndex = template.indexOf("____");
        const pronounIndex = template.indexOf(pronoun);

        if (blankIndex === -1 || pronounIndex === -1) continue;

        // Only check pronouns that appear BEFORE the blank
        if (pronounIndex < blankIndex) {
          // Get text between pronoun and blank
          const between = template.substring(pronounIndex + pronoun.length, blankIndex).trim();

          // Breaking elements: conjunctions, relative pronouns, punctuation
          const breakingElements = [
            "que",
            "quando",
            "se",
            "como",
            "onde",
            "porque",
            ",",
            ":",
            ";",
            ".",
            "!",
            "?",
          ];
          const hasBreaker = breakingElements.some((elem) => between.includes(elem));

          // Count words between (excluding the pronoun itself)
          const wordsBetween = between.split(/\s+/).filter((w) => w.length > 0).length;

          // Flag as error if:
          // 1. No breaking elements between pronoun and blank AND
          // 2. Distance is small (0-2 words, allowing for adverbs like "sempre")
          if (!hasBreaker && wordsBetween <= 2) {
            issues.push({
              verb: verb.infinitive,
              field,
              severity: "error",
              message: `Template contains explicit subject pronoun "${pronoun.trim()}" before the blank - templates must work with all grammatical persons`,
            });
            break; // Only report once per template
          }
        }
      }
    }

    // Check that referenced tense exists in conjugations
    if (!verb.conjugations[tense]) {
      issues.push({
        verb: verb.infinitive,
        field,
        severity: "warning",
        message: `Sentence template exists but conjugation for ${tense} is missing`,
      });
    }
  }

  return issues;
}

// ============================================================================
// QUALITY VALIDATION
// ============================================================================

export function validateQuality(verb: IntermediateVerb): QualityIssue[] {
  const issues: QualityIssue[] = [];

  if (!verb.sentenceTemplates) {
    return issues;
  }

  for (const tense of REQUIRED_TENSES) {
    const template = verb.sentenceTemplates[tense];
    if (!template) continue;

    const field = `sentenceTemplates.${tense}`;

    // Count words (excluding the blank)
    const words = template.replace(/____/g, "").trim().split(/\s+/);
    const wordCount = words.filter((w) => w.length > 0).length + 1; // +1 for the verb that will fill blank

    // Check sentence length (ideal: 7-15 words)
    if (wordCount < 7) {
      issues.push({
        verb: verb.infinitive,
        field,
        severity: "warning",
        message: `Sentence is too short (${wordCount} words). Ideal: 7-15 words`,
      });
    } else if (wordCount > 15) {
      issues.push({
        verb: verb.infinitive,
        field,
        severity: "warning",
        message: `Sentence is too long (${wordCount} words). Ideal: 7-15 words`,
      });
    }

    // Check for English words
    const lowerTemplate = template.toLowerCase();
    const foundEnglishWords = COMMON_ENGLISH_WORDS.filter((word) =>
      lowerTemplate.includes(` ${word} `),
    );

    if (foundEnglishWords.length > 0) {
      issues.push({
        verb: verb.infinitive,
        field,
        severity: "error",
        message: `Contains English words: ${foundEnglishWords.join(", ")}`,
      });
    }

    // Check for proper Portuguese punctuation
    if (!/[.!?]$/.test(template.trim())) {
      issues.push({
        verb: verb.infinitive,
        field,
        severity: "warning",
        message: "Sentence should end with proper punctuation (. ! ?)",
      });
    }

    // Check for blank at end (unusual pattern)
    if (template.trim().endsWith("____")) {
      issues.push({
        verb: verb.infinitive,
        field,
        severity: "warning",
        message: "Blank at end of sentence is unusual - consider restructuring",
      });
    }

    // Check CEFR level vocabulary consistency (heuristic)
    if (verb.cefrLevel === "A1" || verb.cefrLevel === "A2") {
      // Check for overly complex words in A1/A2 sentences
      const complexWords = ["consequentemente", "entretanto", "ademais", "outrossim", "destarte"];
      for (const complexWord of complexWords) {
        if (lowerTemplate.includes(complexWord)) {
          issues.push({
            verb: verb.infinitive,
            field,
            severity: "warning",
            message: `Word "${complexWord}" may be too advanced for CEFR level ${verb.cefrLevel}`,
          });
        }
      }
    }
  }

  return issues;
}

// ============================================================================
// COVERAGE VALIDATION
// ============================================================================

export function validateCoverage(verbs: IntermediateVerb[]): CoverageReport {
  const report: CoverageReport = {
    totalVerbs: verbs.length,
    verbsWithSentences: 0,
    verbsWithoutSentences: 0,
    verbsNeedingSentences: [],
    tenseCoverage: {},
    cefrDistribution: {},
    sentencesPerVerbDistribution: {},
  };

  // Collect all tenses that exist in the data (discover dynamically)
  const allTensesInData = new Set<string>();
  for (const verb of verbs) {
    if (verb.sentenceTemplates) {
      for (const tense of Object.keys(verb.sentenceTemplates)) {
        allTensesInData.add(tense);
      }
    }
  }

  // Initialize tense coverage for all discovered tenses
  for (const tense of allTensesInData) {
    report.tenseCoverage[tense] = 0;
  }

  // Analyze each verb
  for (const verb of verbs) {
    const cefrLevel = verb.cefrLevel || "unknown";

    // Initialize CEFR distribution
    if (!report.cefrDistribution[cefrLevel]) {
      report.cefrDistribution[cefrLevel] = { withSentences: 0, total: 0 };
    }
    report.cefrDistribution[cefrLevel].total++;

    // Check if verb has sentence templates
    if (!verb.sentenceTemplates || Object.keys(verb.sentenceTemplates).length === 0) {
      report.verbsWithoutSentences++;
      report.verbsNeedingSentences.push(verb.infinitive);
    } else {
      report.verbsWithSentences++;
      report.cefrDistribution[cefrLevel].withSentences++;

      // Count sentences per verb
      const sentenceCount = Object.keys(verb.sentenceTemplates).length;
      report.sentencesPerVerbDistribution[sentenceCount] =
        (report.sentencesPerVerbDistribution[sentenceCount] || 0) + 1;

      // Track tense coverage for ALL tenses present
      for (const tense of Object.keys(verb.sentenceTemplates)) {
        if (report.tenseCoverage[tense] !== undefined) {
          report.tenseCoverage[tense]++;
        }
      }
    }
  }

  return report;
}

// ============================================================================
// MAIN VALIDATION FUNCTION
// ============================================================================

export function validateSentences(verbs: IntermediateVerb[]): ValidationReport {
  const structuralIssues: StructuralIssue[] = [];
  const qualityIssues: QualityIssue[] = [];

  // Validate each verb
  for (const verb of verbs) {
    structuralIssues.push(...validateStructure(verb));
    qualityIssues.push(...validateQuality(verb));
  }

  // Generate coverage report
  const coverage = validateCoverage(verbs);

  // QUALITY ANALYSIS
  console.log("\n=== Quality Analysis ===\n");

  // Convert IntermediateVerb[] to SentenceData[]
  const sentenceDataList: SentenceData[] = [];
  for (const verb of verbs) {
    if (!verb.sentenceTemplates) continue;

    for (const [tenseId, template] of Object.entries(verb.sentenceTemplates)) {
      if (typeof template === "string") {
        sentenceDataList.push({
          lemma: verb.infinitive,
          tenseId,
          template,
          blanks: [],
        });
      }
    }
  }

  const uniqueLemmas = new Set(sentenceDataList.map((s) => s.lemma));
  const uniqueTenses = new Set(sentenceDataList.map((s) => s.tenseId));

  console.log("Running length analysis...");
  const lengthAnalysis = analyzeLengths(sentenceDataList);

  console.log("Running trigger analysis...");
  const SUBJUNCTIVE_TENSES = [
    "presente-do-subjuntivo",
    "imperfeito-do-subjuntivo",
    "futuro-do-subjuntivo",
  ];
  const triggerAnalysis: Record<string, AnalysisTriggerAnalysis> = {};
  for (const tenseId of SUBJUNCTIVE_TENSES) {
    triggerAnalysis[tenseId] = analyzeTriggers(sentenceDataList, tenseId);
  }

  console.log("Running verb placement analysis...");
  const verbPlacementAnalysis: Record<string, VerbPlacementAnalysis> = {};
  for (const tenseId of SUBJUNCTIVE_TENSES) {
    verbPlacementAnalysis[tenseId] = analyzeVerbPlacement(sentenceDataList, tenseId);
  }

  // Generate recommendations
  const recommendations: Recommendation[] = [];

  // High priority: Too-short sentences (< 7 words)
  for (const sentence of lengthAnalysis.tooShort) {
    recommendations.push({
      type: "replace",
      reason: "too-short",
      target: sentence,
      details: `Sentence has fewer than 7 words. Consider replacing with a longer sentence.`,
      priority: "high",
    });
  }

  // Medium priority: Trigger saturation (> 30% in a tense)
  for (const [tenseId, analysis] of Object.entries(triggerAnalysis)) {
    for (const [trigger, data] of Object.entries(analysis.triggerDistribution)) {
      if (data.percentage > 30) {
        const sentence = data.sentences[0];
        recommendations.push({
          type: "add",
          reason: "trigger-saturation",
          target: sentence,
          details: `Trigger "${trigger}" appears in ${data.percentage}% of ${tenseId} sentences (${data.count}/${analysis.totalSentences}). Consider adding sentences with other triggers.`,
          priority: "medium",
        });
      }
    }
  }

  const qualityReport: AnalysisQualityReport = {
    metadata: {
      generatedAt: new Date().toISOString(),
      totalSentences: sentenceDataList.length,
      totalLemmas: uniqueLemmas.size,
      totalTenses: uniqueTenses.size,
    },
    lengthAnalysis,
    triggerAnalysis,
    verbPlacementAnalysis,
    recommendations,
  };

  // Write quality reports
  const analysisDir = "../Data/analysis";
  const docsAnalysisDir = "../docs/analysis";

  mkdirSync(analysisDir, { recursive: true });
  mkdirSync(docsAnalysisDir, { recursive: true });

  const qualityJsonPath = `${analysisDir}/quality-report.json`;
  const qualityMdPath = `${docsAnalysisDir}/quality-summary.md`;

  console.log("Writing quality reports...");
  writeJSON(qualityJsonPath, qualityReport);
  console.log(`✓ Wrote ${qualityJsonPath}`);

  const markdownContent = generateMarkdownSummary(qualityReport);
  writeFileSync(qualityMdPath, markdownContent, "utf-8");
  console.log(`✓ Wrote ${qualityMdPath}`);

  // Print quality summary
  console.log("\n--- Quality Summary ---");
  console.log(`Too-short sentences: ${lengthAnalysis.tooShort.length}`);
  console.log(
    `High priority recommendations: ${recommendations.filter((r) => r.priority === "high").length}`,
  );
  console.log(
    `Medium priority recommendations: ${recommendations.filter((r) => r.priority === "medium").length}`,
  );
  console.log(
    `Low priority recommendations: ${recommendations.filter((r) => r.priority === "low").length}`,
  );

  // Count issues by severity
  const structuralErrors = structuralIssues.filter((i) => i.severity === "error").length;
  const structuralWarnings = structuralIssues.filter((i) => i.severity === "warning").length;
  const qualityErrors = qualityIssues.filter((i) => i.severity === "error").length;
  const qualityWarnings = qualityIssues.filter((i) => i.severity === "warning").length;

  // Count unique verbs with issues
  const verbsWithIssues = new Set([
    ...structuralIssues.map((i) => i.verb),
    ...qualityIssues.map((i) => i.verb),
  ]).size;

  return {
    structural: {
      issues: structuralIssues,
      errorCount: structuralErrors,
      warningCount: structuralWarnings,
    },
    quality: {
      issues: qualityIssues,
      errorCount: qualityErrors,
      warningCount: qualityWarnings,
    },
    coverage,
    summary: {
      totalIssues: structuralIssues.length + qualityIssues.length,
      totalErrors: structuralErrors + qualityErrors,
      totalWarnings: structuralWarnings + qualityWarnings,
      verbsWithIssues,
      verbsClean: verbs.length - verbsWithIssues,
    },
  };
}

// ============================================================================
// REPORT FORMATTING
// ============================================================================

function formatReport(report: ValidationReport): string {
  let output = "";

  output += "╔═══════════════════════════════════════════════════════════════╗\n";
  output += "║          SENTENCE VALIDATION REPORT                           ║\n";
  output += "╚═══════════════════════════════════════════════════════════════╝\n\n";

  // Summary
  output += "📊 SUMMARY\n";
  output += "─────────────────────────────────────────────────────────────\n";
  output += `  Total Verbs:           ${report.coverage.totalVerbs}\n`;
  output += `  Verbs with Sentences:  ${report.coverage.verbsWithSentences}\n`;
  output += `  Verbs without:         ${report.coverage.verbsWithoutSentences}\n`;
  output += `  Clean Verbs:           ${report.summary.verbsClean}\n`;
  output += `  Verbs with Issues:     ${report.summary.verbsWithIssues}\n`;
  output += `  \n`;
  output += `  Total Issues:          ${report.summary.totalIssues}\n`;
  output += `    Errors:              ${report.summary.totalErrors}\n`;
  output += `    Warnings:            ${report.summary.totalWarnings}\n`;
  output += "\n";

  // Structural Issues
  if (report.structural.issues.length > 0) {
    output += "🏗️  STRUCTURAL ISSUES\n";
    output += "─────────────────────────────────────────────────────────────\n";
    output += `  Errors:   ${report.structural.errorCount}\n`;
    output += `  Warnings: ${report.structural.warningCount}\n\n`;

    const errorIssues = report.structural.issues.filter((i) => i.severity === "error");
    const warningIssues = report.structural.issues.filter((i) => i.severity === "warning");

    if (errorIssues.length > 0) {
      output += "  ERRORS:\n";
      for (const issue of errorIssues.slice(0, 10)) {
        output += `    ❌ ${issue.verb} [${issue.field}]\n`;
        output += `       ${issue.message}\n`;
      }
      if (errorIssues.length > 10) {
        output += `    ... and ${errorIssues.length - 10} more errors\n`;
      }
      output += "\n";
    }

    if (warningIssues.length > 0) {
      output += "  WARNINGS:\n";
      for (const issue of warningIssues.slice(0, 5)) {
        output += `    ⚠️  ${issue.verb} [${issue.field}]\n`;
        output += `       ${issue.message}\n`;
      }
      if (warningIssues.length > 5) {
        output += `    ... and ${warningIssues.length - 5} more warnings\n`;
      }
      output += "\n";
    }
  }

  // Quality Issues
  if (report.quality.issues.length > 0) {
    output += "✨ QUALITY ISSUES\n";
    output += "─────────────────────────────────────────────────────────────\n";
    output += `  Errors:   ${report.quality.errorCount}\n`;
    output += `  Warnings: ${report.quality.warningCount}\n\n`;

    const errorIssues = report.quality.issues.filter((i) => i.severity === "error");
    const warningIssues = report.quality.issues.filter((i) => i.severity === "warning");

    if (errorIssues.length > 0) {
      output += "  ERRORS:\n";
      for (const issue of errorIssues.slice(0, 10)) {
        output += `    ❌ ${issue.verb} [${issue.field}]\n`;
        output += `       ${issue.message}\n`;
      }
      if (errorIssues.length > 10) {
        output += `    ... and ${errorIssues.length - 10} more errors\n`;
      }
      output += "\n";
    }

    if (warningIssues.length > 0) {
      output += "  WARNINGS:\n";
      for (const issue of warningIssues.slice(0, 5)) {
        output += `    ⚠️  ${issue.verb} [${issue.field}]\n`;
        output += `       ${issue.message}\n`;
      }
      if (warningIssues.length > 5) {
        output += `    ... and ${warningIssues.length - 5} more warnings\n`;
      }
      output += "\n";
    }
  }

  // Coverage Report
  output += "📈 COVERAGE ANALYSIS\n";
  output += "─────────────────────────────────────────────────────────────\n";
  output += "\n  TENSE COVERAGE:\n";

  // Group tenses by category for better readability
  const simpleTenses = REQUIRED_TENSES;
  const allTenses = Object.keys(report.coverage.tenseCoverage).sort();
  const compoundTenses = allTenses.filter((t) => !simpleTenses.includes(t));

  // Show simple tenses first
  output += "    Simple Tenses:\n";
  for (const tense of simpleTenses) {
    if (report.coverage.tenseCoverage[tense] !== undefined) {
      const count = report.coverage.tenseCoverage[tense];
      const percentage =
        report.coverage.verbsWithSentences > 0
          ? ((count / report.coverage.verbsWithSentences) * 100).toFixed(1)
          : "0.0";
      output += `      ${tense.padEnd(37)} ${count.toString().padStart(4)} (${percentage}%)\n`;
    }
  }

  // Show compound/continuous tenses if they exist
  if (compoundTenses.length > 0) {
    output += "\n    Compound & Continuous Tenses:\n";
    for (const tense of compoundTenses) {
      const count = report.coverage.tenseCoverage[tense];
      const percentage =
        report.coverage.verbsWithSentences > 0
          ? ((count / report.coverage.verbsWithSentences) * 100).toFixed(1)
          : "0.0";
      output += `      ${tense.padEnd(37)} ${count.toString().padStart(4)} (${percentage}%)\n`;
    }
  }

  output += "\n  CEFR LEVEL DISTRIBUTION:\n";
  for (const [level, data] of Object.entries(report.coverage.cefrDistribution)) {
    const percentage =
      data.total > 0 ? ((data.withSentences / data.total) * 100).toFixed(1) : "0.0";
    output += `    ${level.toUpperCase().padEnd(10)} ${data.withSentences.toString().padStart(3)}/${data.total.toString().padStart(3)} with sentences (${percentage}%)\n`;
  }

  output += "\n  SENTENCES PER VERB:\n";
  const sortedDistribution = Object.entries(report.coverage.sentencesPerVerbDistribution).sort(
    ([a], [b]) => Number(a) - Number(b),
  );
  for (const [count, verbs] of sortedDistribution) {
    output += `    ${count} tenses: ${verbs} verbs\n`;
  }

  if (report.coverage.verbsNeedingSentences.length > 0) {
    output += "\n  VERBS WITHOUT SENTENCES:\n";
    const toShow = report.coverage.verbsNeedingSentences.slice(0, 10);
    output += `    ${toShow.join(", ")}\n`;
    if (report.coverage.verbsNeedingSentences.length > 10) {
      output += `    ... and ${report.coverage.verbsNeedingSentences.length - 10} more\n`;
    }
  }

  output += "\n";
  output += "═══════════════════════════════════════════════════════════════\n";

  return output;
}

// ============================================================================
// CLI RUNNER
// ============================================================================

if (import.meta.url === `file://${process.argv[1]}`) {
  console.log("🔍 Validating sentence templates...\n");

  const dataPath = process.argv[2] || "../Data/intermediate/intermediate-verbs-complete.json";

  try {
    const data = readJSON<{ verbs: IntermediateVerb[] }>(dataPath);
    const report = validateSentences(data.verbs);

    console.log(formatReport(report));

    // Exit with error code if there are errors
    if (report.summary.totalErrors > 0) {
      console.log("❌ Validation failed with errors\n");
      process.exit(1);
    } else if (report.summary.totalWarnings > 0) {
      console.log("⚠️  Validation passed with warnings\n");
      process.exit(0);
    } else {
      console.log("✅ All validations passed!\n");
      process.exit(0);
    }
  } catch (error) {
    console.error("❌ Error:", error instanceof Error ? error.message : String(error));
    process.exit(1);
  }
}
