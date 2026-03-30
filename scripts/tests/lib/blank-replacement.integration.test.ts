// scripts/tests/lib/blank-replacement.integration.test.ts
import { describe, test } from "node:test";
import assert from "node:assert";
import {
  extractAndReplaceVerb,
  validateVerbPlacement,
  ValidationError,
} from "../../lib/blank-replacement.ts";

describe("Blank Replacement Integration", () => {
  test("handles typical subjunctive sentence with trigger word", () => {
    // End-to-end flow: extract verb, validate placement
    const sentence = "Quando você fizer o trabalho, me avise por favor.";
    const targetForm = "fizer";

    // Step 1: Extract and replace verb
    const { template, metadata } = extractAndReplaceVerb(sentence, targetForm, {
      triggerWord: "quando",
    });

    // Verify template has blank with preserved punctuation
    assert.strictEqual(template, "Quando você ____ o trabalho, me avise por favor.");

    // Verify metadata
    assert.strictEqual(metadata.verbPosition, 3);
    assert.strictEqual(metadata.wordCount, 9);
    assert.strictEqual(metadata.triggerWord, "quando");
    assert.strictEqual(metadata.clausePosition, "dependent");

    // Step 2: Validate placement passes quality checks
    assert.doesNotThrow(() => {
      validateVerbPlacement(template, metadata, {
        minWordCount: 7,
        requireDependentClause: true,
      });
    });
  });

  test("handles edge case with punctuation on verb", () => {
    // End-to-end flow with verb followed by comma
    const sentence = "Se você vier, será ótimo!";
    const targetForm = "vier";

    // Step 1: Extract and replace verb (preserves comma)
    const { template, metadata } = extractAndReplaceVerb(sentence, targetForm);

    // Verify template preserves comma after blank
    assert.strictEqual(template, "Se você ____, será ótimo!");

    // Verify metadata
    assert.strictEqual(metadata.verbPosition, 3);
    assert.strictEqual(metadata.wordCount, 5);
    assert.strictEqual(metadata.triggerWord, "se");
    assert.strictEqual(metadata.clausePosition, "dependent");

    // Step 2: Validate with relaxed word count (sentence is short but valid)
    assert.doesNotThrow(() => {
      validateVerbPlacement(template, metadata, {
        minWordCount: 5,
        requireDependentClause: true,
      });
    });

    // Step 3: Verify strict validation fails for short sentence
    assert.throws(
      () => {
        validateVerbPlacement(template, metadata, {
          minWordCount: 7,
          requireDependentClause: true,
        });
      },
      ValidationError,
      "Should reject sentence with less than 7 words",
    );
  });

  test("handles retry scenario when verb not found", () => {
    // Simulate LLM generating wrong form, requiring retry
    const sentence = "Quando eu chegar em casa, te ligo.";
    const wrongForm = "chegue"; // LLM generated wrong form

    // Step 1: First attempt fails - verb not found
    assert.throws(
      () => {
        extractAndReplaceVerb(sentence, wrongForm);
      },
      ValidationError,
      'Should throw error: Target verb form "chegue" not found',
    );

    // Step 2: Retry with correct form succeeds
    const correctForm = "chegar";
    const { template, metadata } = extractAndReplaceVerb(sentence, correctForm);

    // Verify successful extraction
    assert.strictEqual(template, "Quando eu ____ em casa, te ligo.");
    assert.strictEqual(metadata.verbPosition, 3);
    assert.strictEqual(metadata.wordCount, 7);
    assert.strictEqual(metadata.triggerWord, "quando");
    assert.strictEqual(metadata.clausePosition, "dependent");

    // Step 3: Validation passes
    assert.doesNotThrow(() => {
      validateVerbPlacement(template, metadata, {
        minWordCount: 7,
        requireDependentClause: true,
      });
    });
  });

  test("handles complete flow with multi-word trigger phrase", () => {
    // End-to-end flow with multi-word trigger
    const sentence = "Assim que você termine o projeto, nos avise imediatamente.";
    const targetForm = "termine";

    // Step 1: Extract and replace verb
    const { template, metadata } = extractAndReplaceVerb(sentence, targetForm);

    // Verify template
    assert.strictEqual(template, "Assim que você ____ o projeto, nos avise imediatamente.");

    // Verify metadata detects multi-word trigger
    assert.strictEqual(metadata.verbPosition, 4);
    assert.strictEqual(metadata.wordCount, 9);
    assert.strictEqual(metadata.triggerWord, "assim que");
    assert.strictEqual(metadata.clausePosition, "dependent");

    // Step 2: Validate placement with full configuration
    assert.doesNotThrow(() => {
      validateVerbPlacement(template, metadata, {
        minWordCount: 7,
        requireDependentClause: true,
        verbPlacement: { early: 20, late: 60 },
      });
    });
  });

  test("handles main clause rejection when requiring dependent clause", () => {
    // End-to-end flow where verb is in main clause but we require dependent
    const sentence = "Quando eu chegar, você me avisa.";
    const targetForm = "avisa"; // This is in the main clause

    // Step 1: Extract and replace verb
    const { template, metadata } = extractAndReplaceVerb(sentence, targetForm);

    // Verify extraction identifies main clause
    assert.strictEqual(template, "Quando eu chegar, você me ____.");
    assert.strictEqual(metadata.clausePosition, "main");
    assert.strictEqual(metadata.triggerWord, null); // Main clause verb gets null trigger

    // Step 2: Validation fails when requiring dependent clause
    assert.throws(
      () => {
        validateVerbPlacement(template, metadata, {
          minWordCount: 5,
          requireDependentClause: true,
        });
      },
      ValidationError,
      "Should reject main clause verb when requireDependentClause is true",
    );

    // Step 3: Validation passes when not requiring dependent clause
    assert.doesNotThrow(() => {
      validateVerbPlacement(template, metadata, {
        minWordCount: 5,
        requireDependentClause: false,
      });
    });
  });

  test("handles context-provided trigger word for implicit subjunctive", () => {
    // End-to-end flow where trigger word is provided via context
    // (e.g., "espero que" was in prompt but LLM didn't include it in sentence)
    const sentence = "Você fique em casa hoje.";
    const targetForm = "fique";

    // Step 1: Extract with context trigger (simulating prompt context)
    const { template, metadata } = extractAndReplaceVerb(sentence, targetForm, {
      triggerWord: "que",
    });

    // Verify template
    assert.strictEqual(template, "Você ____ em casa hoje.");

    // Verify metadata uses context trigger
    assert.strictEqual(metadata.verbPosition, 2);
    assert.strictEqual(metadata.wordCount, 5);
    assert.strictEqual(metadata.triggerWord, "que");
    assert.strictEqual(metadata.clausePosition, "dependent"); // Context trigger implies dependent

    // Step 2: Validate with relaxed word count
    assert.doesNotThrow(() => {
      validateVerbPlacement(template, metadata, {
        minWordCount: 5,
        requireDependentClause: true,
      });
    });
  });

  test("handles compound verb forms (auxiliary + participle)", () => {
    // End-to-end flow with compound verb (present perfect)
    const sentence =
      "Desde que comecei o tratamento para asma, tenho aspirado medicamentos duas vezes ao dia.";
    const targetForm = "tenho aspirado";

    // Step 1: Extract and replace compound verb
    const { template, metadata } = extractAndReplaceVerb(sentence, targetForm);

    // Verify template has blank replacing both words
    assert.strictEqual(
      template,
      "Desde que comecei o tratamento para asma, ____ medicamentos duas vezes ao dia.",
    );

    // Verify metadata - position should be first word of compound form
    assert.strictEqual(metadata.verbPosition, 8); // "tenho" is 8th word
    assert.strictEqual(metadata.wordCount, 13); // Total after replacement (removed 1 word)
    // Note: clausePosition detection is tested separately

    // Step 2: Validate placement passes quality checks
    assert.doesNotThrow(() => {
      validateVerbPlacement(template, metadata, {
        minWordCount: 7,
      });
    });
  });

  test("handles compound verb with punctuation", () => {
    // Compound verb where last word has punctuation
    const sentence = "Neste mês, tenho assistido a documentários sobre o Pantanal.";
    const targetForm = "tenho assistido";

    // Step 1: Extract and replace compound verb (preserve punctuation)
    const { template, metadata } = extractAndReplaceVerb(sentence, targetForm);

    // Verify template preserves structure
    assert.strictEqual(template, "Neste mês, ____ a documentários sobre o Pantanal.");

    // Verify metadata
    assert.strictEqual(metadata.verbPosition, 3); // "tenho" is 3rd word
    assert.strictEqual(metadata.wordCount, 8); // Total after replacement (removed 1 word)
  });

  test("handles compound verb with different auxiliary verbs", () => {
    // Test with different auxiliary (3rd person)
    const sentence = "Ela tem casado casais em cerimônias humanistas.";
    const targetForm = "tem casado";

    // Step 1: Extract and replace
    const { template, metadata } = extractAndReplaceVerb(sentence, targetForm);

    // Verify extraction
    assert.strictEqual(template, "Ela ____ casais em cerimônias humanistas.");
    assert.strictEqual(metadata.verbPosition, 2);
    assert.strictEqual(metadata.wordCount, 6);
  });
});
