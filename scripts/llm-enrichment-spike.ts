#!/usr/bin/env node
/**
 * LLM Vocabulary Enrichment Spike
 *
 * Tests different prompt strategies for enriching vocabulary data:
 * 1. Curating meanings from dictionary (selecting top 5 most common Brazilian Portuguese)
 * 2. Generating examples when dictionary examples are missing/insufficient
 * 3. Generating complete entries for words not in dictionary
 *
 * Usage:
 *   node llm-enrichment-spike.ts              # Run all tests
 *   node llm-enrichment-spike.ts --strategy 1 # Test specific strategy
 */

import { LLMClient, type LLMConfig } from "./lib/llm-client.ts";
import {
  lookup,
  loadDictionary,
  type LookupResult,
  type DictionaryEntry,
} from "./lib/dictionary-lookup.ts";
import type { CefrLevel } from "./lib/dataset-types.ts";

// =============================================================================
// Types
// =============================================================================

interface EnrichedMeaning {
  translation: string;
  context?: string;
  example: string;
  cefr: CefrLevel;
}

interface EnrichedVocabEntry {
  word: string;
  pos: string;
  gender?: "masculine" | "feminine";
  meanings: EnrichedMeaning[];
}

interface PromptStrategy {
  name: string;
  description: string;
  buildCurationPrompt: (
    word: string,
    dictionaryData: LookupResult,
  ) => { prompt: string; systemPrompt: string };
  buildGenerationPrompt: (word: string, hint?: string) => { prompt: string; systemPrompt: string };
}

// =============================================================================
// Test Data
// =============================================================================

const TEST_WORDS = {
  // Words IN dictionary - test curation
  curation: [
    {
      word: "quadra",
      expectedMeanings: 4,
      description: "dictionary has 4 meanings - test curation",
    },
    {
      word: "banco",
      expectedMeanings: "many",
      description: "dictionary has many meanings - test curation",
    },
  ],
  // Words NOT in dictionary - test generation
  generation: [
    { word: "gira-gira", description: "NOT in dictionary - test generation (merry-go-round)" },
    {
      word: "Vôlei de Praia",
      description: "multi-word phrase, NOT in dictionary - test generation (beach volleyball)",
    },
  ],
};

// =============================================================================
// Prompt Strategies
// =============================================================================

