#!/usr/bin/env node
/**
 * spike-context-prompt.ts
 *
 * Spike to test improved prompt strategies for using CSV context hints.
 *
 * Problem: The LLM ignores translation/context hints from CSV and invents meanings.
 * Example: "povô" with hints "center / big man" + "basketball" becomes
 *          "big man / community leader" in "regional (northeastern Brazil)" context.
 *
 * Solution: Change prompt from "here's a hint, generate meanings" to
 *           "this word means X in context Y, generate examples for it".
 */

import { LLMClient, type LLMConfig } from "./lib/llm-client.ts";

// =============================================================================
// Test Cases from vocabulary.csv
// =============================================================================

interface TestCase {
  word: string;
  translation?: string;
  context?: string;
  example?: string;
  expectedTranslation: string;
  expectedContext: string;
}

const TEST_CASES: TestCase[] = [
  {
    word: "povô",
    translation: "center / big man",
    context: "basketball",
    expectedTranslation: "center",
    expectedContext: "basketball",
  },
  {
    word: "Titular",
    translation: "starter",
    context: "basketball",
    example: "Gui foi titular contra o Miami Heat",
    expectedTranslation: "starter",
    expectedContext: "basketball",
  },
  {
    word: "Garrafão",
    translation: "the paint",
    context: "basketball",
    expectedTranslation: "the paint",
    expectedContext: "basketball",
  },
  {
    word: "Roubadas",
    translation: "steals",
    context: "basketball",
    expectedTranslation: "steals",
    expectedContext: "basketball",
  },
];

// =============================================================================
// Prompt Strategies
// =============================================================================

interface PromptStrategy {
  name: string;
  description: string;
  buildPrompt: (testCase: TestCase) => { prompt: string; systemPrompt: string };
}

/**
 * CURRENT STRATEGY (Baseline)
 * This is how the prompt currently works - weak hint in parentheses
 */
const currentStrategy: PromptStrategy = {
  name: "current",
  description: "Current implementation - hint in parentheses, asks LLM to generate meanings",
  buildPrompt: (tc: TestCase) => {
    const hint = tc.translation || tc.context;
    const hintText = hint ? ` (${hint})` : "";

    const prompt = `Generate a vocabulary entry for "${tc.word}"${hintText}.

EXAMPLE OUTPUT (for "pula-pula"):
{
  "word": "o pula-pula",
  "pos": "noun",
  "gender": "masculine",
  "meanings": [
    {
      "translation": "trampoline",
      "context": "playground",
      "example": "As crianças adoram brincar no pula-pula da festa.",
      "cefr": "A2"
    }
  ]
}

FIELD VALUE CONSTRAINTS (must follow exactly):
- "pos" must be one of: noun, verb, adjective, adverb, preposition, conjunction, interjection, phrase, pronoun, article, numeral
- "gender" must be one of: masculine, feminine (only include for nouns)
- "cefr" must be one of: A1, A2, B1, B2, C1, C2

RULES:
- Generate 1-5 meanings, ordered by frequency (most common first)
- Focus on BRAZILIAN Portuguese usage (not European)
- A1/A2 for everyday meanings, B1+ for specialized
- Include article (o/a) in word field for nouns
- Examples must be natural Brazilian Portuguese

Now generate for "${tc.word}". Return ONLY valid JSON.`;

    const systemPrompt = `You are a Brazilian Portuguese vocabulary expert. Generate accurate entries with natural examples. Always use English for field values (pos, gender). Output only valid JSON.`;

    return { prompt, systemPrompt };
  },
};

/**
 * IMPROVED STRATEGY v1: Authoritative Meaning
 * States the meaning as fact, not as a hint
 */
