// scripts/tests/lib/llm-enrichment.test.ts
import { describe, it } from "node:test";
import assert from "node:assert";
import {
  buildCurationPrompt,
  buildGenerationPrompt,
  normalizePos,
  normalizeGender,
  normalizeCefr,
  validateAndNormalize,
  parseResponse,
  type EnrichedVocabEntry,
  type GenerationHints,
} from "../../lib/llm-enrichment.ts";
import type { LookupResult } from "../../lib/dictionary-lookup.ts";

// =============================================================================
// normalizePos tests
// =============================================================================

describe("normalizePos", () => {
  it("should normalize English POS values", () => {
    assert.strictEqual(normalizePos("noun"), "noun");
    assert.strictEqual(normalizePos("verb"), "verb");
    assert.strictEqual(normalizePos("adjective"), "adjective");
    assert.strictEqual(normalizePos("adverb"), "adverb");
    assert.strictEqual(normalizePos("phrase"), "phrase");
  });

  it("should normalize Portuguese POS values to English", () => {
    assert.strictEqual(normalizePos("substantivo"), "noun");
    assert.strictEqual(normalizePos("verbo"), "verb");
    assert.strictEqual(normalizePos("adjetivo"), "adjective");
    assert.strictEqual(normalizePos("advérbio"), "adverb");
    assert.strictEqual(normalizePos("preposição"), "preposition");
    assert.strictEqual(normalizePos("conjunção"), "conjunction");
    assert.strictEqual(normalizePos("interjeição"), "interjection");
    assert.strictEqual(normalizePos("pronome"), "pronoun");
    assert.strictEqual(normalizePos("frase"), "phrase");
    assert.strictEqual(normalizePos("expressão"), "phrase");
  });

  it("should normalize Portuguese POS without diacritics", () => {
    assert.strictEqual(normalizePos("adverbio"), "adverb");
    assert.strictEqual(normalizePos("preposicao"), "preposition");
    assert.strictEqual(normalizePos("conjuncao"), "conjunction");
    assert.strictEqual(normalizePos("interjeicao"), "interjection");
    assert.strictEqual(normalizePos("expressao"), "phrase");
  });

  it("should normalize common abbreviations", () => {
    assert.strictEqual(normalizePos("n"), "noun");
    assert.strictEqual(normalizePos("v"), "verb");
    assert.strictEqual(normalizePos("adj"), "adjective");
    assert.strictEqual(normalizePos("adv"), "adverb");
    assert.strictEqual(normalizePos("prep"), "preposition");
    assert.strictEqual(normalizePos("conj"), "conjunction");
    assert.strictEqual(normalizePos("interj"), "interjection");
    assert.strictEqual(normalizePos("pron"), "pronoun");
  });

  it("should be case-insensitive", () => {
    assert.strictEqual(normalizePos("NOUN"), "noun");
    assert.strictEqual(normalizePos("Verb"), "verb");
    assert.strictEqual(normalizePos("SUBSTANTIVO"), "noun");
    assert.strictEqual(normalizePos("Adjetivo"), "adjective");
  });

  it("should handle whitespace", () => {
    assert.strictEqual(normalizePos("  noun  "), "noun");
    assert.strictEqual(normalizePos("\tverb\t"), "verb");
  });

  it("should return null for invalid values", () => {
    assert.strictEqual(normalizePos("unknown"), null);
    assert.strictEqual(normalizePos(""), null);
    assert.strictEqual(normalizePos("something random"), null);
  });
});

// =============================================================================
// normalizeGender tests
// =============================================================================

