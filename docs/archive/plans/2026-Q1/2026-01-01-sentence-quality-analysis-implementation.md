# Sentence Quality Analysis Implementation Plan

> **For Claude:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan task-by-task.

**Goal:** Build analysis tools to scan existing sentences, identify quality issues (too short, monotonous triggers, placement imbalance), and generate actionable reports with baseline metrics.

**Architecture:** Analyzer library extracting metrics → Main script aggregating analysis → Report generator creating JSON + Markdown outputs

**Tech Stack:** TypeScript, Node.js 24.11.0, file-based sentence/lemma data, JSON reports, Markdown summaries

---

## Task 1: Create Analyzer Library Structure

**Files:**
- Create: `scripts/lib/sentence-analyzer.ts`

**Step 1: Write interface definitions**

```typescript
export interface SentenceRef {
  lemma: string;
  tenseId: string;
  template: string;
  sentenceId: string;
}

export interface LengthAnalysis {
  tooShort: SentenceRef[];
  distribution: Record<number, number>;
  averageByTense: Record<string, number>;
}

export interface TriggerAnalysis {
  totalSentences: number;
  triggerDistribution: Record<string, {
    count: number;
    percentage: number;
    sentences: SentenceRef[];
  }>;
  missingTriggers: string[];
}

export interface VerbPlacementAnalysis {
  early: {
    count: number;
    percentage: number;
  };
  late: {
    count: number;
    percentage: number;
  };
  distribution: Record<number, number>;
}

export interface QualityReport {
  metadata: {
    generatedAt: string;
    totalSentences: number;
    totalLemmas: number;
    totalTenses: number;
  };
  lengthAnalysis: LengthAnalysis;
  triggerAnalysis: Record<string, TriggerAnalysis>;
  verbPlacementAnalysis: Record<string, VerbPlacementAnalysis>;
  recommendations: Recommendation[];
}

export interface Recommendation {
  type: 'replace' | 'add';
  reason: 'too-short' | 'trigger-saturation' | 'placement-imbalance';
  target: SentenceRef;
  details: string;
  priority: 'high' | 'medium' | 'low';
}
```

**Step 2: Commit interface definitions**

```bash
git add scripts/lib/sentence-analyzer.ts
git commit -m "feat(analysis): add TypeScript interfaces for quality analysis"
```

---

## Task 2: Implement Trigger Word Extraction

**Files:**
- Modify: `scripts/lib/sentence-analyzer.ts`

**Step 1: Write failing test**

Create: `scripts/lib/sentence-analyzer.test.ts`

```typescript
import { describe, test, expect } from '@jest/globals';
import { extractTriggerWord, findVerbPosition } from './sentence-analyzer.js';

describe('extractTriggerWord', () => {
  test('extracts single-word trigger', () => {
    const template = 'Avise quando você ____ em casa.';
    expect(extractTriggerWord(template)).toBe('quando');
  });

  test('extracts multi-word trigger', () => {
    const template = 'Fale comigo assim que ____ o trabalho.';
    expect(extractTriggerWord(template)).toBe('assim que');
  });

  test('returns null when no trigger found', () => {
    const template = 'Eu ____ amanhã.';
    expect(extractTriggerWord(template)).toBeNull();
  });
});

describe('findVerbPosition', () => {
  test('finds blank position in sentence', () => {
    const template = 'Quando você ____ isso, me avise.';
    expect(findVerbPosition(template)).toBe(3);
  });

  test('returns -1 when no blank found', () => {
    const template = 'Sentence without blank.';
    expect(findVerbPosition(template)).toBe(-1);
  });
});
```

**Step 2: Run test to verify failure**

Run: `cd scripts && npm test -- sentence-analyzer.test.ts`
Expected: FAIL with "Cannot find module" or undefined function

**Step 3: Implement extraction functions**

Add to `scripts/lib/sentence-analyzer.ts`:

