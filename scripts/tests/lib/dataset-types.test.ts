// scripts/tests/lib/dataset-types.test.ts
import { describe, it } from "node:test";
import assert from "node:assert";
import type { Tense, Lemma, Conjugation, Sentence, Form } from "../../lib/dataset-types.ts";

describe("Dataset Types", () => {
  it("should validate tense structure", () => {
    const tense: Tense = {
      id: "presente",
      name: "Presente do Indicativo",
      baseCefrLevel: "A1",
      validPersons: ["1s", "3s", "1p", "3p"],
    };
    assert.strictEqual(tense.id, "presente");
    assert.strictEqual(tense.validPersons.length, 4);
  });

  it("should validate tense with fewer persons (imperativo)", () => {
    const tense: Tense = {
      id: "imperativo",
      name: "Imperativo",
      baseCefrLevel: "A2",
      validPersons: ["3s", "1p", "3p"],
    };
    assert.strictEqual(tense.validPersons.length, 3);
    assert.ok(!tense.validPersons.includes("1s"));
  });

  it("should validate lemma structure with frequency", () => {
    const lemma: Lemma = {
      id: "ser",
      frequencyRank: 1,
      transitivity: "linking",
      regencia: ["—"],
    };
    assert.strictEqual(lemma.frequencyRank, 1);
  });

  it("should validate conjugation with person codes", () => {
    const conjugation: Conjugation = {
      lemma: "ser",
      tenses: {
        presente: {
          "1s": "sou",
          "3s": "é",
          "1p": "somos",
          "3p": "são",
        },
      },
      participle: "sido",
    };
    assert.strictEqual(conjugation.tenses.presente["1s"], "sou");
  });

  it("should handle double participles", () => {
    const conjugation: Conjugation = {
      lemma: "aceitar",
      tenses: {},
      participle: {
        regular: "aceitado",
        irregular: "aceito",
      },
    };
    assert.strictEqual(typeof conjugation.participle, "object");
  });

  it("should handle defective verbs with null forms", () => {
    const conjugation: Conjugation = {
      lemma: "colorir",
      tenses: {
        presente: {
          "1s": null,
          "3s": "colore",
          "1p": "colorimos",
          "3p": "colorem",
        },
      },
      participle: "colorido",
    };
    assert.strictEqual(conjugation.tenses.presente["1s"], null);
  });

  it("should validate sentence with form blanks", () => {
    const sentence: Sentence = {
      id: "abc123",
      template: "____ muito inteligente.",
      blanks: [
        {
          position: 1,
          type: "form",
          valid: [{ lemma: "ser", tense: "presente" }],
        },
      ],
      vocabLevel: "A1",
    };
    assert.strictEqual(sentence.blanks[0].type, "form");
  });

  it("should validate sentence with slots for agreement", () => {
    const sentence: Sentence = {
      id: "def456",
      template: "{subject} ____ {adjective}.",
      blanks: [{ position: 1, type: "form", valid: [{ lemma: "estar", tense: "presente" }] }],
      slots: {
        subject: { ms: "Ele", fs: "Ela", mp: "Eles", fp: "Elas" },
        adjective: { ms: "cansado", fs: "cansada", mp: "cansados", fp: "cansadas" },
      },
      vocabLevel: "A1",
    };
    assert.strictEqual(sentence.slots?.subject.ms, "Ele");
  });

  it("should validate form with CEFR level", () => {
    const form: Form = {
      tense: "presente",
      person: "1s",
      form: "sou",
      cefrLevel: "A1",
    };
    assert.strictEqual(form.cefrLevel, "A1");
  });
});