describe("normalizeGender", () => {
  it("should normalize English gender values", () => {
    assert.strictEqual(normalizeGender("masculine"), "masculine");
    assert.strictEqual(normalizeGender("feminine"), "feminine");
  });

  it("should normalize Portuguese gender values to English", () => {
    assert.strictEqual(normalizeGender("masculino"), "masculine");
    assert.strictEqual(normalizeGender("feminino"), "feminine");
  });

  it("should normalize abbreviations", () => {
    assert.strictEqual(normalizeGender("masc"), "masculine");
    assert.strictEqual(normalizeGender("fem"), "feminine");
    assert.strictEqual(normalizeGender("m"), "masculine");
    assert.strictEqual(normalizeGender("f"), "feminine");
  });

  it("should be case-insensitive", () => {
    assert.strictEqual(normalizeGender("MASCULINE"), "masculine");
    assert.strictEqual(normalizeGender("Feminine"), "feminine");
    assert.strictEqual(normalizeGender("MASCULINO"), "masculine");
  });

  it("should handle whitespace", () => {
    assert.strictEqual(normalizeGender("  masculine  "), "masculine");
  });

  it("should return null for invalid values", () => {
    assert.strictEqual(normalizeGender("unknown"), null);
    assert.strictEqual(normalizeGender(""), null);
    assert.strictEqual(normalizeGender("neuter"), null);
  });
});

// =============================================================================
// normalizeCefr tests
// =============================================================================

describe("normalizeCefr", () => {
  it("should accept valid CEFR levels", () => {
    assert.strictEqual(normalizeCefr("A1"), "A1");
    assert.strictEqual(normalizeCefr("A2"), "A2");
    assert.strictEqual(normalizeCefr("B1"), "B1");
    assert.strictEqual(normalizeCefr("B2"), "B2");
    assert.strictEqual(normalizeCefr("C1"), "C1");
    assert.strictEqual(normalizeCefr("C2"), "C2");
  });

  it("should normalize to uppercase", () => {
    assert.strictEqual(normalizeCefr("a1"), "A1");
    assert.strictEqual(normalizeCefr("b2"), "B2");
    assert.strictEqual(normalizeCefr("c1"), "C1");
  });

  it("should handle whitespace", () => {
    assert.strictEqual(normalizeCefr("  A1  "), "A1");
    assert.strictEqual(normalizeCefr("\tB1\t"), "B1");
  });

  it("should return null for invalid values", () => {
    assert.strictEqual(normalizeCefr("A3"), null);
    assert.strictEqual(normalizeCefr("D1"), null);
    assert.strictEqual(normalizeCefr(""), null);
    assert.strictEqual(normalizeCefr("beginner"), null);
  });
});

// =============================================================================
// parseResponse tests
// =============================================================================

describe("parseResponse", () => {
  it("should parse clean JSON", () => {
    const input = '{"word": "banco", "pos": "noun"}';
    const result = parseResponse(input) as Record<string, string>;

    assert.strictEqual(result.word, "banco");
    assert.strictEqual(result.pos, "noun");
  });

  it("should extract JSON from markdown code block", () => {
    const input = '```json\n{"word": "banco", "pos": "noun"}\n```';
    const result = parseResponse(input) as Record<string, string>;

    assert.strictEqual(result.word, "banco");
    assert.strictEqual(result.pos, "noun");
  });

  it("should extract JSON from markdown code block without language", () => {
    const input = '```\n{"word": "banco", "pos": "noun"}\n```';
    const result = parseResponse(input) as Record<string, string>;

    assert.strictEqual(result.word, "banco");
    assert.strictEqual(result.pos, "noun");
  });

  it("should remove <think> tags from local LLM responses", () => {
    const input = '<think>Let me think about this...</think>{"word": "banco", "pos": "noun"}';
    const result = parseResponse(input) as Record<string, string>;

    assert.strictEqual(result.word, "banco");
    assert.strictEqual(result.pos, "noun");
  });

  it("should remove text before JSON", () => {
    const input = 'Here is the JSON:\n{"word": "banco", "pos": "noun"}';
    const result = parseResponse(input) as Record<string, string>;

    assert.strictEqual(result.word, "banco");
    assert.strictEqual(result.pos, "noun");
  });

  it("should remove text after JSON", () => {
    const input = '{"word": "banco", "pos": "noun"}\nHope this helps!';
    const result = parseResponse(input) as Record<string, string>;

    assert.strictEqual(result.word, "banco");
    assert.strictEqual(result.pos, "noun");
  });

  it("should throw on invalid JSON", () => {
    const input = "this is not JSON at all";
    assert.throws(() => parseResponse(input), SyntaxError);
  });

  it("should throw on malformed JSON", () => {
    const input = '{"word": "banco", "pos": }';
    assert.throws(() => parseResponse(input), SyntaxError);
  });
});

