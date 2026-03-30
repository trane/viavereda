import { describe, test } from "node:test";
import assert from "node:assert";
import {
  extractTriggerWord,
  findVerbPosition,
  analyzeLengths,
  analyzeTriggers,
  analyzeVerbPlacement,
} from "../../lib/sentence-analyzer.ts";

describe("extractTriggerWord", () => {
  test("extracts single-word trigger", () => {
    const template = "quando eu ___ o livro";
    const result = extractTriggerWord(template);
    assert.strictEqual(result, "quando");
  });

  test("extracts multi-word trigger", () => {
    const template = "assim que eu ___ em casa";
    const result = extractTriggerWord(template);
    assert.strictEqual(result, "assim que");
  });

  test("extracts 'logo que' multi-word trigger", () => {
    const template = "logo que você ___ o trabalho";
    const result = extractTriggerWord(template);
    assert.strictEqual(result, "logo que");
  });

  test("extracts 'mesmo que' multi-word trigger", () => {
    const template = "mesmo que ele ___ cedo";
    const result = extractTriggerWord(template);
    assert.strictEqual(result, "mesmo que");
  });

  test("returns null when no trigger found", () => {
    const template = "eu ___ o livro todos os dias";
    const result = extractTriggerWord(template);
    assert.strictEqual(result, null);
  });

  test("handles trigger at start of sentence", () => {
    const template = "talvez eu ___ amanhã";
    const result = extractTriggerWord(template);
    assert.strictEqual(result, "talvez");
  });

  test("handles trigger with punctuation", () => {
    const template = "Quando eu ___ em casa, vou descansar";
    const result = extractTriggerWord(template);
    assert.strictEqual(result, "quando");
  });
});

describe("findVerbPosition", () => {
  test("finds verb position (1-indexed)", () => {
    const template = "quando eu ___ o livro";
    const result = findVerbPosition(template);
    assert.strictEqual(result, 3);
  });

  test("finds verb at position 1", () => {
    const template = "___ o livro agora";
    const result = findVerbPosition(template);
    assert.strictEqual(result, 1);
  });

  test("finds verb at later position", () => {
    const template = "depois que eu terminar o trabalho, eu ___ para casa";
    const result = findVerbPosition(template);
    assert.strictEqual(result, 8);
  });

  test("returns -1 when no blank found", () => {
    const template = "não há verbo aqui";
    const result = findVerbPosition(template);
    assert.strictEqual(result, -1);
  });

  test("handles multiple spaces between words", () => {
    const template = "eu    ___    algo";
    const result = findVerbPosition(template);
    assert.strictEqual(result, 2);
  });
});

describe("analyzeLengths", () => {
  test("identifies too-short sentences (< 7 words)", () => {
    const sentences = [
      {
        id: "sent-1",
        lemma: "falar",
        tenseId: "present",
        template: "eu ___ português",
        blanks: [],
      },
      {
        id: "sent-2",
        lemma: "estudar",
        tenseId: "present",
        template: "quando eu ___ português na escola todos os dias",
        blanks: [],
      },
    ];

    const result = analyzeLengths(sentences);

    assert.strictEqual(result.tooShort.length, 1);
    assert.strictEqual(result.tooShort[0].sentenceId, "sent-1");
    assert.strictEqual(result.tooShort[0].template, "eu ___ português");
  });

  test("calculates word count distribution", () => {
    const sentences = [
      {
        id: "sent-1",
        lemma: "falar",
        tenseId: "present",
        template: "eu ___ português agora",
        blanks: [],
      },
      {
        id: "sent-2",
        lemma: "estudar",
        tenseId: "present",
        template: "eu ___ muito bem",
        blanks: [],
      },
      {
        id: "sent-3",
        lemma: "ler",
        tenseId: "present",
        template: "quando eu ___ livros interessantes todos os dias",
        blanks: [],
      },
    ];

    const result = analyzeLengths(sentences);

    assert.strictEqual(result.distribution[4], 2); // Two sentences with 4 words
    assert.strictEqual(result.distribution[8], 1); // One sentence with 8 words
  });

  test("calculates average length by tense", () => {
    const sentences = [
      {
        id: "sent-1",
        lemma: "falar",
        tenseId: "present",
        template: "eu ___ português agora",
        blanks: [],
      },
      {
        id: "sent-2",
        lemma: "estudar",
        tenseId: "present",
        template: "eu ___ muito",
        blanks: [],
      },
      {
        id: "sent-3",
        lemma: "ler",
        tenseId: "future",
        template: "quando eu ___ o livro amanhã na escola",
        blanks: [],
      },
    ];

    const result = analyzeLengths(sentences);

    assert.strictEqual(result.averageByTense["present"], 3.5); // (4 + 3) / 2 = 3.5
    assert.strictEqual(result.averageByTense["future"], 8.0); // 8 / 1 = 8.0
  });

  test("handles empty sentence array", () => {
    const sentences: any[] = [];
    const result = analyzeLengths(sentences);

    assert.strictEqual(result.tooShort.length, 0);
    assert.deepStrictEqual(result.distribution, {});
    assert.deepStrictEqual(result.averageByTense, {});
  });

  test("handles sentences without id field", () => {
    const sentences = [
      {
        lemma: "falar",
        tenseId: "present",
        template: "eu ___ bem",
        blanks: [],
      },
    ];

    const result = analyzeLengths(sentences);

    assert.strictEqual(result.tooShort.length, 1);
    assert.strictEqual(result.tooShort[0].sentenceId, "");
  });
});