const authoritativeMeaningStrategy: PromptStrategy = {
  name: "authoritative",
  description: "States meaning as fact - 'this word MEANS X in context Y'",
  buildPrompt: (tc: TestCase) => {
    // Build context description
    let meaningDescription: string;
    if (tc.translation && tc.context) {
      meaningDescription = `This word means "${tc.translation}" in the context of ${tc.context}.`;
    } else if (tc.translation) {
      meaningDescription = `This word means "${tc.translation}".`;
    } else if (tc.context) {
      meaningDescription = `This word is used in the context of ${tc.context}.`;
    } else {
      meaningDescription = `Generate meanings based on common Brazilian Portuguese usage.`;
    }

    const exampleHint = tc.example ? `\nProvided example: "${tc.example}"` : "";

    const prompt = `Generate a vocabulary entry for the Brazilian Portuguese word "${tc.word}".

GIVEN MEANING:
${meaningDescription}${exampleHint}

YOUR TASK:
Generate a vocabulary entry with natural example sentences that demonstrate THIS SPECIFIC MEANING.
Do NOT invent other meanings. Use the provided translation and context.

OUTPUT FORMAT:
{
  "word": "o/a ${tc.word.toLowerCase()}",
  "pos": "noun",
  "gender": "masculine" or "feminine",
  "meanings": [
    {
      "translation": "${tc.translation || "[the given translation]"}",
      "context": "${tc.context || "[the given context if any]"}",
      "example": "[Natural Brazilian Portuguese sentence using this meaning]",
      "cefr": "B1"
    }
  ]
}

FIELD VALUE CONSTRAINTS:
- "pos" must be one of: noun, verb, adjective, adverb, preposition, conjunction, interjection, phrase
- "gender" must be one of: masculine, feminine (only include for nouns)
- "cefr" must be one of: A1, A2, B1, B2, C1, C2

RULES:
- Use ONLY the translation provided: "${tc.translation}"
- Use ONLY the context provided: "${tc.context}"
- Generate 1-2 natural example sentences showing this meaning
- Examples must be natural Brazilian Portuguese
- B1 level for specialized/domain terms like sports vocabulary

Return ONLY valid JSON.`;

    const systemPrompt = `You are a Brazilian Portuguese vocabulary assistant. Your job is to generate example sentences for given word meanings. DO NOT invent or change the meaning - use exactly what is provided. Output only valid JSON.`;

    return { prompt, systemPrompt };
  },
};

/**
 * IMPROVED STRATEGY v2: Template-Based
 * Pre-fills the output structure, LLM only generates examples
 */
const templateBasedStrategy: PromptStrategy = {
  name: "template",
  description: "Pre-fills translation/context, LLM only generates examples",
  buildPrompt: (tc: TestCase) => {
    const word = tc.word.toLowerCase();
    const isNoun = true; // Assume noun for these test cases

    const prompt = `Complete this vocabulary entry by generating a natural example sentence.

ENTRY TO COMPLETE:
{
  "word": "${isNoun ? "o " : ""}${word}",
  "pos": "noun",
  "gender": "masculine",
  "meanings": [
    {
      "translation": "${tc.translation || ""}",
      "context": "${tc.context || ""}",
      "example": "[GENERATE THIS - a natural Brazilian Portuguese sentence using "${word}" with the meaning "${tc.translation}"]",
      "cefr": "B1"
    }
  ]
}

CONTEXT: This is ${tc.context} vocabulary. "${tc.word}" means "${tc.translation}" in this domain.
${tc.example ? `REFERENCE EXAMPLE: "${tc.example}"` : ""}

Generate ONE natural Brazilian Portuguese example sentence that clearly shows "${word}" meaning "${tc.translation}" in a ${tc.context} context.

Return the COMPLETE JSON with your generated example sentence.`;

    const systemPrompt = `You are a Brazilian Portuguese example sentence generator. Generate natural example sentences for vocabulary entries. The meaning and context are already provided - just generate appropriate examples. Output only valid JSON.`;

    return { prompt, systemPrompt };
  },
};

/**
 * IMPROVED STRATEGY v3: Explicit Instructions
 * Very direct instructions with warnings
 */