const strategies: PromptStrategy[] = [
  // Strategy 1: Structured with explicit JSON schema
  {
    name: "Structured Schema",
    description: "Provides explicit JSON schema and step-by-step instructions",
    buildCurationPrompt: (word: string, dictionaryData: LookupResult) => {
      const dictEntries = formatDictionaryEntries(dictionaryData);

      const prompt = `Curate the vocabulary entry for the Brazilian Portuguese word "${word}".

DICTIONARY DATA:
${dictEntries}

TASK:
1. Select the TOP 5 most common meanings in Brazilian Portuguese (not European Portuguese)
2. Prioritize meanings by frequency and practical usefulness for learners
3. For each meaning, either use a dictionary example if it's good, or create a new natural example
4. Assign CEFR levels to each meaning based on how common/essential it is

OUTPUT SCHEMA:
{
  "word": "string (include article for nouns, e.g., 'a quadra')",
  "pos": "noun|verb|adjective|adverb|preposition|conjunction|interjection",
  "gender": "masculine|feminine (only for nouns)",
  "meanings": [
    {
      "translation": "string (English translation)",
      "context": "string (optional: domain like 'sports', 'finance', 'informal')",
      "example": "string (natural Brazilian Portuguese sentence)",
      "cefr": "A1|A2|B1|B2|C1|C2"
    }
  ]
}

RULES:
- Max 5 meanings, ordered by frequency/usefulness
- Examples should be natural everyday Brazilian Portuguese
- CEFR levels: A1/A2 for common meanings, B1/B2 for specialized, C1/C2 for rare/literary
- For nouns, include the definite article in the word field (o/a)
- Prioritize Brazilian usage over European Portuguese

Return ONLY valid JSON.`;

      const systemPrompt = `You are a Brazilian Portuguese vocabulary expert specializing in language pedagogy. You curate dictionary data for language learners, selecting the most useful meanings and creating pedagogically appropriate examples. Always output valid JSON only.`;

      return { prompt, systemPrompt };
    },
    buildGenerationPrompt: (word: string, hint?: string) => {
      const hintText = hint ? `\n\nHINT: ${hint}` : "";

      const prompt = `Generate a complete vocabulary entry for the Brazilian Portuguese word/phrase "${word}".${hintText}

This word is NOT in our dictionary, so you must generate the complete entry from your knowledge.

OUTPUT SCHEMA:
{
  "word": "string (include article for nouns, e.g., 'o gira-gira')",
  "pos": "noun|verb|adjective|adverb|preposition|conjunction|interjection|phrase",
  "gender": "masculine|feminine (only for nouns)",
  "meanings": [
    {
      "translation": "string (English translation)",
      "context": "string (optional: domain like 'playground', 'sports', 'informal')",
      "example": "string (natural Brazilian Portuguese sentence)",
      "cefr": "A1|A2|B1|B2|C1|C2"
    }
  ]
}

RULES:
- Generate 1-5 meanings, ordered by frequency/usefulness
- Focus on BRAZILIAN Portuguese usage (not European)
- Examples should be natural everyday sentences
- CEFR levels should reflect how common the word/meaning is
- For nouns, include the definite article (o/a) in the word field
- For multi-word phrases, treat as a unit

Return ONLY valid JSON.`;

      const systemPrompt = `You are a Brazilian Portuguese vocabulary expert. Generate complete, accurate vocabulary entries for language learners. Focus on Brazilian Portuguese usage and create natural, pedagogically appropriate examples. Always output valid JSON only.`;

      return { prompt, systemPrompt };
    },
  },

  // Strategy 2: Few-shot examples
  {
    name: "Few-Shot Examples",
    description: "Provides concrete examples of desired output format",
    buildCurationPrompt: (word: string, dictionaryData: LookupResult) => {
      const dictEntries = formatDictionaryEntries(dictionaryData);

      const prompt = `Curate the vocabulary entry for "${word}" based on this dictionary data.

DICTIONARY DATA:
${dictEntries}

EXAMPLE INPUT (for "banco"):
Dictionary shows: bank (financial), bench, school of fish, sand bank...

EXAMPLE OUTPUT:
{
  "word": "o banco",
  "pos": "noun",
  "gender": "masculine",
  "meanings": [
    {
      "translation": "bank",
      "context": "finance",
      "example": "Preciso ir ao banco depositar o cheque.",
      "cefr": "A1"
    },
    {
      "translation": "bench",
      "example": "Sentamos no banco da praça para descansar.",
      "cefr": "A2"
    },
    {
      "translation": "school (of fish)",
      "context": "fishing",
      "example": "O pescador encontrou um grande banco de sardinhas.",
      "cefr": "B1"
    }
  ]
}

Now curate "${word}". Select top 5 most useful Brazilian Portuguese meanings. Return ONLY JSON.`;

      const systemPrompt = `You are a Brazilian Portuguese vocabulary curator. Select the most common/useful meanings and create natural example sentences. Output only valid JSON.`;

      return { prompt, systemPrompt };
    },
    buildGenerationPrompt: (word: string, hint?: string) => {
      const hintText = hint ? ` (${hint})` : "";

      const prompt = `Generate a vocabulary entry for "${word}"${hintText}.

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

EXAMPLE OUTPUT (for "futebol de areia"):
{
  "word": "o futebol de areia",
  "pos": "noun",
  "gender": "masculine",
  "meanings": [
    {
      "translation": "beach soccer",
      "context": "sports",
      "example": "O Brasil é campeão mundial de futebol de areia.",
      "cefr": "A2"
    }
  ]
}

Now generate for "${word}". Focus on Brazilian Portuguese. Return ONLY JSON.`;

      const systemPrompt = `You are a Brazilian Portuguese vocabulary expert. Generate accurate entries with natural examples. Output only valid JSON.`;

      return { prompt, systemPrompt };
    },
  },

  // Strategy 3: Role-playing native speaker
  {
    name: "Native Speaker Role",
    description: "Frames the task as a native Brazilian speaker helping a learner",
    buildCurationPrompt: (word: string, dictionaryData: LookupResult) => {
      const dictEntries = formatDictionaryEntries(dictionaryData);

      const prompt = `Você é um brasileiro de São Paulo ajudando um gringo a aprender português.

DADOS DO DICIONÁRIO para "${word}":
${dictEntries}

Escolha os 5 significados MAIS ÚTEIS e COMUNS no dia a dia brasileiro. Para cada um, escreva uma frase de exemplo bem natural, do jeito que a gente fala mesmo.

Retorne em JSON assim:
{
  "word": "a quadra (com artigo para substantivos)",
  "pos": "noun",
  "gender": "feminine",
  "meanings": [
    {
      "translation": "tradução em inglês",
      "context": "contexto se necessário",
      "example": "frase natural em português do Brasil",
      "cefr": "nível A1-C2"
    }
  ]
}

Priorize:
- Significados que a gente usa TODO DIA
- Português brasileiro (não de Portugal)
- Frases que soem naturais, não de livro didático

Retorne APENAS o JSON.`;

      const systemPrompt = `Você é um paulistano ajudando estrangeiros a aprender português brasileiro. Seja natural e use linguagem do dia a dia. Retorne apenas JSON válido.`;

      return { prompt, systemPrompt };
    },
    buildGenerationPrompt: (word: string, hint?: string) => {
      const hintText = hint ? ` (${hint})` : "";

      const prompt = `Você é um brasileiro ajudando um gringo a aprender a palavra "${word}"${hintText}.

Essa palavra não está no dicionário dele, então explique todos os significados que você conhece.

Retorne em JSON:
{
  "word": "palavra com artigo se for substantivo",
  "pos": "noun/verb/adjective/etc",
  "gender": "masculine/feminine (só para substantivos)",
  "meanings": [
    {
      "translation": "tradução em inglês",
      "context": "contexto (playground, esportes, etc)",
      "example": "frase natural em português do Brasil",
      "cefr": "A1-C2"
    }
  ]
}

Lembre:
- Use português BRASILEIRO
- Frases naturais, do jeito que a gente fala
- Pode ter 1-5 significados

Retorne APENAS o JSON.`;

      const systemPrompt = `Você é brasileiro e está ensinando português para gringos. Seja natural, use o jeito que a gente fala no dia a dia. Retorne apenas JSON válido.`;

      return { prompt, systemPrompt };
    },
  },
];