describe("analyzeTriggers", () => {
  test("counts trigger distribution per tense", () => {
    const sentences = [
      {
        id: "sent-1",
        lemma: "falar",
        tenseId: "subjunctive-present",
        template: "quando eu ___ português",
        blanks: [],
      },
      {
        id: "sent-2",
        lemma: "estudar",
        tenseId: "subjunctive-present",
        template: "quando você ___ muito",
        blanks: [],
      },
      {
        id: "sent-3",
        lemma: "ler",
        tenseId: "subjunctive-present",
        template: "se eu ___ o livro",
        blanks: [],
      },
    ];

    const result = analyzeTriggers(sentences, "subjunctive-present");

    assert.strictEqual(result.totalSentences, 3);
    assert.strictEqual(result.triggerDistribution["quando"].count, 2);
    assert.strictEqual(result.triggerDistribution["se"].count, 1);
  });

  test("calculates percentages correctly", () => {
    const sentences = [
      {
        id: "sent-1",
        lemma: "falar",
        tenseId: "subjunctive-present",
        template: "quando eu ___ português",
        blanks: [],
      },
      {
        id: "sent-2",
        lemma: "estudar",
        tenseId: "subjunctive-present",
        template: "quando você ___ muito",
        blanks: [],
      },
      {
        id: "sent-3",
        lemma: "ler",
        tenseId: "subjunctive-present",
        template: "se eu ___ o livro",
        blanks: [],
      },
      {
        id: "sent-4",
        lemma: "comer",
        tenseId: "subjunctive-present",
        template: "talvez eu ___ isso",
        blanks: [],
      },
    ];

    const result = analyzeTriggers(sentences, "subjunctive-present");

    assert.strictEqual(result.totalSentences, 4);
    assert.strictEqual(result.triggerDistribution["quando"].percentage, 50.0);
    assert.strictEqual(result.triggerDistribution["se"].percentage, 25.0);
    assert.strictEqual(result.triggerDistribution["talvez"].percentage, 25.0);
  });

  test("tracks which sentences use each trigger", () => {
    const sentences = [
      {
        id: "sent-1",
        lemma: "falar",
        tenseId: "subjunctive-present",
        template: "quando eu ___ português",
        blanks: [],
      },
      {
        id: "sent-2",
        lemma: "estudar",
        tenseId: "subjunctive-present",
        template: "se você ___ muito",
        blanks: [],
      },
    ];

    const result = analyzeTriggers(sentences, "subjunctive-present");

    assert.strictEqual(result.triggerDistribution["quando"].sentences.length, 1);
    assert.strictEqual(result.triggerDistribution["quando"].sentences[0].sentenceId, "sent-1");
    assert.strictEqual(result.triggerDistribution["quando"].sentences[0].lemma, "falar");
    assert.strictEqual(
      result.triggerDistribution["quando"].sentences[0].template,
      "quando eu ___ português",
    );

    assert.strictEqual(result.triggerDistribution["se"].sentences.length, 1);
    assert.strictEqual(result.triggerDistribution["se"].sentences[0].sentenceId, "sent-2");
  });

  test("filters sentences by tenseId", () => {
    const sentences = [
      {
        id: "sent-1",
        lemma: "falar",
        tenseId: "subjunctive-present",
        template: "quando eu ___ português",
        blanks: [],
      },
      {
        id: "sent-2",
        lemma: "estudar",
        tenseId: "subjunctive-future",
        template: "quando você ___ muito",
        blanks: [],
      },
      {
        id: "sent-3",
        lemma: "ler",
        tenseId: "subjunctive-present",
        template: "se eu ___ o livro",
        blanks: [],
      },
    ];

    const result = analyzeTriggers(sentences, "subjunctive-present");

    assert.strictEqual(result.totalSentences, 2);
    assert.strictEqual(result.triggerDistribution["quando"].count, 1);
    assert.strictEqual(result.triggerDistribution["se"].count, 1);
  });

  test("handles empty result set", () => {
    const sentences = [
      {
        id: "sent-1",
        lemma: "falar",
        tenseId: "subjunctive-future",
        template: "quando eu ___ português",
        blanks: [],
      },
    ];

    const result = analyzeTriggers(sentences, "subjunctive-present");

    assert.strictEqual(result.totalSentences, 0);
    assert.deepStrictEqual(result.triggerDistribution, {});
    assert.deepStrictEqual(result.missingTriggers, []);
  });

  test("handles multi-word triggers", () => {
    const sentences = [
      {
        id: "sent-1",
        lemma: "falar",
        tenseId: "subjunctive-present",
        template: "assim que eu ___ português",
        blanks: [],
      },
      {
        id: "sent-2",
        lemma: "estudar",
        tenseId: "subjunctive-present",
        template: "logo que você ___ muito",
        blanks: [],
      },
    ];

    const result = analyzeTriggers(sentences, "subjunctive-present");

    assert.strictEqual(result.totalSentences, 2);
    assert.strictEqual(result.triggerDistribution["assim que"].count, 1);
    assert.strictEqual(result.triggerDistribution["logo que"].count, 1);
  });

  test("leaves missingTriggers as empty array", () => {
    const sentences = [
      {
        id: "sent-1",
        lemma: "falar",
        tenseId: "subjunctive-present",
        template: "quando eu ___ português",
        blanks: [],
      },
    ];

    const result = analyzeTriggers(sentences, "subjunctive-present");

    assert.deepStrictEqual(result.missingTriggers, []);
  });

  test("handles sentences without triggers", () => {
    const sentences = [
      {
        id: "sent-1",
        lemma: "falar",
        tenseId: "subjunctive-present",
        template: "eu ___ português bem",
        blanks: [],
      },
      {
        id: "sent-2",
        lemma: "estudar",
        tenseId: "subjunctive-present",
        template: "quando você ___ muito",
        blanks: [],
      },
    ];

    const result = analyzeTriggers(sentences, "subjunctive-present");

    // Should only count the sentence with a trigger
    assert.strictEqual(result.totalSentences, 2);
    assert.strictEqual(result.triggerDistribution["quando"].count, 1);
    // Sentences without triggers are not counted in the distribution
  });
});

