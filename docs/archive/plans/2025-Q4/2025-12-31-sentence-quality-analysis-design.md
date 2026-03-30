# Sentence Quality Analysis System

**Date:** 2025-12-31  
**Status:** Approved Design  
**Dependencies:** None (can run on current data)  
**Estimated Time:** 3-4 hours

## Problem Statement

We suspect sentence quality issues but lack concrete data:

1. **No visibility** into how many sentences are too short
2. **No metrics** on trigger word distribution (is "quando" really overused?)
3. **No verb placement stats** (are complex tenses placing verbs too early?)
4. **No regência coverage analysis** (which verbs lack preposition demonstrations?)
5. **No baseline** to measure improvements against

**Example unknowns:**
- How many Futuro do Subjuntivo sentences use "quando"?
- What percentage of sentences have verb in position 1-3 vs 4+?
- Which verbs in the top 50 have zero regência demonstrations?

## Goals

Build analysis tools that:
1. **Scan** all existing sentences
2. **Identify** quality issues (too short, monotonous, missing coverage)
3. **Generate** actionable reports (JSON + markdown)
4. **Provide** baseline metrics for measuring improvements
5. **Recommend** specific fixes (replace vs add)

## Solution Architecture

### Analysis Pipeline

```
┌─────────────────────┐
│ Sentence Files      │ → Data/source/sentences/*.json
└──────────┬──────────┘
           │
           ▼
┌─────────────────────┐
│ Analyzer Engine     │ → Extract: triggers, lengths, positions
│ (sentence-analyzer) │    Count: distributions, coverage gaps
└──────────┬──────────┘
           │
           ▼
┌─────────────────────┐
│ Report Generator    │ → JSON: Data/analysis/quality-report.json
│ (analyze-sentences) │    Markdown: docs/analysis/quality-summary.md
└─────────────────────┘
```

### Analysis Dimensions

**1. Length Analysis**
- Count sentences by word count
- Flag sentences < 7 words
- Calculate average length per tense

**2. Trigger Word Analysis (Subjunctive tenses)**
- Extract trigger words (quando, se, caso, etc.)
- Calculate frequency distribution
- Compare against ideal quotas

**3. Verb Placement Analysis**
- Find `____` position in each sentence
- Calculate early (1-3) vs late (4+) percentages
- Break down by tense complexity

**4. Regência Coverage Analysis**
- Check which verbs have regência arrays
- Find sentences demonstrating each preposition
- Identify coverage gaps

## Data Structures

### Quality Report JSON

```typescript
interface QualityReport {
  metadata: {
    generatedAt: string;
    totalSentences: number;
    totalLemmas: number;
    totalTenses: number;
  };
  
  lengthAnalysis: {
    tooShort: SentenceRef[];  // < 7 words
    distribution: {
      [wordCount: string]: number;  // "5": 12, "6": 8, etc.
    };
    averageByTense: {
      [tenseId: string]: number;
    };
  };
  
  triggerAnalysis: {
    [tenseId: string]: {
      totalSentences: number;
      triggerDistribution: {
        [trigger: string]: {
          count: number;
          percentage: number;
          sentences: SentenceRef[];
        };
      };
      missingTriggers: string[];  // Expected but not found
    };
  };
  
  verbPlacementAnalysis: {
    [tenseId: string]: {
      early: {  // positions 1-3
        count: number;
        percentage: number;
      };
      late: {  // positions 4+
        count: number;
        percentage: number;
      };
      distribution: {
        [position: string]: number;  // "1": 45, "2": 67, etc.
      };
    };
  };
  
  regenciaAnalysis: {
    verbsWithRegencia: number;
    totalRegenciaPatterns: number;
    coverage: {
      [lemma: string]: {
        prepositions: string[];
        sentencesPerPreposition: {
          [prep: string]: {
            count: number;
            sentences: SentenceRef[];
          };
        };
        missingPrepositions: string[];  // In regencia but no sentences
      };
    };
  };
  
  recommendations: Recommendation[];
}

interface SentenceRef {
  lemma: string;
  tenseId: string;
  template: string;
  sentenceId: string;
}

interface Recommendation {
  type: 'replace' | 'add';
  reason: 'too-short' | 'trigger-saturation' | 'placement-imbalance' | 'regencia-gap';
  target: SentenceRef;
  details: string;
  priority: 'high' | 'medium' | 'low';
}
```