// =============================================================================
// Utility Functions
// =============================================================================

function formatDictionaryEntries(result: LookupResult): string {
  if (!result.found || result.entries.length === 0) {
    return "(No dictionary entries found)";
  }

  const lines: string[] = [];
  for (const entry of result.entries) {
    lines.push(`Entry: ${entry.word}`);
    if (entry.pronunciation) {
      lines.push(`  Pronunciation: ${entry.pronunciation}`);
    }
    for (let i = 0; i < entry.meanings.length; i++) {
      const meaning = entry.meanings[i];
      lines.push(`  Meaning ${i + 1}:`);
      if (meaning.partOfSpeech) {
        lines.push(`    Part of Speech: ${meaning.partOfSpeech}`);
      }
      if (meaning.context) {
        lines.push(`    Context: ${meaning.context}`);
      }
      if (meaning.translations.length > 0) {
        lines.push(`    Translations: ${meaning.translations.join(", ")}`);
      }
      if (meaning.examples.length > 0) {
        for (const ex of meaning.examples) {
          lines.push(`    Example: ${ex.portuguese}${ex.english ? ` -> ${ex.english}` : ""}`);
        }
      }
    }
    lines.push("");
  }
  return lines.join("\n");
}

function printResult(
  strategyName: string,
  word: string,
  result: EnrichedVocabEntry | null,
  error?: string,
): void {
  console.log(`\n${"=".repeat(60)}`);
  console.log(`Strategy: ${strategyName}`);
  console.log(`Word: ${word}`);
  console.log("=".repeat(60));

  if (error) {
    console.log(`ERROR: ${error}`);
    return;
  }

  if (!result) {
    console.log("No result");
    return;
  }

  console.log(JSON.stringify(result, null, 2));
}

function summarizeResults(results: Map<string, Map<string, EnrichedVocabEntry | null>>): void {
  console.log("\n");
  console.log("=".repeat(80));
  console.log("SUMMARY");
  console.log("=".repeat(80));

  for (const [strategyName, wordResults] of results) {
    console.log(`\n${strategyName}:`);
    for (const [word, result] of wordResults) {
      if (result) {
        const meaningCount = result.meanings.length;
        const hasExamples = result.meanings.every((m) => m.example && m.example.length > 0);
        const hasCefr = result.meanings.every((m) => m.cefr);
        console.log(
          `  ${word}: ${meaningCount} meanings, examples: ${hasExamples ? "yes" : "NO"}, CEFR: ${hasCefr ? "yes" : "NO"}`,
        );
      } else {
        console.log(`  ${word}: FAILED`);
      }
    }
  }
}

// =============================================================================
// Main
// =============================================================================