// =============================================================================
// validateAndNormalize tests
// =============================================================================

describe("validateAndNormalize", () => {
  describe("valid entries", () => {
    it("should accept a valid complete entry", () => {
      const entry: EnrichedVocabEntry = {
        word: "o banco",
        pos: "noun",
        gender: "masculine",
        meanings: [
          {
            translation: "bank",
            context: "finance",
            examples: ["Preciso ir ao banco."],
            cefr: "A1",
          },
        ],
      };

      const result = validateAndNormalize(entry);

      assert.strictEqual(result.valid, true);
      assert.strictEqual(result.errors.length, 0);
      assert.deepStrictEqual(result.normalizedEntry, entry);
    });

    it("should accept entry without optional gender", () => {
      const entry = {
        word: "falar",
        pos: "verb",
        meanings: [
          {
            translation: "to speak",
            examples: ["Eu falo português."],
            cefr: "A1",
          },
        ],
      };

      const result = validateAndNormalize(entry);

      assert.strictEqual(result.valid, true);
      assert.strictEqual(result.normalizedEntry?.pos, "verb");
      assert.strictEqual(result.normalizedEntry?.gender, undefined);
    });

    it("should accept entry without optional context", () => {
      const entry = {
        word: "o banco",
        pos: "noun",
        gender: "masculine",
        meanings: [
          {
            translation: "bench",
            examples: ["Sentei no banco."],
            cefr: "A2",
          },
        ],
      };

      const result = validateAndNormalize(entry);

      assert.strictEqual(result.valid, true);
      assert.strictEqual(result.normalizedEntry?.meanings[0].context, undefined);
    });
  });

  describe("normalization", () => {
    it("should normalize Portuguese pos to English", () => {
      const entry = {
        word: "o banco",
        pos: "substantivo",
        gender: "masculino",
        meanings: [
          {
            translation: "bank",
            examples: ["Vou ao banco."],
            cefr: "A1",
          },
        ],
      };

      const result = validateAndNormalize(entry);

      assert.strictEqual(result.valid, true);
      assert.strictEqual(result.normalizedEntry?.pos, "noun");
      assert.strictEqual(result.normalizedEntry?.gender, "masculine");
    });

    it("should normalize lowercase CEFR to uppercase", () => {
      const entry = {
        word: "falar",
        pos: "verb",
        meanings: [
          {
            translation: "to speak",
            examples: ["Eu falo."],
            cefr: "a1",
          },
        ],
      };

      const result = validateAndNormalize(entry);

      assert.strictEqual(result.valid, true);
      assert.strictEqual(result.normalizedEntry?.meanings[0].cefr, "A1");
    });

    it("should trim whitespace from all fields", () => {
      const entry = {
        word: "  o banco  ",
        pos: "  noun  ",
        gender: "  masculine  ",
        meanings: [
          {
            translation: "  bank  ",
            examples: ["  Vou ao banco.  "],
            cefr: "  A1  ",
            context: "  finance  ",
          },
        ],
      };

      const result = validateAndNormalize(entry);

      assert.strictEqual(result.valid, true);
      assert.strictEqual(result.normalizedEntry?.word, "o banco");
      assert.strictEqual(result.normalizedEntry?.meanings[0].translation, "bank");
      assert.strictEqual(result.normalizedEntry?.meanings[0].examples[0], "Vou ao banco.");
      assert.strictEqual(result.normalizedEntry?.meanings[0].context, "finance");
    });

    it("should truncate to 5 meanings with warning", () => {
      const entry = {
        word: "teste",
        pos: "noun",
        meanings: [
          { translation: "1", examples: ["Ex 1"], cefr: "A1" },
          { translation: "2", examples: ["Ex 2"], cefr: "A1" },
          { translation: "3", examples: ["Ex 3"], cefr: "A1" },
          { translation: "4", examples: ["Ex 4"], cefr: "A1" },
          { translation: "5", examples: ["Ex 5"], cefr: "A1" },
          { translation: "6", examples: ["Ex 6"], cefr: "A1" },
          { translation: "7", examples: ["Ex 7"], cefr: "A1" },
        ],
      };

      const result = validateAndNormalize(entry);

      assert.strictEqual(result.valid, true);
      assert.strictEqual(result.normalizedEntry?.meanings.length, 5);
      assert.ok(result.warnings.some((w) => w.includes("truncating to 5")));
    });

    it("should default invalid CEFR to A2 with warning", () => {
      const entry = {
        word: "teste",
        pos: "noun",
        meanings: [
          {
            translation: "test",
            examples: ["Teste."],
            cefr: "X9",
          },
        ],
      };

      const result = validateAndNormalize(entry);

      assert.strictEqual(result.valid, true);
      assert.strictEqual(result.normalizedEntry?.meanings[0].cefr, "A2");
      assert.ok(result.warnings.some((w) => w.includes('invalid CEFR "X9"')));
    });

    it("should warn when noun is missing gender", () => {
      const entry = {
        word: "o banco",
        pos: "noun",
        meanings: [
          {
            translation: "bank",
            examples: ["Vou ao banco."],
            cefr: "A1",
          },
        ],
      };

      const result = validateAndNormalize(entry);

      assert.strictEqual(result.valid, true);
      assert.ok(result.warnings.some((w) => w.includes("missing gender")));
    });

    it("should remove invalid gender with warning", () => {
      const entry = {
        word: "o banco",
        pos: "noun",
        gender: "neuter",
        meanings: [
          {
            translation: "bank",
            examples: ["Vou ao banco."],
            cefr: "A1",
          },
        ],
      };

      const result = validateAndNormalize(entry);

      assert.strictEqual(result.valid, true);
      assert.strictEqual(result.normalizedEntry?.gender, undefined);
      assert.ok(result.warnings.some((w) => w.includes('Invalid gender value: "neuter"')));
    });
  });

  describe("invalid entries", () => {
    it("should reject non-object input", () => {
      const result = validateAndNormalize("not an object");

      assert.strictEqual(result.valid, false);
      assert.ok(result.errors.some((e) => e.includes("must be an object")));
    });

    it("should reject null input", () => {
      const result = validateAndNormalize(null);

      assert.strictEqual(result.valid, false);
      assert.ok(result.errors.some((e) => e.includes("must be an object")));
    });

    it("should reject missing word field", () => {
      const entry = {
        pos: "noun",
        meanings: [{ translation: "test", examples: ["Test."], cefr: "A1" }],
      };

      const result = validateAndNormalize(entry);

      assert.strictEqual(result.valid, false);
      assert.ok(result.errors.some((e) => e.includes("'word'")));
    });

    it("should reject empty word field", () => {
      const entry = {
        word: "   ",
        pos: "noun",
        meanings: [{ translation: "test", examples: ["Test."], cefr: "A1" }],
      };

      const result = validateAndNormalize(entry);

      assert.strictEqual(result.valid, false);
      assert.ok(result.errors.some((e) => e.includes("'word'")));
    });

    it("should reject missing pos field", () => {
      const entry = {
        word: "banco",
        meanings: [{ translation: "test", examples: ["Test."], cefr: "A1" }],
      };

      const result = validateAndNormalize(entry);

      assert.strictEqual(result.valid, false);
      assert.ok(result.errors.some((e) => e.includes("'pos'")));
    });

    it("should reject invalid pos value", () => {
      const entry = {
        word: "banco",
        pos: "unknownpos",
        meanings: [{ translation: "test", examples: ["Test."], cefr: "A1" }],
      };

      const result = validateAndNormalize(entry);

      assert.strictEqual(result.valid, false);
      assert.ok(result.errors.some((e) => e.includes("Invalid pos value")));
    });

    it("should reject missing meanings array", () => {
      const entry = {
        word: "banco",
        pos: "noun",
      };

      const result = validateAndNormalize(entry);

      assert.strictEqual(result.valid, false);
      assert.ok(result.errors.some((e) => e.includes("'meanings'")));
    });

    it("should reject empty meanings array", () => {
      const entry = {
        word: "banco",
        pos: "noun",
        meanings: [],
      };

      const result = validateAndNormalize(entry);

      assert.strictEqual(result.valid, false);
      assert.ok(result.errors.some((e) => e.includes("'meanings'")));
    });

    it("should reject meaning without translation", () => {
      const entry = {
        word: "banco",
        pos: "noun",
        meanings: [{ examples: ["Test."], cefr: "A1" }],
      };

      const result = validateAndNormalize(entry);

      assert.strictEqual(result.valid, false);
      assert.ok(result.errors.some((e) => e.includes("missing translation")));
    });

    it("should reject meaning without examples array", () => {
      const entry = {
        word: "banco",
        pos: "noun",
        meanings: [{ translation: "bank", cefr: "A1" }],
      };

      const result = validateAndNormalize(entry);

      assert.strictEqual(result.valid, false);
      assert.ok(result.errors.some((e) => e.includes("missing examples array")));
    });

    it("should accept multiple examples in array", () => {
      const entry = {
        word: "o banco",
        pos: "noun",
        gender: "masculine",
        meanings: [
          {
            translation: "bank",
            context: "finance",
            examples: ["Preciso ir ao banco.", "O banco abre às nove."],
            cefr: "A1",
          },
        ],
      };

      const result = validateAndNormalize(entry);

      assert.strictEqual(result.valid, true);
      assert.strictEqual(result.normalizedEntry?.meanings[0].examples.length, 2);
      assert.strictEqual(result.normalizedEntry?.meanings[0].examples[0], "Preciso ir ao banco.");
      assert.strictEqual(result.normalizedEntry?.meanings[0].examples[1], "O banco abre às nove.");
    });
  });
});