### Example Report Output

```json
{
  "metadata": {
    "generatedAt": "2025-12-31T14:00:00Z",
    "totalSentences": 1247,
    "totalLemmas": 150,
    "totalTenses": 18
  },
  "lengthAnalysis": {
    "tooShort": [
      {
        "lemma": "voltar",
        "tenseId": "futuro-do-subjuntivo",
        "template": "Ligarei quando ____ para casa.",
        "sentenceId": "voltar-futuro-do-subjuntivo-001"
      }
    ],
    "distribution": {
      "5": 3,
      "6": 9,
      "7": 45,
      "8": 123,
      "9": 187
    },
    "averageByTense": {
      "presente": 8.2,
      "futuro-do-subjuntivo": 9.4,
      "preterito-imperfeito": 7.8
    }
  },
  "triggerAnalysis": {
    "futuro-do-subjuntivo": {
      "totalSentences": 234,
      "triggerDistribution": {
        "quando": {
          "count": 122,
          "percentage": 52.1,
          "sentences": [...]
        },
        "se": {
          "count": 42,
          "percentage": 17.9,
          "sentences": [...]
        },
        "caso": {
          "count": 19,
          "percentage": 8.1,
          "sentences": [...]
        }
      },
      "missingTriggers": ["assim que", "logo que"]
    }
  },
  "recommendations": [
    {
      "type": "replace",
      "reason": "too-short",
      "target": {
        "lemma": "voltar",
        "tenseId": "futuro-do-subjuntivo",
        "template": "Ligarei quando ____ para casa.",
        "sentenceId": "voltar-futuro-do-subjuntivo-001"
      },
      "details": "5 words (minimum 7)",
      "priority": "high"
    },
    {
      "type": "add",
      "reason": "trigger-saturation",
      "target": {
        "lemma": "fazer",
        "tenseId": "futuro-do-subjuntivo",
        "template": "Avise quando ____ o trabalho.",
        "sentenceId": "fazer-futuro-do-subjuntivo-003"
      },
      "details": "'quando' at 52.1% (target: 25%)",
      "priority": "medium"
    }
  ]
}
```

## Implementation Details

### Core Analyzer Library (`lib/sentence-analyzer.ts`)