```typescript
/**
 * Extract trigger word from sentence template
 */
export function extractTriggerWord(template: string): string | null {
  const triggers = [
    'assim que', 'logo que', 'depois que',  // Multi-word first
    'mesmo que', 'ainda que', 'embora',
    'para que', 'a fim de que',
    'antes que', 'até que', 'sem que',
    'tomara que', 'caso',
    'quando', 'se', 'talvez', 'oxalá', 'quem dera'
  ];

  const lowerTemplate = template.toLowerCase();

  // Sort by length (longest first) to match multi-word triggers first
  const sortedTriggers = triggers.sort((a, b) => b.length - a.length);

  for (const trigger of sortedTriggers) {
    if (lowerTemplate.includes(trigger)) {
      return trigger;
    }
  }

  return null;
}

/**
 * Find verb position (blank position) - 1-indexed
 */
export function findVerbPosition(template: string): number {
  const words = template.split(/\s+/);
  const blankIndex = words.findIndex(w => w.includes('____'));
  return blankIndex === -1 ? -1 : blankIndex + 1;  // 1-indexed
}
```

**Step 4: Run test to verify pass**

Run: `cd scripts && npm test -- sentence-analyzer.test.ts`
Expected: All tests PASS

**Step 5: Commit extraction functions**

```bash
git add scripts/lib/sentence-analyzer.ts scripts/lib/sentence-analyzer.test.ts
git commit -m "feat(analysis): add trigger and verb position extraction"
```

---

## Task 3: Implement Length Analysis

**Files:**
- Modify: `scripts/lib/sentence-analyzer.ts`

**Step 1: Write failing test**

Add to `scripts/lib/sentence-analyzer.test.ts`:

```typescript
import { analyzeLengths } from './sentence-analyzer.js';

describe('analyzeLengths', () => {
  test('identifies too-short sentences', () => {
    const sentences = [
      {
        id: 'test-001',
        lemma: 'voltar',
        tenseId: 'futuro-subjuntivo',
        template: 'Quando você ____.',  // 3 words - too short
        blanks: []
      },
      {
        id: 'test-002',
        lemma: 'fazer',
        tenseId: 'presente',
        template: 'Eu ____ isso amanhã na cidade.',  // 6 words - too short
        blanks: []
      },
      {
        id: 'test-003',
        lemma: 'ir',
        tenseId: 'presente',
        template: 'Eu ____ para casa depois do trabalho hoje.',  // 8 words - OK
        blanks: []
      }
    ];

    const result = analyzeLengths(sentences);
    expect(result.tooShort).toHaveLength(2);
    expect(result.tooShort[0].sentenceId).toBe('test-001');
  });

  test('calculates distribution', () => {
    const sentences = [
      { template: 'A B C D E F G', tenseId: 'presente' },
      { template: 'A B C D E F G H', tenseId: 'presente' }
    ] as any;

    const result = analyzeLengths(sentences);
    expect(result.distribution[7]).toBe(1);
    expect(result.distribution[8]).toBe(1);
  });

  test('calculates average by tense', () => {
    const sentences = [
      { template: 'A B C D E F G', tenseId: 'presente' },
      { template: 'A B C D E F G H I', tenseId: 'presente' }
    ] as any;

    const result = analyzeLengths(sentences);
    expect(result.averageByTense['presente']).toBe(8.0); // (7+9)/2
  });
});
```

**Step 2: Run test to verify failure**

Run: `cd scripts && npm test -- sentence-analyzer.test.ts`
Expected: FAIL - function not found

**Step 3: Implement length analysis**

Add to `scripts/lib/sentence-analyzer.ts`:

```typescript
interface SentenceData {
  id?: string;
  lemma: string;
  tenseId: string;
  template: string;
  blanks: any[];
}

/**
 * Analyze length distribution
 */
export function analyzeLengths(sentences: SentenceData[]): LengthAnalysis {
  const tooShort: SentenceRef[] = [];
  const distribution: Record<number, number> = {};
  const byTense: Record<string, number[]> = {};

  for (const sentence of sentences) {
    const wordCount = sentence.template.split(/\s+/).length;

    // Count distribution
    distribution[wordCount] = (distribution[wordCount] || 0) + 1;

    // Track by tense for averages
    if (!byTense[sentence.tenseId]) {
      byTense[sentence.tenseId] = [];
    }
    byTense[sentence.tenseId].push(wordCount);

    // Flag too short (< 7 words)
    if (wordCount < 7) {
      tooShort.push({
        lemma: sentence.lemma,
        tenseId: sentence.tenseId,
        template: sentence.template,
        sentenceId: sentence.id || 'unknown'
      });
    }
  }

  // Calculate averages
  const averageByTense: Record<string, number> = {};
  for (const [tenseId, counts] of Object.entries(byTense)) {
    const avg = counts.reduce((a, b) => a + b, 0) / counts.length;
    averageByTense[tenseId] = Math.round(avg * 10) / 10;  // 1 decimal
  }

  return { tooShort, distribution, averageByTense };
}
```