// =============================================================================
// Prompt building tests
// =============================================================================

describe("buildCurationPrompt", () => {
  const mockDictionaryData: LookupResult = {
    query: "quadra",
    found: true,
    entries: [
      {
        word: "quadra",
        entryId: "quadra-1",
        meanings: [
          {
            partOfSpeech: "noun",
            translations: ["court", "block"],
            context: "sports",
            examples: [{ portuguese: "A quadra de tênis.", english: "The tennis court." }],
          },
        ],
      },
    ],
    candidatesTried: ["quadra"],
  };

  it("should include the target word in the prompt", () => {
    const { prompt } = buildCurationPrompt("quadra", mockDictionaryData);

    assert.ok(prompt.includes('"quadra"'));
  });

  it("should include dictionary data in the prompt", () => {
    const { prompt } = buildCurationPrompt("quadra", mockDictionaryData);

    assert.ok(prompt.includes("DICTIONARY DATA:"));
    assert.ok(prompt.includes("court"));
    assert.ok(prompt.includes("block"));
  });

  it("should include few-shot example", () => {
    const { prompt } = buildCurationPrompt("quadra", mockDictionaryData);

    assert.ok(prompt.includes("EXAMPLE INPUT"));
    assert.ok(prompt.includes("EXAMPLE OUTPUT"));
    assert.ok(prompt.includes('"o banco"'));
  });

  it("should include field value constraints", () => {
    const { prompt } = buildCurationPrompt("quadra", mockDictionaryData);

    assert.ok(prompt.includes("FIELD VALUE CONSTRAINTS"));
    assert.ok(prompt.includes("noun, verb, adjective"));
    assert.ok(prompt.includes("masculine, feminine"));
    assert.ok(prompt.includes("A1, A2, B1, B2, C1, C2"));
  });

  it("should include Brazilian Portuguese focus in rules", () => {
    const { prompt } = buildCurationPrompt("quadra", mockDictionaryData);

    assert.ok(prompt.includes("Brazilian Portuguese"));
  });

  it("should include system prompt mentioning English field values", () => {
    const { systemPrompt } = buildCurationPrompt("quadra", mockDictionaryData);

    assert.ok(systemPrompt.includes("English for field values"));
  });
});