```typescript
interface AnalyzerContext {
  sentences: SentenceData[];
  lemmas: Map<string, LemmaData>;
  regenciaData?: Record<string, { prepositions: string[] }>;
}

/**
 * Extract trigger word from sentence template
 */
function extractTriggerWord(template: string): string | null {
  const triggers = [
    'quando', 'se', 'caso', 'assim que', 'logo que',
    'embora', 'mesmo que', 'ainda que',
    'para que', 'a fim de que',
    'antes que', 'até que', 'sem que',
    'tomara que', 'talvez', 'oxalá'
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
 * Find verb position (blank position)
 */
function findVerbPosition(template: string): number {
  const words = template.split(/\s+/);
  const blankIndex = words.findIndex(w => w.includes('____'));
  return blankIndex === -1 ? -1 : blankIndex + 1;  // 1-indexed
}

/**
 * Check if verb is in dependent clause after trigger
 */
function isVerbInDependentClause(
  template: string, 
  triggerWord: string | null
): boolean {
  if (!triggerWord) return false;
  
  const triggerIndex = template.toLowerCase().indexOf(triggerWord);
  const blankIndex = template.indexOf('____');
  
  // Verb must appear after trigger
  return blankIndex > triggerIndex;
}

/**
 * Analyze length distribution
 */
function analyzeLengths(sentences: SentenceData[]): LengthAnalysis {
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
    
    // Flag too short
    if (wordCount < 7) {
      tooShort.push({
        lemma: sentence.lemma,
        tenseId: sentence.tenseId,
        template: sentence.template,
        sentenceId: sentence.id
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

/**
 * Analyze trigger word usage per tense
 */
function analyzeTriggers(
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
      sentenceId: sentence.id
    });
  }
  
  // Calculate percentages
  const total = tenseSentences.length;
  for (const data of Object.values(triggerDistribution)) {
    data.percentage = Math.round((data.count / total) * 1000) / 10;  // 1 decimal
  }
  
  // Check for missing expected triggers
  const expectedTriggers = getExpectedTriggersForTense(tenseId);
  const foundTriggers = new Set(Object.keys(triggerDistribution));
  const missingTriggers = expectedTriggers.filter(t => !foundTriggers.has(t));
  
  return {
    totalSentences: total,
    triggerDistribution,
    missingTriggers
  };
}

/**
 * Analyze verb placement
 */
function analyzeVerbPlacement(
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

/**
 * Analyze regência coverage
 */
function analyzeRegenciaCoverage(
  sentences: SentenceData[],
  regenciaData: Record<string, { prepositions: string[] }>
): RegenciaAnalysis {
  const coverage: Record<string, {
    prepositions: string[];
    sentencesPerPreposition: Record<string, {
      count: number;
      sentences: SentenceRef[];
    }>;
    missingPrepositions: string[];
  }> = {};
  
  for (const [lemma, data] of Object.entries(regenciaData)) {
    const lemmaSentences = sentences.filter(s => s.lemma === lemma);
    
    const sentencesPerPreposition: Record<string, {
      count: number;
      sentences: SentenceRef[];
    }> = {};
    
    // Initialize all prepositions
    for (const prep of data.prepositions) {
      sentencesPerPreposition[prep] = { count: 0, sentences: [] };
    }
    
    // Check each sentence for preposition usage
    for (const sentence of lemmaSentences) {
      const prepsInSentence = detectPrepositionsInSentence(
        sentence.template, 
        data.prepositions
      );
      
      for (const prep of prepsInSentence) {
        sentencesPerPreposition[prep].count++;
        sentencesPerPreposition[prep].sentences.push({
          lemma: sentence.lemma,
          tenseId: sentence.tenseId,
          template: sentence.template,
          sentenceId: sentence.id
        });
      }
    }
    
    // Find missing prepositions (in regencia but no sentences)
    const missingPrepositions = data.prepositions.filter(
      prep => sentencesPerPreposition[prep].count === 0
    );
    
    coverage[lemma] = {
      prepositions: data.prepositions,
      sentencesPerPreposition,
      missingPrepositions
    };
  }
  
  return {
    verbsWithRegencia: Object.keys(regenciaData).length,
    totalRegenciaPatterns: Object.values(regenciaData)
      .reduce((sum, d) => sum + d.prepositions.length, 0),
    coverage
  };
}

/**
 * Detect which prepositions appear in sentence
 */
function detectPrepositionsInSentence(
  template: string,
  validPrepositions: string[]
): string[] {
  const found: string[] = [];
  const lowerTemplate = template.toLowerCase();
  
  // Check for direct object marker
  if (validPrepositions.includes('—')) {
    // Look for blank followed immediately by object (no preposition)
    if (/____\s+(?:o|a|os|as|um|uma|uns|umas|alguém|algo)\b/i.test(template)) {
      found.push('—');
    }
  }
  
  // Check for each preposition
  for (const prep of validPrepositions) {
    if (prep === '—') continue;  // Already handled
    
    // Look for "blank + preposition"
    const pattern = new RegExp(`____\\s+${prep}\\b`, 'i');
    if (pattern.test(template)) {
      found.push(prep);
    }
  }
  
  return found;
}
```

### Main Analysis Script (`analyze-sentences.ts`)