**Step 4: Run test to verify pass**

Run: `cd scripts && npm test -- sentence-analyzer.test.ts`
Expected: All tests PASS

**Step 5: Commit length analysis**

```bash
git add scripts/lib/sentence-analyzer.ts scripts/lib/sentence-analyzer.test.ts
git commit -m "feat(analysis): implement sentence length analysis"
```

---

## Task 4: Implement Trigger Distribution Analysis

**Files:**
- Modify: `scripts/lib/sentence-analyzer.ts`

**Step 1: Write failing test**

Add to `scripts/lib/sentence-analyzer.test.ts`:

```typescript
import { analyzeTriggers } from './sentence-analyzer.js';

describe('analyzeTriggers', () => {
  test('counts trigger distribution', () => {
    const sentences = [
      { template: 'Quando você ____ isso.', tenseId: 'futuro-subj', lemma: 'fazer', id: '1' },
      { template: 'Se eu ____ amanhã.', tenseId: 'futuro-subj', lemma: 'ir', id: '2' },
      { template: 'Quando ela ____ aqui.', tenseId: 'futuro-subj', lemma: 'chegar', id: '3' }
    ] as any;

    const result = analyzeTriggers(sentences, 'futuro-subj');
    expect(result.totalSentences).toBe(3);
    expect(result.triggerDistribution['quando'].count).toBe(2);
    expect(result.triggerDistribution['se'].count).toBe(1);
  });

  test('calculates percentages', () => {
    const sentences = [
      { template: 'Quando ____.', tenseId: 'futuro-subj', lemma: 'fazer', id: '1' },
      { template: 'Quando ____.', tenseId: 'futuro-subj', lemma: 'ir', id: '2' },
      { template: 'Quando ____.', tenseId: 'futuro-subj', lemma: 'ir', id: '3' },
      { template: 'Quando ____.', tenseId: 'futuro-subj', lemma: 'ir', id: '4' }
    ] as any;

    const result = analyzeTriggers(sentences, 'futuro-subj');
    expect(result.triggerDistribution['quando'].percentage).toBe(100.0);
  });
});
```

**Step 2: Run test to verify failure**

Run: `cd scripts && npm test -- sentence-analyzer.test.ts`
Expected: FAIL

**Step 3: Implement trigger analysis**

Add to `scripts/lib/sentence-analyzer.ts`:

```typescript
/**
 * Analyze trigger word usage per tense
 */
export function analyzeTriggers(
  sentences: SentenceData[],
  tenseId: string
): TriggerAnalysis {
  const tenseSentences = sentences.filter(s => s.tenseId === tenseId);
  const triggerDistribution: Record<string, {
    count: number;
    percentage: number;
    sentences: SentenceRef[];
  }> = {};

  for (const sentence of tenseSentences) {
    const trigger = extractTriggerWord(sentence.template);
    if (!trigger) continue;

    if (!triggerDistribution[trigger]) {
      triggerDistribution[trigger] = {
        count: 0,
        percentage: 0,
        sentences: []
      };
    }

    triggerDistribution[trigger].count++;
    triggerDistribution[trigger].sentences.push({
      lemma: sentence.lemma,
      tenseId: sentence.tenseId,
      template: sentence.template,
      sentenceId: sentence.id || 'unknown'
    });
  }

  // Calculate percentages
  const total = tenseSentences.length;
  for (const data of Object.values(triggerDistribution)) {
    data.percentage = Math.round((data.count / total) * 1000) / 10;  // 1 decimal
  }

  return {
    totalSentences: total,
    triggerDistribution,
    missingTriggers: []  // TODO: implement expected trigger check
  };
}
```

**Step 4: Run test to verify pass**

Run: `cd scripts && npm test -- sentence-analyzer.test.ts`
Expected: All tests PASS

**Step 5: Commit trigger analysis**

```bash
git add scripts/lib/sentence-analyzer.ts scripts/lib/sentence-analyzer.test.ts
git commit -m "feat(analysis): implement trigger word distribution analysis"
```

---

## Task 5: Implement Verb Placement Analysis

**Files:**
- Modify: `scripts/lib/sentence-analyzer.ts`

