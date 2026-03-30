// scripts/tests/parse-vocab-csv.test.ts
import { describe, it } from "node:test";
import assert from "node:assert";
import {
  validateHeaders,
  parseVocabRow,
  groupEntriesToCards,
  parseVocabCSV,
} from "../parse-vocab-csv.ts";
import type { VocabEntry } from "../lib/vocab-types.ts";

describe("parse-vocab-csv", () => {
  describe("validateHeaders", () => {
    it("accepts valid headers", () => {
      const headers = ["portuguese", "gender", "english", "cefr", "pos"];
      const result = validateHeaders(headers);
      assert.strictEqual(result.valid, true);
      assert.deepStrictEqual(result.missing, []);
    });

    it("accepts headers with different casing", () => {
      const headers = ["Portuguese", "GENDER", "English", "CEFR", "POS"];
      const result = validateHeaders(headers);
      assert.strictEqual(result.valid, true);
      assert.deepStrictEqual(result.missing, []);
    });

    it("accepts headers with extra whitespace", () => {
      const headers = [" portuguese ", " gender", "english ", "cefr", "pos"];
      const result = validateHeaders(headers);
      assert.strictEqual(result.valid, true);
      assert.deepStrictEqual(result.missing, []);
    });

    it("rejects missing headers", () => {
      const headers = ["portuguese", "english"];
      const result = validateHeaders(headers);
      assert.strictEqual(result.valid, false);
      assert.ok(result.missing.includes("gender"));
      assert.ok(result.missing.includes("cefr"));
      assert.ok(result.missing.includes("pos"));
    });

    it("handles empty headers array", () => {
      const result = validateHeaders([]);
      assert.strictEqual(result.valid, false);
      assert.strictEqual(result.missing.length, 5);
    });
  });

  describe("parseVocabRow", () => {
    it("parses a valid row", () => {
      const row = {
        portuguese: "casa",
        gender: "f",
        english: "house",
        cefr: "A1",
        pos: "noun",
      };
      const result = parseVocabRow(row, 2);
      assert.strictEqual(result.error, null);
      assert.strictEqual(result.warning, null);
      assert.deepStrictEqual(result.entry, {
        portuguese: "casa",
        gender: "feminine",
        english: "house",
        cefr: "A1",
        pos: "noun",
      });
    });

    it("accepts full gender names", () => {
      const row = {
        portuguese: "livro",
        gender: "masculine",
        english: "book",
        cefr: "A1",
        pos: "noun",
      };
      const result = parseVocabRow(row, 2);
      assert.strictEqual(result.error, null);
      assert.strictEqual(result.entry?.gender, "masculine");
    });

    it("skips rows with empty gender (verbs)", () => {
      const row = {
        portuguese: "falar",
        gender: "",
        english: "to speak",
        cefr: "A1",
        pos: "verb",
      };
      const result = parseVocabRow(row, 2);
      assert.strictEqual(result.entry, null);
      assert.strictEqual(result.error, null);
      assert.ok(result.warning?.includes("empty gender"));
    });

    it("rejects missing portuguese", () => {
      const row = {
        portuguese: "",
        gender: "m",
        english: "something",
        cefr: "A1",
        pos: "noun",
      };
      const result = parseVocabRow(row, 2);
      assert.strictEqual(result.entry, null);
      assert.ok(result.error?.includes("Missing portuguese"));
    });

    it("rejects invalid gender", () => {
      const row = {
        portuguese: "casa",
        gender: "neuter",
        english: "house",
        cefr: "A1",
        pos: "noun",
      };
      const result = parseVocabRow(row, 2);
      assert.strictEqual(result.entry, null);
      assert.ok(result.error?.includes("Invalid gender"));
    });

    it("rejects missing english", () => {
      const row = {
        portuguese: "casa",
        gender: "f",
        english: "",
        cefr: "A1",
        pos: "noun",
      };
      const result = parseVocabRow(row, 2);
      assert.strictEqual(result.entry, null);
      assert.ok(result.error?.includes("Missing english"));
    });

    it("rejects invalid CEFR level", () => {
      const row = {
        portuguese: "casa",
        gender: "f",
        english: "house",
        cefr: "X1",
        pos: "noun",
      };
      const result = parseVocabRow(row, 2);
      assert.strictEqual(result.entry, null);
      assert.ok(result.error?.includes("Invalid CEFR"));
    });

    it("rejects invalid POS", () => {
      const row = {
        portuguese: "casa",
        gender: "f",
        english: "house",
        cefr: "A1",
        pos: "verb",
      };
      const result = parseVocabRow(row, 2);
      assert.strictEqual(result.entry, null);
      assert.ok(result.error?.includes("Invalid POS"));
    });

    it("handles case-insensitive CEFR", () => {
      const row = {
        portuguese: "casa",
        gender: "f",
        english: "house",
        cefr: "a1",
        pos: "noun",
      };
      const result = parseVocabRow(row, 2);
      assert.strictEqual(result.entry?.cefr, "A1");
    });
  });

  describe("groupEntriesToCards", () => {
    it("groups entries by portuguese and gender", () => {
      const entries: VocabEntry[] = [
        { portuguese: "banco", gender: "masculine", english: "bank", cefr: "A1", pos: "noun" },
        { portuguese: "banco", gender: "masculine", english: "bench", cefr: "A1", pos: "noun" },
      ];
      const cards = groupEntriesToCards(entries);
      assert.strictEqual(cards.length, 1);
      assert.strictEqual(cards[0].id, "banco-m");
      assert.deepStrictEqual(cards[0].meanings, ["bank", "bench"]);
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
          cefr: "B1",
          pos: "noun",
        },
      ];
      const cards = groupEntriesToCards(entries);
      assert.strictEqual(cards.length, 2);
      const ids = cards.map((c) => c.id);
      assert.ok(ids.includes("capital-m"));
      assert.ok(ids.includes("capital-f"));
    });

    it("uses first CEFR level for grouped entries", () => {
      const entries: VocabEntry[] = [
        { portuguese: "casa", gender: "feminine", english: "house", cefr: "A1", pos: "noun" },
        { portuguese: "casa", gender: "feminine", english: "home", cefr: "A2", pos: "noun" },
      ];
      const cards = groupEntriesToCards(entries);
      assert.strictEqual(cards[0].cefr, "A1");
    });

    it("does not duplicate meanings", () => {
      const entries: VocabEntry[] = [
        { portuguese: "casa", gender: "feminine", english: "house", cefr: "A1", pos: "noun" },
        { portuguese: "casa", gender: "feminine", english: "house", cefr: "A1", pos: "noun" },
      ];
      const cards = groupEntriesToCards(entries);
      assert.strictEqual(cards[0].meanings.length, 1);
    });

    it("handles empty input", () => {
      const cards = groupEntriesToCards([]);
      assert.deepStrictEqual(cards, []);
    });
  });

  describe("parseVocabCSV", () => {
    it("returns error for non-existent file", () => {
      const result = parseVocabCSV("/nonexistent/path/vocab.csv");
      assert.strictEqual(result.errors.length, 1);
      assert.ok(result.errors[0].includes("not found"));
      assert.strictEqual(result.cards.length, 0);
    });

    it("returns expected stats structure", () => {
      const result = parseVocabCSV("/nonexistent/path/vocab.csv");
      assert.ok("totalRows" in result.stats);
      assert.ok("validRows" in result.stats);
      assert.ok("skippedVerbs" in result.stats);
      assert.ok("skippedInvalid" in result.stats);
      assert.ok("uniqueCards" in result.stats);
    });
  });
});
