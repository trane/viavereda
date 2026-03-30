export interface BlankMetadata {
  verbPosition: number; // 1-indexed position
  wordCount: number; // Total words in sentence
  triggerWord: string | null; // Detected trigger (quando, se, etc.)
  clausePosition: "dependent" | "main" | "unknown";
}

export interface BlankReplacementResult {
  template: string;
  metadata: BlankMetadata;
}

export class ValidationError extends Error {
  constructor(message: string) {
    super(message);
    this.name = "ValidationError";
  }
}

// Subjunctive trigger words (multi-word triggers first for greedy matching)
const TRIGGER_WORDS = [
  "assim que",
  "logo que",
  "depois que", // Temporal multi-word
  "mesmo que",
  "ainda que", // Concessive multi-word
  "para que",
  "a fim de que", // Purpose multi-word
  "antes que",
  "até que",
  "sem que", // Other multi-word
  "tomara que", // Optative multi-word
  "embora", // Concessive single
  "caso", // Conditional single
  "quando",
  "se", // Conditional/temporal single
  "talvez",
  "oxalá",
  "quem dera", // Optative single
];

/**
 * Detect subjunctive trigger word in sentence
 * Returns the trigger word found, or null if none present
 */
export function detectTriggerWord(sentence: string): string | null {
  const lowerSentence = sentence.toLowerCase();

  // Check multi-word triggers first (greedy matching)
  for (const trigger of TRIGGER_WORDS) {
    // Match trigger as whole word(s) with word boundaries
    const pattern = new RegExp(`\\b${trigger}\\b`, "i");
    if (pattern.test(lowerSentence)) {
      return trigger;
    }
  }

  return null;
}

/**
 * Analyze whether the verb is in dependent or main clause
 * based on trigger word position and verb position
 */
export function analyzeClausePlacement(
  sentence: string,
  verbIndex: number,
  triggerWord: string | null,
): "dependent" | "main" | "unknown" {
  if (!triggerWord) {
    return "unknown";
  }

  const lowerSentence = sentence.toLowerCase();
  const triggerPattern = new RegExp(`\\b${triggerWord}\\b`, "i");
  const triggerMatch = lowerSentence.match(triggerPattern);

  if (!triggerMatch || triggerMatch.index === undefined) {
    return "unknown";
  }

  const triggerIndex = triggerMatch.index;

  // Find the character position of the verb
  const words = sentence.split(/\s+/);
  let charPosition = 0;

  for (let i = 0; i < verbIndex; i++) {
    charPosition += words[i].length + 1; // +1 for space
  }

  // If verb comes after trigger (and they're in different clauses separated by comma)
  // Check for comma between trigger and verb
  const textBetween = sentence.substring(triggerIndex, charPosition);
  const hasCommaAfterTrigger = textBetween.includes(",");

  // If trigger comes before verb and verb is after comma, verb is in main clause
  if (triggerIndex < charPosition && hasCommaAfterTrigger) {
    return "main";
  }

  // If trigger comes before verb and no comma, verb is in dependent clause
  if (triggerIndex < charPosition && !hasCommaAfterTrigger) {
    return "dependent";
  }

  // If trigger comes after verb, verb is in main clause
  if (triggerIndex > charPosition) {
    return "main";
  }

  return "dependent";
}

/**
 * Validate verb placement and sentence quality
 * Throws ValidationError if sentence does not meet quality standards
 */
export function validateVerbPlacement(
  template: string,
  metadata: BlankMetadata,
  config?: {
    minWordCount?: number;
    requireDependentClause?: boolean;
    verbPlacement?: { early: number; late: number };
  },
): void {
  // Default configuration
  const minWordCount = config?.minWordCount ?? 7;
  const requireDependentClause = config?.requireDependentClause ?? false;
  const verbPlacement = config?.verbPlacement;

  // Rule 1: Universal minimum length check
  if (metadata.wordCount < minWordCount) {
    throw new ValidationError(
      `Sentence too short: ${metadata.wordCount} words (minimum: ${minWordCount})`,
    );
  }

  // Rule 2: Clause placement validation
  if (requireDependentClause && metadata.clausePosition !== "dependent") {
    throw new ValidationError(
      `Verb must be in dependent clause, found in: ${metadata.clausePosition}`,
    );
  }

  // Rule 3: Position distribution validation (optional)
  if (verbPlacement) {
    const position = metadata.verbPosition;
    const totalWords = metadata.wordCount;
    const positionPercent = (position / totalWords) * 100;

    // If position is too early (below early threshold), randomly reject to enforce distribution
    if (positionPercent < verbPlacement.early) {
      // Randomly reject 50% of early placements to encourage diversity
      if (Math.random() < 0.5) {
        throw new ValidationError(
          `Verb position too early: ${position}/${totalWords} (${positionPercent.toFixed(0)}%)`,
        );
      }
    }

    // If position is between early and late, always accept
    // If position is late (above late threshold), always accept
  }
}

/**
 * Extract verb from sentence and replace with blank
 * Returns template with blank and metadata about the replacement
 */
