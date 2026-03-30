// scripts/tests/lib/blank-replacement.test.ts
import { describe, it } from "node:test";
import assert from "node:assert";
import {
  extractAndReplaceVerb,
  validateVerbPlacement,
  ValidationError,
} from "../../lib/blank-replacement.ts";

describe("extractAndReplaceVerb", () => {
  it("should replace verb with blank", () => {
    const result = extractAndReplaceVerb("Eu falo português.", "falo");

    assert.strictEqual(result.template, "Eu ____ português.");
    assert.strictEqual(result.metadata.verbPosition, 2);
    assert.strictEqual(result.metadata.wordCount, 3);
  });

  it("should preserve punctuation after verb", () => {
    const result = extractAndReplaceVerb("Você come, né?", "come");

    assert.strictEqual(result.template, "Você ____, né?");
    assert.strictEqual(result.metadata.verbPosition, 2);
  });

  it("should be case insensitive", () => {
    const result1 = extractAndReplaceVerb("Nós FALAMOS português.", "falamos");
    const result2 = extractAndReplaceVerb("Nós falamos português.", "FALAMOS");

    assert.strictEqual(result1.template, "Nós ____ português.");
    assert.strictEqual(result2.template, "Nós ____ português.");
  });

  it("should throw ValidationError when verb not found", () => {
    assert.throws(() => extractAndReplaceVerb("Eu falo português.", "como"), ValidationError);
  });

  it("should detect temporal trigger words", () => {
    const result = extractAndReplaceVerb("Quando eu chegar, te ligo.", "chegar");

    assert.strictEqual(result.metadata.triggerWord, "quando");
    assert.strictEqual(result.metadata.clausePosition, "dependent");
  });

  it("should detect conditional trigger words", () => {
    const result = extractAndReplaceVerb("Se você vier, será ótimo.", "vier");

    assert.strictEqual(result.metadata.triggerWord, "se");
    assert.strictEqual(result.metadata.clausePosition, "dependent");
  });

  it("should detect concessive trigger words", () => {
    const result = extractAndReplaceVerb("Embora seja difícil, vou tentar.", "seja");

    assert.strictEqual(result.metadata.triggerWord, "embora");
    assert.strictEqual(result.metadata.clausePosition, "dependent");
  });

  it("should detect multi-word trigger phrases", () => {
    const result = extractAndReplaceVerb("Assim que chegue, me avise.", "chegue");

    assert.strictEqual(result.metadata.triggerWord, "assim que");
    assert.strictEqual(result.metadata.clausePosition, "dependent");
  });

  it("should handle no trigger word present", () => {
    const result = extractAndReplaceVerb("Eu falo português.", "falo");

    assert.strictEqual(result.metadata.triggerWord, null);
    assert.strictEqual(result.metadata.clausePosition, "unknown");
  });

  it("should identify main clause verb with trigger in sentence", () => {
    const result = extractAndReplaceVerb("Quando eu chegar, te ligo.", "ligo");

    assert.strictEqual(result.metadata.triggerWord, null);
    assert.strictEqual(result.metadata.clausePosition, "main");
  });

  it("should handle comma-separated dependent clause", () => {
    const result = extractAndReplaceVerb("Caso você queira, podemos ir.", "queira");

    assert.strictEqual(result.metadata.triggerWord, "caso");
    assert.strictEqual(result.metadata.clausePosition, "dependent");
  });

  it("should handle punctuation-tolerant verb matching", () => {
    const result = extractAndReplaceVerb("Ela fala, come e dorme.", "fala");

    assert.strictEqual(result.template, "Ela ____, come e dorme.");
    assert.strictEqual(result.metadata.verbPosition, 2);
  });

  it("should provide context via optional parameter", () => {
    const result = extractAndReplaceVerb("Eu fale com você.", "fale", { triggerWord: "talvez" });

    assert.strictEqual(result.metadata.triggerWord, "talvez");
    assert.strictEqual(result.metadata.clausePosition, "dependent");
  });
});