**Step 1: Write failing test**

Add to `scripts/lib/sentence-analyzer.test.ts`:

```typescript
import { analyzeVerbPlacement } from './sentence-analyzer.js';

describe('analyzeVerbPlacement', () => {
  test('categorizes early vs late placement', () => {
    const sentences = [
      { template: '____ amanhã.', tenseId: 'presente', lemma: 'ir', id: '1' },  // position 1 - early
      { template: 'Quando você ____ isso.', tenseId: 'presente', lemma: 'fazer', id: '2' },  // position 3 - early
      { template: 'Vou ligar quando ____ em casa.', tenseId: 'presente', lemma: 'chegar', id: '3' }  // position 4 - late
    ] as any;

    const result = analyzeVerbPlacement(sentences, 'presente');
    expect(result.early.count).toBe(2);
    expect(result.late.count).toBe(1);
  });

  test('calculates percentages', () => {
    const sentences = [
      { template: '____ A B C.', tenseId: 'presente', lemma: 'ir', id: '1' },  // position 1
      { template: 'A ____ B C.', tenseId: 'presente', lemma: 'ir', id: '2' },  // position 2
      { template: 'A B C ____.', tenseId: 'presente', lemma: 'ir', id: '3' }   // position 4
    ] as any;

    const result = analyzeVerbPlacement(sentences, 'presente');
    expect(result.early.percentage).toBeCloseTo(66.7, 1);
    expect(result.late.percentage).toBeCloseTo(33.3, 1);
  });
});
```

**Step 2: Run test to verify failure**

Run: `cd scripts && npm test -- sentence-analyzer.test.ts`
Expected: FAIL

**Step 3: Implement placement analysis**

Add to `scripts/lib/sentence-analyzer.ts`:

```typescript
/**
 * Analyze verb placement (early vs late)
 */
export function analyzeVerbPlacement(
  sentences: SentenceData[],
  tenseId: string
): VerbPlacementAnalysis {
  const tenseSentences = sentences.filter(s => s.tenseId === tenseId);
  const distribution: Record<number, number> = {};
  let earlyCount = 0;
  let lateCount = 0;

  for (const sentence of tenseSentences) {
    const position = findVerbPosition(sentence.template);
    if (position === -1) continue;

    distribution[position] = (distribution[position] || 0) + 1;

    if (position <= 3) {
      earlyCount++;
    } else {
      lateCount++;
    }
  }

  const total = tenseSentences.length;

  return {
    early: {
      count: earlyCount,
      percentage: Math.round((earlyCount / total) * 1000) / 10
    },
    late: {
      count: lateCount,
      percentage: Math.round((lateCount / total) * 1000) / 10
    },
    distribution
  };
}
```

**Step 4: Run test to verify pass**

Run: `cd scripts && npm test -- sentence-analyzer.test.ts`
Expected: All tests PASS

**Step 5: Commit placement analysis**

```bash
git add scripts/lib/sentence-analyzer.ts scripts/lib/sentence-analyzer.test.ts
git commit -m "feat(analysis): implement verb placement analysis"
```

---

## Task 6: Create Main Analysis Script

**Files:**
- Create: `scripts/analyze-sentences.ts`

**Step 1: Write data loading stub**