const explicitStrategy: PromptStrategy = {
  name: "explicit",
  description: "Very explicit instructions with DO NOT warnings",
  buildPrompt: (tc: TestCase) => {
    const prompt = `Generate a vocabulary entry for "${tc.word}".

CRITICAL INFORMATION - DO NOT IGNORE:
- Translation: "${tc.translation}"
- Context/Domain: "${tc.context}"
${tc.example ? `- Example Usage: "${tc.example}"` : ""}

WARNING: The translation and context above are AUTHORITATIVE.
- DO NOT change the translation to something else
- DO NOT change the context to something else
- DO NOT invent additional meanings
- Your job is ONLY to format this and generate example sentences

REQUIRED OUTPUT:
{
  "word": "o ${tc.word.toLowerCase()}",
  "pos": "noun",
  "gender": "masculine",
  "meanings": [
    {
      "translation": "${tc.translation}",
      "context": "${tc.context}",
      "example": "[Generate a natural Brazilian Portuguese sentence here]",
      "cefr": "B1"
    }
  ]
}

Generate the entry. The translation MUST be "${tc.translation}" and context MUST be "${tc.context}".
Return ONLY valid JSON.`;

    const systemPrompt = `You generate vocabulary entries. The user provides the translation and context - use them EXACTLY as given. Only generate example sentences. Output valid JSON only.`;

    return { prompt, systemPrompt };
  },
};

const ALL_STRATEGIES: PromptStrategy[] = [
  currentStrategy,
  authoritativeMeaningStrategy,
  templateBasedStrategy,
  explicitStrategy,
];

// =============================================================================
// Testing Infrastructure
// =============================================================================

interface TestResult {
  strategy: string;
  testCase: string;
  success: boolean;
  translationMatch: boolean;
  contextMatch: boolean;
  output: any;
  error?: string;
}

function parseResponse(content: string): unknown {
  let cleaned = content;

  // Extract from markdown code block
  const markdownMatch = content.match(/```(?:json)?\s*\n?([\s\S]*?)\n?```/);
  if (markdownMatch) {
    cleaned = markdownMatch[1];
  }

  // Remove LLM artifacts
  cleaned = cleaned
    .replace(/<think>[\s\S]*?<\/think>/gi, "")
    .replace(/^[^{\[]*/, "")
    .replace(/[^}\]]*$/, "")
    .trim();

  return JSON.parse(cleaned);
}

function checkTranslationMatch(output: any, expected: string): boolean {
  if (!output?.meanings?.[0]?.translation) return false;
  const actual = output.meanings[0].translation.toLowerCase();
  const exp = expected.toLowerCase();
  // Check if expected is contained in actual (handles "center / big man" matching "center")
  return actual.includes(exp) || exp.includes(actual.split("/")[0].trim());
}

function checkContextMatch(output: any, expected: string): boolean {
  if (!output?.meanings?.[0]?.context) return false;
  const actual = output.meanings[0].context.toLowerCase();
  const exp = expected.toLowerCase();
  return actual.includes(exp) || exp.includes(actual);
}

async function runTest(
  llm: LLMClient,
  strategy: PromptStrategy,
  testCase: TestCase,
): Promise<TestResult> {
  const result: TestResult = {
    strategy: strategy.name,
    testCase: testCase.word,
    success: false,
    translationMatch: false,
    contextMatch: false,
    output: null,
  };

  try {
    const { prompt, systemPrompt } = strategy.buildPrompt(testCase);
    console.log(`\n--- Testing "${testCase.word}" with ${strategy.name} strategy ---`);

    const response = await llm.sendMessage(prompt, systemPrompt);
    const parsed = parseResponse(response.content);
    result.output = parsed;

    result.translationMatch = checkTranslationMatch(parsed, testCase.expectedTranslation);
    result.contextMatch = checkContextMatch(parsed, testCase.expectedContext);
    result.success = result.translationMatch && result.contextMatch;

    console.log(`Translation match: ${result.translationMatch}`);
    console.log(`Context match: ${result.contextMatch}`);
    console.log(`Output: ${JSON.stringify(parsed, null, 2)}`);
  } catch (error) {
    result.error = error instanceof Error ? error.message : String(error);
    console.error(`Error: ${result.error}`);
  }

  return result;
}

// =============================================================================
// Main
// =============================================================================