export function extractAndReplaceVerb(
  sentence: string,
  targetForm: string,
  context?: {
    triggerWord?: string;
  },
): BlankReplacementResult {
  const debug = process.env.DEBUG_BLANK_REPLACEMENT === "true";

  if (debug) {
    console.log("\n--- Blank Replacement Debug ---");
    console.log(`Input: ${sentence}`);
    console.log(`Target: ${targetForm}`);
    console.log(`Context:`, context);
  }

  const words = sentence.split(/\s+/);
  const lowerTarget = targetForm.toLowerCase();

  // Check if target is a compound form (multiple words)
  const targetWords = targetForm.split(/\s+/);
  const isCompound = targetWords.length > 1;

  // Find the target verb (case-insensitive, punctuation-tolerant)
  let verbIndex = -1;
  let originalWord = "";
  let compoundLength = 1; // Number of words in the matched form

  if (isCompound) {
    // Search for consecutive word sequence matching compound form
    for (let i = 0; i <= words.length - targetWords.length; i++) {
      let match = true;

      // Check if all consecutive words match
      for (let j = 0; j < targetWords.length; j++) {
        const word = words[i + j];
        let cleanWord = word.replace(/[.,;:!?¿¡—…]/g, "");

        // Only apply clitic stripping to the last word of compound
        if (j === targetWords.length - 1) {
          cleanWord = cleanWord.replace(/-(me|te|se|o|a|lhe|nos|vos|os|as|lhes)$/i, "");
          cleanWord = cleanWord.replace(
            /-(me|te|se|o|a|lhe|nos|vos|os|as|lhes)-(ei|ás|á|emos|eis|ão|ia|ias|íamos|íeis|iam)$/i,
            "$2",
          );
        }

        if (cleanWord.toLowerCase() !== targetWords[j].toLowerCase()) {
          match = false;
          break;
        }
      }

      if (match) {
        verbIndex = i;
        originalWord = words[i + targetWords.length - 1]; // Last word (for punctuation)
        compoundLength = targetWords.length;
        break;
      }
    }
  } else {
    // Single-word verb: use existing logic
    for (let i = 0; i < words.length; i++) {
      const word = words[i];
      // Strip punctuation for comparison
      let cleanWord = word.replace(/[.,;:!?¿¡—…]/g, "");

      // Strip clitic pronouns (enclitic and mesoclitic)
      // Common clitics: me, te, se, o, a, lhe, nos, vos, os, as, lhes
      // Examples: "Agradava-me", "Disse-lhe", "Vejo-te", "Dar-me-á"
      cleanWord = cleanWord.replace(/-(me|te|se|o|a|lhe|nos|vos|os|as|lhes)$/i, "");

      // Handle mesoclitic (middle insertion): "Dar-me-á" -> "Dará"
      // Pattern: verb-pronoun-ending (e.g., "fá-lo-ei" -> "farei")
      cleanWord = cleanWord.replace(
        /-(me|te|se|o|a|lhe|nos|vos|os|as|lhes)-(ei|ás|á|emos|eis|ão|ia|ias|íamos|íeis|iam)$/i,
        "$2",
      );

      if (cleanWord.toLowerCase() === lowerTarget) {
        verbIndex = i;
        originalWord = word;
        break;
      }
    }
  }

  // Throw error if verb not found
  if (verbIndex === -1) {
    if (debug) {
      console.log(`ERROR: Verb not found in sentence`);
      console.log(`Words:`, words);
      console.log("--- End Debug ---\n");
    }
    throw new ValidationError(
      `Target verb form "${targetForm}" not found in sentence: "${sentence}"`,
    );
  }

  if (debug) {
    console.log(`Found verb at index: ${verbIndex}`);
    console.log(`Compound form: ${isCompound ? `yes (${compoundLength} words)` : "no"}`);
    console.log(
      `Original word(s): ${isCompound ? words.slice(verbIndex, verbIndex + compoundLength).join(" ") : originalWord}`,
    );
    console.log(`Words:`, words);
  }

  // Extract punctuation from original word (last word of compound)
  const punctuationMatch = originalWord.match(/[.,;:!?¿¡—…]+$/);
  const punctuation = punctuationMatch ? punctuationMatch[0] : "";

  // Replace verb with blank (preserve punctuation)
  const templateWords = [...words];

  if (isCompound) {
    // Replace first word of compound with blank, remove subsequent words
    templateWords[verbIndex] = `____${punctuation}`;
    templateWords.splice(verbIndex + 1, compoundLength - 1);
  } else {
    // Single word replacement
    templateWords[verbIndex] = `____${punctuation}`;
  }

  const template = templateWords.join(" ");

  // Detect trigger word (from context or from sentence)
  const detectedTrigger = detectTriggerWord(sentence);
  const triggerWord = context?.triggerWord ?? detectedTrigger;

  if (debug) {
    console.log(`Detected trigger: ${detectedTrigger}`);
    console.log(`Final trigger word: ${triggerWord}`);
  }

  // Analyze clause placement
  let clausePosition = analyzeClausePlacement(sentence, verbIndex, triggerWord);

  if (debug) {
    console.log(`Initial clause position: ${clausePosition}`);
  }

  // Special case: if trigger word was provided via context (not detected in sentence)
  // and clause position is 'unknown', assume it's a dependent clause
  // (context trigger implies subjunctive mood which is typically dependent)
  if (context?.triggerWord && !detectedTrigger && clausePosition === "unknown") {
    clausePosition = "dependent";
    if (debug) {
      console.log(`Adjusted clause position to: ${clausePosition} (context trigger)`);
    }
  }

  // Build metadata
  // Only include trigger word in metadata if the verb is in dependent clause
  // (main clause verbs don't get the trigger word in their metadata)
  const metadata: BlankMetadata = {
    verbPosition: verbIndex + 1, // 1-indexed
    wordCount: templateWords.length, // Use template word count (accounts for compound form reduction)
    triggerWord: clausePosition === "dependent" ? triggerWord : null,
    clausePosition,
  };

  if (debug) {
    console.log(`Output: ${template}`);
    console.log(`Metadata:`, metadata);
    console.log("--- End Debug ---\n");
  }

  return {
    template,
    metadata,
  };
}
