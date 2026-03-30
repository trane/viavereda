// scripts/tests/generate-vocab-cards.test.ts
import { describe, it } from "node:test";
import assert from "node:assert";
import {
  isAtOrBelowLevel,
  getLevelsAtOrBelow,
  validateCard,
  generateCardId,
  generateTieredCards,
} from "../generate-vocab-cards.ts";
import type { VocabEntry } from "../lib/vocab-types.ts";
import type { CefrLevel } from "../lib/dataset-types.ts";

describe("generate-vocab-cards", () => {
  describe("isAtOrBelowLevel", () => {
    it("returns true for same level", () => {
      assert.strictEqual(isAtOrBelowLevel("A1", "A1"), true);
      assert.strictEqual(isAtOrBelowLevel("B2", "B2"), true);
    });

    it("returns true for lower levels", () => {
      assert.strictEqual(isAtOrBelowLevel("A1", "A2"), true);
      assert.strictEqual(isAtOrBelowLevel("A1", "C2"), true);
      assert.strictEqual(isAtOrBelowLevel("B1", "B2"), true);
    });

    it("returns false for higher levels", () => {
      assert.strictEqual(isAtOrBelowLevel("A2", "A1"), false);
      assert.strictEqual(isAtOrBelowLevel("C2", "A1"), false);
      assert.strictEqual(isAtOrBelowLevel("B2", "B1"), false);
    });
  });

  describe("getLevelsAtOrBelow", () => {
    it("returns only A1 for A1", () => {
      assert.deepStrictEqual(getLevelsAtOrBelow("A1"), ["A1"]);
    });

    it("returns A1-A2 for A2", () => {
      assert.deepStrictEqual(getLevelsAtOrBelow("A2"), ["A1", "A2"]);
    });

    it("returns all levels for C2", () => {
      assert.deepStrictEqual(getLevelsAtOrBelow("C2"), ["A1", "A2", "B1", "B2", "C1", "C2"]);
    });
  });

  describe("validateCard", () => {
    it("returns no errors for valid card", () => {
      const card = {
        id: "vocab-casa-f-A1",
        baseWord: "casa",
        gender: "feminine" as const,
        cefrLevel: "A1" as CefrLevel,
        meanings: [{ english: "house", cefrLevel: "A1" as CefrLevel }],
      };
      const errors = validateCard(card);
      assert.deepStrictEqual(errors, []);
    });

    it("rejects empty baseWord", () => {
      const card = {
        id: "vocab-test-m-A1",
        baseWord: "",
        gender: "masculine" as const,
        cefrLevel: "A1" as CefrLevel,
        meanings: [{ english: "test", cefrLevel: "A1" as CefrLevel }],
      };
      const errors = validateCard(card);
      assert.ok(errors.some((e) => e.includes("empty baseWord")));
    });

    it("rejects empty meanings", () => {
      const card = {
        id: "vocab-casa-f-A1",
        baseWord: "casa",
        gender: "feminine" as const,
        cefrLevel: "A1" as CefrLevel,
        meanings: [],
      };
      const errors = validateCard(card);
      assert.ok(errors.some((e) => e.includes("no meanings")));
    });

    it("rejects meaning with level above card level", () => {
      const card = {
        id: "vocab-casa-f-A1",
        baseWord: "casa",
        gender: "feminine" as const,
        cefrLevel: "A1" as CefrLevel,
        meanings: [{ english: "house", cefrLevel: "B1" as CefrLevel }],
      };
      const errors = validateCard(card);
      assert.ok(errors.some((e) => e.includes("above card level")));
    });

    it("accepts meaning with level below card level", () => {
      const card = {
        id: "vocab-livro-m-A2",
        baseWord: "livro",
        gender: "masculine" as const,
        cefrLevel: "A2" as CefrLevel,
        meanings: [
          { english: "book", cefrLevel: "A1" as CefrLevel },
          { english: "tome", cefrLevel: "A2" as CefrLevel },
        ],
      };
      const errors = validateCard(card);
      assert.deepStrictEqual(errors, []);
    });
  });

  describe("generateCardId", () => {
    it("generates correct format for masculine", () => {
      const id = generateCardId("livro", "masculine", "A1");
      assert.strictEqual(id, "vocab-livro-m-A1");
    });

    it("generates correct format for feminine", () => {
      const id = generateCardId("casa", "feminine", "A2");
      assert.strictEqual(id, "vocab-casa-f-A2");
    });

    it("lowercases baseWord", () => {
      const id = generateCardId("CASA", "feminine", "A1");
      assert.strictEqual(id, "vocab-casa-f-A1");
    });
  });

  describe("generateTieredCards", () => {
    it("generates single card for single-level word", () => {
      const entries: VocabEntry[] = [
        { portuguese: "casa", gender: "feminine", english: "house", cefr: "A1", pos: "noun" },
      ];
      const result = generateTieredCards(entries);

      assert.strictEqual(result.cards.length, 1);
      assert.strictEqual(result.cards[0].id, "vocab-casa-f-A1");
      assert.strictEqual(result.cards[0].cefrLevel, "A1");
      assert.strictEqual(result.cards[0].meanings.length, 1);
    });

    it("generates multiple tiered cards for multi-level word", () => {
      const entries: VocabEntry[] = [
        { portuguese: "livro", gender: "masculine", english: "book", cefr: "A1", pos: "noun" },
        { portuguese: "livro", gender: "masculine", english: "tome", cefr: "A2", pos: "noun" },
      ];
      const result = generateTieredCards(entries);

      assert.strictEqual(result.cards.length, 2);

      // A1 card should have only "book"
      const a1Card = result.cards.find((c) => c.cefrLevel === "A1");
      assert.ok(a1Card);
      assert.strictEqual(a1Card.id, "vocab-livro-m-A1");
      assert.strictEqual(a1Card.meanings.length, 1);
      assert.strictEqual(a1Card.meanings[0].english, "book");

      // A2 card should have both "book" and "tome"
      const a2Card = result.cards.find((c) => c.cefrLevel === "A2");
      assert.ok(a2Card);
      assert.strictEqual(a2Card.id, "vocab-livro-m-A2");
      assert.strictEqual(a2Card.meanings.length, 2);
    });

    it("keeps different genders as separate cards", () => {
      const entries: VocabEntry[] = [
        {
          portuguese: "capital",
          gender: "masculine",
          english: "capital (money)",
          cefr: "B1",
          pos: "noun",
        },
        {
          portuguese: "capital",
          gender: "feminine",
          english: "capital (city)",
          cefr: "A2",
          pos: "noun",
        },
      ];
      const result = generateTieredCards(entries);

      assert.strictEqual(result.cards.length, 2);
      const ids = result.cards.map((c) => c.id);
      assert.ok(ids.includes("vocab-capital-m-B1"));
      assert.ok(ids.includes("vocab-capital-f-A2"));
    });

    it("groups same-level meanings together", () => {
      const entries: VocabEntry[] = [
        { portuguese: "casa", gender: "feminine", english: "house", cefr: "A1", pos: "noun" },
        { portuguese: "casa", gender: "feminine", english: "home", cefr: "A1", pos: "noun" },
      ];
      const result = generateTieredCards(entries);

      assert.strictEqual(result.cards.length, 1);
      assert.strictEqual(result.cards[0].meanings.length, 2);
      const meanings = result.cards[0].meanings.map((m) => m.english);
      assert.ok(meanings.includes("house"));
      assert.ok(meanings.includes("home"));
    });

    it("handles three-level tiering correctly", () => {
      const entries: VocabEntry[] = [
        { portuguese: "banco", gender: "masculine", english: "bench", cefr: "A1", pos: "noun" },
        { portuguese: "banco", gender: "masculine", english: "bank", cefr: "A2", pos: "noun" },
        {
          portuguese: "banco",
          gender: "masculine",
          english: "financial institution",
          cefr: "B1",
          pos: "noun",
        },
      ];
      const result = generateTieredCards(entries);

      assert.strictEqual(result.cards.length, 3);

      // A1: only bench
      const a1 = result.cards.find((c) => c.cefrLevel === "A1")!;
      assert.strictEqual(a1.meanings.length, 1);

      // A2: bench + bank
      const a2 = result.cards.find((c) => c.cefrLevel === "A2")!;
      assert.strictEqual(a2.meanings.length, 2);

      // B1: all three
      const b1 = result.cards.find((c) => c.cefrLevel === "B1")!;
      assert.strictEqual(b1.meanings.length, 3);
    });

    it("does not duplicate meanings with same english text", () => {
      const entries: VocabEntry[] = [
        { portuguese: "casa", gender: "feminine", english: "house", cefr: "A1", pos: "noun" },
        { portuguese: "casa", gender: "feminine", english: "house", cefr: "A1", pos: "noun" },
      ];
      const result = generateTieredCards(entries);

      assert.strictEqual(result.cards[0].meanings.length, 1);
    });

    it("sorts meanings by CEFR level then alphabetically", () => {
      const entries: VocabEntry[] = [
        { portuguese: "livro", gender: "masculine", english: "tome", cefr: "A2", pos: "noun" },
        { portuguese: "livro", gender: "masculine", english: "book", cefr: "A1", pos: "noun" },
        { portuguese: "livro", gender: "masculine", english: "album", cefr: "A1", pos: "noun" },
      ];
      const result = generateTieredCards(entries);

      const a2Card = result.cards.find((c) => c.cefrLevel === "A2")!;
      // Should be sorted: A1 meanings first (alphabetically), then A2
      assert.strictEqual(a2Card.meanings[0].english, "album");
      assert.strictEqual(a2Card.meanings[1].english, "book");
      assert.strictEqual(a2Card.meanings[2].english, "tome");
    });

    it("returns correct stats", () => {
      const entries: VocabEntry[] = [
        { portuguese: "casa", gender: "feminine", english: "house", cefr: "A1", pos: "noun" },
        { portuguese: "livro", gender: "masculine", english: "book", cefr: "A1", pos: "noun" },
        { portuguese: "livro", gender: "masculine", english: "tome", cefr: "A2", pos: "noun" },
      ];
      const result = generateTieredCards(entries);

      assert.strictEqual(result.stats.inputEntries, 3);
      assert.strictEqual(result.stats.uniqueWordGenderPairs, 2);
      assert.strictEqual(result.stats.tieredCardsGenerated, 3); // casa A1, livro A1, livro A2
    });

    it("handles empty input", () => {
      const result = generateTieredCards([]);

      assert.deepStrictEqual(result.cards, []);
      assert.strictEqual(result.stats.inputEntries, 0);
      assert.strictEqual(result.stats.uniqueWordGenderPairs, 0);
    });
  });
});