describe("analyzeVerbPlacement", () => {
  test("categorizes early vs late placement", () => {
    const sentences = [
      {
        id: "sent-1",
        lemma: "falar",
        tenseId: "subjunctive-present",
        template: "quando eu ___ o livro", // position 3 (early)
        blanks: [],
      },
      {
        id: "sent-2",
        lemma: "estudar",
        tenseId: "subjunctive-present",
        template: "___ muito bem agora", // position 1 (early)
        blanks: [],
      },
      {
        id: "sent-3",
        lemma: "ler",
        tenseId: "subjunctive-present",
        template: "depois que eu terminar o trabalho eu ___ o livro", // position 8 (late)
        blanks: [],
      },
    ];

    const result = analyzeVerbPlacement(sentences, "subjunctive-present");

    assert.strictEqual(result.early.count, 2);
    assert.strictEqual(result.late.count, 1);
  });

  test("calculates percentages correctly", () => {
    const sentences = [
      {
        id: "sent-1",
        lemma: "falar",
        tenseId: "subjunctive-present",
        template: "eu ___ bem", // position 2 (early)
        blanks: [],
      },
      {
        id: "sent-2",
        lemma: "estudar",
        tenseId: "subjunctive-present",
        template: "___ muito", // position 1 (early)
        blanks: [],
      },
      {
        id: "sent-3",
        lemma: "ler",
        tenseId: "subjunctive-present",
        template: "quando eu terminar o trabalho eu ___ isso", // position 7 (late)
        blanks: [],
      },
      {
        id: "sent-4",
        lemma: "comer",
        tenseId: "subjunctive-present",
        template: "se você quiser muito então você ___ agora", // position 7 (late)
        blanks: [],
      },
    ];

    const result = analyzeVerbPlacement(sentences, "subjunctive-present");

    assert.strictEqual(result.early.count, 2);
    assert.strictEqual(result.early.percentage, 50.0);
    assert.strictEqual(result.late.count, 2);
    assert.strictEqual(result.late.percentage, 50.0);
  });

  test("builds position distribution", () => {
    const sentences = [
      {
        id: "sent-1",
        lemma: "falar",
        tenseId: "subjunctive-present",
        template: "quando eu ___ bem", // position 3
        blanks: [],
      },
      {
        id: "sent-2",
        lemma: "estudar",
        tenseId: "subjunctive-present",
        template: "quando eu ___ muito", // position 3
        blanks: [],
      },
      {
        id: "sent-3",
        lemma: "ler",
        tenseId: "subjunctive-present",
        template: "___ o livro agora", // position 1
        blanks: [],
      },
      {
        id: "sent-4",
        lemma: "comer",
        tenseId: "subjunctive-present",
        template: "então você pode ___ isso agora", // position 4
        blanks: [],
      },
    ];

    const result = analyzeVerbPlacement(sentences, "subjunctive-present");

    assert.strictEqual(result.distribution[1], 1);
    assert.strictEqual(result.distribution[3], 2);
    assert.strictEqual(result.distribution[4], 1);
  });

  test("filters sentences by tenseId", () => {
    const sentences = [
      {
        id: "sent-1",
        lemma: "falar",
        tenseId: "subjunctive-present",
        template: "eu ___ bem", // position 2 (early)
        blanks: [],
      },
      {
        id: "sent-2",
        lemma: "estudar",
        tenseId: "subjunctive-future",
        template: "quando eu ___ muito", // should be ignored
        blanks: [],
      },
      {
        id: "sent-3",
        lemma: "ler",
        tenseId: "subjunctive-present",
        template: "quando você terminar o trabalho você ___ isso", // position 6 (late)
        blanks: [],
      },
    ];

    const result = analyzeVerbPlacement(sentences, "subjunctive-present");

    assert.strictEqual(result.early.count, 1);
    assert.strictEqual(result.late.count, 1);
    assert.strictEqual(result.early.percentage, 50.0);
    assert.strictEqual(result.late.percentage, 50.0);
  });

  test("handles empty result set", () => {
    const sentences = [
      {
        id: "sent-1",
        lemma: "falar",
        tenseId: "subjunctive-future",
        template: "eu ___ bem",
        blanks: [],
      },
    ];

    const result = analyzeVerbPlacement(sentences, "subjunctive-present");

    assert.strictEqual(result.early.count, 0);
    assert.strictEqual(result.early.percentage, 0);
    assert.strictEqual(result.late.count, 0);
    assert.strictEqual(result.late.percentage, 0);
    assert.deepStrictEqual(result.distribution, {});
  });

  test("treats position 3 as early", () => {
    const sentences = [
      {
        id: "sent-1",
        lemma: "falar",
        tenseId: "subjunctive-present",
        template: "eu agora ___ bem", // position 3 (boundary - early)
        blanks: [],
      },
    ];

    const result = analyzeVerbPlacement(sentences, "subjunctive-present");

    assert.strictEqual(result.early.count, 1);
    assert.strictEqual(result.late.count, 0);
  });

  test("treats position 4 as late", () => {
    const sentences = [
      {
        id: "sent-1",
        lemma: "falar",
        tenseId: "subjunctive-present",
        template: "eu agora sempre ___ bem", // position 4 (late)
        blanks: [],
      },
    ];

    const result = analyzeVerbPlacement(sentences, "subjunctive-present");

    assert.strictEqual(result.early.count, 0);
    assert.strictEqual(result.late.count, 1);
  });

  test("handles sentences without blanks", () => {
    const sentences = [
      {
        id: "sent-1",
        lemma: "falar",
        tenseId: "subjunctive-present",
        template: "eu falo português bem", // no blank
        blanks: [],
      },
      {
        id: "sent-2",
        lemma: "estudar",
        tenseId: "subjunctive-present",
        template: "quando eu ___ muito", // position 3 (early)
        blanks: [],
      },
    ];

    const result = analyzeVerbPlacement(sentences, "subjunctive-present");

    // Sentence without blank should be ignored (position -1 is not counted)
    assert.strictEqual(result.early.count, 1);
    assert.strictEqual(result.late.count, 0);
  });
});