async function main(): Promise<void> {
  console.log("LLM Vocabulary Enrichment Spike");
  console.log("================================\n");

  // Parse args
  const args = process.argv.slice(2);
  const strategyIndex = args.includes("--strategy")
    ? parseInt(args[args.indexOf("--strategy") + 1], 10) - 1
    : -1;

  // Initialize LLM client (local by default for spike)
  const llmConfig: LLMConfig = {
    provider: "local",
    localUrl: process.env.LOCAL_LLM_URL || "http://localhost:1234",
  };

  console.log(`Using LLM: ${llmConfig.provider} at ${llmConfig.localUrl}`);

  const llm = new LLMClient(llmConfig);

  // Load dictionary
  console.log("\nLoading dictionary...");
  const dictLoaded = await loadDictionary();
  if (!dictLoaded) {
    console.error("Failed to load dictionary. Some tests may fail.");
  }

  // Results storage
  const allResults = new Map<string, Map<string, EnrichedVocabEntry | null>>();

  // Determine which strategies to test
  const strategiesToTest =
    strategyIndex >= 0 && strategyIndex < strategies.length
      ? [strategies[strategyIndex]]
      : strategies;

  // Test each strategy
  for (const strategy of strategiesToTest) {
    console.log(`\n${"#".repeat(70)}`);
    console.log(`# Testing Strategy: ${strategy.name}`);
    console.log(`# ${strategy.description}`);
    console.log("#".repeat(70));

    const strategyResults = new Map<string, EnrichedVocabEntry | null>();

    // Test curation (words IN dictionary)
    console.log("\n--- CURATION TESTS (words in dictionary) ---");
    for (const testWord of TEST_WORDS.curation) {
      console.log(`\nTesting curation for: ${testWord.word} (${testWord.description})`);

      // Look up in dictionary
      const dictResult = await lookup(testWord.word);
      console.log(`  Dictionary found: ${dictResult.found}, entries: ${dictResult.entries.length}`);

      if (dictResult.found) {
        const totalMeanings = dictResult.entries.reduce((sum, e) => sum + e.meanings.length, 0);
        console.log(`  Total meanings in dictionary: ${totalMeanings}`);
      }

      // Build and send prompt
      const { prompt, systemPrompt } = strategy.buildCurationPrompt(testWord.word, dictResult);

      try {
        console.log("  Calling LLM...");
        const result = await llm.generateJSON<EnrichedVocabEntry>(prompt, systemPrompt);
        printResult(strategy.name, testWord.word, result);
        strategyResults.set(testWord.word, result);
      } catch (error) {
        const errorMsg = error instanceof Error ? error.message : String(error);
        printResult(strategy.name, testWord.word, null, errorMsg);
        strategyResults.set(testWord.word, null);
      }
    }

    // Test generation (words NOT in dictionary)
    console.log("\n--- GENERATION TESTS (words NOT in dictionary) ---");
    for (const testWord of TEST_WORDS.generation) {
      console.log(`\nTesting generation for: ${testWord.word} (${testWord.description})`);

      // Verify it's not in dictionary
      const dictResult = await lookup(testWord.word);
      console.log(`  Dictionary found: ${dictResult.found}`);

      if (dictResult.found) {
        console.log(`  WARNING: Word found in dictionary! Proceeding with generation test anyway.`);
      }

      // Build and send prompt
      const hint = testWord.description.includes("merry-go-round")
        ? "playground equipment that spins"
        : testWord.description.includes("beach volleyball")
          ? "beach sport"
          : undefined;
      const { prompt, systemPrompt } = strategy.buildGenerationPrompt(testWord.word, hint);

      try {
        console.log("  Calling LLM...");
        const result = await llm.generateJSON<EnrichedVocabEntry>(prompt, systemPrompt);
        printResult(strategy.name, testWord.word, result);
        strategyResults.set(testWord.word, result);
      } catch (error) {
        const errorMsg = error instanceof Error ? error.message : String(error);
        printResult(strategy.name, testWord.word, null, errorMsg);
        strategyResults.set(testWord.word, null);
      }
    }

    allResults.set(strategy.name, strategyResults);
  }

  // Print summary
  summarizeResults(allResults);

  // Print recommendations
  console.log("\n");
  console.log("=".repeat(80));
  console.log("RECOMMENDATIONS");
  console.log("=".repeat(80));
  console.log(`
Based on the test results, evaluate each strategy on:

1. JSON Reliability: Did the LLM return valid, parseable JSON?
2. Meaning Quality: Are the selected meanings the most common/useful?
3. Example Quality: Are examples natural Brazilian Portuguese?
4. CEFR Accuracy: Do CEFR levels reflect word/meaning frequency?
5. Brazilian Focus: Does it correctly prioritize BR over PT-PT usage?

Best strategy should:
- Consistently produce valid JSON
- Select truly common meanings (not obscure ones)
- Generate natural-sounding examples
- Correctly handle both curation and generation tasks
`);
}

main().catch(console.error);
