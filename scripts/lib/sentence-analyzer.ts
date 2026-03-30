export interface SentenceData {
  id?: string;
  lemma: string;
  tenseId: string;
  template: string;
  blanks: any[];
}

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
  triggerDistribution: Record<
    string,
    {
      count: number;
      percentage: number;
      sentences: SentenceRef[];
    }
  >;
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
  type: "replace" | "add";
  reason: "too-short" | "trigger-saturation" | "placement-imbalance";
  target: SentenceRef;
  details: string;
  priority: "high" | "medium" | "low";
}

/**
 * List of subjunctive trigger words/phrases.
 * Multi-word triggers are listed first for correct matching precedence.
 */
const TRIGGER_WORDS = [
  // Multi-word triggers (must be checked first)
  "assim que",
  "logo que",
  "depois que",
  "mesmo que",
  "ainda que",
  "para que",
  "a fim de que",
  "antes que",
  "até que",
  "sem que",
  "tomara que",
  // Single-word triggers
  "embora",
  "caso",
  "quando",
  "se",
  "talvez",
  "oxalá",
  "quem dera",
];

/**
 * Extracts the trigger word/phrase from a sentence template.
 * Returns the trigger word if found, null otherwise.
 * Handles both single-word and multi-word triggers.
 *
 * @param template - The sentence template (e.g., "quando eu ___ o livro")
 * @returns The trigger word/phrase or null if not found
 */
export function extractTriggerWord(template: string): string | null {
  const normalized = template.toLowerCase().trim();

  for (const trigger of TRIGGER_WORDS) {
    // Create a regex that matches the trigger as a whole word/phrase
    // Use word boundaries for single words, or space/punctuation for multi-word
    const pattern = new RegExp(`(?:^|\\s|,)${trigger.replace(/\s+/g, "\\s+")}(?:\\s|,|$)`, "i");

    if (pattern.test(normalized)) {
      return trigger;
    }
  }

  return null;
}

/**
 * Finds the position of the verb (blank placeholder) in a sentence template.
 * Returns 1-indexed position (1 for first word, 2 for second, etc.).
 * Returns -1 if no blank is found.
 *
 * @param template - The sentence template (e.g., "quando eu ___ o livro")
 * @returns 1-indexed position of the blank, or -1 if not found
 */
export function findVerbPosition(template: string): number {
  // Split by whitespace, filtering out empty strings
  const words = template
    .trim()
    .split(/\s+/)
    .filter((w) => w.length > 0);

  // Find the index of the blank
  const blankIndex = words.findIndex((word) => word.includes("___"));

  // Return -1 if not found, otherwise return 1-indexed position
  return blankIndex === -1 ? -1 : blankIndex + 1;
}

/**
 * Analyzes sentence lengths and generates statistics.
 * Identifies too-short sentences, calculates word count distribution,
 * and computes average length by tense.
 *
 * @param sentences - Array of sentence data to analyze
 * @returns Length analysis with too-short sentences, distribution, and averages by tense
 */
export function analyzeLengths(sentences: SentenceData[]): LengthAnalysis {
  const tooShort: SentenceRef[] = [];
  const distribution: Record<number, number> = {};
  const tenseWordCounts: Record<string, number[]> = {};

  // Process each sentence
  for (const sentence of sentences) {
    // Count words by splitting on whitespace
    const wordCount = sentence.template
      .trim()
      .split(/\s+/)
      .filter((w) => w.length > 0).length;

    // Identify too-short sentences (< 7 words)
    if (wordCount < 7) {
      tooShort.push({
        lemma: sentence.lemma,
        tenseId: sentence.tenseId,
        template: sentence.template,
        sentenceId: sentence.id || "",
      });
    }

    // Build distribution map
    distribution[wordCount] = (distribution[wordCount] || 0) + 1;

    // Collect word counts by tense for averaging
    if (!tenseWordCounts[sentence.tenseId]) {
      tenseWordCounts[sentence.tenseId] = [];
    }
    tenseWordCounts[sentence.tenseId].push(wordCount);
  }

  // Calculate average word count per tense (rounded to 1 decimal)
  const averageByTense: Record<string, number> = {};
  for (const [tenseId, counts] of Object.entries(tenseWordCounts)) {
    const sum = counts.reduce((acc, count) => acc + count, 0);
    const average = sum / counts.length;
    averageByTense[tenseId] = Math.round(average * 10) / 10;
  }

  return {
    tooShort,
    distribution,
    averageByTense,
  };
}