```typescript
import { readFileSync, readdirSync } from 'fs';
import path from 'path';
import { analyzeLengths, analyzeTriggers, analyzeVerbPlacement, type QualityReport } from './lib/sentence-analyzer.js';

interface SentenceData {
  id?: string;
  lemma: string;
  tenseId: string;
  template: string;
  blanks: any[];
}

/**
 * Load all sentences from Data/source/sentences/
 */
function loadAllSentences(): SentenceData[] {
  const sentencesDir = 'Data/source/sentences';
  const allSentences: SentenceData[] = [];

  // TODO: Implement based on actual file structure
  // This is a placeholder - adjust based on your sentence file format

  return allSentences;
}

/**
 * Analyze all sentences and generate quality report
 */
async function analyzeAllSentences(): Promise<void> {
  console.log('Loading sentences...');
  const sentences = loadAllSentences();

  console.log(`Analyzing ${sentences.length} sentences...`);

  // Get unique tenses
  const tenses = [...new Set(sentences.map(s => s.tenseId))];

  // Build report
  const report: QualityReport = {
    metadata: {
      generatedAt: new Date().toISOString(),
      totalSentences: sentences.length,
      totalLemmas: new Set(sentences.map(s => s.lemma)).size,
      totalTenses: tenses.length
    },
    lengthAnalysis: analyzeLengths(sentences),
    triggerAnalysis: {},
    verbPlacementAnalysis: {},
    recommendations: []
  };

  // Analyze each tense
  for (const tenseId of tenses) {
    report.triggerAnalysis[tenseId] = analyzeTriggers(sentences, tenseId);
    report.verbPlacementAnalysis[tenseId] = analyzeVerbPlacement(sentences, tenseId);
  }

  // Generate recommendations
  report.recommendations = generateRecommendations(report);

  // Write JSON report
  const reportPath = 'Data/analysis/quality-report.json';
  await writeJSON(reportPath, report);
  console.log(`✓ Wrote ${reportPath}`);

  // Print summary
  printSummary(report);
}

function generateRecommendations(report: QualityReport): any[] {
  const recommendations: any[] = [];

  // Too-short sentences
  for (const sentence of report.lengthAnalysis.tooShort) {
    recommendations.push({
      type: 'replace',
      reason: 'too-short',
      target: sentence,
      details: `${sentence.template.split(/\s+/).length} words (minimum 7)`,
      priority: 'high'
    });
  }

  // Trigger saturation
  for (const [tenseId, analysis] of Object.entries(report.triggerAnalysis)) {
    for (const [trigger, data] of Object.entries(analysis.triggerDistribution)) {
      if (data.percentage > 30) {
        const exampleSentence = data.sentences[0];
        recommendations.push({
          type: 'add',
          reason: 'trigger-saturation',
          target: exampleSentence,
          details: `'${trigger}' at ${data.percentage}% in ${tenseId}`,
          priority: 'medium'
        });
      }
    }
  }

  return recommendations;
}

function printSummary(report: QualityReport): void {
  console.log('');
  console.log('='.repeat(60));
  console.log('SENTENCE QUALITY ANALYSIS SUMMARY');
  console.log('='.repeat(60));
  console.log('');
  console.log(`Total sentences: ${report.metadata.totalSentences}`);
  console.log(`Total lemmas: ${report.metadata.totalLemmas}`);
  console.log(`Total tenses: ${report.metadata.totalTenses}`);
  console.log('');
  console.log('LENGTH ISSUES:');
  console.log(`  Too short (< 7 words): ${report.lengthAnalysis.tooShort.length}`);
  console.log('');
  console.log(`Total recommendations: ${report.recommendations.length}`);
}

async function writeJSON(filePath: string, data: any): Promise<void> {
  const fs = await import('fs');
  const path = await import('path');
  const dir = path.dirname(filePath);
  fs.mkdirSync(dir, { recursive: true });
  fs.writeFileSync(filePath, JSON.stringify(data, null, 2), 'utf-8');
}

// CLI entry point
if (import.meta.url === `file://${process.argv[1]}`) {
  analyzeAllSentences();
}
```

**Step 2: Commit analysis script stub**

```bash
git add scripts/analyze-sentences.ts
git commit -m "feat(analysis): add main analysis script skeleton"
```

**Step 3: Implement loadAllSentences based on actual data structure**

Note: This step requires inspecting the actual sentence file structure. The implementation will vary based on whether sentences are stored as:
- Individual files per lemma/tense
- Aggregated JSON files
- Other formats

Run: `ls Data/source/sentences/ | head -10`
Expected: Shows actual file structure

Then update `loadAllSentences()` accordingly.

**Step 4: Test analysis script**

Run: `cd scripts && node analyze-sentences.ts`
Expected: Processes sentences and creates `Data/analysis/quality-report.json`

**Step 5: Commit working implementation**

```bash
git add scripts/analyze-sentences.ts
git commit -m "feat(analysis): implement full sentence quality analysis"
```

---

## Task 7: Create Markdown Report Generator

**Files:**
- Create: `scripts/lib/markdown-reporter.ts`

**Step 1: Write implementation**

```typescript
import type { QualityReport } from './sentence-analyzer.js';

/**
 * Generate markdown summary from quality report
 */
