/**
 * markdown-reporter.ts
 *
 * Generates human-readable markdown summaries from quality reports.
 * Provides formatted sections for length analysis, trigger distribution,
 * verb placement, and recommendations.
 */

import type { QualityReport, SentenceRef } from "./sentence-analyzer.ts";

/**
 * Generates a formatted markdown summary from a quality report.
 * Creates sections for metadata, length analysis, trigger analysis,
 * verb placement, and recommendations.
 *
 * @param report - The quality report to format
 * @returns Formatted markdown string
 */
export function generateMarkdownSummary(report: QualityReport): string {
  const sections: string[] = [];

  // Header
  sections.push("# Sentence Quality Analysis Report");
  sections.push("");
  sections.push(`Generated: ${new Date(report.metadata.generatedAt).toLocaleString()}`);
  sections.push("");

  // Metadata section
  sections.push("## Dataset Overview");
  sections.push("");
  sections.push(`- **Total Sentences:** ${report.metadata.totalSentences}`);
  sections.push(`- **Total Lemmas:** ${report.metadata.totalLemmas}`);
  sections.push(`- **Total Tenses:** ${report.metadata.totalTenses}`);
  sections.push("");

  // Length Analysis section
  sections.push("## Length Analysis");
  sections.push("");
  sections.push(`**Too-Short Sentences (< 7 words):** ${report.lengthAnalysis.tooShort.length}`);
  sections.push("");

  if (report.lengthAnalysis.tooShort.length > 0) {
    sections.push("### Examples of Too-Short Sentences");
    sections.push("");
    // Show first 10 examples
    const exampleCount = Math.min(10, report.lengthAnalysis.tooShort.length);
    for (let i = 0; i < exampleCount; i++) {
      const sentence = report.lengthAnalysis.tooShort[i];
      const wordCount = sentence.template.trim().split(/\s+/).length;
      sections.push(`${i + 1}. **${sentence.lemma}** (${sentence.tenseId})`);
      sections.push(`   - "${sentence.template}"`);
      sections.push(`   - Word count: ${wordCount}`);
      sections.push(`   - ID: ${sentence.sentenceId}`);
      sections.push("");
    }

    if (report.lengthAnalysis.tooShort.length > 10) {
      sections.push(`_... and ${report.lengthAnalysis.tooShort.length - 10} more_`);
      sections.push("");
    }
  }

  // Word count distribution
  sections.push("### Word Count Distribution");
  sections.push("");
  const sortedLengths = Object.entries(report.lengthAnalysis.distribution)
    .map(([length, count]) => ({ length: Number(length), count }))
    .sort((a, b) => a.length - b.length);

  sections.push("| Word Count | Sentence Count |");
  sections.push("|------------|----------------|");
  for (const { length, count } of sortedLengths) {
    sections.push(`| ${length} | ${count} |`);
  }
  sections.push("");

  // Average by tense
  sections.push("### Average Length by Tense");
  sections.push("");
  sections.push("| Tense | Average Words |");
  sections.push("|-------|---------------|");
  const sortedTenses = Object.entries(report.lengthAnalysis.averageByTense).sort(
    (a, b) => b[1] - a[1],
  );
  for (const [tenseId, average] of sortedTenses) {
    sections.push(`| ${tenseId} | ${average} |`);
  }
  sections.push("");

  // Trigger Analysis section
  sections.push("## Trigger Word Analysis");
  sections.push("");
  sections.push("Analysis of subjunctive trigger word distribution.");
  sections.push("");

  for (const [tenseId, analysis] of Object.entries(report.triggerAnalysis)) {
    sections.push(`### ${tenseId}`);
    sections.push("");
    sections.push(`**Total Sentences:** ${analysis.totalSentences}`);
    sections.push("");

    const sortedTriggers = Object.entries(analysis.triggerDistribution)
      .map(([trigger, data]) => ({ trigger, ...data }))
      .sort((a, b) => b.percentage - a.percentage);

    if (sortedTriggers.length > 0) {
      sections.push("| Trigger | Count | Percentage | Status |");
      sections.push("|---------|-------|------------|--------|");

      for (const { trigger, count, percentage } of sortedTriggers) {
        // Mark saturated triggers (> 30%)
        const status = percentage > 30 ? "⚠️ SATURATED" : "✓";
        sections.push(`| "${trigger}" | ${count} | ${percentage}% | ${status} |`);
      }
      sections.push("");
    } else {
      sections.push("_No trigger words found in sentences._");
      sections.push("");
    }
  }

  // Verb Placement Analysis section
  sections.push("## Verb Placement Analysis");
  sections.push("");
  sections.push(
    "Distribution of verb position in sentences (early: position ≤3, late: position >3).",
  );
  sections.push("");

  for (const [tenseId, analysis] of Object.entries(report.verbPlacementAnalysis)) {
    sections.push(`### ${tenseId}`);
    sections.push("");
    sections.push("| Placement | Count | Percentage |");
    sections.push("|-----------|-------|------------|");
    sections.push(`| Early (≤3) | ${analysis.early.count} | ${analysis.early.percentage}% |`);
    sections.push(`| Late (>3) | ${analysis.late.count} | ${analysis.late.percentage}% |`);
    sections.push("");

    // Position distribution
    const sortedPositions = Object.entries(analysis.distribution)
      .map(([position, count]) => ({ position: Number(position), count }))
      .sort((a, b) => a.position - b.position);

    if (sortedPositions.length > 0) {
      sections.push("**Position Distribution:**");
      sections.push("");
      sections.push("| Position | Count |");
      sections.push("|----------|-------|");
      for (const { position, count } of sortedPositions) {
        sections.push(`| ${position} | ${count} |`);
      }
      sections.push("");
    }
  }

  // Recommendations section
  sections.push("## Recommendations");
  sections.push("");

  const highPriority = report.recommendations.filter((r) => r.priority === "high");
  const mediumPriority = report.recommendations.filter((r) => r.priority === "medium");
  const lowPriority = report.recommendations.filter((r) => r.priority === "low");

  sections.push("### Summary");
  sections.push("");
  sections.push(`- **High Priority:** ${highPriority.length}`);
  sections.push(`- **Medium Priority:** ${mediumPriority.length}`);
  sections.push(`- **Low Priority:** ${lowPriority.length}`);
  sections.push(`- **Total:** ${report.recommendations.length}`);
  sections.push("");

  // High priority recommendations
  if (highPriority.length > 0) {
    sections.push("### High Priority");
    sections.push("");
    for (const rec of highPriority) {
      sections.push(`#### ${rec.reason} - ${rec.target.lemma}`);
      sections.push("");
      sections.push(`**Action:** ${rec.type}`);
      sections.push(`**Tense:** ${rec.target.tenseId}`);
      sections.push(`**Sentence ID:** ${rec.target.sentenceId}`);
      sections.push("");
      sections.push(`> "${rec.target.template}"`);
      sections.push("");
      sections.push(`**Details:** ${rec.details}`);
      sections.push("");
    }
  }

  // Medium priority recommendations
  if (mediumPriority.length > 0) {
    sections.push("### Medium Priority");
    sections.push("");
    for (const rec of mediumPriority) {
      sections.push(`#### ${rec.reason} - ${rec.target.lemma}`);
      sections.push("");
      sections.push(`**Action:** ${rec.type}`);
      sections.push(`**Tense:** ${rec.target.tenseId}`);
      sections.push(`**Sentence ID:** ${rec.target.sentenceId}`);
      sections.push("");
      sections.push(`> "${rec.target.template}"`);
      sections.push("");
      sections.push(`**Details:** ${rec.details}`);
      sections.push("");
    }
  }

  // Low priority recommendations (summarize only if many)
  if (lowPriority.length > 0) {
    sections.push("### Low Priority");
    sections.push("");
    sections.push(`${lowPriority.length} low priority recommendations.`);
    sections.push("");
  }

  return sections.join("\n");
}