```typescript
/**
 * Load all sentences and perform comprehensive analysis
 */
async function analyzeAllSentences(): Promise<void> {
  console.log('Loading sentences...');
  const sentences = await loadAllSentences();
  
  console.log('Loading lemmas...');
  const lemmas = await loadAllLemmas();
  
  console.log('Loading regência data...');
  const regenciaData = await loadRegenciaProduction();
  
  console.log(`Analyzing ${sentences.length} sentences...`);
  
  // Build report
  const report: QualityReport = {
    metadata: {
      generatedAt: new Date().toISOString(),
      totalSentences: sentences.length,
      totalLemmas: lemmas.size,
      totalTenses: new Set(sentences.map(s => s.tenseId)).size
    },
    lengthAnalysis: analyzeLengths(sentences),
    triggerAnalysis: {},
    verbPlacementAnalysis: {},
    regenciaAnalysis: analyzeRegenciaCoverage(sentences, regenciaData),
    recommendations: []
  };
  
  // Analyze each tense
  const tenses = [...new Set(sentences.map(s => s.tenseId))];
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
  
  // Generate markdown summary
  const markdownPath = 'docs/analysis/quality-summary.md';
  await writeMarkdownSummary(report, markdownPath);
  console.log(`✓ Wrote ${markdownPath}`);
  
  // Print summary to console
  printSummary(report);
}

/**
 * Generate actionable recommendations
 */
function generateRecommendations(report: QualityReport): Recommendation[] {
  const recommendations: Recommendation[] = [];
  
  // 1. Too short → replace
  for (const sentence of report.lengthAnalysis.tooShort) {
    recommendations.push({
      type: 'replace',
      reason: 'too-short',
      target: sentence,
      details: `${sentence.template.split(/\s+/).length} words (minimum 7)`,
      priority: 'high'
    });
  }
  
  // 2. Trigger saturation → add variety
  for (const [tenseId, analysis] of Object.entries(report.triggerAnalysis)) {
    for (const [trigger, data] of Object.entries(analysis.triggerDistribution)) {
      if (data.percentage > 30) {  // Arbitrary threshold
        // Pick one sentence as example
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
  
  // 3. Regência gaps → add demonstrations
  for (const [lemma, coverage] of Object.entries(report.regenciaAnalysis.coverage)) {
    if (coverage.missingPrepositions.length > 0) {
      recommendations.push({
        type: 'add',
        reason: 'regencia-gap',
        target: {
          lemma,
          tenseId: 'any',  // Can add in any tense
          template: '',
          sentenceId: ''
        },
        details: `Missing demos for: ${coverage.missingPrepositions.join(', ')}`,
        priority: 'medium'
      });
    }
  }
  
  return recommendations;
}

/**
 * Print summary to console
 */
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
  
  console.log('TRIGGER WORD ISSUES:');
  for (const [tenseId, analysis] of Object.entries(report.triggerAnalysis)) {
    const topTrigger = Object.entries(analysis.triggerDistribution)
      .sort((a, b) => b[1].percentage - a[1].percentage)[0];
    
    if (topTrigger && topTrigger[1].percentage > 30) {
      console.log(`  ${tenseId}: "${topTrigger[0]}" at ${topTrigger[1].percentage}%`);
    }
  }
  console.log('');
  
  console.log('REGÊNCIA COVERAGE:');
  const totalGaps = Object.values(report.regenciaAnalysis.coverage)
    .reduce((sum, c) => sum + c.missingPrepositions.length, 0);
  console.log(`  Total gaps: ${totalGaps} preposition patterns`);
  console.log('');
  
  console.log(`Total recommendations: ${report.recommendations.length}`);
  console.log('  High priority: ' + 
    report.recommendations.filter(r => r.priority === 'high').length);
  console.log('  Medium priority: ' + 
    report.recommendations.filter(r => r.priority === 'medium').length);
  console.log('');
  console.log('See docs/analysis/quality-summary.md for full report');
}
```

## Implementation Plan

### Phase 1: Core Analyzer (2 hours)

**Tasks:**
- Create `lib/sentence-analyzer.ts`
- Implement analysis functions
- Write unit tests for each analyzer
- Test on sample data

**Deliverable:** Reusable analyzer library

### Phase 2: Main Script (1 hour)

**Tasks:**
- Create `analyze-sentences.ts`
- Integrate all analyzers
- Generate JSON report
- Test full pipeline

**Deliverable:** Working analysis script

### Phase 3: Reporting (1 hour)

**Tasks:**
- Generate markdown summary
- Add console output
- Format recommendations
- Test readability

**Deliverable:** Human-readable reports

## Success Metrics

**Coverage:**
- Analyze 100% of existing sentences
- Report on all tenses
- Check all verbs with regência data

**Accuracy:**
- Trigger word detection: 100% accuracy on manual spot-check
- Verb position: Correct for all sentences
- Regência detection: Catches all preposition patterns

**Usefulness:**
- Recommendations are actionable
- Reports are easy to understand
- Identifies real quality issues

## Future Enhancements

1. **Trend analysis** - Compare reports over time to track improvements
2. **CEFR analysis** - Check vocabulary level distribution
3. **Grammatical pattern analysis** - Detect overused sentence structures
4. **Difficulty scoring** - Rate sentences by complexity
5. **Export formats** - CSV, Excel for further analysis

## Notes

**Why build this before regeneration?**
- Understand the current state
- Set improvement targets
- Measure success objectively
- Prioritize which tenses to fix first

**What to do with the report?**
- Use as input to decide what to regenerate
- Share with stakeholders to justify work
- Track before/after metrics
- Guide manual curation efforts