async function main() {
  console.log("=== Context Prompt Spike ===\n");
  console.log("Testing improved prompt strategies for CSV context hints.\n");

  // Parse args
  const args = process.argv.slice(2);
  const strategyArg = args.find((a) => a.startsWith("--strategy="))?.slice(11);
  const wordArg = args.find((a) => a.startsWith("--word="))?.slice(7);
  const showPrompt = args.includes("--show-prompt");

  // Create LLM client (local only for spike)
  const config: LLMConfig = {
    provider: "local",
    localUrl: process.env.LOCAL_LLM_URL || "http://localhost:1234",
  };

  const llm = new LLMClient(config);
  console.log(`Using local LLM at ${config.localUrl}\n`);

  // Filter strategies and test cases if specified
  const strategies = strategyArg
    ? ALL_STRATEGIES.filter((s) => s.name === strategyArg)
    : ALL_STRATEGIES;

  const testCases = wordArg
    ? TEST_CASES.filter((t) => t.word.toLowerCase() === wordArg.toLowerCase())
    : TEST_CASES;

  if (strategies.length === 0) {
    console.error(`Unknown strategy: ${strategyArg}`);
    console.error(`Available: ${ALL_STRATEGIES.map((s) => s.name).join(", ")}`);
    process.exit(1);
  }

  if (testCases.length === 0) {
    console.error(`Unknown word: ${wordArg}`);
    console.error(`Available: ${TEST_CASES.map((t) => t.word).join(", ")}`);
    process.exit(1);
  }

  // Show prompt if requested
  if (showPrompt) {
    for (const strategy of strategies) {
      for (const tc of testCases) {
        console.log(`\n=== ${strategy.name} strategy for "${tc.word}" ===`);
        const { prompt, systemPrompt } = strategy.buildPrompt(tc);
        console.log("\nSYSTEM PROMPT:");
        console.log(systemPrompt);
        console.log("\nUSER PROMPT:");
        console.log(prompt);
      }
    }
    return;
  }

  // Run tests
  const results: TestResult[] = [];

  for (const strategy of strategies) {
    console.log(`\n${"=".repeat(60)}`);
    console.log(`STRATEGY: ${strategy.name}`);
    console.log(`Description: ${strategy.description}`);
    console.log("=".repeat(60));

    for (const tc of testCases) {
      const result = await runTest(llm, strategy, tc);
      results.push(result);

      // Small delay between requests
      await new Promise((resolve) => setTimeout(resolve, 500));
    }
  }

  // Summary
  console.log("\n" + "=".repeat(60));
  console.log("SUMMARY");
  console.log("=".repeat(60));

  const byStrategy = new Map<string, TestResult[]>();
  for (const r of results) {
    if (!byStrategy.has(r.strategy)) {
      byStrategy.set(r.strategy, []);
    }
    byStrategy.get(r.strategy)!.push(r);
  }

  for (const [strategy, stratResults] of byStrategy) {
    const successes = stratResults.filter((r) => r.success).length;
    const translationMatches = stratResults.filter((r) => r.translationMatch).length;
    const contextMatches = stratResults.filter((r) => r.contextMatch).length;

    console.log(`\n${strategy}:`);
    console.log(`  Overall success: ${successes}/${stratResults.length}`);
    console.log(`  Translation match: ${translationMatches}/${stratResults.length}`);
    console.log(`  Context match: ${contextMatches}/${stratResults.length}`);

    for (const r of stratResults) {
      const status = r.success ? "PASS" : "FAIL";
      const details = r.error
        ? `ERROR: ${r.error.substring(0, 50)}`
        : `trans=${r.translationMatch}, ctx=${r.contextMatch}`;
      console.log(`    - ${r.testCase}: ${status} (${details})`);
    }
  }

  // Best strategy recommendation
  console.log("\n" + "=".repeat(60));
  console.log("RECOMMENDATION");
  console.log("=".repeat(60));

  let bestStrategy = "";
  let bestScore = -1;
  for (const [strategy, stratResults] of byStrategy) {
    const score = stratResults.filter((r) => r.success).length;
    if (score > bestScore) {
      bestScore = score;
      bestStrategy = strategy;
    }
  }

  if (bestScore > 0) {
    console.log(`\nBest strategy: ${bestStrategy} (${bestScore} successes)`);
  } else {
    console.log("\nNo strategy achieved success. Review the outputs above.");
  }
}

main().catch((error) => {
  console.error("Fatal error:", error);
  process.exit(1);
});