/**
 * Analyzes trigger word distribution for a specific tense.
 * Counts how often each trigger word appears, calculates percentages,
 * and tracks which sentences use each trigger.
 *
 * @param sentences - Array of sentence data to analyze
 * @param tenseId - The tense ID to filter by
 * @returns Trigger analysis with distribution, percentages, and sentence references
 */
export function analyzeTriggers(sentences: SentenceData[], tenseId: string): TriggerAnalysis {
  // Filter sentences by tenseId
  const filteredSentences = sentences.filter((s) => s.tenseId === tenseId);

  const triggerDistribution: Record<
    string,
    {
      count: number;
      percentage: number;
      sentences: SentenceRef[];
    }
  > = {};

  // Process each sentence
  for (const sentence of filteredSentences) {
    // Extract trigger word from template
    const trigger = extractTriggerWord(sentence.template);

    if (trigger) {
      // Initialize trigger entry if it doesn't exist
      if (!triggerDistribution[trigger]) {
        triggerDistribution[trigger] = {
          count: 0,
          percentage: 0,
          sentences: [],
        };
      }

      // Increment count
      triggerDistribution[trigger].count++;

      // Add sentence reference
      triggerDistribution[trigger].sentences.push({
        lemma: sentence.lemma,
        tenseId: sentence.tenseId,
        template: sentence.template,
        sentenceId: sentence.id || "",
      });
    }
  }

  // Calculate percentages (rounded to 1 decimal place)
  const totalSentences = filteredSentences.length;
  for (const trigger in triggerDistribution) {
    const count = triggerDistribution[trigger].count;
    triggerDistribution[trigger].percentage = Math.round((count / totalSentences) * 1000) / 10;
  }

  return {
    totalSentences,
    triggerDistribution,
    missingTriggers: [], // TODO: Implement missing trigger detection
  };
}

/**
 * Analyzes verb placement patterns for a specific tense.
 * Categorizes sentences as having early (position <= 3) or late (position > 3) verb placement.
 * Builds a distribution map showing how often verbs appear at each position.
 *
 * @param sentences - Array of sentence data to analyze
 * @param tenseId - The tense ID to filter by
 * @returns Verb placement analysis with early/late counts, percentages, and position distribution
 */
export function analyzeVerbPlacement(
  sentences: SentenceData[],
  tenseId: string,
): VerbPlacementAnalysis {
  // Filter sentences by tenseId
  const filteredSentences = sentences.filter((s) => s.tenseId === tenseId);

  let earlyCount = 0;
  let lateCount = 0;
  const distribution: Record<number, number> = {};

  // Process each sentence
  for (const sentence of filteredSentences) {
    // Find verb position (1-indexed)
    const position = findVerbPosition(sentence.template);

    // Skip sentences without blanks (position -1)
    if (position === -1) {
      continue;
    }

    // Categorize as early (position <= 3) or late (position > 3)
    if (position <= 3) {
      earlyCount++;
    } else {
      lateCount++;
    }

    // Build position distribution
    distribution[position] = (distribution[position] || 0) + 1;
  }

  // Calculate total valid sentences (excluding those without blanks)
  const totalSentences = earlyCount + lateCount;

  // Calculate percentages (rounded to 1 decimal place)
  const earlyPercentage =
    totalSentences > 0 ? Math.round((earlyCount / totalSentences) * 1000) / 10 : 0;
  const latePercentage =
    totalSentences > 0 ? Math.round((lateCount / totalSentences) * 1000) / 10 : 0;

  return {
    early: {
      count: earlyCount,
      percentage: earlyPercentage,
    },
    late: {
      count: lateCount,
      percentage: latePercentage,
    },
    distribution,
  };
}