describe("buildGenerationPrompt", () => {
  describe("standard mode (no hints)", () => {
    it("should include the target word in the prompt", () => {
      const { prompt } = buildGenerationPrompt("gira-gira");

      assert.ok(prompt.includes('"gira-gira"'));
    });

    it("should include few-shot examples for different word types", () => {
      const { prompt } = buildGenerationPrompt("test");

      // Compound noun example
      assert.ok(prompt.includes('"o pula-pula"'));
      assert.ok(prompt.includes("trampoline"));

      // Multi-word phrase example
      assert.ok(prompt.includes('"o futebol de areia"'));
      assert.ok(prompt.includes("beach soccer"));
    });

    it("should include field value constraints", () => {
      const { prompt } = buildGenerationPrompt("test");

      assert.ok(prompt.includes("FIELD VALUE CONSTRAINTS"));
      assert.ok(prompt.includes("noun, verb, adjective"));
      assert.ok(prompt.includes("masculine, feminine"));
    });

    it("should include Brazilian Portuguese focus in rules", () => {
      const { prompt } = buildGenerationPrompt("test");

      assert.ok(prompt.includes("BRAZILIAN Portuguese"));
    });

    it("should include system prompt mentioning English field values", () => {
      const { systemPrompt } = buildGenerationPrompt("test");

      assert.ok(systemPrompt.includes("English for field values"));
    });

    it("should use standard mode with empty hints object", () => {
      const { prompt } = buildGenerationPrompt("test", {});

      // Should use standard mode (few-shot examples)
      assert.ok(prompt.includes("EXAMPLE OUTPUT"));
      assert.ok(prompt.includes('"o pula-pula"'));
    });
  });

  describe("authoritative mode (with hints)", () => {
    it("should use authoritative prompt when translation is provided", () => {
      const hints: GenerationHints = { translation: "center / big man" };
      const { prompt } = buildGenerationPrompt("povô", hints);

      assert.ok(prompt.includes("GIVEN MEANING:"));
      assert.ok(prompt.includes('This word means "center / big man"'));
      assert.ok(prompt.includes("Do NOT invent other meanings"));
    });

    it("should use authoritative prompt when context is provided", () => {
      const hints: GenerationHints = { context: "basketball" };
      const { prompt } = buildGenerationPrompt("povô", hints);

      assert.ok(prompt.includes("GIVEN MEANING:"));
      assert.ok(prompt.includes("in the context of basketball"));
    });

    it("should combine translation and context in meaning description", () => {
      const hints: GenerationHints = {
        translation: "center / big man",
        context: "basketball",
      };
      const { prompt } = buildGenerationPrompt("povô", hints);

      assert.ok(prompt.includes('This word means "center / big man" in the context of basketball'));
    });

    it("should include provided example in the prompt", () => {
      const hints: GenerationHints = {
        translation: "starter",
        context: "basketball",
        example: "Gui foi titular contra o Miami Heat",
      };
      const { prompt } = buildGenerationPrompt("Titular", hints);

      assert.ok(prompt.includes("Provided example:"));
      assert.ok(prompt.includes("Gui foi titular contra o Miami Heat"));
    });

    it("should include field value constraints in authoritative mode", () => {
      const hints: GenerationHints = { translation: "test" };
      const { prompt } = buildGenerationPrompt("test", hints);

      assert.ok(prompt.includes("FIELD VALUE CONSTRAINTS"));
      assert.ok(prompt.includes("noun, verb, adjective"));
      assert.ok(prompt.includes("masculine, feminine"));
    });

    it("should include RULES section with provided translation and context", () => {
      const hints: GenerationHints = {
        translation: "the paint",
        context: "basketball",
      };
      const { prompt } = buildGenerationPrompt("Garrafão", hints);

      assert.ok(prompt.includes('Use ONLY the translation provided: "the paint"'));
      assert.ok(prompt.includes('Use ONLY the context provided: "basketball"'));
    });

    it("should have system prompt that prevents inventing meanings", () => {
      const hints: GenerationHints = { translation: "test" };
      const { systemPrompt } = buildGenerationPrompt("test", hints);

      assert.ok(systemPrompt.includes("DO NOT invent or change the meaning"));
      assert.ok(systemPrompt.includes("use exactly what is provided"));
    });

    it("should include system prompt mentioning English field values", () => {
      const hints: GenerationHints = { translation: "test" };
      const { systemPrompt } = buildGenerationPrompt("test", hints);

      assert.ok(systemPrompt.includes("English for field values"));
    });
  });
});