export function generateMarkdownSummary(report: QualityReport): string {
  const sections: string[] = [];

  // Header
  sections.push('# Sentence Quality Analysis Report');
  sections.push('');
  sections.push(`**Generated:** ${new Date(report.metadata.generatedAt).toLocaleString()}`);
  sections.push(`**Total Sentences:** ${report.metadata.totalSentences}`);
  sections.push(`**Total Lemmas:** ${report.metadata.totalLemmas}`);
  sections.push(`**Total Tenses:** ${report.metadata.totalTenses}`);
  sections.push('');

  // Length analysis
  sections.push('## Length Analysis');
  sections.push('');
  sections.push(`**Too Short (< 7 words):** ${report.lengthAnalysis.tooShort.length} sentences`);
  sections.push('');

  if (report.lengthAnalysis.tooShort.length > 0) {
    sections.push('### Examples:');
    report.lengthAnalysis.tooShort.slice(0, 5).forEach(s => {
      sections.push(`- ${s.template} (${s.lemma}, ${s.tenseId})`);
    });
    sections.push('');
  }

  // Trigger analysis
  sections.push('## Trigger Word Analysis');
  sections.push('');

  for (const [tenseId, analysis] of Object.entries(report.triggerAnalysis)) {
    const topTrigger = Object.entries(analysis.triggerDistribution)
      .sort((a, b) => b[1].percentage - a[1].percentage)[0];

    if (topTrigger && topTrigger[1].percentage > 30) {
      sections.push(`**${tenseId}:** "${topTrigger[0]}" at ${topTrigger[1].percentage}%`);
    }
  }
  sections.push('');

  // Recommendations
  sections.push('## Recommendations');
  sections.push('');
  sections.push(`**Total:** ${report.recommendations.length}`);
  sections.push(`- High priority: ${report.recommendations.filter(r => r.priority === 'high').length}`);
  sections.push(`- Medium priority: ${report.recommendations.filter(r => r.priority === 'medium').length}`);
  sections.push('');

  return sections.join('\n');
}
```

**Step 2: Integrate into main script**

Update `scripts/analyze-sentences.ts` to call markdown generator:

```typescript
import { generateMarkdownSummary } from './lib/markdown-reporter.js';

// In analyzeAllSentences(), after writing JSON:
const markdownPath = 'docs/analysis/quality-summary.md';
await writeFile(markdownPath, generateMarkdownSummary(report));
console.log(`✓ Wrote ${markdownPath}`);
```

**Step 3: Run to generate markdown**

Run: `cd scripts && node analyze-sentences.ts`
Expected: Creates both JSON and markdown reports

**Step 4: Verify markdown output**

Run: `cat docs/analysis/quality-summary.md`
Expected: Readable markdown summary

**Step 5: Commit markdown reporter**

```bash
git add scripts/lib/markdown-reporter.ts scripts/analyze-sentences.ts
git commit -m "feat(analysis): add markdown report generation"
```

---

## Task 8: Run Full Analysis and Review

**Files:**
- Create: `Data/analysis/quality-report.json`
- Create: `docs/analysis/quality-summary.md`

**Step 1: Run complete analysis**

Run: `cd scripts && node analyze-sentences.ts`
Expected: Success output with counts

**Step 2: Review JSON report**

Run: `cat Data/analysis/quality-report.json | jq '.metadata'`
Expected: Shows metadata with totals

**Step 3: Review recommendations**

Run: `cat Data/analysis/quality-report.json | jq '.recommendations | length'`
Expected: Number of recommendations

**Step 4: Read markdown summary**

Run: `cat docs/analysis/quality-summary.md`
Expected: Human-readable summary

**Step 5: Commit analysis outputs**

```bash
git add Data/analysis/ docs/analysis/
git commit -m "data(analysis): add initial quality analysis baseline report"
```

---

## Success Criteria

- [ ] Analysis processes 100% of existing sentences without errors
- [ ] JSON report contains all required sections (metadata, length, triggers, placement, recommendations)
- [ ] Markdown summary is readable and actionable
- [ ] Too-short sentences identified correctly (< 7 words)
- [ ] Trigger distribution calculated with percentages
- [ ] Verb placement categorized as early (1-3) vs late (4+)
- [ ] Recommendations prioritized by severity
- [ ] All code has passing tests
- [ ] All changes committed with descriptive messages

## Next Steps After Completion

1. Use quality report to prioritize which sentences to regenerate
2. Track before/after metrics when implementing improvements
3. Set target thresholds for trigger distribution (e.g., no trigger > 30%)
4. Identify verbs needing more sentence variety