describe("validateVerbPlacement", () => {
  describe("minimum word count validation", () => {
    it("should accept sentence meeting minimum word count (default 7)", () => {
      const template = "Quando eu ____ em casa, te ligo.";
      const metadata = {
        verbPosition: 3,
        wordCount: 7,
        triggerWord: "quando",
        clausePosition: "dependent" as const,
      };

      // Should not throw
      assert.doesNotThrow(() => validateVerbPlacement(template, metadata));
    });

    it("should reject sentence below minimum word count (default 7)", () => {
      const template = "Quando eu ____ casa.";
      const metadata = {
        verbPosition: 3,
        wordCount: 4,
        triggerWord: "quando",
        clausePosition: "dependent" as const,
      };

      assert.throws(() => validateVerbPlacement(template, metadata), ValidationError);
    });

    it("should accept sentence meeting custom minimum word count", () => {
      const template = "Eu ____ muito.";
      const metadata = {
        verbPosition: 2,
        wordCount: 3,
        triggerWord: null,
        clausePosition: "unknown" as const,
      };

      // Should not throw with minWordCount = 3
      assert.doesNotThrow(() => validateVerbPlacement(template, metadata, { minWordCount: 3 }));
    });

    it("should reject sentence below custom minimum word count", () => {
      const template = "Eu ____.";
      const metadata = {
        verbPosition: 2,
        wordCount: 2,
        triggerWord: null,
        clausePosition: "unknown" as const,
      };

      assert.throws(
        () => validateVerbPlacement(template, metadata, { minWordCount: 3 }),
        ValidationError,
      );
    });
  });

  describe("clause placement validation", () => {
    it("should accept verb in dependent clause when requireDependentClause is true", () => {
      const template = "Quando eu ____ em casa, te ligo.";
      const metadata = {
        verbPosition: 3,
        wordCount: 7,
        triggerWord: "quando",
        clausePosition: "dependent" as const,
      };

      // Should not throw
      assert.doesNotThrow(() =>
        validateVerbPlacement(template, metadata, { requireDependentClause: true }),
      );
    });

    it("should reject verb in main clause when requireDependentClause is true", () => {
      const template = "Quando eu chegar, ____ você.";
      const metadata = {
        verbPosition: 5,
        wordCount: 5,
        triggerWord: null,
        clausePosition: "main" as const,
      };

      assert.throws(
        () => validateVerbPlacement(template, metadata, { requireDependentClause: true }),
        ValidationError,
      );
    });

    it("should reject unknown clause when requireDependentClause is true", () => {
      const template = "Eu ____ português muito bem.";
      const metadata = {
        verbPosition: 2,
        wordCount: 5,
        triggerWord: null,
        clausePosition: "unknown" as const,
      };

      assert.throws(
        () => validateVerbPlacement(template, metadata, { requireDependentClause: true }),
        ValidationError,
      );
    });

    it("should accept any clause when requireDependentClause is false", () => {
      const template = "Quando eu chegar em casa, ____ você imediatamente.";
      const metadata = {
        verbPosition: 6,
        wordCount: 8,
        triggerWord: null,
        clausePosition: "main" as const,
      };

      // Should not throw
      assert.doesNotThrow(() =>
        validateVerbPlacement(template, metadata, { requireDependentClause: false }),
      );
    });
  });

  describe("verb position distribution validation", () => {
    it("should accept early placement when distribution check not configured", () => {
      const template = "____ você mora em casa com sua família?";
      const metadata = {
        verbPosition: 1,
        wordCount: 7,
        triggerWord: null,
        clausePosition: "unknown" as const,
      };

      // Should not throw (no verbPlacement config)
      assert.doesNotThrow(() => validateVerbPlacement(template, metadata));
    });

    it("should accept late placement always", () => {
      const template = "Você está em casa agora esperando ____?";
      const metadata = {
        verbPosition: 6,
        wordCount: 7,
        triggerWord: null,
        clausePosition: "unknown" as const,
      };

      // Should not throw (late placement always valid)
      assert.doesNotThrow(() =>
        validateVerbPlacement(template, metadata, {
          verbPlacement: { early: 0, late: 100 },
        }),
      );
    });

    it("should accept position between early and late threshold", () => {
      const template = "Você ____ em casa todos os dias agora.";
      const metadata = {
        verbPosition: 2,
        wordCount: 8,
        triggerWord: null,
        clausePosition: "unknown" as const,
      };

      // Position 2/8 = 25% (between 20% and 60%)
      assert.doesNotThrow(() =>
        validateVerbPlacement(template, metadata, {
          verbPlacement: { early: 20, late: 60 },
        }),
      );
    });
  });

  describe("combined validation", () => {
    it("should apply all validation rules together", () => {
      const template = "Quando eu ____ em casa, te ligo sempre.";
      const metadata = {
        verbPosition: 3,
        wordCount: 8,
        triggerWord: "quando",
        clausePosition: "dependent" as const,
      };

      // Should pass: 8 words >= 7, dependent clause, reasonable position
      assert.doesNotThrow(() =>
        validateVerbPlacement(template, metadata, {
          minWordCount: 7,
          requireDependentClause: true,
          verbPlacement: { early: 20, late: 60 },
        }),
      );
    });

    it("should fail on first violated rule (word count)", () => {
      const template = "Quando eu ____.";
      const metadata = {
        verbPosition: 3,
        wordCount: 3,
        triggerWord: "quando",
        clausePosition: "dependent" as const,
      };

      assert.throws(
        () =>
          validateVerbPlacement(template, metadata, {
            minWordCount: 7,
            requireDependentClause: true,
          }),
        ValidationError,
      );
    });
  });
});
